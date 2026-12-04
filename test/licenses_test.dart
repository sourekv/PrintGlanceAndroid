import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:print_glance_android/third_party_licenses.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the license screen gets the GPL-3.0 of the app and the MIT notice',
      () async {
    registerThirdPartyLicenses();
    final entries = await LicenseRegistry.licenses.toList();
    String textOf(String package) {
      final entry = entries.firstWhere((e) => e.packages.contains(package));
      return entry.paragraphs.map((p) => p.text).join('\n');
    }

    final app = textOf('PrintGlance Android');
    expect(app, contains('GNU GENERAL PUBLIC LICENSE'));
    expect(app, contains('Version 3, 29 June 2007'));
    expect(textOf('PrintGlance (talic/PrintGlance)'), contains('MIT License'));
    expect(appLegalese, contains('GNU General Public License v3.0'));
  });
}
