# PrintGlance Android & Windows

A lightweight, modern application built with Flutter to monitor the live printing status of Bambu Lab 3D printers. The app communicates securely over the local network via an encrypted MQTT protocol (port 8883), permanently remembers your login credentials, and automatically hides the configuration forms upon a successful connection for a clean user interface.

## Features
- **Live Status Monitoring:** Real-time data including printer model name, active printing state, and percentage done.
- **Persistent Memory:** Automatically saves the printer's IP address and Access Code using `shared_preferences` so you never have to re-type them.
- **Full Localization:** Native support for both English and Czech, neatly separated into localized dictionaries (`lib/l10n/`).
- **Visual Progress Bar:** A smooth, graphical progress indicator that fills up dynamically as your print job progresses.
- **Cross-Platform:** Crafted to run seamlessly as a native Windows desktop app or inside your Android device.

---

## Original Origin & Credits

This project is a port and rewrite of the original **PrintGlance** macOS script, which was originally developed in Python. The core logic of securing local MQTT handshakes with Bambu Lab hardware has been ported into the Flutter framework to allow it to run as a mobile companion application.

**Credits to the original creator:**
- Original Repository: [talic/PrintGlance](https://github.com/talic/PrintGlance)

---

## How to Run

To run the optimized production release version on Windows, use the following terminal command:
```powershell
flutter run -d windows --release
```

## Acknowledgements
This project is developed with the assistance of **Gemini AI**, which helps with architecture design, code refactoring, and localization implementation.

## Credits & Attributions

* 3D printer icon created by [Magnific - Flaticon](https://www.flaticon.com/free-icons/3d-printer)
