# Changelog

All notable changes to PrintGlance Android. The latest changes are at the top.
Commit hashes refer to the history on `main`.

## 1.3.2

Release `v1.3.2` (build `1.3.2+56`), 24 December 2026, released at the
author's request. Prepared with Claude Code, which ran `flutter analyze` and
`flutter test` on the author's computer and built `app-release.apk`. No result
of a test on a phone is recorded.

- **License:** PrintGlance Android is now licensed under the GNU General
  Public License v3.0 (`LICENSE`, the unchanged text from gnu.org). The
  license screen in the app shows the copyright line and the full text of the
  license (entry `PrintGlance Android`); the MIT notice of the original
  project and the licenses of the packages stay as before. The license also
  applies to the earlier versions, which were published before it was added.

## 1.3.1

Release `v1.3.1` (build `1.3.1+55`), 4 December 2026, released at the
author's request before a test on a phone, so that the tester can try it.
Prepared on 27 November 2026 with Claude Code, which ran
`flutter analyze` (no issues) and `flutter test` (44 tests passed) on the
author's computer and built `app-release.apk`. In a one-off check the app's
`MqttService` connected over TLS to the printer mock in the new P1-like mode:
with the serial number in the certificate it used the exact topic and
received data; without it, it was disconnected right after `SUBSCRIBE`, as in
the tester's log. Not tried on a phone yet.

- **Connection to printers that refuse a wildcard subscription.** The
  diagnostic log from the tester (version 1.3.0) showed that the printer (a
  P1-series model, judging by the serial number starting with `01P`) accepted
  the access code and then closed the connection 30 to 130 ms after
  `SUBSCRIBE device/+/report`, at every attempt, so no data ever arrived. The
  app now reads the serial number from the printer's TLS certificate (its
  common name) while connecting and subscribes to the exact topic
  `device/<serial number>/report`; the data request also goes to
  `device/<serial number>/request` from the start. The wildcard is used only
  when the certificate carries no serial number.
- **Log:** the `SUBSCRIBE` line shows the topic used; the `TLS` line is
  written once per connection (the library checks the certificate twice).
- **Printer mock, P1-like mode** (development tool, not part of the app):
  `--p1` closes the connection after any subscription other than
  `device/<serial>/report` and ignores requests to other topics. The
  certificate command in `tool/mock_printer/README.md` now uses the serial
  number of the scenarios as the common name (`/CN=MOCK0000000001`).

## 1.3.0

Release `v1.3.0` (build `1.3.0+54`, the same build that was tried on the
phone), 26 November 2026. Prepared with Claude Code, which ran
`flutter analyze` (no issues) and `flutter test` (39 tests passed) on the
author's computer, and built `app-release.apk` there with
`flutter build apk --release`. The author installed that build on a phone,
went through the test list (the app connects as before, the log shows the
connection, the outgoing CONNECT with `****` and the incoming reports, a failed
connection is logged, Share, Save a copy, Clear log, Copy status history) and
reported that it works, without further detail. The
build first failed because Gradle could not download the build plugins that
`flutter_file_dialog` needs: Norton Antivirus scans encrypted connections and
signs them with its own root certificate, which the Java of Android Studio does
not trust. It works with a trust store for Gradle on the author's computer (see
limitation 19 in the specification); nothing in the repository changed for it. The reason for the change: a tester could not connect to
their printer (LAN mode and Developer mode on), the card showed none of the known
errors, and the old diagnostics had nothing to copy before the first message
from the printer.

- **Diagnostics page with a communication log.** **Diagnostics** in the
  settings replaces **Copy diagnostics** and opens a page of its own. Every step
  of the connection is logged with millisecond times: the connection attempt
  with its timeouts, the accepted TLS certificate, CONNECT (the access code only
  as `****`), success or failure with the exception, the OS error number, the
  MQTT return code and the category, disconnections, reconnect attempts, the
  outgoing SUBSCRIBE, data requests and pings, and every incoming message in
  full. The page shows the last 500 lines.
- **Log file with rotation.** The log is written to `printglance.log` in the
  app's own folder (`Android/data/<app>/files`); at 1 MB it becomes
  `printglance.1.log` and a new file is started, so at most about 2 MB are kept.
  Writing can be switched off on the page (on by default).
- **Getting the log off the phone.** **Share** opens the Android share sheet,
  **Save a copy** the system dialog for choosing a folder, **Clear log** deletes
  the files. **Copy status history** keeps the function of the former button.
- **New packages:** `path_provider`, `share_plus` and `flutter_file_dialog`
  (all BSD-3-Clause). `file_picker` was tried first and dropped, because it
  pulls in `dbus` (MPL-2.0); the summary of package licenses in
  `THIRD_PARTY_NOTICES.md` is updated (87 packages, no copyleft).

## 1.2.24

Release `v1.2.24` (build `1.2.24+53`), 1 November 2026. The assistant could not
compile or run the code. The author decided that such a small change does not need
to be tried on a phone before the release; neither the test build `1.2.23+52` nor
the released build `1.2.24+53` has been tried.

- **Czech label after the remaining time is one word** (`63a8310`). "do konce" is
  replaced by "zbývá" (for example "27 m zbývá"). The English label "left" is
  unchanged. Only the value of the translation key `label_remaining_time`
  changes.

## 1.2.23

Release `v1.2.23` (build `1.2.23+51`), 20 October 2026. The assistant could not
compile or run the code. The author ran the test build `1.2.22+50` (the same code;
only the version number differs from 1.2.23+51) on his phone with a Bambu Lab X1E
and sent screenshots of a running print in Czech and in English. The released
build 1.2.23+51 itself has not been tried. Not tried: a large system font, a
narrow screen, a long time such as `12 h 30 m`, `< 1 m` and `PREPARE` with the new
label, the paused, failed and finished states with the percentage next to the bar.

- **Two rows less on the printer card** (`1b9ae3f`). The remaining time is the
  large figure followed on the same line by a small grey label "do konce" /
  "left" (the label "Zbývá:" / "Remaining:" above the time is gone), and the
  percentage is to the right of the progress bar instead of under it. On a
  narrow screen the label wraps under the time. The translation key
  `label_remaining_time` now holds "do konce" / "left".

## 1.2.22

Release `v1.2.22` (build `1.2.22+49`), 17 October 2026. The assistant could not
compile or run the code. The author built and tried the test builds `1.2.21+46`
to `1.2.21+48` (the same code; only the version number differs from 1.2.22+49)
on his phone with a Bambu Lab X1E, as debug builds and as release builds started
with `flutter run --release`, and sent screenshots: the new header row, the status
line "Printer not reachable" with **Try again**, the idle state and a running print
(a long job name, the remaining time, the bar with 0 %, both temperatures on one
row with their target values) and the finished state (100 %, no remaining time).
The author also copied `app-release.apk` of build 1.2.22+49 to his phone and
installed it over the earlier test build: the app starts, the settings show
"1.2.22 (49)" and the saved printer details were kept. Not tried: a large system
font, a narrow screen, a very long printer name, the paused and failed states and
an empty job name with the new layout, installing over the released 1.2.21, a long
run with `mqtt_client` 10.13.0.

- **Simpler printer card** (`bacc876`, `af050c3`). The connection dot, the printer
  name and the state share one header row, for example "● X1E – Printing"; a long
  printer name is shortened with `...`. The text "Connected" is no longer shown
  (the green dot says it); any other connection status is still shown as a
  coloured line under the header. The label "Task:" is gone, only the job name is
  shown (or the grey "no name"). The nozzle and bed temperatures share one row
  with icons only, without the words "Nozzle" and "Bed"; on a narrow screen the
  bed moves under the nozzle. The words stay as labels for screen readers. In the
  first test build the bed wrapped under the nozzle even on a wide screen,
  because the gap between the two values was not counted in the width of the
  card; the author saw it on a screenshot and it is fixed.
- **Release builds work with the upgraded packages** (`5732ef5`, `f7160bf`).
  `flutter pub upgrade` raised `shared_preferences_android` to 2.5.0,
  `shared_preferences_foundation` to 2.6.0, `mqtt_client` to 10.13.0 and
  `vm_service` to 15.4.0. With them a release build stayed on a black start
  screen, because R8 renames Kotlin classes that `package:jni` looks up by name
  (`NoSuchMethodError` in `SharedPreferences.getInstance()`). The new
  `android/app/proguard-rules.pro` keeps them (limitation 18 in the
  specification) and the upgraded `pubspec.lock` is committed.

## 1.2.21

Release `v1.2.21` (build `1.2.21+45`), 15 October 2026. The assistant could not
compile or run the code. The author installed the released build `1.2.21+45` on
his phone (reported in chat); the author confirmed that the **Try again** button is shown only once; "no name" was seen on a phone screenshot on 16 October 2026 (a running print with an empty job name: "Úloha: bez názvu" in grey, remaining time 39 m, 0 %). The error
that the first change fixes was seen by the author on a phone screenshot.

- **Fixed: the Try again button appeared twice** (`c1e90bd`). When the connection
  was in an error state, the card showed two **Try again** buttons one under the
  other. The cause was a mistake of the assistant when the card was rearranged
  in `f243f2b`: the block of the button was copied twice. The duplicate is gone.
  The error was in the test builds `1.2.19+39` to `+42` and in the released
  `1.2.20`; the author noticed it on a phone screenshot ("Printer not
  reachable"). The tests during a print did not show it, because the button is
  shown only in the error state.
- **"No name" for an empty job name** (`bb37f83`). When the printer sends an empty
  `subtask_name`, the card shows "Task: no name" ("Úloha: bez názvu" in Czech,
  grey) instead of the label with an empty value. The author asked for a short
  text after seeing a longer proposal. New key `label_no_task_name`; the
  dictionaries have 50 keys.

## 1.2.20

Release `v1.2.20` (build `1.2.20+43`), 15 October 2026. The card shows the
remaining time as the main figure. The assistant could not compile or run the
code. The author built and tried the test builds `1.2.19+39` to `1.2.19+42` on
an Android phone with a Bambu Lab X1E (the same code; only the version number
differs from `1.2.20+43`). The released build itself was not tried before the
release.

- **New card layout with the remaining time as the main figure** (`f243f2b`, colon `d823e4d`). Inspired by
  the touchscreen of the printer and approved by the author on a mockup. The
  remaining time is a small grey label with a colon ("Remaining:" / "Zbývá:")
  with the time under it in font size 34, bold. The timer icon is gone. The
  percentage stays under the progress bar in font size 18, bold, in the colour
  of the state, without the remaining time next to it. The order of the rows is:
  connection status, printer name, status, task, remaining time, progress bar
  with the percentage, nozzle, bed, Try again. The temperatures keep two rows
  with the target values and moved below the bar.
- **`< 1 m` in the last minutes** (`8433e22`). In the state `RUNNING` with 0 minutes
  reported by the printer the card shows `< 1 m` instead of hiding the
  remaining time (build `+41`). In `PREPARE` the time is still hidden at 0.
- **The Czech unit of minutes is `m`**, as in English (`0227466`, build `+42`, at the
  author's request): `2 h 15 m`, `5 m`, `< 1 m`.

Tried by the author (screenshots, builds `+39` to `+42`):

- the new layout during a print: `5 m` at 89 %, `2 h 27 m` and `2 h 21 m`, and a
  print followed from `13 m` (0 %) down to `1 m` (85 %), the card was not wider
  than the screen;
- the colon after the label;
- the format with the Czech unit `m` (`2 h 21 m`, `13 m`);
- `< 1 m`: shown at 92 % and again at 97 % (about two minutes before the end;
  the printer reports 0 minutes in the last minutes), the temperature rows then
  show the nozzle and bed without a target value;
- the finished print: state "Finished", the bar full, 100 %, no remaining time;
- at 98 % with the build `+39` the remaining time was missing (0 minutes
  reported), which led to `< 1 m`.

Not tried: a large system font, a very narrow screen, a very long time such as
`12 h 30 m`, `PREPARE` with 0 minutes.

## 1.2.19

Release `v1.2.19` (build `1.2.19+35`), 13 October 2026. A cosmetic release. The
assistant could not compile or run the code. The author tried build
`1.2.18+34` on an Android phone (same code, only the version number differs)
and then also installed the released build `1.2.19+35`: a screenshot of its
settings (English, dark theme) shows "1.2.19 (35)" and the two buttons with the
same width.

- **Forget printer as wide as Save** (`8433939`). The red **Forget printer**
  button has the same width as the green **Save** button, which sits inside the
  **Printer** frame (before, it was as wide as the whole screen content and so
  wider than **Save**). The height was already the same. The inset of 16
  logical pixels on each side was measured on the author's screenshots;
  the author's screenshot of build `+34` shows the two buttons with the same
  width (the left and right edges line up).

The printer functions did not change since 1.2.18.

## 1.2.18

Release `v1.2.18` (build `1.2.18+33`), 11 October 2026. A cosmetic release. The
assistant could not compile or run the code. The author tried build
`1.2.17+31` and `1.2.17+32` on an Android phone (screenshots in English and
Czech, light and dark theme); the released build has the same code and differs
only in the version number, and it was not installed separately.

- **Spacing in the Printer frame** (`7f2c8ce`, `0f5ecd9`). The first field
  (Printer Name) sits lower, so its floating label no longer touches the
  **Printer** label of the frame (seen in the screenshots of 1.2.17). A larger
  top padding of the frame (`+31`) changed nothing visible, so a separate
  10-pixel spacer above the field is used (`+32`). Confirmed by the author's
  screenshots of `+32`: a clear gap below the **Printer** label.
- **Unused theme setting removed** (`e949658`). `primarySwatch: Colors.green`
  is removed from both themes. With Material 3 it had no visible effect (the
  app is shown in the default purple scheme). Confirmed by the author's
  screenshots of `+31`: the look is unchanged.
- **Documentation.** The settings were also checked with the text size set to
  the maximum the phone allows: **Copy diagnostics** and **Licenses** wrap
  into two rows and nothing is cut off. The confirmation dialog of **Forget
  printer** was seen opening, and, according to the author's report after the
  release, its **Cancel** button works as expected and the confirming **Forget
  printer** button works. The author then removed the printer and added it
  again and reported that **Save** works too. The serial number is documented as missing until
  the printer has sent its first message after every start of the app.

The printer functions did not change since 1.2.17.

## 1.2.17

Release `v1.2.17` (build `1.2.17+30`), 10 October 2026; `+28` and `+29` had the
same layout with other button colours. The assistant could not compile or run
the code. The author built this build and sent
screenshots from an Android phone (English and Czech, dark theme) that show the
new layout, the green **Save**, the red **Forget printer** and the two text
buttons side by side on one row. The author also looked at the light theme: he reported that it is displayed
correctly and sent screenshots of the whole English and Czech settings screen,
where the frame, the green **Save**, the red **Forget printer**, the two text
buttons and the notice at the end are all readable. A genuinely narrow screen was not tried, but a screenshot with the size set to the maximum the phone allows (dark theme, English) shows the two text buttons wrapped into two rows and everything else readable and not cut off. The printer functions did not change since 1.2.16.

### Changed
- **The settings are rearranged and the buttons have a hierarchy.** The author
  noticed that **Save**, the most important button, was at the very end of the
  settings and looked like the rarely used buttons. The layout was drawn and
  agreed with the author before it was written (`lib/main.dart`):
  - **Language** and **Theme** are at the top; they take effect and are saved at
    once, so they are not part of **Save**.
  - The name, IP address and access code fields, the serial number (when it is
    shown) and **Save** are in one frame labelled **Printer** (the same kind of
    frame that already surrounds **Theme**), so the printer details and
    **Save** form one unit. New key `label_printer_group` ("Printer" /
    "Tiskárna"); the dictionaries now have 49 keys.
  - **Save** is a green filled button (`FilledButton`, `Colors.green.shade700` with
    white text; green like the "Connected" and "Printing" colours of the card, in a
    dark shade so that the text is easy to read), the only filled button in the
    settings apart from **Forget printer**. The author asked for it, in the spirit
    of the drawing.
  - **App version** follows the frame.
  - **Copy diagnostics** and **Licenses** are text buttons side by side (they
    wrap into two rows on a very narrow screen).
  - **Forget printer** is a red filled button like **Save** (`Colors.red.shade700`
    with white text). The author wanted it "similar to Save"; the assistant
    first made it a red outlined button (build `+29`) and then a red filled
    one, because that is what was meant.
  - The notice is the last element.
  The other colours still come from the Material 3 theme; changing the seed
  colour of the theme is not part of this change.

## 1.2.16

Release `v1.2.16` (build `1.2.16+27`), 9 October 2026. The assistant could not
compile or run the code. The author built the app and confirmed on an Android
phone that the **Save** button looks like the other buttons (a screenshot) and
that the settings now scroll far enough for **Forget printer** (reported, "the
scrolling works"). The printer functions did not change since 1.2.15.

### Fixed
- **The last button of the settings was hidden under the navigation bar.** On
  the author's phone **Forget printer** was partly covered by the system
  navigation bar and could not be scrolled into view. The scrolled content now
  has a bottom padding of the height of the system bar
  (`MediaQuery.paddingOf(context).bottom` in `lib/main.dart`). The author
  confirmed that the scrolling works.

### Changed
- **The Save button looks like the other buttons.** The author noticed that the
  frame around **Save** looked shifted down. **Save** was the only button of
  the settings that was an `ElevatedButton` (with the shadow of Material 3); it
  is now an `OutlinedButton`, like **Forget printer**, **Copy diagnostics** and
  **Licenses**. The author's screenshot of build 1.2.14 shows **Save** as a filled
  dark button without an outline, while the other buttons have a thin outline;
  that difference, not a shifted frame as such, is what the change removes. A
  screenshot of the new build shows **Save** with the same outline as the
  other buttons.

## 1.2.15

Release `v1.2.15` (build `1.2.15+26`), 9 October 2026. The assistant could not
compile or run the code. The author ran `flutter test` (30 tests, all passed)
and tried the app on an Android phone against the printer mock (scenario
`special_names`), and reported that everything works. After the release the
author ran all the scenarios with `--all` and reported that they went through
without a problem (no details per scenario); if an error turns up later, it will
be fixed then. Apart from the job name the printer functions did not change
since 1.2.14.

### Added
- **Printer mock for development, `tool/mock_printer.dart`.** It is not part of
  the app. It pretends to be a Bambu Lab printer: it listens on port 8883 with
  TLS, accepts the user `bblp` with an access code (a wrong code is refused with
  "not authorized", as the printer does), answers the data request (`pushall`)
  and plays a *scenario*, a JSON file of timed steps (reports, a progress ramp,
  dropped connections, going offline, a raw message or a captured report from
  the diagnostics of another printer). Nine scenarios are included
  (`tool/mock_printer/scenarios/`): a print to the end, a cancelled print,
  pause and resume, job names with HTML entities, a connection loss, a printer
  that is switched off, power-on, a silent printer and partial reports. The
  broker is a small MQTT 3.1/3.1.1 implementation of its own
  (`tool/mock_printer/mock_broker.dart`), the scenario code is in
  `tool/mock_printer/scenario.dart`, the instructions (certificate, firewall,
  file format) are in `tool/mock_printer/README.md`. The folder for the
  throw-away certificate is ignored by git.
- **`--all` for the printer mock.** `dart run tool/mock_printer.dart --all`
  plays all the scenarios one after another (a looping one once), waits
  `--pause` seconds (default 15) after each, and drops the connection before the
  next one so that the app starts with a clean card. The author ran it
  with the app and reported that all the scenarios went through without a
  problem.
- **Tests of the mock, `test/mock_printer_test.dart`** (16 tests; the author ran
  `flutter test`: 30 tests in total, all passed).
  They start the mock on a free port and connect to it with the real
  `mqtt_client` library: the right and a wrong access code (the result is
  sorted by the app's `classifyConnectionFailure` as "wrong access code"), a
  delivered report, the answer to `pushall`, the order of the scenario steps,
  `drop`, a stopped and restarted mock (sorted as "unreachable"), the packet
  reader, topic matching, and the checking of the scenarios (also the shipped
  ones).

### Fixed
- **HTML entities in the job name.** The printer sends the job name with HTML
  entities, so a name containing "&" arrived as `&amp;` and the card showed
  "&amp;". The name is now decoded when it is read (`decodeHtmlEntities()` in
  `lib/mqtt_service.dart`): `&amp;`, `&lt;`, `&gt;`, `&quot;`, `&apos;` and
  numeric references such as `&#39;` and `&#x27;`. The text is decoded in one
  pass (`&amp;lt;` becomes `&lt;`); other entities and invalid references stay
  as they are. Only the job name is decoded. The raw report copied by **Copy
  diagnostics** is unchanged. New test file `test/html_entities_test.dart`
  (7 tests, passed).

## 1.2.14

Release `v1.2.14` (build `1.2.14+25`), 9 October 2026. The assistant could not
compile or run the code. The author built the app and confirmed on an Android
phone that the new **Licenses** button is present, that the notice of the
original project is on the license screen and that the license screen works and
shows all the licenses. The printer functions did not change since 1.2.13.

### Added
- **Licenses in the app.** The settings have a new button
  **Licenses** (`btn_licenses`; Czech "Licence") that
  opens Flutter's license screen (`showLicensePage`). It lists the licenses of
  the packages built into the app (Flutter collects them automatically) and the
  MIT notice of the original project talic/PrintGlance, which is registered at
  start (`lib/third_party_licenses.dart`, `registerThirdPartyLicenses()` in
  `main()`). Until now the app showed none of these notices, although the
  licenses of the packages and of the original project require them to be
  delivered with the app. The dictionaries now have 48 keys.
- **`tool/list_licenses.dart`, a license report for development.** It is not
  part of the app. It reads `.dart_tool/package_config.json` and `pubspec.lock`
  and prints, for every package the project uses, its version, how the project
  depends on it, the license found in its own LICENSE file and its copyright
  line; anything that is not MIT, BSD or Apache 2.0 is marked. The author ran
  it on 9 October 2026: 76 packages, 66 BSD-3-Clause, 3 Apache-2.0, 2 MIT,
  `mqtt_client` BSD-3-Clause and MIT, `sky_engine` Apache-2.0, BSD-3-Clause,
  ISC and MIT, and 3 Flutter SDK packages without a LICENSE file
  (`flutter_localizations`, `flutter_test`, `flutter_web_plugins`). No package
  uses a copyleft license (GPL, LGPL, MPL). The script covers only Dart and
  Flutter packages, not the native Android libraries or the fonts.

### Documentation
- **Notices.** The new file `THIRD_PARTY_NOTICES.md` reproduces the copyright
  and permission notice of the MIT License of the original project
  talic/PrintGlance (Copyright (c) 2026 Armin Talić), copied unchanged from its
  `LICENSE` file, and the README links to it. The MIT License requires this
  notice to stay with copies of the work. The file also summarises the licenses
  of the packages. The license of this project itself has not been chosen yet.

## 1.2.13

Release `v1.2.13` (build `1.2.13+24`), 8 October 2026. The assistant could not
compile or run the code. The author built the app and confirmed on an Android
phone that the renamed button works. The printer functions did not change since
1.2.12.

### Changed
- **The diagnostics button is named "Copy diagnostics"** ("Zkopírovat
  diagnostiku"), because it copies a history of the status fields and a report,
  not only the last message. The notice after copying says "Diagnostics copied
  to the clipboard" in the same way. The behaviour did not change.

### Removed
- `test/widget_test.dart`, the template counter test from the Flutter generator.
  It had nothing to do with the app and failed. The test of the sorting of
  connection errors (`test/connection_failure_test.dart`) stays. The assistant
  could not compile or run the code; the removal of the test was not checked by
  the author separately.

## 1.2.12

Release `v1.2.12` (build `1.2.12+23`), 8 October 2026. The assistant could not
compile or run the code. The author ran `tool/probe_connection.dart` with the new
library on Windows (see below); the author also built the app and tried it on an
Android phone: the normal connection works, with a wrong IP address the
message "Printer not reachable" appeared after about 8 s, and the wrong access
code message works.

### Changed
- **A printer that does not answer is given up on after 8 s instead of about
  21 s.** The library `mqtt_client` is updated from 10.11.11 to 10.12.0, which
  adds a time limit for the network connection (TCP and the TLS handshake). The
  app sets it to 8 s (`_networkTimeoutMs` in `lib/mqtt_service.dart`). Before,
  the system's own TCP timeout applied (about 21 s on Windows; Android was not
  measured). When the limit elapses the library reports a `NoConnectionException`
  without a return code instead of a `SocketException`, so the sorting of
  connection errors treats such an exception as "Printer not reachable" too. The
  unit tests and `tool/probe_connection.dart` are adjusted to this. Measured with the probe
  script on Windows: an address nobody uses and an unroutable address now fail
  after about 8 s (before: about 21 s) with exactly this exception; the correct
  connection, the wrong access code and a closed port behave as before.

## 1.2.11

Release `v1.2.11` (build `1.2.11+22`), 8 October 2026. The assistant could not
compile or run the code. The behaviour of the connection errors was measured by
the author with the script `tool/probe_connection.dart` on Windows against a
Bambu Lab X1E. The author built the app and tried it on an Android phone: the
"Printer not reachable" message, the "Wrong access code" message and a normal
connection work. That the app stops retrying after a connection loss with a
wrong code was not tried separately.

### Changed
- **Connection errors are told apart.** A wrong access code (the printer answers
  with the return code `notAuthorized` or `badUsernameOrPassword`) now shows
  "Wrong access code" on the card and a notice about the access code; a printer
  that cannot be reached (a `SocketException`: switched off, another network,
  another address) shows "Printer not reachable" and a notice that names these
  causes. Any other error keeps "Connection error" and the old notice. The
  sorting (`classifyConnectionFailure` in `lib/mqtt_service.dart`) uses only the
  exception type and the return code. It is based on the measurements made with
  `tool/probe_connection.dart` on Windows; Android was not measured.
- **A wrong access code is no longer retried.** After a connection loss the app
  skips the remaining automatic attempts when the printer refuses the access
  code, because the same code cannot succeed, and shows the error at once.
- Four new texts in the Czech and English dictionaries (47 keys now). A unit
  test of the sorting is in `test/connection_failure_test.dart`. The assistant
  could not compile or run the code or the test.

### Added
- **`tool/probe_connection.dart`, a connection probe for development.** It is
  not part of the app. It connects to the printer like the app does and, for
  several edge situations (wrong access code, closed port, plain TCP on the TLS
  port, another address in the network, unroutable address, unknown host name,
  nothing listening locally), prints the exact exception type, its text, the OS
  error and the MQTT connection status with the return code. With `--watch` it
  reports how and when an established connection drops (printer switched off,
  Wi-Fi lost). The access code is never printed. Its purpose is to base the
  classification of connection errors on real data. The assistant could not
  compile or run the script; it has not been run yet.

## 1.2.10

Release `v1.2.10` (build `1.2.10+21`), 7 October 2026. The assistant could not
compile or run the code. The author built the APK, installed it on an Android
phone and confirmed that the new amber icon is fine. The printer functions did
not change since 1.2.9.

### Changed
- **The app icon is amber instead of dark blue** (`7090939`, `37e3623`). The author saw on the
  phone that the dark icon blends into a dark wallpaper and looks smaller than
  the other icons (its tile is as large as theirs and the drawing is not smaller;
  the low contrast is the reason). The author chose the amber variant from
  drafts: amber gradient background (#FFB938 to #F2780C), white nozzle and ring
  track, dark blue progress arc and laid layer. The drawing is unchanged. The SVG
  sources, the 1024 px renders, the Android icon resources and the description in
  `assets/icon/README.md` are updated; the monochrome layer for themed icons is
  unchanged.

### Documentation
- The README section "Code Review with Claude Code" is now "Development with
  Claude Code": it says that Claude Code is used for regular development, not only
  for a review, and how the work is divided between the author (decides, tests on
  the printer, builds, creates the releases) and the assistant (code,
  documentation, checks of the published releases). The acknowledgements text is
  updated to match.

## 1.2.9

Release `v1.2.9` (build `1.2.9+20`), 6 October 2026. The assistant could not
compile or run the code. This release is a cleanup: the behaviour and the look of
the app are unchanged since 1.2.8. The author built the APK, tried the app on an
Android phone with the updated library versions below (the settings showed
`1.2.9 (20)`) and reported that nothing was broken; the individual functions
were not described separately.

### Changed
- **Two libraries updated** to newer patch versions in `pubspec.lock`
  (`956cfa6`): `shared_preferences` 2.5.5 to 2.5.6 (a direct dependency, it stores
  the printer name, IP, language and theme) and `jni_flutter` 1.0.3 to 1.0.4+1
  (an indirect one). Two more libraries that belong to the Flutter SDK
  (`material_color_utilities`, `test_api`) stay on their versions until Flutter
  itself is upgraded.

### Removed
- **The development dependency `flutter_launcher_icons`** and its configuration in
  `pubspec.yaml` (`69c91a9`). The icon files are rendered directly from the SVG
  sources in `assets/icon/` (see the description there), so the package was no
  longer used. With it, seven development-only libraries left `pubspec.lock`
  (`archive`, `checked_yaml`, `cli_util`, `flutter_launcher_icons`, `image`,
  `json_annotation`, `posix`).
- **The unused `windows/` folder** from the original Flutter template (18 files,
  including its default `app_icon.ico`) (`996c019`). Windows was never a
  supported platform; the Android app does not use it. The matching exclusion in
  `analysis_options.yaml` and the mention in the specification are removed too,
  and a code comment no longer names the Windows credential store. Flutter
  recreates the folder with generated files on `flutter pub get` (the author saw
  this), so `/windows/` is now in `.gitignore` (`9b71b2e`).

## 1.2.8

Release `v1.2.8` (build `1.2.8+19`), 6 October 2026. The assistant could not
compile or run the code. The author built the APK, installed it on an Android
phone and confirmed that the icon is fine; the individual launcher shapes were
not described separately. The printer functions did not change since 1.2.7.

### Changed
- **New app icon, an original design** (`c887b0d`). The 3D printer icon from Flaticon is
  replaced by a drawing made for this project: a progress ring with a printer
  nozzle and a freshly laid layer, dark blue with a teal accent. The author chose
  this variant from drafts. It is an Android adaptive icon (separate foreground
  and background layers, plus a monochrome layer for themed icons on Android 13
  and later); the legacy launcher icons are replaced too. The SVG sources are in
  `assets/icon/`, with a description of the files. `assets/icon/app_icon.png` is
  opaque, 1024 x 1024, ready for a future iOS icon. The reason for the change is
  the licence of the old icon, which does not allow redistributing the file; see
  the README for the credit that applies to releases up to 1.2.7. The old image
  is still in the git history.

## 1.2.7

Release `v1.2.7` (build `1.2.7+18`), 6 October 2026. The assistant could not
compile or run the code. The author built the APK and tried it on a Bambu Lab
X1E with an Android phone, with the test builds `1.2.7+14` to `1.2.7+18`.
Confirmed: a long job name wraps correctly, the paused state works, saving the
settings works, the app version is shown in the settings, and the finished
state works (the job name stays on the card, the green bar is full with 100%,
no remaining time is shown and the state is "Finished"). In the first test
build, a print cancelled from the printer's front panel showed "Failed"; with
the last build (18) it shows "Cancelled" right away (see the entry below; the
status history sent by the author in build 17 showed how the printer reports
it). The card after switching the printer on was not reported as tried.

### Added
- **Copy printer diagnostics** (`040d6cb`, `9a3f34e`). The settings have a button that copies to the
  clipboard a short history of the status fields (`gcode_state`, `fail_reason`,
  `print_error`, `mc_print_error_code`, `err`; one line with the time for every
  change, at most 60 lines) followed by the raw text of a recent report from the
  printer (preferably the last one that contained `fail_reason`). It is meant for
  finding out what the printer sends and in which order, for example after a
  cancelled print. Everything is kept only in memory and cleared when a
  connection is started or ended; the report contains printer details such as
  the serial number, but not the access code. New translation keys
  `btn_copy_report`, `diag_copied`, `diag_empty`; the dictionaries have 43 keys.
- **App version in the settings** (`c5476a6`). The settings show the version of the
  installed app (for example `1.2.7 (14)`: version name and build number), so
  it is always clear which build is on the phone. It is read from the
  installed app with the new dependency `package_info_plus` (`^10.2.1`), so it
  cannot differ from the APK. New translation key `label_app_version`
  (cs/en). The build updates `pubspec.lock`
  for the new dependency.

### Changed
- **A cancelled print is shown as "Cancelled", not "Failed"** (`535913a`,
  `c27cd39`, `2103832`). When the state is
  `FAILED` and the printer reports the number 50348044 ("The task was
  canceled") in `print_error` or in `fail_reason`, the card shows "Cancelled" /
  "Zrušeno" (blue-grey) instead of "Failed" / "Chyba tisku". Any other `FAILED`
  stays "Failed". New translation key `state_cancelled`; the dictionaries have 43
  keys with the diagnostics keys. The status history recorded on the X1E after a
  cancelled print (build 17) shows the order: first `FAILED` with `print_error`
  50348044 and `fail_reason` still `"0"`, three seconds later `fail_reason`
  `"50348044"` (sent as text), and another three seconds later `print_error`
  back to 0 while `fail_reason` keeps the number (it is reset to `"0"` when the
  next print starts). Build 15 read only `print_error`, so "Cancelled" appeared
  for a few seconds and then went back to "Failed"; build 16 read only
  `fail_reason`, so "Failed" was shown first. The app now uses either of the two
  fields. Tried by the author with build 18: "Cancelled" appears right away.
- **The job stays on the card when the print is paused, failed or finished** (`9dfd614`).
  Before, the task name and the progress bar were shown only in the states
  `RUNNING` and `PREPARE` and disappeared at a pause. Now they are shown in
  `RUNNING`, `PREPARE`, `PAUSE`, `FAILED` and `FINISH` (the bar is orange when
  paused, red when failed and full when finished). The remaining time is shown
  only while running or preparing, because it does not count down otherwise.
  In `IDLE`, `UNKNOWN` and other states nothing is shown, as before. Internally
  `isPrinting` was renamed to `hasJob`. Tried by the author: the paused state
  works; after a cancelled print the card showed "Failed" (see the known issue
  below); the finished state works (name, full green bar with 100%, no remaining
  time).

### Known issues
- The number 50348044 was seen only for a print cancelled from the printer's
  front panel on the X1E. How other ways of stopping a print (for example from
  the phone or from the slicer) and real failures are reported has not been
  checked; they are shown as "Failed".
- The card keeps showing the last state, for example "Cancelled", until the next
  print starts, because the printer stays in the state `FAILED` and keeps
  `fail_reason`. The author confirmed this behaviour; whether and how it should
  change is still to be decided.

## 1.2.6

Release `v1.2.6` (build `1.2.6+13`), 5 October 2026. The assistant could not
compile or run the code. The author built the APK and confirmed that the card
looks good; the individual scenarios, such as a very long job name, are not
described separately.

### Changed
- **Linear progress bar instead of the progress ring** (`09c5b07`). While printing, the
  card shows a bar over its full width at the bottom, with the percentage and
  the remaining time under it (for example `42% · Remaining: 2 h 15 m`). The
  separate "Remaining" row above the temperatures and the circular indicator on
  the right are gone, so the text uses the whole width of the card. The bar is
  drawn by hand because `LinearProgressIndicator` does not work inside the
  card's `IntrinsicWidth`.

## 1.2.5

Release `v1.2.5` (build `1.2.5+12`), 5 October 2026. The assistant could not
compile or run the code. The author built the APK and the app works; the
wrapping of a long job name itself has not been tried on a printer.

### Fixed
- **Long job name no longer pushes the progress ring out of the card** (`fe3d4d7`). The
  name wraps to at most two lines and then ends with "..."; the text column of
  the card takes only the width left of the ring.

## 1.2.4

Release `v1.2.4` (build `1.2.4+11`), 5 October 2026. The assistant could not
compile or run the code. The author built the APK and tried it on a Bambu Lab
X1E with an Android phone and confirmed that it works; the individual
scenarios are not described separately.

### Changed
- **Settings and printer card are separate** (`046639a`). The status card is no longer
  shown below the settings: while the settings are open only the settings are
  visible, and when they are hidden only the card is visible (the gear icon
  toggles between them).
- **Save and Forget printer moved to the end of the settings**, below the
  language, theme and the notice. The serial number now follows the access
  code.
- **"Save and connect" is now "Save"** ("Uložit" in Czech). The key
  `btn_connect` keeps its name; the dictionaries still have 38 keys.
- **The settings are hidden as soon as Save is pressed with valid details.**
  Before, they were hidden only when the connection succeeded. The card then
  shows "Connecting...", "Connected" or "Connection error" with "Try again".
  The settings also no longer close by themselves when a connection or a
  reconnection succeeds while the user is editing.

## 1.2.3

Release `v1.2.3` (build `1.2.3+10`), 5 October 2026. The assistant could not
compile or run the code. The author built the APK and confirmed that the new
label is correct.

### Changed
- **Label of the task name** (`63f1c41`). The label above the job name was
  "Tiskne se" in Czech and "Printing task" in English, which did not say the
  same and in Czech sounded like the printer state. It is now "Úloha" and
  "Task". Only the text of the existing key `label_subtask_name` changed (38
  keys as before).

## 1.2.2

Release `v1.2.2` (build `1.2.2+9`), 5 October 2026. The assistant could not
compile or run the code. The author built the APK and tried it on a Bambu Lab
X1E with an Android phone: the settings form is no longer opened after a failed
connection, and after the printer is switched on the card shows "Unknown" and
then "Idle". The other changes were not tried separately. The independent
reading of state, progress and task name was added after that test and was
tried by the author on the same printer too: the state now appears together
with the temperatures, and the progress ring and task name are shown
correctly.

### Changed
- **Unknown printer state** (`067b1e4`). Before the printer has reported a
  state, and after the data has been cleared, the card shows "Unknown" instead
  of "Idle". The initial state is `UNKNOWN`; a message without a usable
  `gcode_state` keeps the previous state instead of switching to `IDLE`. New
  translation key `state_unknown` (cs/en); the dictionaries have 38 keys.
- **No fake temperatures** (`8472883`). While no data has been received (before
  the first message, and after the data was cleared) the card shows "-" for the
  nozzle and bed temperature instead of "0°C".
- **Failed connection no longer opens the settings** (`3af89c1`). When the first
  connection fails (for example the printer is switched off at start), the app
  shows the message and the "Connection error" card with "Try again" but does
  not open the settings form any more. After "Save and connect" the form is open
  anyway.

- **Data is cleared as soon as the connection is lost.** Before, the card kept
  showing the last temperatures and state during "Connecting...", which looked
  like current values. Now it shows "Unknown" and "-" at once. The serial number
  is kept. Starting a connection clears the data too.

### Fixed
- **Raw text `state_` after switching on the printer** (`1f8405f`). Right after
  being switched on, the printer sends an empty `gcode_state`. The app turned it
  into the unknown key `state_` and showed it until the first real state
  arrived. An empty state is now treated like a missing one.

- **State, progress and task name are read independently.** Before, they were
  updated only from messages that contained `mc_percent`, while the
  temperatures were read from every message, so the temperatures could appear
  before the state. Now the state comes from any message with a `gcode_state`,
  the progress from any message with `mc_percent` and the task name from any
  message with `subtask_name`; "is printing" is derived from the current state.
  Verified by the author on a Bambu Lab X1E.

### Documentation
- The texts of the GitHub releases are kept in `release-notes/`, one file per
  version; README and the specification mention it.
- The functional specification is now in English (`b38073d`, `b89cc22`) and
  replaces the Czech version, which remains in the git history (last at
  `4367e91`). From now on the documentation is written in English only.

## 1.2.1

Release `v1.2.1` (build `1.2.1+8`), 5 October 2026. The assistant could not
compile or run the code; the author built the APK and reported that it works.

### Added
- **Disclaimer in the app** (`491825a`): the settings now end with a notice that
  PrintGlance is an independent, unofficial app, not affiliated with, endorsed
  by or sponsored by Bambu Lab. New translation key `disclaimer` (cs/en); the
  dictionaries have 37 keys.

### Documentation
- Added the same disclaimer to the README and the specification (`7f78301`).

## 1.2.0

Release `v1.2.0` (build `1.2.0+7`), 5 October 2026. The assistant could not
compile or run the code; the author built it and tested it on a Bambu Lab X1E
with an Android phone.

### Changed
- **Reconnect is now limited** (`53a30ac`). After an established connection
  drops (printer switched off, Wi-Fi lost, phone asleep) the app retries 5
  times with pauses of 2, 4, 8, 16 and 30 s, instead of trying forever with
  the status stuck on "Connecting...". When the attempts are used up the status
  becomes "Connection error" and the stale data is cleared from the card.
  The library's own `autoReconnect` was replaced by this, because it has no
  usable limit.
- **Serial number moved** (`53a30ac`) from the printer card to the settings,
  where it is read-only, selectable text shown once the printer has reported it.

### Added
- **"Try again" button** on the printer card while the status is a connection
  error (`53a30ac`). New translation key `btn_retry` (cs/en).

### Removed
- The 12 unused translation keys (`c859c33`) are no longer in the build; the
  dictionaries have 36 keys.

### Documentation
- Functional specification updated: scenario S4, settings and card contents,
  FR-4, FR-6, FR-8, the connection parameters and state table, translations
  (36 keys), known limitations 5 and 12 to 14, and the verification status.
- README: new row in the change table.
- `CHANGELOG.md` added.

### Not changed (ideas)
- Retrying a failed *first* connection is deliberately not automatic, because
  wrong IP or access code is the usual cause.
- "Connected but no data" and the cause of an error (wrong code / printer off /
  other network) are still not distinguished.

## 1.1.0

Release `v1.1.0` (build `1.1.0+6`), tested by the author on a Bambu Lab X1E
with an Android phone.

### Security and robustness
- The access code is kept in secure storage (`flutter_secure_storage`); a code
  saved by an older version is migrated once (`f5f4172`).
- MQTT service hardening: logging only in debug builds, unique client ID per
  app instance, type-checked parsing, every message of a batch processed,
  clean-up of the old client on reconnect and dispose (`b6db5cc`).
- The Android release build declares the `INTERNET` permission (`272cb0c`).

### Added
- Library auto-reconnect and a localized message when the first connection
  fails (`83bf892`).
- Data request sent to `device/<serial>/request`, with `device/request` as a
  fallback until the serial is known (`f369ae3`).
- IPv4 address and access code validation with messages under the fields
  (`7893315`).
- "Forget printer" button with confirmation (`a845b7f`).
- Theme selector: system / light / dark; the default follows the system
  (`810317f`).

### Removed
- Unused dependency `cupertino_icons` and 12 unused translation keys
  (`c859c33`; the keys are still present in the 1.1.0 build).

### Documentation
- Functional specification in `docs/functional-specification.md`; README
  section "Code Review with Claude Code" (since renamed "Development with Claude Code").
