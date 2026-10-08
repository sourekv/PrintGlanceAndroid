import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mqtt_client/mqtt_client.dart';
import 'package:print_glance_android/mqtt_service.dart';

// The cases are the ones measured against a real printer with
// tool/probe_connection.dart (Windows, 8 October 2026).
void main() {
  group('classifyConnectionFailure', () {
    test('a refused access code (notAuthorized) is a wrong access code', () {
      final error = NoConnectionException(
          'The maximum allowed connection attempts ({3}) were exceeded.');
      expect(
        classifyConnectionFailure(error, MqttConnectReturnCode.notAuthorized),
        ConnectionFailure.wrongAccessCode,
      );
    });

    test('badUsernameOrPassword is a wrong access code too', () {
      final error = NoConnectionException('refused');
      expect(
        classifyConnectionFailure(
            error, MqttConnectReturnCode.badUsernameOrPassword),
        ConnectionFailure.wrongAccessCode,
      );
    });

    test('a socket error is an unreachable printer', () {
      expect(
        classifyConnectionFailure(
            const SocketException('timed out'), MqttConnectReturnCode.noneSpecified),
        ConnectionFailure.unreachable,
      );
      expect(
        classifyConnectionFailure(const SocketException('refused'), null),
        ConnectionFailure.unreachable,
      );
    });

    test('no answer from the broker without a return code is unreachable', () {
      final error = NoConnectionException('not responding');
      expect(
        classifyConnectionFailure(error, MqttConnectReturnCode.noneSpecified),
        ConnectionFailure.unreachable,
      );
      expect(
        classifyConnectionFailure(error, null),
        ConnectionFailure.unreachable,
      );
    });

    test('the network connection timeout of the client is unreachable', () {
      final error = NoConnectionException(
          'the connection timeout of 8000ms has elapsed');
      expect(
        classifyConnectionFailure(error, MqttConnectReturnCode.noneSpecified),
        ConnectionFailure.unreachable,
      );
    });

    test('another refusal by the broker is "other"', () {
      final error = NoConnectionException('broker unavailable');
      expect(
        classifyConnectionFailure(
            error, MqttConnectReturnCode.brokerUnavailable),
        ConnectionFailure.other,
      );
    });

    test('an unknown error is "other"', () {
      expect(
        classifyConnectionFailure(TimeoutException('slow'), null),
        ConnectionFailure.other,
      );
    });
  });
}
