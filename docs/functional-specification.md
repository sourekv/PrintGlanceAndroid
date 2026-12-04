# PrintGlance – Functional Specification

Document version: matches app version **1.2.24+53** (state of `main` as of 1 November 2026, see the [CHANGELOG](../CHANGELOG.md)).

This document describes what the app does and how it behaves according to the source code. It is not a description of verified behaviour: what has been tried on a real device is summarised in the chapter [Verification status](#12-verification-status). The keys, field names and values below correspond to the code in `lib/`.

## Contents

1. [Purpose and scope](#1-purpose-and-scope)
2. [Platform and environment](#2-platform-and-environment)
3. [User scenarios](#3-user-scenarios)
4. [Screen and controls](#4-screen-and-controls)
5. [Functional requirements](#5-functional-requirements)
6. [Communication with the printer](#6-communication-with-the-printer)
7. [Data model](#7-data-model)
8. [Printer states](#8-printer-states)
9. [Localization](#9-localization)
10. [Non-functional requirements and security](#10-non-functional-requirements-and-security)
11. [Known limitations](#11-known-limitations)
12. [Verification status](#12-verification-status)
13. [Source code structure](#13-source-code-structure)

---

## 1. Purpose and scope

PrintGlance is a mobile app that lets you **take a quick look at the print status** on a Bambu Lab 3D printer. The name can be read as a "quick look" (*glance*) at the progress of a print. The app is a rewrite of the original macOS app [talic/PrintGlance](https://github.com/talic/PrintGlance).

PrintGlance is an **independent, unofficial project**. It is not an official Bambu Lab application and is not affiliated with, endorsed by or sponsored by Bambu Lab. The name "Bambu Lab" and related names are used only to describe which printers the app works with and belong to their respective owners. The notice applies to all platforms and is also shown in the app's settings.

**What the app does**

- connects to one Bambu Lab printer on the local network (LAN) and shows its status in real time,
- shows the print state, the progress in percent, the remaining time, the name of the print job and the nozzle and bed temperatures,
- remembers the printer's details, so it connects by itself after start.

**What the app does not do**

- it does not control the printer (it does not start, pause or cancel a print),
- it does not use the Bambu Lab cloud or the Bambu Studio app, it talks directly to the printer,
- it does not send notifications and does not monitor the printer in the background,
- it does not support more than one printer at a time (see [Known limitations](#11-known-limitations)).

## 2. Platform and environment

| Item | Value |
|------|-------|
| Target platform | Android |
| Framework | Flutter (Dart SDK `>=3.13.1 <4.0.0`) |
| Application ID | `com.example.print_glance_android` |
| Name in the system | PrintGlance |
| Minimum Android version | determined by Flutter (`flutter.minSdkVersion`), not set manually in the project |
| Permissions | `android.permission.INTERNET` (declared in the main manifest) |
| Network | the printer must be reachable from the phone on the local network, port **8883** (MQTT over TLS) |
| Dependencies | `mqtt_client`, `shared_preferences`, `flutter_secure_storage`, `package_info_plus`, `flutter_localizations`; since 1.3.0 also `path_provider` (the folder of the log file), `share_plus` (sharing the log) and `flutter_file_dialog` (saving a copy of the log through the system dialog) |

## 3. User scenarios

| No. | Scenario | Flow |
|-----|----------|------|
| S1 | First start | The user fills in the name (optional), the IP address and the access code of the printer and presses **Save**. The settings are hidden at once and the printer card shows the progress of connecting. |
| S2 | Later starts | The app loads the saved details and connects automatically. The settings stay hidden. |
| S3 | Watching a print | The user opens the app and sees the state, the percentage, the remaining time, the job name and the temperatures on the card. |
| S4 | Connection loss | The connection is interrupted. The app tries to reconnect by itself five times (about a minute) and the connection status is "Connecting..." during that time. The data disappears from the card as soon as the connection is lost. If the attempts fail, the status changes to "Printer not reachable" (or "Connection error" when the cause is not known) and the user can press **Try again**. |
| S5 | Wrong details | The field is highlighted with an error message. After a failed connection a notice is shown and the card shows the cause with the **Try again** button: "Wrong access code" when the printer refused the code, "Printer not reachable" when it could not be reached (switched off, another network, another address), otherwise "Connection error"; the settings are not opened by the app. |
| S6 | Changing the printer or the code | The user opens the settings (gear icon), changes the details and presses **Save** again. |
| S7 | Forgetting the printer | In the settings the user presses **Forget printer** and confirms. The details are deleted. |
| S8 | Language and appearance | In the settings the user changes the language or the theme. The choice is saved. |

## 4. Screen and controls

The app has one main screen (`HomeScreen`) with scrollable content. Since 1.3.0 the settings also open a separate diagnostics page (see [4.4](#44-diagnostics-page)).

Screenshots taken on an Android phone with versions 1.2.16 and 1.2.17 (the serial number is partly hidden). Each state is shown once in each language; the themes are mixed on purpose, to show both:

| | Printer card (printing, dark theme) | Printer card (not reachable, light theme) | Settings |
|---|---|---|---|
| English | <img src="images/main-en.jpg" alt="Printer card, printing, English" width="180"> | <img src="images/error-en-light.jpg" alt="Printer card, not reachable, English" width="180"> | <img src="images/settings-en.jpg" alt="Settings, English, dark theme" width="180"><br>dark theme |
| Czech | <img src="images/main-cs.jpg" alt="Printer card, printing, Czech" width="180"> | <img src="images/error-cs-light.jpg" alt="Printer card, not reachable, Czech" width="180"> | <img src="images/settings-cs-light.jpg" alt="Settings, Czech, light theme" width="180"><br>light theme (the whole screen) |

### 4.1 Top bar

- Title: **PrintGlance** (key `title`), centred.
- **Gear** icon: toggles between the settings and the printer card (the card is shown while the settings are hidden). Details typed but not saved are not applied when the settings are closed with the gear.

### 4.2 Settings (shown instead of the printer card)

The settings and the printer card are not shown together: while the settings are open, the card is hidden. Elements from top to bottom (the order changed in 1.2.17):

| Element | Description |
|---------|-------------|
| App Language | Choice from a dialog: Čeština, English. It takes effect and is saved at once, so it is outside the **Printer** frame. |
| Theme | A switch with three values: System, Light, Dark. It takes effect and is saved at once, so it is outside the **Printer** frame. |
| Printer frame | A frame with the label **Printer** (`label_printer_group`; the same kind of frame as the one around **Theme**) around the name, IP address and access code fields, the serial number (when it is shown) and **Save**, so that the printer details and **Save** form one unit. Added in 1.2.17. |
| Printer Name | Text field, optional. Hint `X1E`. |
| Printer IP Address | Text field with a numeric keyboard. Hint e.g. `192.168.1.50`. Shows the error `error_ip_invalid`. |
| Access Code | Text field, hidden by default. The eye icon toggles the display. Shows the error `error_code_required`. |
| Serial number | Informational only, selectable text (can be copied). It appears only after the printer has sent its first message; until then it is missing. It is not saved on the device, so after every start of the app it is missing until the printer connects and sends its first message, and it stays missing as long as the printer is not reachable (the settings then show only the name, the IP address and the access code). After a connection loss it is kept. |
| Save | Inside the **Printer** frame, below the fields. A green filled button (a `FilledButton` with `Colors.green.shade700` and white text; green like the "Connected" and "Printing" colours of the card, in a dark shade so that the text is easy to read), one of the two filled buttons of the settings, with **Forget printer**; before 1.2.17 it was an `OutlinedButton` at the end of the settings and, up to 1.2.15, an `ElevatedButton`. Checks and saves the printer details, hides the settings and starts the connection. |
| App version | Informational only, selectable text, e.g. `1.2.6 (13)` (version name and build number). It is read from the installed app (`package_info_plus`), so it is always the version that is on the phone; if it cannot be read, the field is left out. |
| Diagnostics | Text button with an icon (`btn_diagnostics`, icon of a bug), side by side with **Licenses** (they wrap into two rows on a very narrow screen). Opens the diagnostics page (see [4.4](#44-diagnostics-page)). Since 1.3.0; it replaces the button **Copy diagnostics** (`btn_copy_report`, up to 1.2.24; named "Copy last printer message" up to 1.2.12), whose function moved to the diagnostics page as **Copy status history**. |
| Licenses | Text button with an icon (`btn_licenses`, icon of a document), next to **Diagnostics** (up to 1.2.24 next to **Copy diagnostics**; before 1.2.17 below it, outlined). Opens Flutter's license screen (`showLicensePage`, application name `PrintGlance`, with the app version when it could be read). The screen lists the licenses of the packages built into the app, which Flutter collects automatically, and the MIT notice of the original project talic/PrintGlance (see `lib/third_party_licenses.dart`). Since 1.3.2 it also shows the copyright line of the app with its license at the top (`applicationLegalese`) and the full text of the app's own license, GPL-3.0, as the entry `PrintGlance Android` (the `LICENSE` file of the project, bundled as an asset). Added in 1.2.14 (see the [CHANGELOG](../CHANGELOG.md)); the author built it and confirmed on an Android phone that the button is present, that the notice of the original project is on the license screen, and that the screen works and shows all the licenses. |
| Forget printer | A red filled button like **Save** (a `FilledButton` with `Colors.red.shade700` and white text), red because it is destructive; since 1.2.19 it is as wide as **Save** (inset by 16 logical pixels on each side, measured on screenshots; the author's screenshot of build 1.2.18+34 shows the two buttons with the same width); it opens a confirmation dialog (**Cancel** / **Forget printer**). Before 1.2.17 it was an outlined button in the colour of the other buttons. |
| Notice | The last element. Small centred text (key `disclaimer`): the app is independent, unofficial and not affiliated with Bambu Lab. |

The content scrolls, and its bottom padding includes the height of the system navigation bar, so that the last element can be scrolled fully into view above it (added in 1.2.16, when the last element was **Forget printer**). The settings are visible on the first start. They are hidden when the printer's details are saved (at start) and when **Save** is pressed with valid details. The language and the theme take effect and are saved at once; **Save** concerns the printer details.

### 4.3 Printer card

It is shown whenever the settings are hidden (also without a connection). It is a single column. Rows are in this order: the header (connection dot, printer name and status on one line, for example `X1E – Printing`), the connection status text (only when not connected), the task name, remaining time (the large figure), progress bar with the percentage, the nozzle and bed temperatures on one row, and the Try again button. The remaining time, the progress bar and the percentage appear while a job is shown.

| Item | Shown when | Content |
|------|------------|---------|
| Connection status | always | a coloured dot at the start of the header (green connected, orange connecting, grey disconnected, red error); when not connected, a line of coloured text under the header: Connecting... (orange), Disconnected (grey), and in red one of: Wrong access code, Printer not reachable, Connection error (see FR-4); no text while connected |
| Printer Name | always | in the header after the dot, bold; the entered name, otherwise `-`; one line, a long name ends with `...` |
| Status | always | in the header after a dash (` – `), bold: the localized printer state, coloured by state (see [chapter 8](#8-printer-states)) |
| Task | a job is shown (see [chapter 8](#8-printer-states)) and its name is known | without a label; `subtask_name` from the printer, with HTML entities decoded (for example `&amp;` is shown as `&`); a long name wraps to at most two lines and then ends with `...`, so it never widens the card beyond the screen; when the printer sends an empty name the card shows "no name" in grey (since 1.2.21) |
| Remaining time | a job is shown and the state is `RUNNING`, or `PREPARE` with more than 0 minutes remaining | the main figure of the card (since 1.2.20; test builds 1.2.19+39 to +42): the time in font size 34, bold, e.g. `2 h 15 m` or `45 m`, followed on the same line by a small grey label (`label_remaining_time`, "left" / "zbývá"; since 1.2.23, seen on phone screenshots in Czech and English; the Czech word was "do konce" in 1.2.23 and is "zbývá" since 1.2.24, not tried on a phone yet; up to 1.2.22 the label was above the time with a colon, "Remaining:" / "Zbývá:"); on a narrow screen the label wraps under the time; without an icon. In `RUNNING` with 0 minutes reported by the printer the card shows `< 1 m`; the printer reports 0 in the last minutes of a print (the author saw `< 1 m` at 92 % and at 97 %). The author tried it on a phone: `13 m` to `1 m`, `2 h 21 m`, `< 1 m` and the finished state without a time; a large system font and `PREPARE` with 0 minutes have not been tried |
| Progress bar | a job is shown (see [chapter 8](#8-printer-states)) | a bar over the width of the card, filled according to the progress, colour by state; to the right of it the percentage in font size 18, bold, in the colour of the state (since 1.2.23, seen on phone screenshots; up to 1.2.22 the percentage was under the bar; since 1.2.20 without the remaining time, which has its own row; the percentage was in font size 14 up to 1.2.19; tried on a phone during a print and after it finished (100 %, full bar)) |
| Nozzle | always | flame icon, no word (the word is only a screen-reader label); the current temperature in °C, after a slash the target temperature if greater than 0; `-` while no data has been received |
| Bed | always | grid icon, no word (screen-reader label only); on the same row as the nozzle, on a narrow screen it wraps under it; the current temperature in °C, after a slash the target temperature if greater than 0; `-` while no data has been received |
| Try again | the connection status is an error (red) | a button that starts the connection again with the entered details (including the input check, see FR-2) |

Temperatures are rounded to whole numbers. Units of the remaining time: `h` and `m` in both languages (Czech `min` was shortened to `m` in 1.2.20 at the author's request; tried on a phone).

### 4.4 Diagnostics page

Opened with **Diagnostics** in the settings (since 1.3.0); the back arrow returns to the settings. It exists so that a connection that fails on someone else's phone can be investigated: the log records the whole connection attempt, also when the printer never sends a message. Elements from top to bottom:

| Element | Description |
|---------|-------------|
| Write the communication to a file | A switch (`diag_log_to_file`), **on by default**, saved in `shared_preferences` (`diag_log_enabled`). When off, nothing is written to the file; the lines are still shown on the page (kept in memory). Disabled when the log file could not be opened. |
| File | The full path of the log file, selectable text. The file is `printglance.log` in the app's own folder on the shared storage (`getExternalStorageDirectory()`, on Android `Android/data/<app id>/files`, which can be reached over a USB cable; no storage permission is needed); when that folder is not available, the app's private folder (`getApplicationSupportDirectory()`). The location is fixed; a copy can be saved elsewhere (below). |
| Size | The size of the log files together, with the limit (`2 x 1024 kB`). |
| Log | A framed, scrollable list of the most recent 500 lines (monospaced, selectable). New lines are added at the bottom; the list follows them while it is scrolled to the end and stays in place when the user has scrolled up. |
| Notice | Small text (`diag_privacy`): the log contains the IP address and the serial number of the printer, never the access code. |
| Share | Text button (`btn_diag_share`). Opens the Android share sheet with the log (both files joined, older first) as a text file `printglance-log-<date>-<time>.txt`, for example to e-mail or a cloud drive. |
| Save a copy | Text button (`btn_diag_save`). Opens the system dialog for creating a file (Storage Access Framework) with the same file name; the user picks the folder (for example Downloads). A notice confirms the saving. |
| Clear log | Text button (`btn_diag_clear`) with a confirmation dialog. Deletes both files and the lines shown. |
| Copy status history | Text button (`btn_copy_report`). The function of the former **Copy diagnostics**: copies the history of the status fields and a recent report to the clipboard (see [7.3](#73-diagnostic-log)). |

**Rotation.** When `printglance.log` reaches 1024 kB it is renamed to `printglance.1.log` (an older `printglance.1.log` is deleted) and a new `printglance.log` is started, so at most about 2 MB are kept. During a print the printer sends a report about every second, so the files then cover roughly the last tens of minutes.

## 5. Functional requirements

### FR-1 Printer configuration

- The app lets the user enter the name, the IP address and the access code of one printer.
- The **Save** button first checks the details (FR-2), then saves them (FR-3), hides the settings and only then starts the connection (FR-4). The details are therefore saved even when the connection fails.
- The printer name is trimmed of spaces when saved. An empty name is saved as empty text.

### FR-2 Input validation

- The **IP address** must be a valid **IPv4** address: four parts separated by dots, each 1 to 3 digits in the range 0 to 255. Host names are not allowed.
- The **access code** must not be empty (after trimming spaces). Its length and format are not checked.
- On an error a localized message is shown under the field, the settings stay (or are shown again) and no connection is made.
- The message under the field disappears as soon as the user starts editing the field.
- Validation also applies to the automatic connection after start. Missing or invalid saved values therefore open the form with an error.

### FR-3 Saving the details

| Item | Storage | Key |
|------|---------|-----|
| IP address | `shared_preferences` | `bambu_ip` |
| Printer name | `shared_preferences` | `bambu_name` |
| Access code | `flutter_secure_storage` (Android Keystore) | `bambu_code` |
| Language | `shared_preferences` | `app_language` (`cs` / `en`) |
| Theme | `shared_preferences` | `app_theme` (`system` / `light` / `dark`) |

- **Migration:** a code saved by an older version of the app in `shared_preferences` under the key `bambu_code` is moved once to the secure storage on load and deleted from `shared_preferences`.
- If the secure storage cannot be read or written, the app keeps working: reading returns an empty code (the user enters it again), and a failed write does not block connecting.

### FR-4 Connecting to the printer

- At start the app loads the saved details. If an IP address is saved, the form is hidden and the app connects.
- The connection parameters are described in [chapter 6](#6-communication-with-the-printer).
- On a new connection call the previous client, timer and message listener are stopped first, so that nothing from the old connection keeps running.
- The settings are hidden when the connection is started with valid details (**Save**), not only after it succeeds, so that the result is visible on the card.
- On a failed **first** connection (after start or after pressing **Save**): the connection status is an error, the **Try again** button appears on the card and a message appears at the bottom of the screen (see [chapter 9](#9-localization)). The cause is sorted by `classifyConnectionFailure` from the exception type and the MQTT return code, never from texts or OS error numbers: return code `notAuthorized` or `badUsernameOrPassword` is a **wrong access code** (`mqtt_status_wrong_code`, message `error_wrong_access_code`); a `SocketException`, or a `NoConnectionException` without a return code (this is how the library reports that the network connection timeout of 8 s elapsed, and that the broker did not answer), is an **unreachable printer** (`mqtt_status_unreachable`, message `error_unreachable`); anything else keeps "Connection error" and the message `error_connect_failed`. The app does not open the settings: the card with the error is shown (after **Save** the settings were already hidden, and after the automatic connection at start they stay hidden because a printer with saved details is usually just switched off); the user can open them with the gear icon. The app does not retry by itself in this case, because wrong details are the most common cause; the user can press **Try again** or correct the details.

### FR-5 Receiving and processing data

- The app subscribes to the printer's messages and processes the data described in [chapter 7](#7-data-model) from the JSON field `print`.
- Every message in a batch of received messages is processed.
- Messages that are not JSON, are not an object or do not contain a `print` object are ignored.
- Fields of an unexpected type are ignored and the value keeps its previous state. A single field therefore does not break the processing of the whole message.
- A message may contain only part of the data. Missing fields are filled in from the last known state.

### FR-6 Displaying the state

The card (see [4.3](#43-printer-card)) is updated with every new message. When the connection is lost, **the received data is cleared at once**: the card shows the placeholders ("Unknown" for the state, `-` for the temperatures) while the status is "Connecting..." or "Connection error", so old values never look current. The printer name stays. The serial number is kept until a new connection is started by the user, because the data request topic needs it. Starting a connection (after start, **Save**, **Try again**) clears the data as well.

### FR-7 Data updates

- After connecting, the app requests the full state from the printer (see [chapter 6](#6-communication-with-the-printer)): the first request about 0.5 s after connecting, then every **10 s**.
- The request is sent only while the client is connected.

### FR-8 Automatic reconnection

- The retries are controlled by the app itself (the automatic reconnection of the `mqtt_client` library is switched off, because the number of attempts cannot be limited with it).
- They start when an **already established** connection is unexpectedly interrupted (printer switched off, Wi-Fi outage, phone put to sleep).
- There are **5** attempts, with a pause before each of **2 s, 4 s, 8 s, 16 s and 30 s** (the pauses add up to 60 s; one attempt takes about 8 s when the printer cannot be reached and up to about 15 s when it accepts the connection but does not answer, so using up all the attempts takes at most about 2 minutes). The status is "Connecting..." between the attempts and during them.
- A successful attempt: the status is "Connected", the topic subscription is restored and the app requests fresh data. The attempt counter is reset after the first message from the printer is received; merely establishing the connection does not reset it, so a connection that breaks again immediately cannot repeat the attempts forever.
- Attempts used up: the status is an error (the cause of the last failed attempt, usually "Printer not reachable") and the **Try again** button appears on the card (the data was already cleared when the connection was lost). The app makes no further attempts by itself.
- **A wrong access code is not retried:** when an attempt fails with the return code `notAuthorized` or `badUsernameOrPassword`, the remaining attempts are skipped and the status becomes an error at once, because the same code cannot succeed.
- On a disconnect caused by the app (forgetting the printer, a new connection) the app removes the client's handlers, stops the planned attempts and calls `disconnect()`, so nothing reconnects.

### FR-9 Forgetting the printer

After confirmation in the dialog the app:

1. disconnects from the printer and resets the received data,
2. deletes the saved IP address and name (`shared_preferences`) and the access code (secure storage, and possibly an old copy in `shared_preferences`),
3. clears the form fields and the error messages, resets the card and shows the settings.

The language and theme settings are kept.

### FR-10 Language

- Supported languages: **Czech (`cs`)** and **English (`en`)**.
- The default language without a saved choice is **English**. The app does not take over the system language.
- A language change takes effect immediately and is saved.

### FR-11 Appearance

- Options: **System**, **Light**, **Dark**. Without a saved choice the app follows the system theme.
- A change takes effect immediately and is saved.
- In the dark theme the printer card has a fixed dark background (`#2C2C2C`); in the light theme it has the card colour of that theme.

## 6. Communication with the printer

The app uses the printer's local MQTT interface.

| Parameter | Value |
|-----------|-------|
| Protocol | MQTT over TLS |
| Address and port | the entered IP address, port **8883** |
| User name | `bblp` |
| Password | the printer's access code |
| Client ID | `printglance_<random hexadecimal number>`, new on every start of the app, so that several devices can be connected at the same time |
| Clean session | yes (`startClean`) |
| Keep-alive | 20 s |
| Time limit of the network connection (TCP and TLS), `connectionTimeout` | 8 s |
| Time limit of the wait for the broker's acknowledgement | 5 s (the library repeats the wait 3 times, so about 15 s in all) |
| Automatic retries after a connection loss | 5 attempts, pauses 2, 4, 8, 16, 30 s (see FR-8) |
| Certificate verification | **not performed** (see [chapter 10](#10-non-functional-requirements-and-security)) |
| Library logging | on only in a debug build |

**Topics and messages**

| Direction | Topic | Content |
|-----------|-------|---------|
| Subscribe | `device/<serial number>/report` | the printer's status messages; the serial number is also taken from the second part of the topic of every message. Only when the serial number is not known yet, the wildcard `device/+/report` is used (up to 1.3.0 always) |
| Publish | `device/<serial number>/request` | `{"pushing": {"sequence_id": "0", "command": "pushall"}}` |

**Where the serial number comes from (since 1.3.1).** The printer's TLS certificate carries the serial number as its common name (subject `/CN=<serial number>`, issuer `BBL CA`). The app reads it when it accepts the certificate, before the MQTT connection is acknowledged, so the subscription and the first data request already use the exact topics. Later the serial number from the topic of the messages takes precedence. The reason: the log of a tester's printer (a P1-series model, judging by the serial number starting with `01P`; LAN mode and Developer mode on) showed that the printer accepted the access code and then closed the connection 30 to 130 ms after `SUBSCRIBE device/+/report`, every time, without a SUBACK or any message; the X1E of the author accepts the wildcard. If the certificate has no common name that looks like a serial number (8 to 32 letters and digits), the app falls back to `device/+/report` and, until the first message, sends the request to the fallback topic `device/request`. The quality of service level is `atMostOnce`.

## 7. Data model

### 7.1 Telemetry (`TelemetryData`)

| Field | Source in JSON (`print`) | Type | Default | Note |
|-------|--------------------------|------|---------|------|
| `nozzleTemp` | `nozzle_temper` | number | 0 | nozzle temperature, °C |
| `nozzleTargetTemp` | `nozzle_target_temper` | number | 0 | target nozzle temperature |
| `bedTemp` | `bed_temper` | number | 0 | bed temperature, °C |
| `bedTargetTemp` | `bed_target_temper` | number | 0 | target bed temperature |
| `remainingMinutes` | `mc_remaining_time` | integer | 0 | understood as minutes; an invalid value is set to 0 |
| `progressValue` | `mc_percent` | 0.0 to 1.0 | 0.0 | percent / 100; updated by any message that contains `mc_percent` |
| `rawGcodeState` | `gcode_state` | text, upper case | `UNKNOWN` | updated by any message that contains a non-empty `gcode_state`; if the message has no `gcode_state`, or it is not text or is empty, the previous value is kept |
| `printError` | `print_error` | integer | 0 | the value of the last report that contained it; 0 means none |
| `failReason` | `fail_reason` | integer (the printer sends it as text, for example `"50348044"`) | 0 | the value of the last report that contained it; 0 means none. Together with `printError` it tells, in the state `FAILED`, a print cancelled by the user from a real failure (chapter 8) |
| `hasJob` | derived from `rawGcodeState` | yes/no | no | yes for `RUNNING`, `PREPARE`, `PAUSE`, `FAILED` and `FINISH`, that is while a job exists (being printed, paused, failed or finished); recomputed from the current state on every message |
| `taskName` | `subtask_name` | text | none | updated by any message that contains `subtask_name` as text; HTML entities in it are decoded (`decodeHtmlEntities()`: `&amp;`, `&lt;`, `&gt;`, `&quot;`, `&apos;`, numeric references; other entities stay as they are) |
| `serialNumber` | message topic | text | none | from every received message |
| `hasData` | derived | yes/no | no | becomes yes after the first processed message with a `print` object; no again when the data is cleared. While it is no, the card shows `-` for the temperatures |

### 7.2 Connection status

Values: `disconnected` (default), `connecting`, `connected`, `error`.

| Event | New status |
|-------|------------|
| connecting starts | `connecting` |
| connection established | `connected` |
| connection failed | `error` |
| unexpected interruption of the connection (retries begin) | `connecting` (and the telemetry is cleared, the serial number is kept) |
| next automatic attempt | `connecting` |
| automatic reconnection succeeded | `connected` |
| automatic attempts used up | `error` |
| disconnect caused by the user (forgetting the printer) | `disconnected` |

### 7.3 Diagnostic log

Written by `DiagnosticLog` (`lib/diagnostic_log.dart`) from the calls in `MqttService`. Every entry is one line: the local time with milliseconds, a kind and the text, for example `2026-11-26 14:02:11.890 CONN connected in 686ms: return code connectionAccepted`. Line breaks inside a text are written as `\n`.

| Kind | What is recorded |
|------|------------------|
| `APP` | at every start of the app: the app version and build, the operating system and its version, the Dart version and the locale |
| `CONN` | a connection requested (IP address, port, client ID); the opening of a connection (timeouts, keep alive); success with the time it took and the MQTT return code; failure with the time it took, the exception type and text (for a socket error also the OS error number and text, the address and the port), the connection state, the return code, the origin of the disconnection and the resulting category (`wrongAccessCode`, `unreachable`, `other`); an unexpected disconnection with its origin; every planned reconnect attempt and giving up; a disconnection requested by the app |
| `TLS` | the printer's certificate when it is accepted: subject (with the serial number), issuer and validity (shows that TCP and TLS got that far); the library checks the certificate twice per connection, the same line is written once (since 1.3.1) |
| `OUT` | `CONNECT` (client ID, user `bblp`, the password only as `****` with its length), `SUBSCRIBE` with the topic (`device/<serial number>/report`, or the wildcard with a note when the serial number is unknown), every `PUBLISH` of the data request with its topic and text, `PINGREQ` |
| `IN` | `SUBACK` (or its failure), every `PUBLISH` from the printer with the topic, the size and the full text, `PINGRESP` |

The access code is never written: it is registered as a secret when a connection is started, and every occurrence of it in any line is replaced by `****` before the line is kept or written. The IP address and the serial number of the printer are written. The internal logging of the MQTT library is not part of the log (it is printed only in a debug build, see [chapter 10](#10-non-functional-requirements-and-security)).

The status history (one line per change of `gcode_state`, `fail_reason`, `print_error`, `mc_print_error_code`, `err`, at most 60 lines) and the raw text of a recent report are kept only in memory and cleared when a connection is started or ended; **Copy status history** copies them (when nothing has been received yet, a notice says so).

## 8. Printer states

The state is shown as `state_<value in lower case>` from the localization dictionary and is coloured.

| `gcode_state` | Czech | English | Colour | The card shows the job (`hasJob`) |
|---------------|-------|---------|--------|-----------------------------------|
| `RUNNING` | Tiskne | Printing | green | yes |
| `PREPARE` | Příprava | Preparing | teal | yes |
| `PAUSE` | Pozastaveno | Paused | orange | yes |
| `FINISH` | Dokončeno | Finished | green | yes |
| `FAILED` | Chyba tisku | Failed | red | yes |
| `FAILED` with 50348044 in `print_error` or `fail_reason` | Zrušeno | Cancelled | blue-grey | yes |
| `IDLE` | Nečinná | Idle | grey | no |
| `UNKNOWN` | Neznámý | Unknown | grey | no |
| other | the key `state_<value>` is shown | – | grey | no |

`UNKNOWN` is not a value sent by the printer. It is the app's own value used until the printer has reported a state, and again after the received data has been cleared (for example after the automatic attempts are used up). A real `IDLE` reported by the printer is shown as "Idle".

The **Task** row and the progress bar with the percentage are shown only when `hasJob` is true, that is in the states `RUNNING`, `PREPARE`, `PAUSE`, `FAILED` and `FINISH`: the card shows the job that is being printed, is paused, has failed (the bar stays at the point where it stopped) or has finished (the bar is full). The remaining time is shown only in the states `RUNNING` and `PREPARE` (in `PREPARE` only when greater than 0), because it does not count down in the other states. In `IDLE`, `UNKNOWN` and other states no job is shown. A print cancelled by the user is reported by the X1E as `FAILED` (observed by the author). The status history recorded by the app on the X1E after a cancelled print (supplied by the author) shows this order: `gcode_state` = `FAILED` with `print_error` = 50348044 (hexadecimal `0x0300400C`, "The task was canceled" in the printer's error code list) and `fail_reason` still `"0"`; three seconds later `fail_reason` = `"50348044"`; three seconds after that `print_error` is 0 again while `fail_reason` keeps the number until the next print starts. When the state is `FAILED` and either field is 50348044 the app shows "Cancelled" (`state_cancelled`) instead of "Failed". Any other `FAILED` stays "Failed". Reading only one of the fields made the label appear for a few seconds only (`print_error`) or late (`fail_reason`); the app reads both. Tried by the author with build `1.2.7+18`: "Cancelled" appears right away after a print is cancelled from the X1E's front panel. The bar has the colour of the state (orange when paused, red when failed). How the X1E fills `mc_percent`, `subtask_name` and `mc_remaining_time` in the states `PAUSE`, `FAILED` and `FINISH` has not been verified; the app shows the last values it received.

## 9. Localization

- The texts are in the dictionaries `lib/l10n/cs.dart` and `lib/l10n/en.dart` (a map of key → text); the list of languages is in `lib/l10n/languages.dart`.
- For a language the dictionaries do not know, English is used. A missing key is shown as the key itself.
- To add a language you need a new dictionary, an entry in `AppLocalizations.values` and in `supportedLanguages`.

**Message texts**

| Key | Czech | English |
|-----|-------|---------|
| `error_ip_invalid` | Zadejte platnou IPv4 adresu, např. 192.168.1.50 | Enter a valid IPv4 address, e.g. 192.168.1.50 |
| `error_code_required` | Zadejte přístupový kód | Enter the access code |
| `mqtt_status_wrong_code` | Špatný přístupový kód | Wrong access code |
| `mqtt_status_unreachable` | Tiskárna není dosažitelná | Printer not reachable |
| `error_wrong_access_code` | Tiskárna odmítla přístupový kód. Zkontrolujte přístupový kód v nastavení. | The printer refused the access code. Check the access code in the settings. |
| `error_unreachable` | Tiskárna není dosažitelná. Zkontrolujte, že je zapnutá, že IP adresa je správná a že jste ve stejné síti jako tiskárna. | The printer is not reachable. Check that it is switched on, that the IP address is correct and that you are on the same network as the printer. |
| `error_connect_failed` | K tiskárně se nepodařilo připojit. Zkontrolujte IP adresu a přístupový kód a že jste ve stejné síti jako tiskárna. | Could not connect to the printer. Check the IP address and access code, and that you are on the same network as the printer. |
| `btn_retry` | Zkusit znovu | Try again |
| `disclaimer` | PrintGlance je nezávislá, neoficiální aplikace. Není oficiální aplikací Bambu Lab a není s touto firmou spojena, ani ji firma neschvaluje či nesponzoruje. | PrintGlance is an independent, unofficial app. It is not an official Bambu Lab application and is not affiliated with, endorsed by or sponsored by Bambu Lab. |
| `forget_confirm` | Odstranit z tohoto zařízení uloženou tiskárnu a její přístupový kód? | Remove the saved printer and its access code from this device? |

The dictionaries contain 50 keys, identical in both languages, and each of them is used in the code (the `state_*` keys are composed dynamically from `gcode_state`).

## 10. Non-functional requirements and security

- **Protection of the access code:** the code is stored in the platform's secure storage, not in plain text. On the screen it is hidden until the user taps the eye icon.
- **Logging:** the logging of the MQTT library is switched on only in a debug build. The diagnostic log of the app (section [7.3](#73-diagnostic-log)) is written to the app's own folder, never contains the access code, and leaves the phone only when the user shares it or saves a copy.
- **Verification of the printer's certificate:** the printer uses a self-signed certificate, so the app accepts **any certificate** (`onBadCertificate` always returns `true`). The connection is encrypted, but the identity of the printer is not verified. For a trusted home network this is a common solution; on an untrusted network there is a risk of eavesdropping or of a spoofed printer.
- **Network:** the app communicates only with the address entered by the user. It does not connect to any service on the internet and does not collect analytics data.
- **Response time:** the app requests new data every 10 s. The actual delay of the display also depends on the printer and has not been measured.
- **Background operation:** the app does not run a background service or notifications. The behaviour after the app goes to the background is governed by Android and has not been examined.

## 11. Known limitations

The list is based on the code and does not describe defects verified on a device.

1. **One printer.** The app saves and shows a single printer.
2. **IPv4 only.** Host names and IPv6 addresses do not pass validation.
3. **Unverified certificate** (see [chapter 10](#10-non-functional-requirements-and-security)).
4. **Unknown printer state.** For a `gcode_state` the dictionary does not know, the user sees a technical key instead of translated text.
5. **No last known values while unreachable.** As soon as the connection is lost the card shows "Unknown" and `-`, so the last known progress or temperature is not available while the printer is unreachable.
6. **An empty name does not clear the displayed name.** Saving an empty name clears the value in `shared_preferences`, but the name on the card stays until the next start. Only **Forget printer** clears it completely.
7. **Serial number before the first message.** Since 1.3.1 the serial number is read from the printer's TLS certificate, so the exact topics are used from the start. Only when the certificate does not carry it (not seen so far), the app subscribes with the wildcard `device/+/report`, which some models refuse by closing the connection, and sends the data request to the fallback topic `device/request` until the first message. That the certificate of the author's X1E carries the serial number has not been checked yet (the `TLS` line of the diagnostic log shows it).
8. **Default language.** Without a saved choice the language is English, not the system language.
9. **App window title.** The `MaterialApp` title is `PrintGlance Android`, the title in the heading and in the system is `PrintGlance`.
10. **Automatic tests.** The tests of the app are `test/connection_failure_test.dart` (the sorting of connection errors; 7 tests, run by the author with a passing result) and `test/html_entities_test.dart` (the decoding of HTML entities in the job name; 7 tests, run by the author together with the first file: all 14 passed) and `test/mock_printer_test.dart` (tests of the development tool `tool/mock_printer.dart`, not of the app; 16 tests, run by the author: all passed, 30 tests together with the others) and, since 1.3.0, `test/diagnostic_log_test.dart` (the diagnostic log: timestamps, masking of the access code, rotation, switching off, clearing, the description of a socket error, since 1.3.1 also reading the serial number from the certificate subject; 12 tests). Since 1.3.1 `test/mock_printer_test.dart` also tests the P1-like mode of the mock (`--p1`, 2 tests). Since 1.3.2 `test/licenses_test.dart` checks that the license screen gets the GPL-3.0 text of the app and the MIT notice of the original project (1 test). All 45 tests passed when Claude Code ran them on 4 December 2026. The app has no tests of the screens. The template counter test of the Flutter generator (`test/widget_test.dart`), which was unrelated to the app and failed, has been removed.
11. **No notifications.** The app does not notify about a finished or failed print.
12. **Connection errors are sorted coarsely.** A wrong access code and an unreachable printer are told apart (see FR-4). An unreachable printer is not split further (switched off, another network, another address look the same), and every other error is "Connection error". Without a response from the printer (a wrong address, another network) the network connection is given up on after 8 s (`connectionTimeout`, `mqtt_client` 10.12.0 or newer); before 1.2.12 it took about 21 s on Windows, the system's own TCP timeout. The time on Android was not measured.
13. **Connected without data.** When the connection is established but the printer sends no message, the app does not report it in any way and the card stays empty.
14. **Manual retry after the attempts are used up.** After a minute of failed attempts the app no longer reconnects by itself until the user presses **Try again** (or starts the app again).
15. **Delay of the state after switching on the printer (resolved in 1.2.2).** Before 1.2.2 the state appeared with a delay after the printer was switched on (the card showed "Unknown" first, then "Idle"), because it was only read from messages containing `mc_percent`, while temperatures were read from every message. Since 1.2.2 each field is read from whichever message carries it (section 7.1); the author confirmed on a Bambu Lab X1E that the state now appears together with the temperatures.
16. **A cancelled print is recognised only by one number.** The card shows "Cancelled" instead of "Failed" when the state is `FAILED` and `print_error` or `fail_reason` is 50348044 (see chapter 8). The number was seen only for a print cancelled from the X1E's front panel; other ways of stopping a print and real failures were not checked and are shown as "Failed". The card keeps showing the last state, for example "Cancelled", until the next print starts, because the printer stays in the state `FAILED` and `fail_reason` keeps its value; the author confirmed this behaviour. **Decision (10 October 2026): it stays as it is.** The card shows the last state the printer reports, and the author observed that the same holds for a finished print (the card keeps showing "Finished") and for a paused one ("Paused"), without a time limit, until the printer reports something else. A time limit would only be a guess, and a cancelled or paused print would then look like an idle printer. The app does not keep the time of the last message from the printer, so the card does not show how old the last state is. Tried by the author: after a cancelled print the card shows "Cancelled" right away.
17. **Some job names are not shown.** The card shows the name that the printer sends in `subtask_name`; for some jobs the printer sends it empty and the card shows no name (the author saw the same on the printer's own display). The author sent 16 test jobs one by one and wrote down whether the name appeared on the card and on the printer's display (the full table is in [12.1](#121-job-name-test)) (results reported on 15 October 2026, Bambu Lab X1E). Shown on both: `test.3mf`, `test-one.3mf`, `test_one.3mf`, `test.one.3mf`, `test@one.3mf`, `test&one.3mf`, `test+one.3mf`, `test%one.3mf`, `test,one;two.3mf`, `test=one.3mf` and `testěščřžýáíé.3mf`. Not shown on either: `test one.3mf` (a space), `test & one.3mf`, `test (1).3mf` and `test'one.3mf` (an apostrophe). For `test#one.3mf` the author noted that the printer does not see the job, so there is no name to show. The card and the display always agreed, so the app shows what the printer sends. The author's observation: the printer does not show names with a space (all three tested, 2, 8 and 9) or with `#` (the one tested, 11); the apostrophe (13) behaved the same. The cause is unknown: other names with spaces were shown (for example `Einschweißhilfe / Ring für Filament Vakuum Tüten` on the card, and `Vacuum+sealer+bags+and+sealing+aid.3mf`, whose `+` characters are part of the file name). Names that were not shown earlier: `suzuki@keychain & name.3mf`, `suzuki@keychain.3mf` and `suzuki keychain & name - kopie.3mf` (reported by the author; `suzuki@keychain.3mf` has no space, so the space alone does not explain it). Not found out whether the way the job is sent matters. The app cannot show a name that the printer does not send. On 15 October 2026 the author closed the investigation of the characters in job names (it brings nothing to the development of the app); no further tests are planned. When the printer sends an empty name, the card shows "no name" (`label_no_task_name`, "bez názvu" in Czech, grey) after the label **Task** (since 1.2.21; before, an empty value without an explanation).
18. **Release builds need R8 keep rules for `package:jni` (found on 17 October 2026, worked around since 1.2.22).** `flutter pub upgrade` raised `shared_preferences_android` from 2.4.28 to 2.5.0 (with `shared_preferences_foundation` 2.6.0, `vm_service` 15.4.0 and later `mqtt_client` 10.13.0). A debug build with these versions started normally on the author's phone, but a **release** build stayed on a black screen with the app logo: `main()` waits for `SharedPreferences.getInstance()`, which failed with `java.lang.NoSuchMethodError` for `SharedPreferencesApiRegistrar.getAll(String, List, Continuation)` (seen in the output of `flutter run --release`), so the app never drew its first screen. Cause: version 2.5.0 reaches Android through `package:jni`, which looks up some Kotlin classes by name, and R8 renames them in release builds; this is the problem described in [dart-lang/native#3732](https://github.com/dart-lang/native/issues/3732), which was still open on 17 October 2026. Workaround: `android/app/proguard-rules.pro` keeps the six classes proposed there and `android/app/build.gradle.kts` uses it for the release build. With it the author ran a release build on the phone with the upgraded packages (`flutter run --release`, build 48, the same code as 1.2.22) and reported that it runs and looks fine; the APK of build 1.2.22+49 was also installed over the earlier test build and the saved settings were kept; not tried: installing over the released 1.2.21 and a long run with `mqtt_client` 10.13.0. The rules can be removed when `package:jni` ships them itself; after any later dependency upgrade a **release** build must be run on a phone, not only a debug build.
19. **Building behind Norton Antivirus (found on 26 November 2026).** Norton scans encrypted connections and signs them with its own root certificate ("Norton Web/Mail Shield Root"). Windows trusts it, the Java of Android Studio that runs Gradle does not, so Gradle cannot download anything it does not have yet (`PKIX path building failed`). It showed up with 1.3.0, whose plugin `flutter_file_dialog` needs Android Gradle Plugin 8.7.3 and Kotlin Gradle Plugin 2.3.20. `systemProp.javax.net.ssl.trustStoreType=Windows-ROOT` does not work with Gradle ("Could not initialize SSL context"). What works: a trust store of the author's own, `C:/Users/<user>/.gradle/truststore.p12` (a copy of `jbr/lib/security/cacerts` of Android Studio plus the exported Norton root), set in the user's `~/.gradle/gradle.properties` with `systemProp.javax.net.ssl.trustStore`, `trustStorePassword=changeit` and `trustStoreType=PKCS12`. It is a setting of the computer, not of the repository. The copy has to be made again when Android Studio updates its certificates or Norton renews its root. The same build also warns that `flutter_file_dialog` applies the Kotlin Gradle Plugin itself and that future versions of Flutter will refuse such plugins; this matters for the next Flutter upgrade.

## 12. Verification status

- App version 1.1.0 was built and tried by the author on a **Bambu Lab X1E** printer with an Android phone. The app connected and works.
- The author's observation: an earlier version, after the printer disappeared (switched off, another network), reconnected without a limit and the status stayed "Connecting...". The changes in the CHANGELOG describe this fix.
- The changes in version 1.2.0 (limited reconnection, the **Try again** button, moving the serial number to the settings) were built and tried by the author on a **Bambu Lab X1E** printer with an Android phone. The individual scenarios are not described separately.
- Version 1.2.1 (the notice in the settings) was built by the author, who confirmed that the APK works. The code was written without the possibility of compiling or running it; the individual scenarios are not described separately.
- Version 1.2.2 (state "Unknown", "-" for temperatures, no settings form after a failed connection, empty `gcode_state`) was built by the author and tried on a **Bambu Lab X1E** printer with an Android phone: the settings form is no longer opened after a failed connection, and after the printer is switched on the card shows "Unknown" and then "Idle". The other changes were not tried separately. The change that reads the state, progress and task name independently (section 7.1) was added afterwards and was tried by the author on the same printer as well: the state appears together with the temperatures, and the progress ring and task name of a print are shown correctly.
- Version 1.2.3 (the label of the task name, "Úloha" / "Task") was built by the author, who confirmed that the translation is correct.
- Version 1.2.4 (settings and printer card on separate views, **Save** and **Forget printer** at the end of the settings, the settings hidden as soon as **Save** is pressed) was built by the author and tried on a **Bambu Lab X1E** printer with an Android phone; the author confirmed that it works. The individual scenarios are not described separately.
- Version 1.2.5 (a long job name wraps to two lines instead of pushing the circular indicator out of the card) was built by the author, and the app works. The wrapping of a long job name itself has not been tried on a printer.
- Version 1.2.6 (a linear progress bar at the bottom of the card instead of the progress ring) was built by the author, who confirmed that the card looks good. The individual scenarios, such as a very long job name, are not described separately.
- Version 1.2.7 (the job stays on the card when a print is paused, failed or finished; the installed app version in the settings; Save closing the settings) was built by the author and tried on a **Bambu Lab X1E** printer with an Android phone. Confirmed: a long job name wraps correctly, the paused state works, saving the settings works, and the app version is shown in the settings. After a print was cancelled the printer reported `FAILED` and the card showed "Failed". The finished state works: the job name stays on the card, the green bar is full with 100%, no remaining time is shown and the state is "Finished". The card after switching the printer on was not reported as tried. For the cancelled print the author tried builds 15, 16 and 17 and sent the status history recorded by build 17, which shows the order of `print_error` and `fail_reason` (chapter 8); with build 18, which reads both fields, the card showed "Cancelled" right away. The card keeps showing the last state, for example "Cancelled", until the next print starts (confirmed by the author); on 10 October 2026 the author decided to leave this as it is (see limitation 16).
- The new app icon (build `1.2.8+19`) was built by the author, who confirmed on an Android phone that the icon is fine. The launcher shapes and the themed icon of Android 13 and later were not described separately.
- Version 1.2.9 (a cleanup: the `windows/` folder and the `flutter_launcher_icons` dependency removed, two libraries updated to newer patch versions) was built by the author and tried on an Android phone: the settings showed `1.2.9 (20)` and nothing was broken. The individual functions were not described separately.
- The amber app icon (build `1.2.10+21`) was built by the author, who confirmed on an Android phone that the new icon is fine. The other functions did not change since 1.2.9.
- Version 1.2.11 (connection errors told apart): the errors were measured with the script `tool/probe_connection.dart` run by the author on Windows 11 against a **Bambu Lab X1E** (8 October 2026). Results: a wrong access code ends with `NoConnectionException` and the return code `notAuthorized` after about 3 s; a closed port ends with a `SocketException` (connection refused) after about 2 s; an address nobody uses, another network or an unroutable address ends with a `SocketException` (timeout) after about 21 s; an unknown host name ends with a `SocketException` at once; plain TCP on the TLS port ends with a `NoConnectionException` and no return code after about 15 s. A connection that was already established and then lost (Wi-Fi of the computer switched off, printer switched off) was reported by `onDisconnected` with the origin `unsolicited`: at once for the lost Wi-Fi, and about 20 s after the last message (the keep-alive period) for the printer switched off. The sorting in the app was written from these results. The author built the app and tried it on an Android phone: the messages "Printer not reachable" and "Wrong access code" and a normal connection work. That the app stops retrying after a connection loss when the code is refused was not tried separately; the Android error numbers and timeouts were not measured.
- Version 1.2.12 (the network connection time limit of 8 s, `mqtt_client` updated to 10.12.0): written from the library's source. The author ran `tool/probe_connection.dart` with the new library on Windows against the Bambu Lab X1E: an address nobody uses and an unroutable address now fail after about 8 s (before: about 21 s) with a `NoConnectionException` that says the connection timeout of 8000 ms has elapsed and carries no return code; the correct connection (about 1 s), the wrong access code (`notAuthorized`, about 3 s), a closed port (`SocketException`, about 2 s) and an unknown host name behave as before. The author built the app (build `1.2.12+23`) and tried it on an Android phone: the normal connection works, with a wrong IP address the message "Printer not reachable" appeared after about 8 s, and the wrong access code message works.
- Version 1.2.13 (the diagnostics button renamed to "Copy diagnostics", the template test removed) was built by the author, who confirmed on an Android phone that the renaming worked. The other functions did not change since 1.2.12.
- Version 1.2.14 (the **Licenses** button with the license screen) was built by the author and tried on an Android phone: the button is present, the notice of the original project is on the license screen, and the screen works and shows all the licenses. The printer functions did not change since 1.2.13.
- Version 1.2.15 (HTML entities in the job name decoded; the printer mock for development) was built by the author and tried on an Android phone against the printer mock with the scenario `special_names`; the author reported that everything works. After the release the author ran all the scenarios of the mock (`--all`) and reported that they went through without a problem (no details per scenario). The entity decoding was not tried with a real printer. The printer functions did not change since 1.2.14.
- Version 1.2.16 (the Save button as an outlined button like the others; the bottom padding of the settings for the system navigation bar) was built by the author and tried on an Android phone: a screenshot shows **Save** with the same outline as the other buttons, and the settings scroll far enough for **Forget printer** to be reached (the author reported that the scrolling works). The printer functions did not change since 1.2.15.
- Version 1.2.17 (the new layout of the settings: **Language** and **Theme** on top, the framed **Printer** group with **Save** as a filled button, **Copy diagnostics** and **Licenses** as text buttons side by side, **Forget printer** as a red filled button, **Save** green) was written by the assistant, who could not compile or run it. The author built it (build `1.2.17+30`) and sent screenshots from an Android phone, in English and in Czech, with the dark theme: they show the order described in [4.2](#42-settings-shown-instead-of-the-printer-card), the **Printer** frame with **Save** inside, the green **Save**, the red **Forget printer**, and **Copy diagnostics** and **Licenses** side by side on one row (in both languages). The author also looked at the settings with the light theme, reported that they are displayed correctly and sent screenshots of the whole English and Czech settings screen: the **Printer** frame, the green **Save**, the red **Forget printer**, the two text buttons and the notice at the end are all readable. The author also sent a screenshot of the confirmation dialog that opens from **Forget printer** (dark theme, build 30); its texts and buttons are as described. Not reported as tried: pressing **Save** and the buttons of that dialog with the new look, and a genuinely narrow screen. The author also sent an English dark-theme screenshot with the size set to the maximum the phone allows (the author could not say what width that corresponds to), which makes the screen effectively narrower: **Copy diagnostics** and **Licenses** wrapped into two rows, one under the other, and the **Printer** frame, the green **Save**, the red **Forget printer** and the start of the notice stayed fully readable and nothing was cut off. The printer functions did not change since 1.2.16.
- Version 1.2.18 (a cosmetic release: more space above the first field of the **Printer** frame, the unused `primarySwatch` removed from the themes) was written by the assistant, who could not compile or run it. The author tried the builds `1.2.17+31` and `1.2.17+32` (the same code, only the version number differs from 1.2.18+33, which was not installed separately) on an Android phone and sent screenshots in English and Czech, light and dark: the look is unchanged by the removal of `primarySwatch` (`+31`); the larger top padding of the frame had no visible effect (`+31`), the separate spacer above the first field did (`+32`: a clear gap below the **Printer** label). The settings with the text size set to the maximum the phone allows wrap **Copy diagnostics** and **Licenses** into two rows without cutting anything off, and the confirmation dialog of **Forget printer** was seen opening; the author reported that its **Cancel** button works as expected and that the confirming **Forget printer** button works (no further detail was reported). The author then removed the printer and added it again, and reported that **Save** works too (no further detail was reported). The printer functions did not change since 1.2.17.
- Version 1.2.19 (a cosmetic release: the **Forget printer** button is as wide as **Save**) was written by the assistant, who could not compile or run it. The author built and tried the build `1.2.18+34` on an Android phone (the same code; only the version number differs from 1.2.19+35) and sent a screenshot of the settings in English with the dark theme: the two buttons have the same width, their left and right edges line up. The author then installed the released build 1.2.19+35 and sent a screenshot of the settings (English, dark theme) that shows "1.2.19 (35)" and the same layout, with the two buttons of the same width. The printer functions did not change since 1.2.18.
- Version 1.2.20 (the card shows the remaining time as the main figure; `< 1 m` in the last minutes; the Czech unit of minutes is `m`) was written by the assistant, who could not compile or run it. The author built and tried the test builds 1.2.19+39 to 1.2.19+42 (the same code; only the version number differs from 1.2.20+43) on an Android phone with a Bambu Lab X1E and sent screenshots: the new layout during a print (`5 m`, `2 h 27 m`, `2 h 21 m`, a print from `13 m` down to `1 m`), the colon after the label, `< 1 m` at 92 % and at 97 %, and the finished state (100 %, no remaining time). The author reported that the layout is great. The released build 1.2.20+43 itself has not been tried. Not tried: a large system font, a very narrow screen, a very long time such as `12 h 30 m`, `PREPARE` with 0 minutes.
- Job names (a test of 16 file names; the author reported the results on 15 October 2026, Bambu Lab X1E): the author sent the jobs one by one and wrote down whether the name appeared on the card and on the printer's display; the results are in limitation 17. Both the card and the printer's display showed `test&one.3mf` with a plain `&` (reported by the author). The author then sent the diagnostics (**Copy diagnostics**) taken during that job: the printer sent `"subtask_name": "07-test&one.3mf"` with a plain `&`, not `&amp;`. So this case did not exercise the decoding of HTML entities, which has still not been confirmed with a real printer.
- Version 1.2.21 (the duplicated **Try again** button fixed; "no name" for an empty job name) was written by the assistant, who could not compile or run it. The duplicated button was in the card since 1.2.19+39 and in the released 1.2.20; the author found it on a phone screenshot of the card in the error state "Printer not reachable" (two buttons one under the other). The author installed the released build 1.2.21+45 on his phone; the author confirmed that the **Try again** button is shown only once in the error state; "no name" was seen on a phone screenshot on 16 October 2026 (a running print with an empty job name: "Úloha: bez názvu" in grey, under the state, above the remaining time).
- Version 1.2.22 (the simpler printer card: one header row, no "Task:" label, both temperatures on one row; the R8 keep rules for `package:jni`; upgraded packages) was written by the assistant, who could not compile or run it. The author built and tried the test builds 1.2.21+46 to 1.2.21+48 (the same code; only the version number differs from 1.2.22+49) on an Android phone with a Bambu Lab X1E, as debug builds and as release builds started with `flutter run --release`, and sent screenshots: the header "X1E – Unknown" with the red line "Printer not reachable" and **Try again**, the idle state ("Idle" and "Nečinná") with the temperatures, a running print with a long job name (header "X1E – Tiskne", remaining time `14 m`, the bar with 0 %, `229°C / 260°C` and `99°C / 100°C` on one row) and the finished state (header "X1E – Dokončeno", full green bar, 100 %, no remaining time, temperatures without targets). On the first screenshots of the idle state the bed was under the nozzle; this was fixed in 1.2.21+47 and the single row was then seen. The release build with the upgraded packages starts and shows the card (limitation 18). The author also copied `app-release.apk` of build 1.2.22+49 to his phone and installed it over the earlier test build: the app starts, the settings show "1.2.22 (49)" and the saved printer details (IP address, name, access code) were kept. Not tried: a large system font, a narrow screen, a very long printer name, the paused and failed states and an empty job name with the new layout, installing over the released 1.2.21, a long run with `mqtt_client` 10.13.0.
- Version 1.2.23 (two rows less on the printer card: the remaining time followed by the label "do konce" / "left" on the same line, the percentage to the right of the progress bar) was written by the assistant, who could not compile or run it. The author ran the test build 1.2.22+50 (the same code; only the version number differs from 1.2.23+51) on an Android phone with a Bambu Lab X1E and sent screenshots of a running print in Czech ("18 m do konce", the bar with `0%` to its right, `75°C / 75°C` and `30°C / 100°C` on one row) and in English ("18 m left"). The released build 1.2.23+51 itself has not been tried. Not tried: a large system font, a narrow screen (where the label should wrap under the time), a long time such as `12 h 30 m`, `< 1 m` and `PREPARE` with the new label, the paused, failed and finished states with the percentage next to the bar.
- Version 1.2.24 (the Czech label after the remaining time is the one word "zbývá" instead of "do konce") was written by the assistant, who could not compile or run it. It changes only the value of the translation key `label_remaining_time` in Czech. The author decided that such a small change does not need to be tried on a phone before the release. Neither the test build 1.2.23+52 nor the released build 1.2.24+53 has been tried; the layout around the label was seen with "do konce" in 1.2.23.
- Version 1.3.0 (the diagnostics page with the communication log written to a file, rotation, sharing and saving a copy; **Copy diagnostics** replaced by **Diagnostics**) was written with Claude Code, which on the author's computer ran `flutter analyze` (no issues) and `flutter test` (39 tests passed), and built the release APK with `flutter build apk --release` (after the Gradle trust store of limitation 19 was set up). The author installed this release build on an Android phone with a Bambu Lab X1E, went through the test list (the app starts and connects as before, the log shows the `APP`, `CONN`, `TLS` lines, `OUT CONNECT` with the password as `****` and the incoming reports, a failed connection is logged as `connect failed`, **Share**, **Save a copy**, **Clear log** and **Copy status history**) and reported on 26 November 2026 that it works, without further detail. Not tried: the rotation of the file at 1 MB on the phone (covered only by the automatic test), switching the writing off, and the log of a tester's failed connection, for which the page was made.
- Version 1.3.1 (the serial number from the printer's TLS certificate, the exact topic `device/<serial number>/report` instead of the wildcard; the duplicate `TLS` line of the log removed) was written with Claude Code after the diagnostic log of a tester's printer, which closed the connection after the wildcard subscription. Claude Code ran `flutter analyze` (no issues) and `flutter test` (44 tests passed: 3 new for reading the serial number, 2 for the P1-like mode of the printer mock) on the author's computer and built the release APK. In a one-off check (not kept as a test) the `MqttService` of the app connected over TLS to the mock in P1-like mode: with a certificate whose common name is the serial number it subscribed to the exact topic and received data; with the common name `mock-printer` it fell back to the wildcard and was disconnected right after `SUBSCRIBE`, as in the tester's log. Not tried yet: the connection to the author's X1E and to the tester's printer. Released as `v1.3.1` on 4 December 2026 at the author's request without that test, so that the tester can try it.
- The individual functions (forgetting the printer, switching the theme, the behaviour of validation, migration of the old code) were not verified separately and systematically.
- Other printer models have not been tried.
- The changes since version 1.0.4 were made with the help of Claude Code, without the possibility of compiling or running the code. The overview of changes is in the [README](../README.md).

### 12.1 Job-name test

The author sent 16 jobs one by one and wrote down whether the name appeared on the card of the app and on the printer's display (Bambu Lab X1E; results reported on 15 October 2026; the notes are the author's). The summary and the unexplained cases are in [limitation 17](#11-known-limitations).

| # | File name | What it tests | Card of the app | Printer display |
|---|-----------|---------------|-----------------|-----------------|
| 1 | `test.3mf` | basis, no special characters | shown | shown |
| 2 | `test one.3mf` | space | not shown | not shown |
| 3 | `test-one.3mf` | hyphen | shown | shown |
| 4 | `test_one.3mf` | underscore | shown | shown |
| 5 | `test.one.3mf` | another dot | shown | shown |
| 6 | `test@one.3mf` | `@` | shown | shown |
| 7 | `test&one.3mf` | `&` without spaces | shown with a plain `&` (the diagnostics show `"subtask_name": "07-test&one.3mf"`, that is with the prefix `07-`) | shown |
| 8 | `test & one.3mf` | `&` with spaces | not shown | not shown |
| 9 | `test (1).3mf` | brackets, a number and a space | not shown | not shown |
| 10 | `test+one.3mf` | plus | shown | shown |
| 11 | `test#one.3mf` | hash | the author's note: the printer does not see the job | the author's note: there is no way to show it |
| 12 | `test%one.3mf` | percent | shown | shown |
| 13 | `test'one.3mf` | apostrophe | not shown | not shown |
| 14 | `test,one;two.3mf` | comma and semicolon | shown | shown |
| 15 | `test=one.3mf` | equals sign | shown | shown |
| 16 | `testěščřžýáíé.3mf` | Czech characters | shown | shown |

## 13. Source code structure

| File | Content |
|------|---------|
| `lib/main.dart` | app start, theme and language, the `HomeScreen` screen (form, saving, validation, forgetting the printer), the `AppLocalizations` class |
| `lib/mqtt_service.dart` | the `MqttService` class (connecting, retries after a connection loss, subscription, data requests, message processing, the entries of the diagnostic log), `TelemetryData`, the `MqttConnectionStateStatus` enum |
| `lib/diagnostic_log.dart` | the `DiagnosticLog` class: the communication log in memory and in a file, rotation, masking of the access code (since 1.3.0) |
| `lib/diagnostics_screen.dart` | the `DiagnosticsScreen` page: the log, the switch, sharing, saving a copy, clearing, copying the status history (since 1.3.0) |
| `lib/printer_card.dart` | the `PrinterCard` widget with the printer card |
| `lib/third_party_licenses.dart` | registers the license of the app (GPL-3.0, read from the bundled `LICENSE` asset) and the notice of the original project (talic/PrintGlance, MIT) with Flutter's license registry, so they appear on the license screen; the copyright line of the license screen (`appLegalese`) |
| `LICENSE` | the license of the app: GNU General Public License v3.0, the unchanged text from gnu.org (since 1.3.2) |
| `lib/l10n/cs.dart`, `lib/l10n/en.dart` | text dictionaries |
| `lib/l10n/languages.dart` | the list of supported languages |
| `assets/icon/` | the app icon: SVG sources, 1024 px renders and a description (`assets/icon/README.md`); the Android icon resources generated from it are in `android/app/src/main/res/` |
| `tool/probe_connection.dart` | development script, not part of the app: tries connection edge cases against the printer and prints the exact exceptions and return codes (`dart run tool/probe_connection.dart <ip> <access-code> [--watch]`) |
| `tool/mock_printer.dart`, `tool/mock_printer/` | development tool, not part of the app: a printer mock (an MQTT broker with TLS on port 8883 that plays scenarios from JSON files: reports of a print, a cancelled print, a lost connection and so on), see `tool/mock_printer/README.md`; its scenarios are in `tool/mock_printer/scenarios/` |
| `tool/list_licenses.dart` | development script, not part of the app: lists every package the project uses with its license (MIT, BSD, Apache, ...) read from the package's own LICENSE file in the local pub cache (`dart run tool/list_licenses.dart`) |
| `THIRD_PARTY_NOTICES.md` | the copyright and permission notice (MIT License) of the original project talic/PrintGlance, copied unchanged from its `LICENSE` file, and a summary of the licenses of the packages |
| `CHANGELOG.md` | overview of changes by version |
| `release-notes/` | texts of the GitHub releases, one file per version (e.g. `v1.2.1.md`); used with `gh release create --notes-file` |
| `android/` | Android build configuration, manifest, signing (`key.properties` is not committed to the repository) |
