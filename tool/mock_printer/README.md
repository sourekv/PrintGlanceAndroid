# Printer mock

A development tool, not part of the app. `tool/mock_printer.dart` pretends to
be a Bambu Lab printer on your network, so that the app can be tried in
situations that are hard to produce with a real printer: a cancelled print, a
paused print, odd job names, a lost connection, a printer that is switched off,
a printer that sends nothing.

It listens on port 8883 with TLS like the printer does, accepts the user `bblp`
with an access code, answers the app's data request and plays a **scenario**.

**Status:** the tests in `test/mock_printer_test.dart` start the mock and
connect to it with the real `mqtt_client` library; the author ran them and they
passed (30 tests with the others). The author also tried it with the app on a phone (scenario `special_names`) and
reports that it works. He then ran all the scenarios with `--all` and reports that
they went through without a problem (no details per scenario).
Nothing here has been compared with a real printer except what is said below.

## Quick start

1. Create a throw-away certificate (once). The app accepts any certificate, so
   it can be a self-signed one. Open "Git Bash" in the project folder (in the
   Explorer: right click in the folder, "Open Git Bash here") and run:

   ```
   mkdir -p tool/mock_printer/certs
   MSYS_NO_PATHCONV=1 openssl req -x509 -newkey rsa:2048 -nodes -days 3650 \
     -subj "/CN=MOCK0000000001" \
     -keyout tool/mock_printer/certs/key.pem -out tool/mock_printer/certs/cert.pem
   ```

   `MSYS_NO_PATHCONV=1` is needed in Git Bash only: without it Git Bash turns
   `/CN=MOCK0000000001` into a Windows path and `openssl` fails. The common name
   (`CN`) is the serial number of the scenarios: since 1.3.1 the app reads the
   serial number from the certificate, as from a real printer, and subscribes to
   `device/<serial>/report`. A certificate made earlier with `/CN=mock-printer`
   still works, but the app then falls back to the wildcard `device/+/report`,
   which `--p1` refuses (useful to see the behaviour of 1.3.0). The result must be
   two files, `cert.pem` and `key.pem`, in `tool/mock_printer/certs/`; any other
   certificate and key in PEM format can be used with `--cert` and `--key`. The
   folder is ignored by git.

2. Start the mock from the project root:

   ```
   dart run tool/mock_printer.dart --list
   dart run tool/mock_printer.dart --scenario print_and_finish
   dart run tool/mock_printer.dart --all
   ```

   It prints the IP addresses of the computer. If Windows asks whether Dart may
   accept connections from the network, allow it on private networks (or open
   port 8883 in the firewall).

3. In the app enter the IP address of the computer, any printer name and the
   access code the mock prints (default `12345678`). The phone and the computer
   must be on the same network. The scenario starts when the app has connected.

Stop with `quit` or Ctrl+C. While the mock runs you can type commands: `help`,
`clients`, `state`, `drop` (drop all connections), `offline <seconds>`,
`report {"gcode_state":"PAUSE"}`, `quit`.

## Options

| Option | Meaning |
|--------|---------|
| `--scenario <name or file>` | scenario to play; default `print_and_finish` |
| `--all` | play all the scenarios one after another (same as `--scenario all`), see below |
| `--pause <seconds>` | with `--all`: the pause after each scenario, to look at the result; default 15 |
| `--list` | list the scenarios |
| `--code <code>` | the access code the mock accepts (default: the scenario's, else `12345678`). To try a wrong code, type another one in the app. |
| `--port <number>` | port, default 8883 (the app always uses 8883) |
| `--plain` | no TLS; the app always uses TLS, so this is only for other clients |
| `--cert <file>` `--key <file>` | another certificate and key (PEM) |
| `--start-now` | start the scenario at once, not when the first client has subscribed |
| `--p1` | behave like a P1-series printer: a subscription to anything other than `device/<serial>/report` (for example the wildcard `device/+/report`) closes the connection without a SUBACK, and requests to other topics than `device/<serial>/request` are ignored. Modelled on the diagnostic log of a tester's P1-series printer (27 November 2026); the other differences of that series (fewer parallel connections, reports with changes only) are not imitated. |

## Scenarios

Files in `tool/mock_printer/scenarios/`, or any path given to `--scenario`.

| Scenario | What it shows |
|----------|---------------|
| `print_and_finish` | idle, preparing, 60 s of printing with a rising bar, finished |
| `cancelled_print` | a print cancelled from the printer: `FAILED`, then 50348044 in `print_error`, 3 s later in `fail_reason`, 3 s later `print_error` is 0 (the order seen on the X1E) |
| `pause_and_resume` | running, paused for 15 s, running, finished |
| `special_names` | job names with HTML entities (`&amp;` and others), a name without entities, a very long name; repeats |
| `connection_loss` | all connections dropped after 15 s (a Wi-Fi blip): the app should reconnect by itself |
| `printer_off` | the mock refuses connections for 100 s: the app retries for about a minute, then gives up |
| `power_on` | a printer that has just been switched on: an empty `gcode_state`, then `IDLE` |
| `silent_printer` | connects and subscribes, but never sends anything and ignores the data request |
| `partial_reports` | a printer that does not answer the data request and sends only parts of the state |

### Playing all the scenarios

`--all` plays the scenarios one after another, in the order of the table above
(the ones you add follow, by name), and prints a heading for each. A scenario
that loops is played once. After each scenario the mock waits for `--pause`
seconds, so that you can look at the card. Before the next scenario the mock
drops the connection: the app clears its data and reconnects by itself within a
few seconds, and the next scenario starts when it has. In this way every
scenario starts with a clean card, as for a new printer. The whole run takes
about nine minutes, most of it `printer_off` (the mock refuses connections for
100 s: the app gives up after about a minute, and when the mock is back you
press **Try again** if you want to see it reconnect). If the app does not come
back, the mock says so every 30 s and waits.

### File format

```json
{
  "description": "One line that --list shows.",
  "serial": "MOCK0000000001",
  "accessCode": "12345678",
  "answersPushall": true,
  "loop": false,
  "initial": { "gcode_state": "IDLE", "mc_percent": 0 },
  "steps": [
    { "wait": 3 },
    { "report": { "gcode_state": "RUNNING", "subtask_name": "Benchy" } },
    { "ramp": { "seconds": 60, "every": 2, "percent": [0, 100], "remaining": [20, 0],
                "fields": { "gcode_state": "RUNNING" } } },
    { "log": "text for the console" },
    { "drop": true },
    { "offline": 30 },
    { "raw": { "print": { "gcode_state": "PAUSE" }, "other": 1 } },
    { "raw_file": "capture.json" }
  ]
}
```

- `serial`: the reports are published to `device/<serial>/report`; the app
  learns the serial number from that topic and, since 1.3.1, from the common
  name of the certificate (see Quick start).
- `initial`: the fields of the `print` object before the first step. The mock
  keeps the state (the initial fields plus everything reported later) and sends
  it whenever the app sends its data request (`pushall`), like the X1E does.
- `answersPushall`: `false` for a printer that does not answer the data request.
- `loop`: play the steps again after the last one (needs a `wait`, `ramp` or
  `offline` step).
- Every step has exactly one action. A key that starts with `_` is a comment.

| Action | Meaning |
|--------|---------|
| `wait` | pause, in seconds |
| `report` | send a report with these fields of the `print` object (partial reports are fine) |
| `ramp` | send reports every `every` seconds (default 2) for `seconds`; `percent` and `remaining` go from the first to the second number (`mc_percent`, `mc_remaining_time`); `fields` are sent in every report |
| `raw` | send this whole message as it is (an object, or text) |
| `raw_file` | send the message in a file, path relative to the scenario (see below) |
| `drop` | close all connections without a word, like a lost Wi-Fi |
| `offline` | stop listening for this many seconds: connections are refused (the app sees "Printer not reachable"). A real printer that is switched off does not refuse, it does not answer, so the app waits for its 8 s time limit; the mock cannot reproduce that. |
| `log` | print a line |

### Simulating another printer

The mock does not know printer models. It sends what the scenario says, so any
printer can be simulated once its messages are known.

- **From a capture.** In the app: settings, **Copy diagnostics**, paste the text
  into a file next to the scenario (for example `capture_p1s.json`). The file may
  be the whole text of the diagnostics: the mock takes the JSON after
  `Last report:`. Then:

  ```json
  { "serial": "MOCKP1S0001", "initial": {}, "steps": [ { "raw_file": "capture_p1s.json" } ] }
  ```

  The report contains the serial number of the printer; do not publish captures.
- **Behaviour.** `answersPushall: false` and partial `report` steps imitate a
  printer that sends deltas only (`partial_reports`); `silent_printer` imitates
  one that sends nothing; `power_on` one that has just started.

## What the mock does and does not do

- It checks the user name `bblp` and the access code. A wrong one gets the answer
  "not authorized" (return code 5), as the printer does (measured on the X1E).
- It accepts MQTT 3.1 and 3.1.1 (the app's library uses 3.1), answers
  subscriptions and pings, closes a connection that is silent for 1.5 times its
  keep-alive time, and replaces a connection with the same client id.
- It delivers everything with QoS 0, keeps no sessions and routes no messages
  between clients.
- By default it accepts any subscription, also the wildcard `device/+/report`,
  like the X1E. With `--p1` it closes the connection after any other
  subscription than `device/<serial>/report`, like the tester's P1-series
  printer did.
- The reports carry only the fields a scenario puts in them. The real reports of
  the X1E are much bigger; the app reads only a few fields (see the functional
  specification, chapter 7).
