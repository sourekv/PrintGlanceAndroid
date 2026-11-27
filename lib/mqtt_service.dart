import 'dart:async';
import 'dart:convert';
import 'dart:io' show SocketException, X509Certificate;
import 'dart:math';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:mqtt_client/mqtt_client.dart';
import 'package:mqtt_client/mqtt_server_client.dart';

import 'diagnostic_log.dart';

enum MqttConnectionStateStatus {
  disconnected,
  connecting,
  connected,
  error,
}

/// Decodes the HTML entities that the printer leaves in the job name
/// (`subtask_name`): a name typed as "A & B" arrives as "A &amp; B".
///
/// Handles `&amp;`, `&lt;`, `&gt;`, `&quot;`, `&apos;` and numeric references
/// (`&#39;`, `&#x27;`). The text is decoded in one pass, so `&amp;lt;` becomes
/// `&lt;`, not `<`. Anything else that looks like an entity, and a numeric
/// reference that is not a valid character, is left as it is.
String decodeHtmlEntities(String text) {
  if (!text.contains('&')) return text;
  return text.replaceAllMapped(
    RegExp(r'&(#[xX][0-9a-fA-F]+|#[0-9]+|[a-zA-Z]+);'),
    (match) {
      final entity = match.group(1)!;
      if (entity.startsWith('#')) {
        final isHex = entity.startsWith('#x') || entity.startsWith('#X');
        final code = int.tryParse(
          entity.substring(isHex ? 2 : 1),
          radix: isHex ? 16 : 10,
        );
        if (code == null ||
            code <= 0 ||
            code > 0x10FFFF ||
            (code >= 0xD800 && code <= 0xDFFF)) {
          return match.group(0)!;
        }
        return String.fromCharCode(code);
      }
      switch (entity) {
        case 'amp':
          return '&';
        case 'lt':
          return '<';
        case 'gt':
          return '>';
        case 'quot':
          return '"';
        case 'apos':
          return "'";
        default:
          return match.group(0)!;
      }
    },
  );
}

/// Why a connection attempt failed, as far as it can be told. The
/// classification is based on the exception type and the MQTT return code,
/// never on message texts or OS error numbers, which differ between systems.
enum ConnectionFailure {
  /// No failure (yet).
  none,

  /// The printer answered and refused the access code.
  wrongAccessCode,

  /// The printer could not be reached: switched off, other network, other
  /// address (a socket error).
  unreachable,

  /// Anything else.
  other,
}

/// Sorts a failed connection attempt into a [ConnectionFailure].
///
/// Measured against a real printer (see tool/probe_connection.dart): a wrong
/// access code ends with a NoConnectionException and the return code
/// notAuthorized; an unreachable printer (switched off, other network, other
/// address) ends with a SocketException, or, when the network connection
/// timeout of the client (see [_networkTimeoutMs]) elapses, with a
/// NoConnectionException that carries no return code.
ConnectionFailure classifyConnectionFailure(
  Object error,
  MqttConnectReturnCode? returnCode,
) {
  if (returnCode == MqttConnectReturnCode.notAuthorized ||
      returnCode == MqttConnectReturnCode.badUsernameOrPassword) {
    return ConnectionFailure.wrongAccessCode;
  }
  if (error is SocketException) return ConnectionFailure.unreachable;
  if (error is NoConnectionException &&
      (returnCode == null || returnCode == MqttConnectReturnCode.noneSpecified)) {
    return ConnectionFailure.unreachable;
  }
  return ConnectionFailure.other;
}

/// The serial number of a Bambu Lab printer from the subject of its TLS
/// certificate (the common name, e.g. `/CN=01P00A000000000`), or null when the
/// subject has no common name that looks like a serial number (8 to 32 letters
/// and digits).
///
/// The printer's MQTT topics contain the serial number. Some models (seen with
/// a P1-series printer, serial starting with 01P) close the connection right
/// after a subscription with the wildcard `device/+/report`, so the app needs
/// the serial number before the first message arrives.
String? serialFromCertificateSubject(String subject) {
  final match = RegExp(r'CN=([A-Za-z0-9]{8,32})(?:[/,]|$)').firstMatch(subject);
  return match?.group(1);
}

/// The type and text of an error from connecting, with the operating system's
/// error number and the address for a socket error, for the diagnostic log.
String describeConnectionError(Object error) {
  if (error is SocketException) {
    final os = error.osError;
    return 'SocketException: "${error.message}"'
        '${os != null ? ', OS error ${os.errorCode} "${os.message}"' : ''}'
        '${error.address != null ? ', address ${error.address!.address}' : ''}'
        '${error.port != null ? ', port ${error.port}' : ''}';
  }
  return '${error.runtimeType}: $error';
}

class TelemetryData {
  final String rawGcodeState;
  final double progressValue;
  final String? serialNumber;
  final String? taskName;
  final double nozzleTemp;
  final double nozzleTargetTemp;
  final double bedTemp;
  final double bedTargetTemp;
  final int remainingMinutes;
  final bool hasJob;
  // print_error and fail_reason of the last reports that contained them (0 =
  // none). With the state FAILED they tell a print cancelled by the user from a
  // real failure. The printer sends the number first in print_error, a few
  // seconds later it also appears in fail_reason, and print_error then returns
  // to 0 while fail_reason keeps it.
  final int printError;
  final int failReason;
  // False until the first message from the printer has been processed (and
  // again after the data was cleared); the card then shows "-" for temperatures.
  final bool hasData;

  TelemetryData({
    this.rawGcodeState = "UNKNOWN", // until the printer reports a state
    this.progressValue = 0.0,
    this.serialNumber,
    this.taskName,
    this.nozzleTemp = 0.0,
    this.nozzleTargetTemp = 0.0,
    this.bedTemp = 0.0,
    this.bedTargetTemp = 0.0,
    this.remainingMinutes = 0,
    this.hasJob = false,
    this.printError = 0,
    this.failReason = 0,
    this.hasData = false,
  });

  TelemetryData copyWith({
    String? rawGcodeState,
    double? progressValue,
    String? serialNumber,
    String? taskName,
    double? nozzleTemp,
    double? nozzleTargetTemp,
    double? bedTemp,
    double? bedTargetTemp,
    int? remainingMinutes,
    bool? hasJob,
    int? printError,
    int? failReason,
    bool? hasData,
  }) {
    return TelemetryData(
      rawGcodeState: rawGcodeState ?? this.rawGcodeState,
      progressValue: progressValue ?? this.progressValue,
      serialNumber: serialNumber ?? this.serialNumber,
      taskName: taskName ?? this.taskName,
      nozzleTemp: nozzleTemp ?? this.nozzleTemp,
      nozzleTargetTemp: nozzleTargetTemp ?? this.nozzleTargetTemp,
      bedTemp: bedTemp ?? this.bedTemp,
      bedTargetTemp: bedTargetTemp ?? this.bedTargetTemp,
      remainingMinutes: remainingMinutes ?? this.remainingMinutes,
      hasJob: hasJob ?? this.hasJob,
      printError: printError ?? this.printError,
      failReason: failReason ?? this.failReason,
      hasData: hasData ?? this.hasData,
    );
  }
}

class MqttService {
  MqttService({this.log});

  /// Where the communication with the printer is recorded (see
  /// [DiagnosticLog]); null records nothing.
  final DiagnosticLog? log;

  void _log(String kind, String text) => log?.add(kind, text);

  MqttServerClient? client;
  Timer? updateTimer;
  StreamSubscription<List<MqttReceivedMessage<MqttMessage?>>>? _messagesSubscription;

  // Unique per app instance, so that e.g. phone and PC can be connected at
  // the same time without the broker kicking one of them out.
  final String _clientId =
      'printglance_${Random().nextInt(1 << 32).toRadixString(16)}';

  // After an unexpected disconnect the app retries a limited number of times
  // with growing pauses (about a minute in total), then gives up and reports
  // an error. The user can retry manually.
  static const List<Duration> _reconnectDelays = [
    Duration(seconds: 2),
    Duration(seconds: 4),
    Duration(seconds: 8),
    Duration(seconds: 16),
    Duration(seconds: 30),
  ];
  Timer? _reconnectTimer;
  int _reconnectAttempts = 0;

  // The longest time (ms) the network connection to the printer (TCP and the
  // TLS handshake) may take. Without it a printer that does not answer (wrong
  // address, other network) is given up on only after the system's own TCP
  // timeout, about 21 s on Windows. Needs mqtt_client 10.12.0 or newer.
  static const int _networkTimeoutMs = 8000;
  String? _ip;
  String? _accessCode;

  // The serial number read from the printer's TLS certificate during the
  // current connection (see [serialFromCertificateSubject]); null when unknown.
  String? _certificateSerial;

  /// The serial number for the MQTT topics: from the printer's messages, else
  /// from its certificate.
  String? get _topicSerial => _telemetry.serialNumber ?? _certificateSerial;

  // The reason of the last failed attempt; read when the status becomes
  // [MqttConnectionStateStatus.error]. A wrong access code is not retried.
  ConnectionFailure _lastFailure = ConnectionFailure.none;
  ConnectionFailure get lastFailure => _lastFailure;

  final StreamController<MqttConnectionStateStatus> _statusController =
      StreamController<MqttConnectionStateStatus>.broadcast();
  final StreamController<TelemetryData> _telemetryController =
      StreamController<TelemetryData>.broadcast();

  Stream<MqttConnectionStateStatus> get statusStream => _statusController.stream;
  Stream<TelemetryData> get telemetryStream => _telemetryController.stream;

  TelemetryData _telemetry = TelemetryData();

  // The raw text of the last report with a `print` object, and of the last one
  // that contained `fail_reason`. Kept only in memory, for diagnostics (the
  // settings can copy it); cleared when a connection is started or ended.
  String? _lastReport;
  String? _lastErrorReport;

  // A short history of the status fields, one line per change with the time, so
  // that the order in which the printer sends them can be seen (for example
  // after a cancelled print). Kept only in memory.
  static const List<String> _traceKeys = [
    'gcode_state',
    'fail_reason',
    'print_error',
    'mc_print_error_code',
    'err',
  ];
  static const int _traceMaxLines = 60;
  final List<String> _trace = [];
  String? _lastTraceBody;

  /// Text for diagnostics: the history of the status fields followed by the raw
  /// text of a recent report (the last one that had a `fail_reason`, otherwise
  /// the last one at all). Null until a report arrives.
  String? get diagnostics {
    final String? report = _lastErrorReport ?? _lastReport;
    if (report == null) return null;
    return 'Status history (time, fields as sent):\n${_trace.join('\n')}\n\n'
        'Last report:\n$report';
  }

  void _recordTrace(Map<String, dynamic> printData) {
    final List<String> parts = [
      for (final key in _traceKeys)
        if (printData.containsKey(key)) '$key=${jsonEncode(printData[key])}',
    ];
    if (parts.isEmpty) return;
    final String body = parts.join(' ');
    if (body == _lastTraceBody) return;
    _lastTraceBody = body;
    final DateTime now = DateTime.now();
    String two(int n) => n.toString().padLeft(2, '0');
    _trace.add('${two(now.hour)}:${two(now.minute)}:${two(now.second)} $body');
    if (_trace.length > _traceMaxLines) _trace.removeAt(0);
  }

  static double? _asDouble(dynamic value) => value is num ? value.toDouble() : null;
  static int? _asInt(dynamic value) => value is num ? value.toInt() : null;

  // Like _asInt, but also accepts a number sent as text (fail_reason is "50348044").
  static int? _asIntOrText(dynamic value) =>
      value is String ? int.tryParse(value.trim()) : _asInt(value);

  void requestImmediateUpdate() {
    if (client?.connectionStatus?.state != MqttConnectionState.connected) return;

    final Map<String, dynamic> requestJson = {
      "pushing": {
        "sequence_id": "0",
        "command": "pushall"
      }
    };

    final builder = MqttClientPayloadBuilder();
    builder.addString(jsonEncode(requestJson));
    
    // Bambu printers listen on device/<serial>/request. The serial number is
    // read from the printer's certificate when connecting and from the topic
    // of the reports; without it the generic topic is the fallback.
    final serial = _topicSerial;
    final requestTopic = serial != null ? 'device/$serial/request' : 'device/request';

    _log('OUT', 'PUBLISH $requestTopic ${jsonEncode(requestJson)}');
    client!.publishMessage(requestTopic, MqttQos.atMostOnce, builder.payload!);
  }

  void startUpdateTimer() {
    updateTimer?.cancel(); 
    updateTimer = Timer.periodic(const Duration(seconds: 10), (timer) {
      requestImmediateUpdate();
    });
  }

  /// Stops the timer and drops the current client, so that a new connect()
  /// never leaves an old client, timer or message listener running.
  void _teardownClient() {
    updateTimer?.cancel();
    updateTimer = null;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _messagesSubscription?.cancel();
    _messagesSubscription = null;
    final oldClient = client;
    client = null;
    if (oldClient != null) {
      oldClient.onConnected = null;
      oldClient.onDisconnected = null;
      oldClient.onAutoReconnect = null;
      oldClient.onAutoReconnected = null;
      oldClient.onSubscribed = null;
      oldClient.onSubscribeFail = null;
      oldClient.pingCallback = null;
      oldClient.pongCallback = null;
      oldClient.disconnect();
    }
  }

  /// Connects to the printer. [onError] is called when this first attempt
  /// fails. Later connection losses are handled by automatic retries (see
  /// [_reconnectDelays]) and reported only through the status stream.
  Future<void> connect({required String ip, required String accessCode, required Function onError}) async {
    if (ip.isEmpty || accessCode.isEmpty) return;

    _ip = ip;
    _accessCode = accessCode;
    log?.addSecret(accessCode);
    _log('CONN', 'connect requested: $ip:8883, client id $_clientId');
    _reconnectAttempts = 0;
    _lastFailure = ConnectionFailure.none;
    _lastReport = null;
    _lastErrorReport = null;
    _trace.clear();
    _lastTraceBody = null;
    _clearTelemetry(); // nothing from a previous connection or printer
    _statusController.add(MqttConnectionStateStatus.connecting);

    final result = await _openConnection();
    if (result == false) {
      _statusController.add(MqttConnectionStateStatus.error);
      onError();
    }
  }

  /// Opens one connection. Returns true on success, false when the attempt
  /// failed, and null when it was superseded by a newer connect(), disconnect()
  /// or dispose() meanwhile (the caller must then do nothing).
  Future<bool?> _openConnection() async {
    final ip = _ip;
    final accessCode = _accessCode;
    if (ip == null || accessCode == null) return null;

    _teardownClient();

    final newClient = MqttServerClient.withPort(ip, _clientId, 8883);
    client = newClient;
    _certificateSerial = null;
    String? lastCertificateLog; // the TLS check runs twice per connection
    newClient.logging(on: kDebugMode);
    newClient.keepAlivePeriod = 20;
    newClient.connectTimeoutPeriod = 5000;
    newClient.connectionTimeout = _networkTimeoutMs;

    // Bambu printers use a self-signed certificate on the local network.
    newClient.secure = true;
    newClient.onBadCertificate = (dynamic certificate) {
      // Reaching this point means TCP and the TLS handshake got as far as the
      // printer's certificate.
      final String text;
      if (certificate is X509Certificate) {
        if (identical(client, newClient)) {
          _certificateSerial = serialFromCertificateSubject(certificate.subject);
        }
        text = 'certificate accepted: subject "${certificate.subject}", '
            'issuer "${certificate.issuer}", valid '
            '${certificate.startValidity.toIso8601String()} to '
            '${certificate.endValidity.toIso8601String()}';
      } else {
        text = 'certificate accepted (${certificate.runtimeType})';
      }
      if (text != lastCertificateLog) {
        lastCertificateLog = text;
        _log('TLS', text);
      }
      return true;
    };
    newClient.onSubscribed = (topic) => _log('IN', 'SUBACK $topic');
    newClient.onSubscribeFail = (topic) => _log('IN', 'SUBACK failed $topic');
    newClient.pingCallback = () => _log('OUT', 'PINGREQ');
    newClient.pongCallback = () => _log('IN', 'PINGRESP');

    _log('CONN', 'opening $ip:8883 (TLS, network timeout ${_networkTimeoutMs}ms, '
        'MQTT connect timeout ${newClient.connectTimeoutPeriod}ms, '
        'keep alive ${newClient.keepAlivePeriod}s)');
    final Stopwatch stopwatch = Stopwatch()..start();

    // Set once connect() has succeeded; a disconnect during the connecting
    // phase is reported by the thrown exception instead.
    bool established = false;

    newClient.onConnected = () {
      _statusController.add(MqttConnectionStateStatus.connected);
    };

    // The connection dropped by itself (printer switched off, Wi-Fi gone, ...).
    newClient.onDisconnected = () {
      if (!identical(client, newClient)) return;
      final status = newClient.connectionStatus;
      _log('CONN', 'disconnected after ${stopwatch.elapsedMilliseconds}ms: '
          'origin ${status?.disconnectionOrigin.name}, '
          'return code ${status?.returnCode?.name}');
      if (!established) return;
      _teardownClient();
      _clearTelemetry(keepSerial: true); // old values must not look current
      _scheduleReconnect();
    };

    final connMessage = MqttConnectMessage()
        .withClientIdentifier(_clientId)
        .authenticateAs('bblp', accessCode)
        .startClean();
    newClient.connectionMessage = connMessage;
    // The access code is never written, only its length.
    _log('OUT', 'CONNECT client id $_clientId, user bblp, password **** '
        '(${accessCode.length} characters), clean session');

    try {
      await newClient.connect();

      if (!identical(client, newClient)) return null;
      established = true;
      _lastFailure = ConnectionFailure.none;
      _log('CONN', 'connected in ${stopwatch.elapsedMilliseconds}ms: '
          'return code ${newClient.connectionStatus?.returnCode?.name}');

      _messagesSubscription = newClient.updates!.listen((messages) {
        for (final message in messages) {
          final payload = message.payload;
          if (payload is! MqttPublishMessage) {
            _log('IN', '${payload.runtimeType} ${message.topic}');
            continue;
          }
          final String text =
              MqttPublishPayload.bytesToStringAsString(payload.payload.message);
          _log('IN', 'PUBLISH ${message.topic} '
              '(${payload.payload.message.length} bytes) $text');
          _handleMessage(message.topic, text);
        }
      });

      // The exact topic of this printer when its serial number is known: some
      // models drop the connection after a wildcard subscription.
      final serial = _topicSerial;
      final reportTopic =
          serial != null ? 'device/$serial/report' : 'device/+/report';
      _log('OUT', 'SUBSCRIBE $reportTopic'
          '${serial == null ? ' (serial number unknown, wildcard)' : ''}');
      newClient.subscribe(reportTopic, MqttQos.atMostOnce);

      Future.delayed(const Duration(milliseconds: 500), () {
        if (!identical(client, newClient)) return;
        requestImmediateUpdate();
        startUpdateTimer();
      });
      return true;
    } catch (e) {
      if (!identical(client, newClient)) return null;
      // Read the return code before the client is torn down.
      final status = newClient.connectionStatus;
      _lastFailure = classifyConnectionFailure(e, status?.returnCode);
      _log('CONN', 'connect failed after ${stopwatch.elapsedMilliseconds}ms: '
          '${describeConnectionError(e)}; state ${status?.state.name}, '
          'return code ${status?.returnCode?.name}, '
          'origin ${status?.disconnectionOrigin.name}; '
          'classified as ${_lastFailure.name}');
      _teardownClient();
      return false;
    }
  }

  /// Plans the next reconnect attempt, or gives up when the attempts are used
  /// up or when the printer refused the access code (trying again with the
  /// same code cannot succeed): the status becomes [error].
  void _scheduleReconnect() {
    if (_lastFailure == ConnectionFailure.wrongAccessCode ||
        _reconnectAttempts >= _reconnectDelays.length) {
      _log('CONN', 'giving up after $_reconnectAttempts reconnect attempts '
          '(last failure ${_lastFailure.name})');
      _clearTelemetry(keepSerial: true);
      _statusController.add(MqttConnectionStateStatus.error);
      return;
    }

    _statusController.add(MqttConnectionStateStatus.connecting);
    final delay = _reconnectDelays[_reconnectAttempts];
    _reconnectAttempts++;
    _log('CONN', 'reconnect attempt $_reconnectAttempts of '
        '${_reconnectDelays.length} in ${delay.inSeconds}s');

    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(delay, () async {
      final result = await _openConnection();
      if (result == false) _scheduleReconnect();
    });
  }

  void _handleMessage(String topic, String payload) {
    dynamic data;
    try {
      data = jsonDecode(payload);
    } catch (_) {
      return; // not JSON, ignore
    }

    if (data is! Map<String, dynamic>) return;
    final printData = data['print'];
    if (printData is! Map<String, dynamic>) return;

    _reconnectAttempts = 0; // a working connection, start counting afresh

    _lastReport = payload;
    _recordTrace(printData);
    if (printData.containsKey('fail_reason')) {
      _lastErrorReport = payload;
    }

    double nozzleTemp = _asDouble(printData['nozzle_temper']) ?? _telemetry.nozzleTemp;
    double nozzleTargetTemp =
        _asDouble(printData['nozzle_target_temper']) ?? _telemetry.nozzleTargetTemp;
    double bedTemp = _asDouble(printData['bed_temper']) ?? _telemetry.bedTemp;
    double bedTargetTemp =
        _asDouble(printData['bed_target_temper']) ?? _telemetry.bedTargetTemp;

    int remainingMinutes = _telemetry.remainingMinutes;
    if (printData.containsKey('mc_remaining_time')) {
      remainingMinutes = _asInt(printData['mc_remaining_time']) ?? 0;
    }

    double progressValue = _telemetry.progressValue;
    bool hasJob = _telemetry.hasJob;
    String rawGcodeState = _telemetry.rawGcodeState;
    String? serialNumber = _telemetry.serialNumber;
    String? taskName = _telemetry.taskName;
    int printError = _telemetry.printError;
    int failReason = _telemetry.failReason;

    // Report topics look like device/<serial>/report.
    final List<String> topicParts = topic.split('/');
    if (topicParts.length > 1 && topicParts[1].isNotEmpty) {
      serialNumber = topicParts[1];
    }

    // The printer often sends partial reports, so every field is taken on its
    // own from whichever message carries it.

    // A message without a usable gcode_state (missing, not text or empty, as
    // sent by some printers right after switching on) keeps the previous state.
    final gcodeState = printData['gcode_state'];
    if (gcodeState is String && gcodeState.trim().isNotEmpty) {
      rawGcodeState = gcodeState.trim().toUpperCase();
    }
    // A job exists (and the card shows it) while the printer is working on it,
    // paused, has failed or has finished it.
    hasJob = const {"RUNNING", "PREPARE", "PAUSE", "FAILED", "FINISH"}
        .contains(rawGcodeState);

    final int? percent = _asInt(printData['mc_percent']);
    if (percent != null) {
      progressValue = percent / 100.0;
    }

    // The X1E reports a cancelled print as FAILED with the number 50348044, first
    // in print_error and a few seconds later in fail_reason (sent as text).
    final int? error = _asIntOrText(printData['print_error']);
    if (error != null) {
      printError = error;
    }
    final int? reason = _asIntOrText(printData['fail_reason']);
    if (reason != null) {
      failReason = reason;
    }

    final subtaskName = printData['subtask_name'];
    if (subtaskName is String) {
      taskName = decodeHtmlEntities(subtaskName);
    }

    _telemetry = _telemetry.copyWith(
      nozzleTemp: nozzleTemp,
      nozzleTargetTemp: nozzleTargetTemp,
      bedTemp: bedTemp,
      bedTargetTemp: bedTargetTemp,
      remainingMinutes: remainingMinutes,
      progressValue: progressValue,
      hasJob: hasJob,
      printError: printError,
      failReason: failReason,
      rawGcodeState: rawGcodeState,
      serialNumber: serialNumber,
      taskName: taskName,
      hasData: true,
    );

    _telemetryController.add(_telemetry);
  }

  /// Forgets everything received so far. The serial number can be kept (the
  /// same printer is reconnected), because the data request topic needs it.
  void _clearTelemetry({bool keepSerial = false}) {
    _telemetry = TelemetryData(serialNumber: keepSerial ? _telemetry.serialNumber : null);
    _telemetryController.add(_telemetry);
  }

  /// Disconnects and forgets everything received so far.
  void disconnect() {
    _log('CONN', 'disconnect requested by the app');
    _teardownClient();
    _lastReport = null;
    _lastErrorReport = null;
    _trace.clear();
    _lastTraceBody = null;
    _telemetry = TelemetryData();
    _telemetryController.add(_telemetry);
    _statusController.add(MqttConnectionStateStatus.disconnected);
  }

  void dispose() {
    _teardownClient();
    _statusController.close();
    _telemetryController.close();
  }
}
