// Connection probe for development. Not part of the app.
//
// Connects to a Bambu Lab printer the same way the app does (MQTT over TLS,
// port 8883, user "bblp", 5 s connect timeout) in several edge situations and
// prints, for each one, the exact exception type, its text, the OS error and
// the MQTT connection status with the return code. The output is the base for
// sorting connection errors into the messages the app shows.
//
// Run from the project root:
//
//   dart run tool/probe_connection.dart <printer-ip> <access-code>
//
// The access code is never printed (only its length). Optional mode for
// situations that cannot be produced from outside (printer switched off,
// Wi-Fi lost): connect normally, then wait and report how and when the
// connection drops:
//
//   dart run tool/probe_connection.dart <printer-ip> <access-code> --watch

// ignore_for_file: avoid_print

import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:mqtt_client/mqtt_client.dart';
import 'package:mqtt_client/mqtt_server_client.dart';

String _stamp() => DateTime.now().toIso8601String().substring(11, 19);

String _clientId() {
  final random = Random();
  return 'probe_${random.nextInt(1 << 32).toRadixString(16)}';
}

/// Builds a client configured like the one in lib/mqtt_service.dart.
MqttServerClient _buildClient(
  String host,
  int port,
  String accessCode, {
  bool secure = true,
}) {
  final id = _clientId();
  final client = MqttServerClient.withPort(host, id, port);
  client.logging(on: false);
  client.keepAlivePeriod = 20;
  client.connectTimeoutPeriod = 5000;
  client.connectionTimeout = 8000; // needs mqtt_client 10.12.0 or newer
  client.secure = secure;
  client.onBadCertificate = (dynamic certificate) => true;
  client.connectionMessage = MqttConnectMessage()
      .withClientIdentifier(id)
      .authenticateAs('bblp', accessCode)
      .startClean();
  return client;
}

void _printStatus(MqttServerClient client) {
  final status = client.connectionStatus;
  print('connectionStatus: state=${status?.state}, '
      'returnCode=${status?.returnCode}, '
      'disconnectionOrigin=${status?.disconnectionOrigin}');
}

void _printException(Object e) {
  print('exception type: ${e.runtimeType}');
  print('exception text: $e');
  if (e is SocketException) {
    final os = e.osError;
    print('socket: message="${e.message}", '
        'osError=${os == null ? 'none' : '${os.errorCode} "${os.message}"'}, '
        'address=${e.address}, port=${e.port}');
  } else if (e is HandshakeException) {
    print('tls: handshake exception');
  } else if (e is TlsException) {
    print('tls: ${e.message}, osError=${e.osError}');
  }
}

/// One connection attempt; prints everything that is known about the result.
Future<void> _probe(
  String name,
  String host,
  int port,
  String accessCode, {
  bool secure = true,
}) async {
  print('');
  print('=== $name');
  print('target: $host:$port, TLS: $secure, '
      'access code length: ${accessCode.length}');

  final client = _buildClient(host, port, accessCode, secure: secure);
  final watch = Stopwatch()..start();
  try {
    await client.connect().timeout(const Duration(seconds: 30));
    print('result: connect() returned without an exception '
        'after ${watch.elapsedMilliseconds} ms');
  } catch (e) {
    print('result: connect() threw after ${watch.elapsedMilliseconds} ms');
    _printException(e);
  }
  _printStatus(client);
  try {
    client.disconnect();
  } catch (_) {}
}

/// Neighbour address in the same /24 network, for "the printer got another
/// address" (the address may or may not be used by another device).
String? _neighbourAddress(String ip) {
  final parts = ip.split('.');
  if (parts.length != 4) return null;
  final last = int.tryParse(parts[3]);
  if (last == null) return null;
  parts[3] = (last == 201 ? 202 : 201).toString();
  return parts.join('.');
}

/// Connects normally, then reports how and when the connection drops.
Future<void> _watch(String ip, String accessCode) async {
  print('');
  print('=== WATCH: connect, then wait for the connection to drop');
  print('Now switch the printer off or turn Wi-Fi off. Stops after the '
      'disconnect or after 10 minutes.');

  final client = _buildClient(ip, 8883, accessCode);
  try {
    await client.connect().timeout(const Duration(seconds: 30));
  } catch (e) {
    print('${_stamp()} connect failed:');
    _printException(e);
    _printStatus(client);
    return;
  }
  print('${_stamp()} connected');
  _printStatus(client);

  var reports = 0;
  final dropped = Completer<void>();
  client.onDisconnected = () {
    print('${_stamp()} onDisconnected called');
    _printStatus(client);
    if (!dropped.isCompleted) dropped.complete();
  };
  client.updates?.listen((messages) => reports += messages.length);
  client.subscribe('device/+/report', MqttQos.atMostOnce);

  final ticker = Timer.periodic(const Duration(seconds: 10), (_) {
    print('${_stamp()} still connected, reports received: $reports');
  });
  await dropped.future.timeout(
    const Duration(minutes: 10),
    onTimeout: () => print('${_stamp()} no disconnect within 10 minutes'),
  );
  ticker.cancel();
  try {
    client.disconnect();
  } catch (_) {}
}

Future<void> main(List<String> args) async {
  final watchMode = args.contains('--watch');
  final positional = args.where((a) => !a.startsWith('--')).toList();
  if (positional.length != 2) {
    print('Usage: dart run tool/probe_connection.dart '
        '<printer-ip> <access-code> [--watch]');
    exit(64);
  }
  final ip = positional[0];
  final code = positional[1];

  print('Probe started ${DateTime.now().toIso8601String()}');
  print('Platform: ${Platform.operatingSystem} ${Platform.operatingSystemVersion}');
  print('Dart: ${Platform.version.split(' ').first}');

  if (watchMode) {
    await _watch(ip, code);
    exit(0);
  }

  await _probe('A: correct address and access code (control)', ip, 8883, code);
  await _probe(
      'B: wrong access code', ip, 8883, List.filled(code.length, 'x').join());
  await _probe('C: closed port on the printer (port 1)', ip, 1, code);
  await _probe('D: plain TCP on the TLS port (no TLS)', ip, 8883, code,
      secure: false);
  final neighbour = _neighbourAddress(ip);
  if (neighbour != null) {
    await _probe('E: another address in the same network '
        '(printer got a new address)', neighbour, 8883, code);
  }
  await _probe('F: unroutable address (TEST-NET-1)', '192.0.2.1', 8883, code);
  await _probe('G: host name that does not exist (DNS failure)',
      'printer.invalid', 8883, code);
  await _probe('H: local machine, nothing listening (connection refused)',
      '127.0.0.1', 8883, code);

  print('');
  print('Done.');
  exit(0);
}
