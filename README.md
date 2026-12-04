# PrintGlance Android

A lightweight, modern application built with Flutter to monitor the live printing status of Bambu Lab 3D printers. The app communicates securely over the local network via an encrypted MQTT protocol (port 8883), permanently remembers your login credentials, and automatically hides the configuration forms upon a successful connection for a clean user interface.

## Features
- **Live Status Monitoring:** Real-time data including printer model name, active printing state, and percentage done.
- **Persistent Memory:** Automatically saves the printer's IP address and name using `shared_preferences`, and the Access Code in the platform's secure storage (`flutter_secure_storage`), so you never have to re-type them.
- **Full Localization:** Native support for both English and Czech, neatly separated into localized dictionaries (`lib/l10n/`).
- **Visual Progress Bar:** A smooth, graphical progress indicator that fills up dynamically as your print job progresses.
- **Diagnostics:** A page in the settings logs every step of the connection and every message to and from the printer (never the access code) to a rotating file, which can be shared or saved elsewhere, so a failed connection can be investigated on any phone.

## Disclaimer
PrintGlance is an independent, unofficial project. It is **not** an official Bambu Lab application and is not affiliated with, endorsed by or sponsored by Bambu Lab. "Bambu Lab" and related names are used only to describe which printers the app works with and belong to their respective owners. The same notice is shown at the end of the settings in the app.

## Documentation
- [Functional specification](docs/functional-specification.md): what the app does, screens (with screenshots), communication with the printer, data model, known limitations and verification status.
- [Changelog](CHANGELOG.md): what changed in each version.
- [Release notes](release-notes/): the text of the GitHub release of each version, one file per version (e.g. `release-notes/v1.2.1.md`).

---

## Original Origin & Credits

This project is a port and rewrite of the original **PrintGlance** macOS script, which was originally developed in Python. The core logic of securing local MQTT handshakes with Bambu Lab hardware has been ported into the Flutter framework to allow it to run as a mobile companion application.

**Credits to the original creator:**
- Original Repository: [talic/PrintGlance](https://github.com/talic/PrintGlance) (MIT License; its copyright and permission notice are in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md))

## License

Copyright (C) 2026 Vladimir Sourek

PrintGlance Android is free software: you can redistribute it and/or modify it under the terms of the GNU General Public License as published by the Free Software Foundation, version 3 of the License. It is distributed in the hope that it will be useful, but WITHOUT ANY WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See [LICENSE](LICENSE) for the full text.

The license applies to all versions, including the releases up to 1.3.1 that were published before this notice was added. The parts that come from the original project keep the MIT License of their author (see [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)); the packages used by the app keep their own licenses (BSD, MIT, Apache; none is copyleft), which are compatible with GPL-3.0.

---

## AI Disclosure

This project was developed with the assistance of AI tools (Google's Gemini and Anthropic's Claude), including help with architecture design, code, refactoring, localization, documentation, and commit messages. Gemini helped with the architecture design, code refactoring and localization; Claude, used through [Claude Code](https://claude.com/claude-code), reviewed the code and developed it further (see "Development with Claude Code" below and [CHANGELOG.md](CHANGELOG.md)). All AI-generated output was reviewed and tested by the author, who remains responsible for the final result.

The software is provided "as is", without warranty of any kind. Because parts of it were AI-assisted, it may contain errors or unexpected behavior. Test it carefully before relying on it.

## Credits & Attributions

* The app icon is an original design made for this project (SVG sources in `assets/icon/`); it contains no third-party artwork. Releases up to 1.2.7 used a 3D printer icon created by [Magnific - Flaticon](https://www.flaticon.com/free-icons/3d-printer).

## Development with Claude Code

Besides Gemini AI (see "AI Disclosure" above), the code is developed with [Claude Code](https://claude.com/claude-code). It began as a review of `lib/main.dart`, `lib/mqtt_service.dart` and `lib/printer_card.dart` focused on security and robustness, and grew into regular development: features, fixes, translations, the app icon, the functional specification, the changelog and the release notes. The changes are made directly on `main`, one commit per topic, so the history doubles as a changelog.

How the work is divided: the author decides what to build, tries every change on a real printer (a **Bambu Lab X1E**) and an Android phone, builds the APK and creates the GitHub releases; the assistant writes the code and the documentation and checks the published releases afterwards. Up to 1.2.24 the assistant could not compile or run the code. Since 1.3.0 Claude Code runs on the author's computer and also runs `flutter analyze`, the tests and the release build; it still cannot run the app on a phone or reach the printer, so the documentation records only what the author has confirmed there.

### Changes made with Claude Code

| Commit | Change |
|--------|--------|
| `6df1592` | **MQTT service hardening:** logging only in debug builds, a unique MQTT client ID per app instance (several devices can be connected at once), type-checked parsing of printer telemetry, every message of a batch is processed, old client/timer/listener are cleaned up on reconnect and dispose. |
| `28907c6` | **Access code in secure storage:** the code is stored with `flutter_secure_storage` instead of plain `shared_preferences`; a code saved by an older version is migrated once and then removed. Run `flutter pub get` after pulling. |
| `929be61` | **Auto-reconnect and error message:** the app reconnects by itself after a dropped connection, and a localized (cs/en) message is shown when the first connection fails. |
| `a94a686` | **Data request topic:** the "push all" request is sent to `device/<serial>/request` (serial taken from the report topic), with the old `device/request` as a fallback until the serial is known. |
| `51f23c9` | **Validation:** IPv4 address and access code are checked before connecting, with localized messages under the fields. |
| `66512f0` | **Forget printer:** button with confirmation that disconnects and removes the saved IP, name and access code. |
| `9294ab1` | **Theme selector:** system / light / dark, saved in settings; by default the app follows the system theme. |
| `9c329be` | **Limited reconnect:** after a lost connection the app retries 5 times (about a minute), then shows a connection error, clears the stale data and offers a "Try again" button; the serial number moved from the card to the settings. Released in 1.2.0, see [CHANGELOG.md](CHANGELOG.md). |
| `e8f9d91` | **Documentation:** `CHANGELOG.md` added; functional specification and this README updated for the reconnect change. |
| `c6d9bbc` | **Release 1.2.0+7:** version bump and the changelog entry for 1.2.0. |
| `60515ec` | **Disclaimer in the docs:** README and specification state that PrintGlance is unofficial and not affiliated with Bambu Lab. |
| `d255dba` | **Disclaimer in the app:** the same notice at the end of the settings (new translation key `disclaimer`, cs/en). Released in 1.2.1. |
| `f9c8413` | **Unknown state:** the card shows "Unknown" instead of "Idle" while the printer state is not known (new translation key `state_unknown`). Released in 1.2.2. |
| `d568da1` | **Temperatures:** "-" instead of "0°C" while no data has been received. Released in 1.2.2. |
| `1756e63` | **Failed connection:** the settings form is no longer opened; the card shows the error and "Try again". Released in 1.2.2. |
| `c6fc95f` | **Empty printer state:** an empty `gcode_state` (sent right after switching the printer on) no longer shows the raw text `state_`. Released in 1.2.2. |
| `215ceaf` | **Data cleared on connection loss:** the card shows "Unknown" and "-" as soon as the connection is lost instead of keeping old values while reconnecting. Released in 1.2.2. |
| `e02e50e` | **Independent fields:** the printer state, progress and task name are read from whichever message carries them (not only from messages with `mc_percent`), so the state should appear together with the temperatures. Released in 1.2.2. |
| `8d3f21b` | **Task label:** "Tiskne se" / "Printing task" replaced by "Úloha" / "Task" (same meaning in both languages). Released in 1.2.3. |
| `3cb0f0e` | **Separate settings and card:** the status card is no longer shown below the settings; **Save** (formerly "Save and connect") and **Forget printer** are the last controls of the settings, and the settings are hidden as soon as **Save** is pressed. Released in 1.2.4. |
| `40bd7f8` | **Long job name:** the name wraps to at most two lines instead of pushing the progress ring out of the card. Released in 1.2.5. |
| `db76d8a` | **Linear progress bar:** while printing, the card shows a bar over its full width at the bottom with the percentage and the remaining time under it, instead of the progress ring. Released in 1.2.6. |
| `97209c7` | **Job in all states:** the task name and the progress bar stay on the card when the print is paused, failed or finished (before: only while running or preparing). Released in 1.2.7. |
| `c9e70f6` | **App version in the settings:** the settings show the version and build number of the installed app (`package_info_plus`). Released in 1.2.7. |
| `e030b19` | **Cancelled print:** a print cancelled on the printer is shown as "Cancelled" / "Zrušeno" instead of "Failed"; refined in `55a96b4` and `9a81c1c` after the status history of an X1E showed that the number 50348044 arrives first in `print_error` and then in `fail_reason`. Released in 1.2.7. |
| `e3f1b50` | **Copy printer diagnostics:** a button in the settings copies a short history of the status fields and the last report from the printer to the clipboard (extended in `f5047ad`). Released in 1.2.7. |
| `956a2bd` | **New app icon:** an original design (progress ring with a printer nozzle and a laid layer) replaces the Flaticon icon; Android adaptive icon with a monochrome layer, SVG sources in `assets/icon/`. Released in 1.2.8. |
| `5cc79ec` | **Amber app icon:** the icon is amber with a dark blue progress arc instead of dark blue, because the dark icon blended into dark wallpapers. Released in 1.2.10. |
| `32e6ca8` | **Connection probe:** the development script `tool/probe_connection.dart` tries connection edge cases against the printer and prints exact exceptions and return codes. Not part of the app. Released in 1.2.11. |
| `7935844` | **Connection errors told apart:** "Wrong access code" and "Printer not reachable" are shown instead of one "Connection error", and a wrong access code is not retried; based on the probe results. Tried on a phone: "Printer not reachable", "Wrong access code" and a normal connection. Released in 1.2.11. |
| `2afc5c4` | **Faster "Printer not reachable":** `mqtt_client` is updated to 10.12.0 and the network connection is given up on after 8 s instead of about 21 s (Windows). Tried on a phone: the normal connection, a wrong IP address (the message appeared after about 8 s) and a wrong access code. Released in 1.2.12. |
| `5910e34` | **Cleanup:** the diagnostics button is named "Copy diagnostics" (it copies more than the last message) and the unrelated template test `test/widget_test.dart` is removed. Released in 1.2.13. |
| `229f749` | **Licenses in the app:** a settings button opens Flutter's license screen with the licenses of the packages and the MIT notice of the original project; `THIRD_PARTY_NOTICES.md` summarises the package licenses (76 packages, no copyleft). Tried by the author on a phone: the button, the notice of the original project and the list of licenses work and all the licenses are shown. Released in 1.2.14. |
| `fdc33e7` | **HTML entities in the job name:** `&amp;` and the other common entities in `subtask_name` are decoded, so the card shows "&". New test `test/html_entities_test.dart` (passed). Tried on a phone against the printer mock (job names): the author reports that everything works; not tried with a real printer. Released in 1.2.15. |
| `f04ac22` | **Printer mock:** the development tool `tool/mock_printer.dart` pretends to be a printer (MQTT with TLS) and plays JSON scenarios: a print, a cancelled print, pause, odd job names, a lost connection, a printer that is off, a silent printer, a replay of a captured report. Not part of the app; tests in `test/mock_printer_test.dart`. The tests passed (29 in total); the author tried the mock with the app on a phone and reports that it works. Not part of the app; included in 1.2.15. |
| `d68ff3e` | **Printer mock, all scenarios:** `--all` plays every scenario one after another (with a pause and a dropped connection between them). The author ran all the scenarios with the app and reports that they went through without a problem. Included in 1.2.15. |
| `1f3d93b` | **Save button:** it is an outlined button like the others (it was an elevated button whose shadow looked like a frame shifted down). Confirmed on a phone screenshot. Released in 1.2.16. |
| `6af3eb7` | **Bottom of the settings:** the last button (Forget printer) could not be scrolled above the system navigation bar; the scrolled content now has a bottom padding of the bar's height. The author confirmed that the scrolling works. Released in 1.2.16. |
| `9220780` | **Settings layout:** language and theme on top, the printer fields and **Save** in one frame labelled "Printer", **Save** as the only filled button, **Copy diagnostics** and **Licenses** as text buttons side by side, **Forget printer** as a red text button. Agreed with the author on drawings. A phone screenshot of build 1.2.17+30 shows the new layout. Released in 1.2.17. |
| `4b8a961` | **Green Save, red Forget printer:** **Save** is a green filled button (`Colors.green.shade700`, white text) and **Forget printer** is a red outlined button, as the author asked after seeing the drawing. Build 1.2.17+29; the red outlined **Forget printer** was replaced in the next commit. Released in 1.2.17. |
| `4e9ee57` | **Forget printer all red:** **Forget printer** is a red filled button like **Save** (`Colors.red.shade700`, white text) instead of the red outlined one, as the author wanted. Build 1.2.17+30; a phone screenshot shows the green **Save** and the red **Forget printer**. Released in 1.2.17. |
| `a503932` | **Spacing in the Printer frame, first attempt:** the top padding of the frame is raised from 20 to 28. It had no visible effect on the author's phone (build 1.2.17+31); replaced in the next commit. |
| `0ee522b` | **Spacing in the Printer frame:** a separate 10-pixel spacer above the first field (Printer Name), so its label no longer touches the label of the frame. Build 1.2.17+32; the author's phone screenshots show a clear gap. Released in 1.2.18. |
| `16400b2` | **Unused theme setting removed:** `primarySwatch: Colors.green` is removed from both themes (Material 3 ignored it). The author's phone screenshots (build 1.2.17+31) show the look unchanged. Released in 1.2.18. |
| `bc74732` | **Forget printer as wide as Save:** the red button is inset by 16 logical pixels on each side, like **Save** inside the **Printer** frame (the inset was measured on screenshots). Build 1.2.18+34; the author's phone screenshot shows the same width. Released in 1.2.19. |
| `1f4eab1` | **Remaining time as the main figure:** a large time (font size 34) under the label "Remaining", the progress bar and the percentage below it, the temperatures under the bar. Test builds 1.2.19+39 to +42; the author's phone screenshots show the layout during a print and after it. Released in 1.2.20. |
| `7e9cfb3` | **Colon after the label:** "Remaining:" (build 1.2.19+40). Shown on the author's screenshots. Released in 1.2.20. |
| `4720ae4` | **`< 1 m`:** while `RUNNING` with 0 minutes reported the card shows "< 1 m" (build 1.2.19+41). Shown on the author's screenshots at 92 % and 97 %. Released in 1.2.20. |
| `b5dfa30` | **Czech unit of minutes is `m`:** "2 h 15 m", as in English (build 1.2.19+42). Shown on the author's screenshots. Released in 1.2.20. |
| `06edf58` | **Fix: Try again button shown twice:** a duplicated block of the button in the card (my mistake in `1f4eab1`), visible in the error state; present in 1.2.20. Confirmed on the author's phone (one button). Released in 1.2.21. |
| `d8d3181` | **"No name" for an empty job name:** the card shows "Task: no name" ("Úloha: bez názvu") instead of an empty value. Build 1.2.21+45. Seen on the author's phone screenshot of a running print with an empty job name. Released in 1.2.21. |
| `b5ba491` | **Simpler printer card:** one header row ("X1E – Printing"), no "Task:" label, temperatures on one row with icons only. Build 1.2.21+46. Seen on the author's phone screenshots. Released in 1.2.22. |
| `12114df` | **Temperatures on one row:** the gap between the values is part of the item, not of the `Wrap` (the card is an `IntrinsicWidth`); in build 46 the bed wrapped under the nozzle. Build 1.2.21+47. Seen on the author's phone screenshot. Released in 1.2.22. |
| `830b187` | **R8 keep rules for `package:jni`:** `android/app/proguard-rules.pro` keeps six Kotlin classes, so a release build with `shared_preferences_android` 2.5.0 no longer stays on a black screen. Build 1.2.21+48. The author ran it on his phone. Released in 1.2.22. |
| `23963a8` | **Upgraded dependencies:** `shared_preferences_android` 2.5.0, `shared_preferences_foundation` 2.6.0, `mqtt_client` 10.13.0, `vm_service` 15.4.0 (`pubspec.lock`). Committed by the author. Released in 1.2.22. |
| `03536d4` | **Two rows less on the card:** the remaining time is followed by the label "do konce" / "left" on the same line, the percentage is to the right of the bar. Build 1.2.22+50. Seen on the author's phone screenshots in Czech and English. Released in 1.2.23. |
| `488d636` | **Czech label "zbývá":** the label after the remaining time is one word instead of "do konce" ("27 m zbývá"); English "left" is unchanged. Build 1.2.23+52. Not tried on a phone. Released in 1.2.24. |
| `5076772` | **Diagnostics page:** **Diagnostics** replaces **Copy diagnostics**; a log of every connection step and every message to and from the printer (the access code masked) in memory and in a file rotated at 1 MB, with Share, Save a copy, Clear log and Copy status history. New packages `path_provider`, `share_plus`, `flutter_file_dialog`. Build 1.3.0+54, built and tested with Claude Code on the author's computer (analysis, 39 tests, release build); the author tried it on a phone and reports that it works. Released in 1.3.0. |
| `aa2d7bd` | **Exact report topic:** the serial number is read from the printer's TLS certificate while connecting, and the app subscribes to `device/<serial>/report` instead of the wildcard, which a tester's P1-series printer refused by closing the connection. The printer mock gets a P1-like mode (`--p1`). Build 1.3.1+55, built and tested with Claude Code (analysis, 44 tests, release build, a one-off connection to the mock in P1-like mode); not tried on a phone. Released in 1.3.1. |
| `dbbfec7` | **Cleanup:** the unused `windows/` folder from the Flutter template is removed (`/windows/` is ignored by git), and so is the unused development dependency `flutter_launcher_icons` (`1d85e41`); two libraries are updated to newer patch versions (`d1b0f14`). Released in 1.2.9. |
| `195f315` | **English documentation:** the functional specification is now English and replaces the Czech version. |

### Known notes and ideas

- Up to 1.2.24 the assistant could not compile or run the code (since 1.3.0 it runs the analysis, the tests and the build, but not the app); the changes were built and tested by the author on a **Bambu Lab X1E** with an Android phone, where the app works. Other printer models have not been tested.
- The `device/<serial>/report` and `device/<serial>/request` topics follow the Bambu LAN protocol. Since 1.3.1 the serial number is read from the printer's TLS certificate while connecting, so the exact topics are used from the start: a tester's P1-series printer closed the connection after the wildcard subscription `device/+/report` that the app used up to 1.3.0 (seen in the diagnostic log). The fix has not been tried yet on that printer or on the X1E.
- The IP field accepts only IPv4 addresses, host names are rejected.
- Not done yet: support for more than one printer.

### Using Claude Code on this project

Open the project folder in Claude Code and describe the change you want, or ask for a review of the current state of the code, for example "review the code for security and robustness issues and list what you would change". Ask it to commit each change separately with a descriptive message and to document in English; the list above can then be kept up to date from `git log`. Claude Code can run `flutter analyze`, the tests and the build, but try the result on a phone yourself, because the assistant cannot run the app there.
