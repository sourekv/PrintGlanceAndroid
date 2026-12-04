# Third-party notices

PrintGlance Android itself is licensed under the GNU General Public License
v3.0 (see [LICENSE](LICENSE)). The notices below belong to the parts of other
authors, which keep their own licenses.

PrintGlance Android is a port and rewrite of the original **PrintGlance**
project by Armin Talić, <https://github.com/talic/PrintGlance>. The original
project is released under the MIT License, and its copyright notice and
permission notice are reproduced here, as that license requires.

The text below is copied unchanged from the `LICENSE` file of the original
repository (commit `f30452dfb115985b7ad3f62fdb5b80c3f99b7647`, read on
9 October 2026).

---

```text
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
```

## Packages used by the app

The app uses 87 Dart and Flutter packages (direct and transitive, checked on
26 November 2026 with `tool/list_licenses.dart`, after `path_provider`,
`share_plus` and `flutter_file_dialog` were added in 1.3.0). Their licenses are:

| License | Packages |
|---------|----------|
| BSD-3-Clause | 76 |
| Apache-2.0 | 3 (`clock`, `fake_async`, `material_color_utilities`) |
| MIT | 3 (`event_bus`, `uuid`, `yaml`) |
| BSD-3-Clause and MIT | 1 (`mqtt_client`) |
| Apache-2.0, BSD-3-Clause, ISC and MIT | 1 (`sky_engine`, the licenses of the Flutter engine) |
| no LICENSE file in the package | 3 (`flutter_localizations`, `flutter_test`, `flutter_web_plugins`) |

The three packages without a LICENSE file are part of the Flutter SDK and are
covered by the BSD-3-Clause license of Flutter; `flutter_test` is used only for
development and is not part of the app. No package uses a copyleft license
(GPL, LGPL, MPL).

The license texts of the packages that are built into the app are shown in the
app itself: **Settings > Licenses**. Flutter collects them
automatically when the app is built. The same screen shows the notice of the
original project (above).

The check covers only the Dart and Flutter packages. The native Android
libraries that the plugins pull in through Gradle, and the fonts, are not
covered by it.

To repeat the check after the packages have been updated, run
`dart run tool/list_licenses.dart` from the project root.
