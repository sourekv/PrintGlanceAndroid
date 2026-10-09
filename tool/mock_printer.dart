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
  const withValue = {'scenario', 'code', 'port', 'cert', 'key'};
  const flagNames = {'list', 'plain', 'start-now', 'help'};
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
        '-subj "/CN=mock-printer" '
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

  final Scenario scenario;
  try {
    scenario = Scenario.load(
        _resolveScenario(options.values['scenario'] ?? 'print_and_finish'));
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

  final broker = MockBroker(
    accessCode: accessCode,
    securityContext: context,
    log: _log,
  );
  final runner = ScenarioRunner(broker: broker, scenario: scenario, log: _log);
  broker.onPublish = runner.handleRequest;
  final startNow = options.flags.contains('start-now');
  broker.onSubscribed = (_) {
    if (!runner.started && !startNow) {
      runner.run().catchError((Object e) => _log('Scenario error: $e'));
    }
  };

  try {
    await broker.start(port: port);
  } on SocketException catch (e) {
    print('Cannot listen on port $port: ${e.message}');
    print('Another program may use the port, or it needs other rights.');
    exit(73);
  }

  print('Printer mock running${context == null ? ' (no TLS)' : ' (TLS)'}.');
  print('Serial number: ${scenario.serial}   User: bblp   '
      'Access code: $accessCode');
  if (scenario.description.isNotEmpty) print('Scenario: ${scenario.description}');
  print(startNow
      ? 'The scenario starts now.'
      : 'The scenario starts when the app has connected.');
  await _printAddresses(broker.port);
  print('Type "help" for the commands, "quit" to stop.');
  print('');

  Future<void> quit() async {
    runner.stop();
    await broker.stop();
    exit(0);
  }

  ProcessSignal.sigint.watch().listen((_) => quit());
  if (startNow) {
    runner.run().catchError((Object e) => _log('Scenario error: $e'));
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
            print(jsonEncode(runner.state));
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
              runner.publishReport(fields);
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
