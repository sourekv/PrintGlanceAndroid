# Changelog

All notable changes to PrintGlance Android. The latest changes are at the top.
Commit hashes refer to the history on `main`.

## Unreleased

### Changed
- **Failed connection no longer opens the settings.** When the first connection
  fails (for example the printer is switched off at start), the app shows the
  message and the "Connection error" card with "Try again" but does not open the
  settings form any more. After "Save and connect" the form is open anyway.
- **Unknown printer state.** Before the printer has reported a state, and after
  the data has been cleared, the card shows "Unknown" instead of "Idle". The
  initial state is `UNKNOWN`; a message without a usable `gcode_state` now keeps
  the previous state instead of switching to `IDLE`. An empty `gcode_state`, which
  the author's printer sends right after being switched on, is treated the same
  way; before, the card showed the raw text `state_` for a moment. New translation key
  `state_unknown` (cs/en); the dictionaries have 38 keys.
- **No fake temperatures.** While no data has been received (before the first
  message, and after the data was cleared) the card shows "-" for the nozzle
  and bed temperature instead of "0°C".

### Documentation
- The texts of the GitHub releases are kept in `release-notes/`, one file per
  version; README and the specification mention it.
- The functional specification is now in English (`7cfcdf4`) and replaces the
  Czech version, which remains in the git history (last at `4a7e557`). From now
  on the documentation is written in English only.

## 1.2.1

Release `v1.2.1` (build `1.2.1+8`), 5 October 2026. The assistant could not
compile or run the code; the author built the APK and reported that it works.

### Added
- **Disclaimer in the app** (`811d821`): the settings now end with a notice that
  PrintGlance is an independent, unofficial app, not affiliated with, endorsed
  by or sponsored by Bambu Lab. New translation key `disclaimer` (cs/en); the
  dictionaries have 37 keys.

### Documentation
- Added the same disclaimer to the README and the specification (`859eb69`).

## 1.2.0

Release `v1.2.0` (build `1.2.0+7`), 5 October 2026. The assistant could not
compile or run the code; the author built it and tested it on a Bambu Lab X1E
with an Android phone.

### Changed
- **Reconnect is now limited** (`c74444e`). After an established connection
  drops (printer switched off, Wi-Fi lost, phone asleep) the app retries 5
  times with pauses of 2, 4, 8, 16 and 30 s, instead of trying forever with
  the status stuck on "Connecting...". When the attempts are used up the status
  becomes "Connection error" and the stale data is cleared from the card.
  The library's own `autoReconnect` was replaced by this, because it has no
  usable limit.
- **Serial number moved** (`c74444e`) from the printer card to the settings,
  where it is read-only, selectable text shown once the printer has reported it.

### Added
- **"Try again" button** on the printer card while the status is a connection
  error (`c74444e`). New translation key `btn_retry` (cs/en).

### Removed
- The 12 unused translation keys (`eee1088`) are no longer in the build; the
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
  saved by an older version is migrated once (`c1bf51e`).
- MQTT service hardening: logging only in debug builds, unique client ID per
  app instance, type-checked parsing, every message of a batch processed,
  clean-up of the old client on reconnect and dispose (`eec80f8`).
- The Android release build declares the `INTERNET` permission (`5a120c4`).

### Added
- Library auto-reconnect and a localized message when the first connection
  fails (`5d52840`).
- Data request sent to `device/<serial>/request`, with `device/request` as a
  fallback until the serial is known (`cdd61ba`).
- IPv4 address and access code validation with messages under the fields
  (`7817e42`).
- "Forget printer" button with confirmation (`91dc8c9`).
- Theme selector: system / light / dark; the default follows the system
  (`0cf4f37`).

### Removed
- Unused dependency `cupertino_icons` and 12 unused translation keys
  (`eee1088`; the keys are still present in the 1.1.0 build).

### Documentation
- Functional specification in `docs/functional-specification.md`; README
  section "Code Review with Claude Code".
