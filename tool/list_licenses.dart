// License report for development. Not part of the app.
//
// Lists every package the project uses (from .dart_tool/package_config.json,
// which points to the packages in the local pub cache) with its version, how
// the project depends on it (from pubspec.lock), the license(s) found in its
// LICENSE file and its copyright line. Anything that is not MIT, BSD or
// Apache 2.0 is marked, so it can be looked at by hand.
//
// Run from the project root (after `flutter pub get`):
//
//   dart run tool/list_licenses.dart
//
// To keep the result in a file:
//
//   dart run tool/list_licenses.dart > licenses.txt

// ignore_for_file: avoid_print

import 'dart:convert';
import 'dart:io';

/// Names of the license files that are looked for in a package folder.
bool _isLicenseFile(String name) {
  final lower = name.toLowerCase();
  return lower.startsWith('licen') ||
      lower.startsWith('copying') ||
      lower.startsWith('unlicense');
}

/// Recognises the licenses mentioned in [text]. A file can contain several.
Set<String> _classify(String text) {
  final s = text.toLowerCase();
  final found = <String>{};
  if (s.contains('permission is hereby granted, free of charge')) {
    found.add('MIT');
  }
  if (s.contains('apache license') && s.contains('version 2.0')) {
    found.add('Apache-2.0');
  }
  if (s.contains('redistribution and use in source and binary forms')) {
    if (s.contains('neither the name') || s.contains('endorse or promote')) {
      found.add('BSD-3-Clause');
    } else {
      found.add('BSD-2-Clause');
    }
  }
  if (s.contains('permission to use, copy, modify, and/or distribute')) {
    found.add('ISC');
  }
  if (s.contains('gnu lesser general public license')) {
    found.add('LGPL (check!)');
  } else if (s.contains('gnu general public license') ||
      s.contains('gnu affero')) {
    found.add('GPL (check!)');
  }
  if (s.contains('mozilla public license')) {
    found.add('MPL (check!)');
  }
  return found;
}

String _copyrightLine(String text) {
  for (final line in const LineSplitter().convert(text)) {
    if (line.toLowerCase().contains('copyright')) {
      final trimmed = line.trim();
      return trimmed.length > 90 ? '${trimmed.substring(0, 90)}...' : trimmed;
    }
  }
  return '-';
}

/// How the project depends on each package, from pubspec.lock.
Map<String, String> _dependencyKinds() {
  final kinds = <String, String>{};
  final file = File('pubspec.lock');
  if (!file.existsSync()) return kinds;
  String? current;
  final nameLine = RegExp(r'^  ([a-z0-9_]+):\s*$');
  final kindLine = RegExp(r'^    dependency: "?([^"]+?)"?\s*$');
  for (final line in file.readAsLinesSync()) {
    final name = nameLine.firstMatch(line);
    if (name != null) {
      current = name.group(1);
      continue;
    }
    final kind = kindLine.firstMatch(line);
    if (kind != null && current != null) {
      kinds[current] = kind.group(1)!;
    }
  }
  return kinds;
}

void main() {
  final configFile = File('.dart_tool/package_config.json');
  if (!configFile.existsSync()) {
    print('.dart_tool/package_config.json not found. Run this from the '
        'project root after `flutter pub get`.');
    exit(64);
  }
  final config =
      jsonDecode(configFile.readAsStringSync()) as Map<String, dynamic>;
  final packages = (config['packages'] as List).cast<Map<String, dynamic>>();
  final kinds = _dependencyKinds();
  final configUri = configFile.absolute.uri;

  final rows = <List<String>>[];
  final countByLicense = <String, int>{};
  final toCheck = <String>[];

  for (final package in packages) {
    final name = package['name'] as String;
    if (name == 'print_glance_android') continue; // the project itself
    final root = Directory.fromUri(configUri.resolve(package['rootUri']
        as String));
    final folder = root.path.split(Platform.pathSeparator).where((p) {
      return p.isNotEmpty;
    }).last;
    final kind = kinds[name] ?? '-';

    final licenses = <String>{};
    var copyright = '-';
    var files = 0;
    if (root.existsSync()) {
      for (final entity in root.listSync(followLinks: false)) {
        if (entity is! File) continue;
        final fileName = entity.uri.pathSegments.last;
        if (!_isLicenseFile(fileName)) continue;
        files++;
        final text = entity.readAsStringSync();
        licenses.addAll(_classify(text));
        if (copyright == '-') copyright = _copyrightLine(text);
      }
    }
    final String license;
    if (files == 0) {
      license = 'NO LICENSE FILE (check!)';
    } else if (licenses.isEmpty) {
      license = 'UNKNOWN (read the file!)';
    } else {
      license = (licenses.toList()..sort()).join(' + ');
    }
    countByLicense[license] = (countByLicense[license] ?? 0) + 1;
    if (license.contains('check') ||
        license.contains('UNKNOWN') ||
        license.contains('NO LICENSE')) {
      toCheck.add(name);
    }
    rows.add([name, folder, kind, license, copyright]);
  }

  rows.sort((a, b) => a[0].compareTo(b[0]));
  print('Packages: ${rows.length}');
  print('');
  for (final r in rows) {
    print('${r[0]} | ${r[1]} | ${r[2]} | ${r[3]} | ${r[4]}');
  }
  print('');
  print('Summary by license:');
  final summary = countByLicense.entries.toList()
    ..sort((a, b) => b.value.compareTo(a.value));
  for (final e in summary) {
    print('  ${e.value} x ${e.key}');
  }
  print('');
  if (toCheck.isEmpty) {
    print('Every package has a recognised MIT, BSD or Apache license.');
  } else {
    print('To check by hand: ${toCheck.join(', ')}');
  }
}
