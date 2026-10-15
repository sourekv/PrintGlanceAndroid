// Scenarios for the printer mock (tool/mock_printer.dart). Not part of the app.
//
// A scenario is a JSON file that describes what the mock printer does after
// the app has connected: which reports it sends and when, when the connection
// breaks, and so on. See tool/mock_printer/README.md for the format.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' show max;

import 'mock_broker.dart';

/// A mistake in a scenario file; the message says where.
class ScenarioException implements Exception {
  ScenarioException(this.message);

  final String message;

  @override
  String toString() => message;
}

const Set<String> _actions = {
  'wait',
  'report',
  'raw',
  'raw_file',
  'ramp',
  'drop',
  'offline',
  'log',
};

class Scenario {
  Scenario({
    required this.description,
    required this.serial,
    required this.accessCode,
    required this.answersPushall,
    required this.loop,
    required this.initial,
    required this.steps,
    required this.baseDir,
  });

  final String description;

  /// The serial number; the reports are published to `device/<serial>/report`.
  final String serial;

  /// The access code the mock expects, unless the command line gives another.
  final String? accessCode;

  /// Whether the mock answers the app's "pushall" request with the full state
  /// (the X1E does). A printer that does not is simulated with false.
  final bool answersPushall;

  /// Whether the steps start again from the beginning after the last one.
  final bool loop;

  /// The state before the first step: the fields of the `print` object that a
  /// "pushall" answer carries.
  final Map<String, dynamic> initial;

  final List<Map<String, dynamic>> steps;

  /// The folder of the scenario file; `raw_file` paths are relative to it.
  final String baseDir;

  static Scenario load(String path) {
    final file = File(path);
    if (!file.existsSync()) {
      throw ScenarioException('The scenario file "$path" does not exist.');
    }
    final Object? json;
    try {
      json = jsonDecode(file.readAsStringSync());
    } on FormatException catch (e) {
      throw ScenarioException('"$path" is not valid JSON: ${e.message}');
    }
    return Scenario.fromJson(json, baseDir: file.parent.path);
  }

  factory Scenario.fromJson(Object? json, {required String baseDir}) {
    if (json is! Map<String, dynamic>) {
      throw ScenarioException('The scenario must be a JSON object.');
    }
    final description = _optional<String>(json, 'description', '');
    final serial = _optional<String>(json, 'serial', 'MOCK00000000001');
    final accessCode = json['accessCode'];
    if (accessCode != null && accessCode is! String) {
      throw ScenarioException('"accessCode" must be text.');
    }
    final answersPushall = _optional<bool>(json, 'answersPushall', true);
    final loop = _optional<bool>(json, 'loop', false);
    final initialRaw = json['initial'];
    if (initialRaw != null && initialRaw is! Map<String, dynamic>) {
      throw ScenarioException('"initial" must be an object.');
    }
    final stepsRaw = json['steps'];
    if (stepsRaw is! List) {
      throw ScenarioException('"steps" must be a list.');
    }

    final steps = <Map<String, dynamic>>[];
    var hasDelay = false;
    for (var i = 0; i < stepsRaw.length; i++) {
      final step = stepsRaw[i];
      final where = 'Step ${i + 1}';
      if (step is! Map<String, dynamic>) {
        throw ScenarioException('$where must be an object.');
      }
      // Keys that start with an underscore are comments.
      final keys = step.keys.where((k) => !k.startsWith('_')).toList();
      if (keys.length != 1 || !_actions.contains(keys.first)) {
        throw ScenarioException('$where must have exactly one of: '
            '${_actions.join(', ')} (found: ${keys.join(', ')}).');
      }
      final action = keys.first;
      _checkStep(where, action, step[action]);
      if (action == 'wait' || action == 'ramp' || action == 'offline') {
        hasDelay = true;
      }
      steps.add({action: step[action]});
    }
    if (loop && !hasDelay) {
      throw ScenarioException(
          '"loop" needs at least one "wait", "ramp" or "offline" step.');
    }

    return Scenario(
      description: description,
      serial: serial,
      accessCode: accessCode as String?,
      answersPushall: answersPushall,
      loop: loop,
      initial: Map<String, dynamic>.from(
          (initialRaw as Map<String, dynamic>?) ?? const {}),
      steps: steps,
      baseDir: baseDir,
    );
  }

  static T _optional<T>(Map<String, dynamic> json, String key, T fallback) {
    final value = json[key];
    if (value == null) return fallback;
    if (value is! T) {
      throw ScenarioException('"$key" has the wrong type.');
    }
    return value;
  }

  static void _checkStep(String where, String action, Object? value) {
    switch (action) {
      case 'wait':
        if (value is! num || value < 0) {
          throw ScenarioException('$where: "wait" needs a number of seconds.');
        }
      case 'offline':
        if (value is! num || value <= 0) {
          throw ScenarioException(
              '$where: "offline" needs a number of seconds above 0.');
        }
      case 'report':
        if (value is! Map<String, dynamic>) {
          throw ScenarioException('$where: "report" must be an object with '
              'the fields of the "print" object.');
        }
      case 'raw':
        if (value is! Map<String, dynamic> && value is! String) {
          throw ScenarioException(
              '$where: "raw" must be an object or a text.');
        }
      case 'raw_file':
      case 'log':
        if (value is! String) {
          throw ScenarioException('$where: "$action" must be a text.');
        }
      case 'ramp':
        if (value is! Map<String, dynamic>) {
          throw ScenarioException('$where: "ramp" must be an object.');
        }
        final seconds = value['seconds'];
        if (seconds is! num || seconds <= 0) {
          throw ScenarioException('$where: "ramp" needs "seconds" above 0.');
        }
        final every = value['every'];
        if (every != null && (every is! num || every <= 0)) {
          throw ScenarioException('$where: "every" must be above 0.');
        }
        for (final key in ['percent', 'remaining']) {
          final pair = value[key];
          if (pair != null &&
              !(pair is List &&
                  pair.length == 2 &&
                  pair[0] is num &&
                  pair[1] is num)) {
            throw ScenarioException(
                '$where: "$key" must be a pair of numbers [from, to].');
          }
        }
        final fields = value['fields'];
        if (fields != null && fields is! Map<String, dynamic>) {
          throw ScenarioException('$where: "fields" must be an object.');
        }
      case 'drop':
        break;
    }
  }
}

/// Plays a [Scenario] on a [MockBroker].
class ScenarioRunner {
  ScenarioRunner({
    required this.broker,
    required this.scenario,
    required this.log,
  }) {
    _state.addAll(scenario.initial);
  }

  final MockBroker broker;
  final Scenario scenario;
  final void Function(String message) log;

  final Map<String, dynamic> _state = {};
  bool started = false;
  bool _stopped = false;

  String get reportTopic => 'device/${scenario.serial}/report';

  /// The fields of the `print` object as the printer would report them now.
  Map<String, dynamic> get state => Map.unmodifiable(_state);

  void stop() => _stopped = true;

  /// Called for the messages the app publishes. The app asks for the full
  /// state with {"pushing": {"command": "pushall"}}.
  void handleRequest(String topic, String payload) {
    Object? data;
    try {
      data = jsonDecode(payload);
    } catch (_) {
      log('<- $topic (not JSON)');
      return;
    }
    final pushing = data is Map ? data['pushing'] : null;
    if (pushing is Map && pushing['command'] == 'pushall') {
      if (!scenario.answersPushall) {
        log('<- pushall request, not answered (answersPushall is false)');
        return;
      }
      log('<- pushall request, sending the full state');
      _publish(jsonEncode({'print': Map<String, dynamic>.of(_state)}));
    } else {
      log('<- $topic ${_short(payload)}');
    }
  }

  /// Plays the steps (again and again when the scenario loops, unless
  /// [playOnce] is true: a looping scenario is then played a single time).
  Future<void> run({bool playOnce = false}) async {
    if (started) return;
    started = true;
    log('Scenario started.');
    do {
      for (var i = 0; i < scenario.steps.length && !_stopped; i++) {
        await _runStep(scenario.steps[i]);
      }
    } while (scenario.loop && !playOnce && !_stopped);
    if (!_stopped) {
      log('Scenario finished. The mock keeps answering requests.');
    }
  }

  /// Publishes [fields] as a `print` report and keeps them in the state.
  void publishReport(Map<String, dynamic> fields) {
    _state.addAll(fields);
    _publish(jsonEncode({'print': fields}));
  }

  Future<void> _runStep(Map<String, dynamic> step) async {
    final action = step.keys.first;
    final value = step[action];
    switch (action) {
      case 'wait':
        await _sleep((value as num).toDouble());
      case 'report':
        publishReport(Map<String, dynamic>.from(value as Map));
      case 'raw':
        _publishRaw(value is String ? value : jsonEncode(value));
      case 'raw_file':
        _publishRaw(_readCapture(value as String));
      case 'ramp':
        await _ramp(value as Map<String, dynamic>);
      case 'drop':
        log('-- dropping all connections');
        broker.dropClients();
      case 'offline':
        final seconds = (value as num).toDouble();
        log('-- offline for $seconds s (connections are refused)');
        await broker.stop();
        await _sleep(seconds);
        if (_stopped) return;
        await broker.start(port: broker.port);
        log('-- back online');
      case 'log':
        log('-- $value');
    }
  }

  Future<void> _ramp(Map<String, dynamic> spec) async {
    final seconds = (spec['seconds'] as num).toDouble();
    final every = ((spec['every'] ?? 2) as num).toDouble();
    final percent = _pair(spec['percent']);
    final remaining = _pair(spec['remaining']);
    final fields = spec['fields'] is Map
        ? Map<String, dynamic>.from(spec['fields'] as Map)
        : <String, dynamic>{};
    final ticks = max(1, (seconds / every).round());
    for (var i = 0; i <= ticks && !_stopped; i++) {
      final fraction = i / ticks;
      final report = Map<String, dynamic>.from(fields);
      if (percent != null) report['mc_percent'] = _lerp(percent, fraction);
      if (remaining != null) {
        report['mc_remaining_time'] = _lerp(remaining, fraction);
      }
      publishReport(report);
      if (i < ticks) await _sleep(seconds / ticks);
    }
  }

  static List<num>? _pair(Object? value) {
    if (value is List && value.length == 2) {
      return [value[0] as num, value[1] as num];
    }
    return null;
  }

  static int _lerp(List<num> pair, double fraction) =>
      (pair[0] + (pair[1] - pair[0]) * fraction).round();

  /// Reads a capture. The file can be the whole text copied with "Copy
  /// diagnostics" from the app: the part after "Last report:" is used, and
  /// from it the JSON between the first "{" and the last "}".
  String _readCapture(String relativePath) {
    final file = File(relativePath).isAbsolute
        ? File(relativePath)
        : File('${scenario.baseDir}${Platform.pathSeparator}$relativePath');
    var text = file.readAsStringSync();
    const marker = 'Last report:';
    final markerAt = text.indexOf(marker);
    if (markerAt >= 0) text = text.substring(markerAt + marker.length);
    final start = text.indexOf('{');
    final end = text.lastIndexOf('}');
    if (start < 0 || end < start) {
      throw ScenarioException('No JSON found in "$relativePath".');
    }
    return text.substring(start, end + 1);
  }

  void _publishRaw(String text) {
    // Keep the state in step with the report, so that a later "pushall"
    // answer is consistent.
    try {
      final data = jsonDecode(text);
      final printData = data is Map ? data['print'] : null;
      if (printData is Map<String, dynamic>) _state.addAll(printData);
    } catch (_) {
      // Published as it is, even if it is not JSON.
    }
    _publish(text);
  }

  void _publish(String payload) {
    final delivered = broker.publish(reportTopic, payload);
    log('-> ${_short(payload)}'
        '${delivered == 0 ? '  (no client is subscribed)' : ''}');
  }

  Future<void> _sleep(double seconds) =>
      Future<void>.delayed(Duration(milliseconds: (seconds * 1000).round()));

  static String _short(String text) =>
      text.length > 150 ? '${text.substring(0, 150)}...' : text;
}
