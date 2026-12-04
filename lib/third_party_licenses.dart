import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// The copyright line of the app, shown at the top of the license screen.
const String appLegalese = 'Copyright (C) 2026 Vladimir Sourek\n'
    'Licensed under the GNU General Public License v3.0';

/// Registers the license of the app (GPL-3.0, the `LICENSE` file of the
/// project, bundled as an asset) and the notice of the original project with
/// Flutter's license registry, so that both are shown on the license screen
/// (`showLicensePage`) together with the licenses of the packages.
///
/// The text of the original project is the same as in
/// `THIRD_PARTY_NOTICES.md`, copied unchanged from the `LICENSE` file of
/// talic/PrintGlance. Keep the two in step.
void registerThirdPartyLicenses() {
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(
      <String>['PrintGlance Android'],
      await rootBundle.loadString('LICENSE'),
    );
    yield LicenseEntryWithLineBreaks(
      <String>['PrintGlance (talic/PrintGlance)'],
      _talicPrintGlanceLicense,
    );
  });
}

const String _talicPrintGlanceLicense = '''
MIT License

Copyright (c) 2026 Armin Talić

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
''';
