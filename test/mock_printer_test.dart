import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mqtt_client/mqtt_client.dart';
import 'package:mqtt_client/mqtt_server_client.dart';
import 'package:print_glance_android/mqtt_service.dart'
    show ConnectionFailure, classifyConnectionFailure;

import '../tool/mock_printer/mock_broker.dart';
import '../tool/mock_printer/scenario.dart';

// Tests of the development tool tool/mock_printer.dart (not of the app). The
// broker is tested with the real mqtt_client, the library the app uses, over
// a plain connection on a free local port.

const Duration _wait = Duration(seconds: 5);

MqttServerClient _client(int port, String code, String id) {
  final client = MqttServerClient.withPort('127.0.0.1', id, port);
  client.logging(on: false);
  client.keepAlivePeriod = 20;
  client.secure = false;
  client.connectionMessage = MqttConnectMessage()
      .withClientIdentifier(id)
      .authenticateAs('bblp', code)
      .startClean();
  return client;
}

String _text(MqttReceivedMessage<MqttMessage?> message) {
  final payload = message.payload as MqttPublishMessage;
  return MqttPublishPayload.bytesToStringAsString(payload.payload.message);
}

Scenario _scenario(String json) =>
    Scenario.fromJson(jsonDecode(json), baseDir: '.');

void main() {
  group('topicMatches', () {
    test('an exact topic', () {
      expect(topicMatches('device/A/report', 'device/A/report'), isTrue);
      expect(topicMatches('device/A/report', 'device/B/report'), isFalse);
    });

    test('+ matches one level, # matches the rest', () {
      expect(topicMatches('device/+/report', 'device/A/report'), isTrue);
      expect(topicMatches('device/+/report', 'device/A/request'), isFalse);
      expect(topicMatches('device/+/report', 'device/A/B/report'), isFalse);
      expect(topicMatches('device/#', 'device/A/report'), isTrue);
      expect(topicMatches('#', 'anything/at/all'), isTrue);
    });
  });

  group('PacketReader', () {
    test('a packet that arrives in pieces', () {
      final reader = PacketReader();
      final body = List<int>.filled(200, 7); // needs a two-byte length
      final bytes = buildPacket(0x30, body);
      expect(bytes.length, 203);
      reader.add(bytes.sublist(0, 2));
      expect(reader.next(), isNull);
      reader.add(bytes.sublist(2, 100));
      expect(reader.next(), isNull);
      reader.add(bytes.sublist(100));
      final packet = reader.next();
      expect(packet, isNotNull);
      expect(packet!.type, 3);
      expect(packet.body.length, 200);
      expect(reader.next(), isNull);
    });

    test('two packets in one chunk', () {
      final reader = PacketReader();
      reader.add([0xC0, 0x00, 0xE0, 0x00]);
      expect(reader.next()!.type, 12);
      expect(reader.next()!.type, 14);
      expect(reader.next(), isNull);
    });

    test('a malformed remaining length is an error', () {
      final reader = PacketReader();
      reader.add([0x30, 0x80, 0x80, 0x80, 0x80, 0x01]);
      expect(reader.next, throwsFormatException);
    });
  });

  group('MockBroker with the real mqtt_client', () {
    late MockBroker broker;

    setUp(() async {
      broker = MockBroker(accessCode: '12345678');
      await broker.start(port: 0);
    });

    tearDown(() async {
      await broker.stop();
    });

    test('accepts the right access code and delivers a report', () async {
      final subscribed = Completer<void>();
      broker.onSubscribed = (_) {
        if (!subscribed.isCompleted) subscribed.complete();
      };
      final client = _client(broker.port, '12345678', 'test_deliver');
      await client.connect();
      expect(client.connectionStatus?.state, MqttConnectionState.connected);

      final received = Completer<String>();
      client.updates!.listen((messages) {
        if (!received.isCompleted) received.complete(_text(messages.first));
      });
      client.subscribe('device/+/report', MqttQos.atMostOnce);
      await subscribed.future.timeout(_wait);

      const report = '{"print":{"gcode_state":"RUNNING"}}';
      expect(broker.publish('device/MOCK1/report', report), 1);
      expect(await received.future.timeout(_wait), report);
      client.disconnect();
    });

    test('refuses a wrong access code like the printer does', () async {
      final client = _client(broker.port, 'wrong-code', 'test_wrong');
      Object? error;
      try {
        await client.connect();
      } catch (e) {
        error = e;
      }
      expect(error, isNotNull, reason: 'connect() should have failed');
      expect(client.connectionStatus?.returnCode,
          MqttConnectReturnCode.notAuthorized);
      expect(
        classifyConnectionFailure(error!, client.connectionStatus?.returnCode),
        ConnectionFailure.wrongAccessCode,
      );
      expect(broker.clientCount, 0);
    }, timeout: const Timeout(Duration(seconds: 30)));

    test('answers the pushall request with the state of the scenario',
        () async {
      final scenario = _scenario('''
        {"serial": "MOCK1",
         "initial": {"gcode_state": "IDLE", "subtask_name": "A &amp; B"},
         "steps": []}''');
      final runner =
          ScenarioRunner(broker: broker, scenario: scenario, log: (_) {});
      broker.onPublish = runner.handleRequest;
      final subscribed = Completer<void>();
      broker.onSubscribed = (_) => subscribed.complete();

      final client = _client(broker.port, '12345678', 'test_pushall');
      await client.connect();
      final received = Completer<String>();
      client.updates!.listen((messages) {
        if (!received.isCompleted) received.complete(_text(messages.first));
      });
      client.subscribe('device/+/report', MqttQos.atMostOnce);
      await subscribed.future.timeout(_wait);

      final request = MqttClientPayloadBuilder()
        ..addString(jsonEncode({
          'pushing': {'sequence_id': '0', 'command': 'pushall'},
        }));
      client.publishMessage(
          'device/MOCK1/request', MqttQos.atMostOnce, request.payload!);

      final data = jsonDecode(await received.future.timeout(_wait))
          as Map<String, dynamic>;
      final printData = data['print'] as Map<String, dynamic>;
      expect(printData['gcode_state'], 'IDLE');
      expect(printData['subtask_name'], 'A &amp; B'); // raw, as the printer sends it
      client.disconnect();
    });

    test('does not answer pushall when the scenario says so', () async {
      final scenario = _scenario(
          '{"answersPushall": false, "initial": {"gcode_state": "IDLE"}, '
          '"steps": []}');
      final runner =
          ScenarioRunner(broker: broker, scenario: scenario, log: (_) {});
      broker.onPublish = runner.handleRequest;
      final subscribed = Completer<void>();
      broker.onSubscribed = (_) => subscribed.complete();

      final client = _client(broker.port, '12345678', 'test_silent');
      await client.connect();
      var messages = 0;
      client.updates!.listen((_) => messages++);
      client.subscribe('device/+/report', MqttQos.atMostOnce);
      await subscribed.future.timeout(_wait);

      final request = MqttClientPayloadBuilder()
        ..addString('{"pushing": {"command": "pushall"}}');
      client.publishMessage(
          'device/MOCK00000000001/request', MqttQos.atMostOnce, request.payload!);
      await Future<void>.delayed(const Duration(milliseconds: 500));
      expect(messages, 0);
      client.disconnect();
    });

    test('plays the steps in order and keeps the state', () async {
      final scenario = _scenario('''
        {"serial": "MOCK1",
         "steps": [
           {"report": {"gcode_state": "RUNNING"}},
           {"wait": 0.1},
           {"report": {"mc_percent": 50}},
           {"ramp": {"seconds": 0.2, "every": 0.1, "percent": [50, 100]}}
         ]}''');
      final runner =
          ScenarioRunner(broker: broker, scenario: scenario, log: (_) {});
      final subscribed = Completer<void>();
      broker.onSubscribed = (_) => subscribed.complete();

      final client = _client(broker.port, '12345678', 'test_steps');
      await client.connect();
      final reports = <Map<String, dynamic>>[];
      client.updates!.listen((messages) {
        for (final message in messages) {
          final data = jsonDecode(_text(message)) as Map<String, dynamic>;
          reports.add(data['print'] as Map<String, dynamic>);
        }
      });
      client.subscribe('device/+/report', MqttQos.atMostOnce);
      await subscribed.future.timeout(_wait);

      await runner.run().timeout(_wait);
      await Future<void>.delayed(const Duration(milliseconds: 300));

      // 1 state report, 1 percent report and 3 ramp reports (50, 75, 100).
      expect(reports.length, 5);
      expect(reports.first['gcode_state'], 'RUNNING');
      expect(reports.map((r) => r['mc_percent']).whereType<int>().toList(),
          [50, 50, 75, 100]);
      expect(runner.state['gcode_state'], 'RUNNING');
      expect(runner.state['mc_percent'], 100);
      client.disconnect();
    });

    test('drop closes the connection of the client', () async {
      final client = _client(broker.port, '12345678', 'test_drop');
      final disconnected = Completer<void>();
      client.onDisconnected = () {
        if (!disconnected.isCompleted) disconnected.complete();
      };
      await client.connect();
      expect(broker.clientCount, 1);
      broker.dropClients();
      await disconnected.future.timeout(_wait);
      expect(broker.clientCount, 0);
    });

    test('stop refuses new connections, start accepts them again', () async {
      final port = broker.port;
      await broker.stop();
      final refused = _client(port, '12345678', 'test_refused');
      Object? error;
      try {
        await refused.connect();
      } catch (e) {
        error = e;
      }
      expect(error, isA<SocketException>());
      expect(
        classifyConnectionFailure(error!, refused.connectionStatus?.returnCode),
        ConnectionFailure.unreachable,
      );

      await broker.start(port: port);
      final client = _client(port, '12345678', 'test_back');
      await client.connect();
      expect(client.connectionStatus?.state, MqttConnectionState.connected);
      client.disconnect();
    });

    test('P1-like: a wildcard subscription closes the connection', () async {
      broker.strictSerial = 'MOCK1';
      final client = _client(broker.port, '12345678', 'test_p1_wildcard');
      final disconnected = Completer<void>();
      client.onDisconnected = () {
        if (!disconnected.isCompleted) disconnected.complete();
      };
      var subacks = 0;
      client.onSubscribed = (_) => subacks++;
      await client.connect();
      expect(client.connectionStatus?.state, MqttConnectionState.connected);

      client.subscribe('device/+/report', MqttQos.atMostOnce);
      await disconnected.future.timeout(_wait);
      expect(subacks, 0);
      expect(broker.clientCount, 0);
    });

    test('P1-like: the exact topic is accepted and requests to it are read',
        () async {
      broker.strictSerial = 'MOCK1';
      final requests = <String>[];
      broker.onPublish = (topic, _) => requests.add(topic);
      final subscribed = Completer<void>();
      broker.onSubscribed = (_) => subscribed.complete();

      final client = _client(broker.port, '12345678', 'test_p1_exact');
      await client.connect();
      final received = Completer<String>();
      client.updates!.listen((messages) {
        if (!received.isCompleted) received.complete(_text(messages.first));
      });
      client.subscribe('device/MOCK1/report', MqttQos.atMostOnce);
      await subscribed.future.timeout(_wait);

      final request = MqttClientPayloadBuilder()..addString('{}');
      client.publishMessage(
          'device/request', MqttQos.atMostOnce, request.payload!);
      client.publishMessage(
          'device/MOCK1/request', MqttQos.atMostOnce, request.payload!);
      expect(broker.publish('device/MOCK1/report', '{"print":{}}'), 1);
      expect(await received.future.timeout(_wait), '{"print":{}}');
      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(requests, ['device/MOCK1/request']);
      client.disconnect();
    });
  });

  group('Scenario', () {
    test('a comment key is allowed and ignored', () {
      final scenario = _scenario(
          '{"steps": [{"_why": "text", "log": "hello"}]}');
      expect(scenario.steps.length, 1);
      expect(scenario.steps.first.keys.single, 'log');
    });

    test('mistakes are reported', () {
      for (final json in [
        '[]', // not an object
        '{}', // no steps
        '{"steps": [{"wait": 1, "drop": true}]}', // two actions
        '{"steps": [{"sleep": 1}]}', // unknown action
        '{"steps": [{"wait": "soon"}]}', // wrong type
        '{"steps": [{"offline": 0}]}',
        '{"steps": [{"ramp": {"seconds": 5, "percent": [1]}}]}',
        '{"loop": true, "steps": [{"log": "no delay"}]}', // would spin
      ]) {
        expect(() => _scenario(json), throwsA(isA<ScenarioException>()),
            reason: json);
      }
    });

    test('a looping scenario is played once with playOnce', () async {
      final scenario = _scenario(
          '{"loop": true, "steps": [{"log": "a"}, {"wait": 0.05}]}');
      final runner = ScenarioRunner(
          broker: MockBroker(accessCode: 'x'), scenario: scenario, log: (_) {});
      await runner.run(playOnce: true).timeout(_wait);
      expect(runner.started, isTrue);
    });

    test('every scenario that is shipped is valid', () {
      final files = Directory('tool/mock_printer/scenarios')
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.json'))
          .toList();
      expect(files, isNotEmpty);
      for (final file in files) {
        expect(() => Scenario.load(file.path), returnsNormally,
            reason: file.path);
      }
    });
  });
}
