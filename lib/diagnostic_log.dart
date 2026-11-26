import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

/// A log of the communication with the printer, for finding out why a
/// connection fails on someone else's phone.
///
/// Every line gets a timestamp with milliseconds. The lines are kept in memory
/// (the last [memoryLines], for the diagnostics screen) and, while [enabled],
/// appended to `printglance.log` in [directory]. When the file grows over
/// [maxFileBytes] it is renamed to `printglance.1.log` (replacing the older
/// one) and a new file is started, so at most about twice [maxFileBytes] is
/// kept on the device.
///
/// Secrets registered with [addSecret] (the access code) are replaced by
/// `****` in every line before it is kept or written.
class DiagnosticLog extends ChangeNotifier {
  DiagnosticLog({
    this.maxFileBytes = 1024 * 1024,
    this.memoryLines = 500,
  });

  static const String fileName = 'printglance.log';
  static const String olderFileName = 'printglance.1.log';

  final int maxFileBytes;
  final int memoryLines;

  Directory? _directory;
  bool _enabled = true;
  final List<String> _lines = [];
  final Set<String> _secrets = {};
  Future<void> _writes = Future.value();

  /// The folder of the log files; null until [open] has been called (the log
  /// then works in memory only).
  Directory? get directory => _directory;

  File? get file =>
      _directory == null ? null : File('${_directory!.path}/$fileName');
  File? get olderFile =>
      _directory == null ? null : File('${_directory!.path}/$olderFileName');

  /// Whether new lines are written to the file. The lines are kept in memory
  /// either way.
  bool get enabled => _enabled;
  set enabled(bool value) {
    if (_enabled == value) return;
    _enabled = value;
    notifyListeners();
  }

  /// The recent lines, oldest first.
  List<String> get lines => List.unmodifiable(_lines);

  /// Starts writing to [directory] (created when missing).
  Future<void> open(Directory directory, {bool enabled = true}) async {
    await directory.create(recursive: true);
    _directory = directory;
    _enabled = enabled;
    notifyListeners();
  }

  /// Text that must never appear in the log (e.g. the access code). Empty and
  /// very short texts are ignored, they would mask ordinary characters.
  void addSecret(String secret) {
    if (secret.length >= 4) _secrets.add(secret);
  }

  String _redact(String text) {
    var result = text;
    for (final secret in _secrets) {
      result = result.replaceAll(secret, '****');
    }
    return result;
  }

  static String _timestamp(DateTime t) {
    String two(int n) => n.toString().padLeft(2, '0');
    final ms = t.millisecond.toString().padLeft(3, '0');
    return '${t.year}-${two(t.month)}-${two(t.day)} '
        '${two(t.hour)}:${two(t.minute)}:${two(t.second)}.$ms';
  }

  /// Adds one entry. [kind] is a short tag such as `CONN`, `OUT` or `IN`. Line
  /// breaks in [text] are kept as `\n`, so that every entry is one line.
  void add(String kind, String text, {DateTime? time}) {
    final String body = _redact(text).replaceAll('\r', '').replaceAll('\n', r'\n');
    final String line = '${_timestamp(time ?? DateTime.now())} $kind $body';
    _lines.add(line);
    if (_lines.length > memoryLines) {
      _lines.removeRange(0, _lines.length - memoryLines);
    }
    if (_enabled && _directory != null) {
      _writes = _writes.then((_) => _append('$line\n'));
    }
    notifyListeners();
  }

  Future<void> _append(String text) async {
    try {
      final current = file!;
      if (await current.exists() && await current.length() >= maxFileBytes) {
        final older = olderFile!;
        if (await older.exists()) await older.delete();
        await current.rename(older.path);
      }
      await current.writeAsString(text, mode: FileMode.append, flush: false);
    } catch (e) {
      // The log must never break the app; the line stays in memory.
      if (kDebugMode) debugPrint('DiagnosticLog: cannot write: $e');
    }
  }

  /// Waits until all lines added so far are in the file.
  Future<void> flush() => _writes;

  /// The total size of the log files in bytes.
  Future<int> sizeOnDisk() async {
    await flush();
    var size = 0;
    for (final f in [olderFile, file]) {
      if (f != null && await f.exists()) size += await f.length();
    }
    return size;
  }

  /// The content of both files, older first, as one text.
  Future<String> readAll() async {
    await flush();
    final buffer = StringBuffer();
    for (final f in [olderFile, file]) {
      if (f != null && await f.exists()) {
        buffer.write(await f.readAsString(encoding: utf8));
      }
    }
    return buffer.toString();
  }

  /// Deletes both files and the lines in memory.
  Future<void> clear() async {
    await flush();
    _lines.clear();
    for (final f in [olderFile, file]) {
      try {
        if (f != null && await f.exists()) await f.delete();
      } catch (_) {
        // Nothing more to do.
      }
    }
    notifyListeners();
  }
}
