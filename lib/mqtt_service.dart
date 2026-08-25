import 'dart:async';
import 'dart:convert';
import 'package:mqtt_client/mqtt_client.dart';
import 'package:mqtt_client/mqtt_server_client.dart';

enum MqttConnectionStateStatus {
  disconnected,
  connecting,
  connected,
  error,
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
  final bool isPrinting;

  TelemetryData({
    this.rawGcodeState = "IDLE",
    this.progressValue = 0.0,
    this.serialNumber,
    this.taskName,
    this.nozzleTemp = 0.0,
    this.nozzleTargetTemp = 0.0,
    this.bedTemp = 0.0,
    this.bedTargetTemp = 0.0,
    this.remainingMinutes = 0,
    this.isPrinting = false,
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
    bool? isPrinting,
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
      isPrinting: isPrinting ?? this.isPrinting,
    );
  }
}

class MqttService {
  MqttServerClient? client;
  Timer? updateTimer;

  final StreamController<MqttConnectionStateStatus> _statusController =
      StreamController<MqttConnectionStateStatus>.broadcast();
  final StreamController<TelemetryData> _telemetryController =
      StreamController<TelemetryData>.broadcast();

  Stream<MqttConnectionStateStatus> get statusStream => _statusController.stream;
  Stream<TelemetryData> get telemetryStream => _telemetryController.stream;

  TelemetryData _telemetry = TelemetryData();

  void requestImmediateUpdate() {
    if (client == null || client!.connectionStatus!.state != MqttConnectionState.connected) return;

    final Map<String, dynamic> requestJson = {
      "pushing": {
        "sequence_id": "0",
        "command": "pushall"
      }
    };

    final builder = MqttClientPayloadBuilder();
    builder.addString(jsonEncode(requestJson));
    
    client!.publishMessage('device/request', MqttQos.atMostOnce, builder.payload!);
  }

  void startUpdateTimer() {
    updateTimer?.cancel(); 
    updateTimer = Timer.periodic(const Duration(seconds: 10), (timer) {
      requestImmediateUpdate();
    });
  }

  Future<void> connect({required String ip, required String accessCode, required Function onError}) async {
    if (ip.isEmpty || accessCode.isEmpty) return;

    _statusController.add(MqttConnectionStateStatus.connecting);

    client = MqttServerClient.withPort(ip, 'flutter_client', 8883);
    client!.logging(on: true); 
    client!.keepAlivePeriod = 20;
    client!.connectTimeoutPeriod = 5000;

    client!.secure = true;
    client!.onBadCertificate = (dynamic certificate) => true;

    client!.onConnected = () {
      _statusController.add(MqttConnectionStateStatus.connected);
    };

    client!.onDisconnected = () {
      _statusController.add(MqttConnectionStateStatus.disconnected);
    };

    final connMessage = MqttConnectMessage()
        .withClientIdentifier('flutter_client')
        .authenticateAs('bblp', accessCode)
        .startClean();
    client!.connectionMessage = connMessage;

    try {
      await client!.connect();

      const topic = 'device/+/report'; 
      client!.subscribe(topic, MqttQos.atMostOnce);

      Future.delayed(const Duration(milliseconds: 500), () {
        requestImmediateUpdate();
        startUpdateTimer();
      });

      client!.updates!.listen((List<MqttReceivedMessage<MqttMessage?>>? c) {
        if (c != null && c.isNotEmpty) {
          final MqttPublishMessage recMess = c.first.payload as MqttPublishMessage;
          final pt = MqttPublishPayload.bytesToStringAsString(recMess.payload.message);

          try {
            final Map<String, dynamic> data = jsonDecode(pt);
            
            if (data.containsKey('print')) {
              final printData = data['print'];

              double nozzleTemp = _telemetry.nozzleTemp;
              double nozzleTargetTemp = _telemetry.nozzleTargetTemp;
              double bedTemp = _telemetry.bedTemp;
              double bedTargetTemp = _telemetry.bedTargetTemp;
              int remainingMinutes = _telemetry.remainingMinutes;
              double progressValue = _telemetry.progressValue;
              bool isPrinting = _telemetry.isPrinting;
              String rawGcodeState = _telemetry.rawGcodeState;
              String? serialNumber = _telemetry.serialNumber;
              String? taskName = _telemetry.taskName;

              if (printData.containsKey('nozzle_temper')) {
                nozzleTemp = (printData['nozzle_temper'] as num).toDouble();
              }
              if (printData.containsKey('nozzle_target_temper')) {
                nozzleTargetTemp = (printData['nozzle_target_temper'] as num).toDouble();
              }
              if (printData.containsKey('bed_temper')) {
                bedTemp = (printData['bed_temper'] as num).toDouble();
              }
              if (printData.containsKey('bed_target_temper')) {
                bedTargetTemp = (printData['bed_target_temper'] as num).toDouble();
              }

              if (printData.containsKey('mc_remaining_time')) {
                remainingMinutes = printData['mc_remaining_time'] ?? 0;
              }

              if (printData.containsKey('mc_percent')) {
                final int percent = printData['mc_percent'];
                final String gcodeState = printData['gcode_state'] ?? "IDLE";

                String stateUpper = gcodeState.toUpperCase();
                bool currentlyPrinting = (stateUpper == "RUNNING" || stateUpper == "PREPARE");

                progressValue = percent / 100.0; 
                isPrinting = currentlyPrinting; 
                rawGcodeState = stateUpper; 
                
                final String currentTopic = c.first.topic;
                final List<String> parts = currentTopic.split('/');
                if (parts.length > 1) {
                  serialNumber = parts[1]; 
                }

                if (printData.containsKey('subtask_name')) {
                  taskName = printData['subtask_name'];
                }
              }

              _telemetry = _telemetry.copyWith(
                nozzleTemp: nozzleTemp,
                nozzleTargetTemp: nozzleTargetTemp,
                bedTemp: bedTemp,
                bedTargetTemp: bedTargetTemp,
                remainingMinutes: remainingMinutes,
                progressValue: progressValue,
                isPrinting: isPrinting,
                rawGcodeState: rawGcodeState,
                serialNumber: serialNumber,
                taskName: taskName,
              );

              _telemetryController.add(_telemetry);
            }
          } catch (jsonError) {
            // Ignorujeme
          }
        }
      });

    } catch (e) {
      _statusController.add(MqttConnectionStateStatus.error);
      updateTimer?.cancel(); 
      client?.disconnect();
      onError();
    }
  }

  void dispose() {
    updateTimer?.cancel();
    client?.disconnect();
    _statusController.close();
    _telemetryController.close();
  }
}