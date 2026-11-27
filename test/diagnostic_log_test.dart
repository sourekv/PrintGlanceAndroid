import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:print_glance_android/diagnostic_log.dart';
import 'package:print_glance_android/mqtt_service.dart';

void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('printglance_log_test');
  });

  tearDown(() async {
    if (await dir.exists()) await dir.delete(recursive: true);
  });

  test('lines get a timestamp with milliseconds and the kind', () async {
    final log = DiagnosticLog();
    await log.open(dir);
    log.add('CONN', 'hello', time: DateTime(2026, 11, 26, 9, 5, 3, 7));
    expect(log.lines.single, '2026-11-26 09:05:03.007 CONN hello');
    expect(await log.readAll(), '2026-11-26 09:05:03.007 CONN hello\n');
  });

  test('the access code is masked in memory and in the file', () async {
    final log = DiagnosticLog();
    await log.open(dir);
    log.addSecret('a1b2c3d4');
    log.add('CONN', 'error text with a1b2c3d4 inside');
    expect(log.lines.single, contains('with **** inside'));
    expect(await log.readAll(), isNot(contains('a1b2c3d4')));
  });

  test('very short secrets are ignored', () async {
    final log = DiagnosticLog();
    log.addSecret('a');
    log.add('IN', 'a b c');
    expect(log.lines.single, endsWith('IN a b c'));
  });

  test('line breaks are kept on one line', () async {
    final log = DiagnosticLog();
    log.add('IN', 'one\r\ntwo');
    expect(log.lines.single, endsWith(r'IN one\ntwo'));
  });

  test('the file is rotated and at most two files are kept', () async {
    final log = DiagnosticLog(maxFileBytes: 200);
    await log.open(dir);
    for (var i = 0; i < 40; i++) {
      log.add('IN', 'message number $i ${'x' * 20}');
    }
    await log.flush();
    final files = dir.listSync().map((e) => e.uri.pathSegments.last).toSet();
    expect(files, {DiagnosticLog.fileName, DiagnosticLog.olderFileName});
    // A file is rotated once it has reached the limit, so it holds at most the
    // limit plus one line.
    expect(await log.file!.length(), lessThan(200 + 80));
    expect(await log.olderFile!.length(), lessThan(200 + 80));
    final text = await log.readAll();
    expect(text, contains('message number 39'));
    expect(text, isNot(contains('message number 0 ')));
  });

  test('nothing is written to the file while disabled', () async {
    final log = DiagnosticLog();
    await log.open(dir, enabled: false);
    log.add('IN', 'kept in memory');
    await log.flush();
    expect(log.lines, hasLength(1));
    expect(await log.file!.exists(), isFalse);
  });

  test('memory keeps only the newest lines', () {
    final log = DiagnosticLog(memoryLines: 3);
    for (var i = 0; i < 5; i++) {
      log.add('IN', '$i');
    }
    expect(log.lines.map((l) => l.split(' ').last), ['2', '3', '4']);
  });

  test('clear deletes the files and the lines', () async {
    final log = DiagnosticLog(maxFileBytes: 50);
    await log.open(dir);
    for (var i = 0; i < 5; i++) {
      log.add('IN', 'line $i ${'y' * 30}');
    }
    await log.clear();
    expect(log.lines, isEmpty);
    expect(dir.listSync(), isEmpty);
    expect(await log.sizeOnDisk(), 0);
  });

  test('a socket error is described with the OS error and the address', () {
    final text = describeConnectionError(SocketException(
      'Connection timed out',
      osError: const OSError('Connection timed out', 110),
      address: InternetAddress('192.168.1.50'),
      port: 8883,
    ));
    expect(text, contains('OS error 110'));
    expect(text, contains('address 192.168.1.50'));
    expect(text, contains('port 8883'));
  });

  group('serial number from the certificate subject', () {
    test('a Bambu Lab subject gives the serial number', () {
      expect(serialFromCertificateSubject('/CN=01P00A000000000'),
          '01P00A000000000');
    });
    test('the common name may be followed by other parts', () {
      expect(serialFromCertificateSubject('/CN=00M00A000000000/O=Example'),
          '00M00A000000000');
      expect(serialFromCertificateSubject('CN=00M00A000000000, O=Example'),
          '00M00A000000000');
    });
    test('a subject without a serial-like common name gives null', () {
      expect(serialFromCertificateSubject('/C=CN/O=BBL Technologies Co., Ltd/CN=BBL CA'),
          isNull);
      expect(serialFromCertificateSubject('/CN=printer.local'), isNull);
      expect(serialFromCertificateSubject('/CN=abc'), isNull);
      expect(serialFromCertificateSubject(''), isNull);
    });
  });
}
