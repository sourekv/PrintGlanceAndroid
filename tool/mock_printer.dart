// Printer mock for development. Not part of the app.
//
// Pretends to be a Bambu Lab printer on the local network: it listens on the
// MQTT port (8883, with TLS), accepts the user "bblp" with an access code and
// plays a scenario (a JSON file): reports of a print, a cancelled print, names
// with special characters, a lost connection and so on. The app is pointed at
// the IP address of the computer that runs the mock.
//
// Run from the project root:
//
//   dart run tool/mock_printer.dart --list
//   dart run tool/mock_printer.dart --scenario print_and_finish
//
// More in tool/mock_printer/README.md (certificate, firewall, scenarios).

// ignore_for_file: avoid_print

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'mock_printer/mock_broker.dart';
import 'mock_printer/scenario.dart';

const String _usage = '''
Usage: dart run tool/mock_printer.dart [options]

  --scenario <name|file>  scenario to play (default: print_and_finish);
                          a name from tool/mock_printer/scenarios or a path
  --all                   play all the scenarios one after another (the same
                          as --scenario all); a looping scenario is played
                          once, and between two scenarios the connection is
                          dropped so that the app starts afresh
  --pause <seconds>       with --all: the pause after each scenario, to look
                          at the result (default: 15)
  --list                  list the scenarios and exit
  --code <access code>    the access code the mock accepts
                          (default: the one in the scenario, else 12345678)
  --port <number>         port to listen on (default: 8883)
  --plain                 no TLS (the app always uses TLS, so this is only
                          for other clients)
  --cert <file> --key <file>
                          certificate and private key (PEM); default:
                          tool/mock_printer/certs/cert.pem and key.pem
  --start-now             start the scenario at once instead of when the
                          first client has subscribed
  --p1                    behave like a P1-series printer: a subscription to
                          anything other than device/<serial>/report (e.g. the
                          wildcard device/+/report) closes the connection, and
                          requests to other topics are ignored. For the app to
                          use the exact topic, the common name of the
                          certificate must be the serial number of the scenario
                          (see tool/mock_printer/README.md)
  --help                  this text

While it runs, type: help, clients, state, drop, offline <seconds>,
report <json fields>, quit.
''';

String _stamp() {
  final now = DateTime.now();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(now.hour)}:${two(now.minute)}:${two(now.second)}';
}

void _log(String message) => print('${_stamp()} $message');

class _Options {
  final Map<String, String> values = {};
  final Set<String> flags = {};
}

_Options? _parse(List<String> args) {
  const withValue = {'scenario', 'code', 'port', 'cert', 'key', 'pause'};
  const flagNames = {'list', 'plain', 'start-now', 'help', 'all', 'p1'};
  final options = _Options();
  for (var i = 0; i < args.length; i++) {
    var arg = args[i];
    if (!arg.startsWith('--')) {
      print('Unexpected argument "$arg".');
      return null;
    }
    arg = arg.substring(2);
    String? inlineValue;
    final equals = arg.indexOf('=');
    if (equals >= 0) {
      inlineValue = arg.substring(equals + 1);
      arg = arg.substring(0, equals);
    }
    if (flagNames.contains(arg)) {
      options.flags.add(arg);
    } else if (withValue.contains(arg)) {
      final value = inlineValue ?? (i + 1 < args.length ? args[++i] : null);
      if (value == null) {
        print('Option --$arg needs a value.');
        return null;
      }
      options.values[arg] = value;
    } else {
      print('Unknown option --$arg.');
      return null;
    }
  }
  return options;
}

Directory get _scenariosDir =>
    Directory.fromUri(Platform.script.resolve('mock_printer/scenarios/'));

String _certsFile(String name) =>
    File.fromUri(Platform.script.resolve('mock_printer/certs/$name')).path;

List<File> _scenarioFiles() {
  final dir = _scenariosDir;
  if (!dir.existsSync()) return [];
  return dir
      .listSync()
      .whereType<File>()
      .where((f) => f.path.endsWith('.json'))
      .toList()
    ..sort((a, b) => a.path.compareTo(b.path));
}

String _nameOf(File file) {
  final name = file.uri.pathSegments.last;
  return name.substring(0, name.length - '.json'.length);
}

/// The order in which --all plays the scenarios; others follow by name.
const List<String> _playOrder = [
  'print_and_finish',
  'pause_and_resume',
  'cancelled_print',
  'special_names',
  'power_on',
  'partial_reports',
  'silent_printer',
  'connection_loss',
  'printer_off',
];

List<String> _allScenarioPaths() {
  int rank(File file) {
    final index = _playOrder.indexOf(_nameOf(file));
    return index < 0 ? _playOrder.length : index;
  }

  final files = _scenarioFiles()
    ..sort((a, b) {
      final byRank = rank(a).compareTo(rank(b));
      return byRank != 0 ? byRank : a.path.compareTo(b.path);
    });
  return [for (final file in files) file.path];
}

String _resolveScenario(String argument) {
  if (File(argument).existsSync()) return argument;
  for (final file in _scenarioFiles()) {
    if (_nameOf(file) == argument) return file.path;
  }
  throw ScenarioException('No scenario "$argument". '
      'Use --list to see the available ones.');
}

void _listScenarios() {
  print('Scenarios in tool/mock_printer/scenarios:');
  for (final file in _scenarioFiles()) {
    String description = '';
    try {
      description = Scenario.load(file.path).description;
    } on ScenarioException catch (e) {
      description = '(invalid: $e)';
    }
    print('  ${_nameOf(file).padRight(20)} $description');
  }
}

Future<SecurityContext?> _securityContext(_Options options) async {
  if (options.flags.contains('plain')) return null;
  final certPath = options.values['cert'] ?? _certsFile('cert.pem');
  final keyPath = options.values['key'] ?? _certsFile('key.pem');
  if (!File(certPath).existsSync() || !File(keyPath).existsSync()) {
    print('The certificate "$certPath" or the key "$keyPath" is missing.');
    print('Create a self-signed certificate (the app accepts any certificate).');
    print('In Git Bash put MSYS_NO_PATHCONV=1 before openssl:');
    print('');
    print('  mkdir -p tool/mock_printer/certs');
    print('  openssl req -x509 -newkey rsa:2048 -nodes -days 3650 '
        '-subj "/CN=MOCK0000000001" '
        '-keyout tool/mock_printer/certs/key.pem '
        '-out tool/mock_printer/certs/cert.pem');
    print('');
    print('or start with --plain (no TLS).');
    exit(66);
  }
  return SecurityContext(withTrustedRoots: false)
    ..useCertificateChain(certPath)
    ..usePrivateKey(keyPath);
}

Future<void> _printAddresses(int port) async {
  print('The app must connect to one of these addresses (port $port):');
  try {
    final interfaces =
        await NetworkInterface.list(type: InternetAddressType.IPv4);
    for (final interface in interfaces) {
      for (final address in interface.addresses) {
        print('  ${address.address}  (${interface.name})');
      }
    }
  } catch (_) {
    print('  (the addresses could not be listed; use ipconfig / ip addr)');
  }
}

Future<void> _run(List<String> args) async {
  final options = _parse(args);
  if (options == null) {
    print(_usage);
    exit(64);
  }
  if (options.flags.contains('help')) {
    print(_usage);
    return;
  }
  if (options.flags.contains('list')) {
    _listScenarios();
    return;
  }

  final scenarioArgument = options.values['scenario'] ?? 'print_and_finish';
  final allMode = options.flags.contains('all') || scenarioArgument == 'all';
  final pause = double.tryParse(options.values['pause'] ?? '15');
  if (pause == null || pause < 0) {
    print('The pause must be a number of seconds.');
    exit(64);
  }
  final List<String> paths;
  final Scenario scenario; // the first (or the only) one
  try {
    paths = allMode ? _allScenarioPaths() : [_resolveScenario(scenarioArgument)];
    if (paths.isEmpty) throw ScenarioException('There are no scenarios.');
    // Load all of them now, so that a mistake shows before anything starts.
    final loaded = [for (final path in paths) Scenario.load(path)];
    scenario = loaded.first;
  } on ScenarioException catch (e) {
    print('Scenario error: $e');
    exit(65);
  }
  final port = int.tryParse(options.values['port'] ?? '8883');
  if (port == null) {
    print('The port must be a number.');
    exit(64);
  }
  final accessCode = options.values['code'] ?? scenario.accessCode ?? '12345678';
  final context = await _securityContext(options);

  final p1 = options.flags.contains('p1');
  final broker = MockBroker(
    accessCode: accessCode,
    securityContext: context,
    log: _log,
  )..strictSerial = p1 ? scenario.serial : null;
  ScenarioRunner? current = allMode
      ? null
      : ScenarioRunner(broker: broker, scenario: scenario, log: _log);
  Completer<void>? subscribedSignal;
  var stopped = false;
  final startNow = options.flags.contains('start-now') && !allMode;
  broker.onPublish = (topic, payload) => current?.handleRequest(topic, payload);
  broker.onSubscribed = (_) {
    if (allMode) {
      final signal = subscribedSignal;
      if (signal != null && !signal.isCompleted) signal.complete();
      return;
    }
    final single = current;
    if (single != null && !single.started && !startNow) {
      single.run().catchError((Object e) => _log('Scenario error: $e'));
    }
  };

  try {
    await broker.start(port: port);
  } on SocketException catch (e) {
    print('Cannot listen on port $port: ${e.message}');
    print('Another program may use the port, or it needs other rights.');
    exit(73);
  }

  print('Printer mock running${context == null ? ' (no TLS)' : ' (TLS)'}'
      '${p1 ? ', P1-like: only device/<serial>/report may be subscribed' : ''}.');
  if (allMode) {
    print('User: bblp   Access code: $accessCode');
    print('Scenarios: all ${paths.length}, one after another '
        '(a pause of $pause s after each).');
    print('The first one starts when the app has connected.');
  } else {
    print('Serial number: ${scenario.serial}   User: bblp   '
        'Access code: $accessCode');
    if (scenario.description.isNotEmpty) {
      print('Scenario: ${scenario.description}');
    }
    print(startNow
        ? 'The scenario starts now.'
        : 'The scenario starts when the app has connected.');
  }
  await _printAddresses(broker.port);
  print('Type "help" for the commands, "quit" to stop.');
  print('');

  Future<void> quit() async {
    stopped = true;
    current?.stop();
    await broker.stop();
    exit(0);
  }

  // --all: every scenario in turn. For each new one the connection is dropped,
  // so that the app clears its data and reconnects (it does so within seconds);
  // the scenario starts when the app has subscribed again.
  Future<void> playAll() async {
    final total = paths.length;
    for (var i = 0; i < total && !stopped; i++) {
      final item = Scenario.load(paths[i]);
      print('');
      _log('=== Scenario ${i + 1} of $total: ${_nameOf(File(paths[i]))} ===');
      if (item.description.isNotEmpty) _log(item.description);
      final next = ScenarioRunner(broker: broker, scenario: item, log: _log);
      if (p1) broker.strictSerial = item.serial;
      final signal = Completer<void>();
      subscribedSignal = signal;
      current = next;
      if (i > 0) {
        _log('-- dropping the connection so that the app starts afresh');
        broker.dropClients();
      }
      var waited = 0;
      while (!signal.isCompleted && !stopped) {
        await Future<void>.delayed(const Duration(seconds: 1));
        waited++;
        if (waited % 30 == 0) {
          _log('-- waiting for the app to connect '
              '(press Try again in the app if it has given up)');
        }
      }
      if (stopped) return;
      await next.run(playOnce: true);
      if (i < total - 1 && !stopped) {
        _log('-- next scenario in $pause s');
        await Future<void>.delayed(
            Duration(milliseconds: (pause * 1000).round()));
      }
    }
    if (!stopped) {
      print('');
      _log('=== All scenarios played. The mock keeps running; '
          'type quit to stop. ===');
    }
  }

  ProcessSignal.sigint.watch().listen((_) => quit());
  if (allMode) {
    playAll().catchError((Object e) => _log('Scenario error: $e'));
  } else if (startNow) {
    current?.run().catchError((Object e) => _log('Scenario error: $e'));
  }

  try {
    stdin.transform(utf8.decoder).transform(const LineSplitter()).listen(
      (line) async {
        final text = line.trim();
        if (text.isEmpty) return;
        final space = text.indexOf(' ');
        final command = space < 0 ? text : text.substring(0, space);
        final rest = space < 0 ? '' : text.substring(space + 1).trim();
        switch (command) {
          case 'help':
            print('help | clients | state | drop | offline <seconds> | '
                'report <json fields> | quit');
          case 'clients':
            print('Connected clients: ${broker.clientCount}');
          case 'state':
            print(jsonEncode(current?.state ?? {}));
          case 'drop':
            broker.dropClients();
          case 'offline':
            final seconds = double.tryParse(rest);
            if (seconds == null || seconds <= 0) {
              print('Usage: offline <seconds>');
              return;
            }
            _log('-- offline for $seconds s');
            await broker.stop();
            await Future<void>.delayed(
                Duration(milliseconds: (seconds * 1000).round()));
            await broker.start(port: broker.port);
            _log('-- back online');
          case 'report':
            try {
              final fields = jsonDecode(rest);
              if (fields is! Map<String, dynamic>) {
                print('Give a JSON object, e.g. report {"gcode_state":"PAUSE"}');
                return;
              }
              final active = current;
              if (active == null) {
                print('No scenario is running yet.');
                return;
              }
              active.publishReport(fields);
            } on FormatException catch (e) {
              print('Not valid JSON: ${e.message}');
            }
          case 'quit' || 'exit':
            await quit();
          default:
            print('Unknown command "$command". Type "help".');
        }
      },
      onError: (Object _) {},
    );
  } catch (_) {
    // No console input (for example when the output is redirected): the mock
    // keeps running and can be stopped with Ctrl+C.
  }
}

Future<void> main(List<String> args) async {
  await runZonedGuarded(
    () => _run(args),
    (error, stack) => _log('Unexpected error: $error'),
  );
}
