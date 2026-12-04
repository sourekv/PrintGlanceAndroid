import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:print_glance_android/printer_card.dart';
import 'diagnostic_log.dart';
import 'diagnostics_screen.dart';
import 'mqtt_service.dart';
import 'third_party_licenses.dart';
import 'l10n/cs.dart';
import 'l10n/en.dart';
import 'l10n/languages.dart';

/// The log of the communication with the printer (see the diagnostics page).
final DiagnosticLog diagnosticLog = DiagnosticLog();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  registerThirdPartyLicenses();

  final prefs = await SharedPreferences.getInstance();
  _HomeScreenState.currentOverrideLang = prefs.getString('app_language');
  _HomeScreenState.currentThemeMode = prefs.getString('app_theme');

  await _openDiagnosticLog(prefs);

  runApp(const PrintGlanceApp());
}

/// Opens the log file in the app's own folder on the shared storage
/// (`Android/data/<app>/files`, reachable over a USB cable) or, when that is not
/// available, in the app's private folder, and writes a header line.
Future<void> _openDiagnosticLog(SharedPreferences prefs) async {
  try {
    final Directory dir =
        await getExternalStorageDirectory() ?? await getApplicationSupportDirectory();
    await diagnosticLog.open(dir,
        enabled: prefs.getBool(diagLogEnabledKey) ?? true);
  } catch (_) {
    // Without a folder the log works in memory only.
  }
  String version = '?';
  try {
    final info = await PackageInfo.fromPlatform();
    version = '${info.version} (${info.buildNumber})';
  } catch (_) {}
  diagnosticLog.add('APP', 'PrintGlance $version started; '
      '${Platform.operatingSystem} "${Platform.operatingSystemVersion}", '
      'Dart ${Platform.version.split(' ').first}, locale ${Platform.localeName}');
}

class PrintGlanceApp extends StatefulWidget {
  const PrintGlanceApp({super.key});

  @override
  State<PrintGlanceApp> createState() => _PrintGlanceAppState();
}

class _PrintGlanceAppState extends State<PrintGlanceApp> {
  void rebuildApp() {
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PrintGlance Android',
      theme: ThemeData(
        brightness: Brightness.light,
        useMaterial3: true,
      ),
      darkTheme: ThemeData(
        brightness: Brightness.dark,
        useMaterial3: true,
      ),
      themeMode: _HomeScreenState.themeModeFromName(_HomeScreenState.currentThemeMode),
      locale: _HomeScreenState.currentOverrideLang != null 
          ? Locale(_HomeScreenState.currentOverrideLang!, '') 
          : const Locale('en', ''),
      supportedLocales: supportedLanguages.map((lang) => Locale(lang.code, '')).toList(),
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: HomeScreen(onLanguageChanged: rebuildApp),
    );
  }
}

class HomeScreen extends StatefulWidget {
  final VoidCallback onLanguageChanged;
  const HomeScreen({super.key, required this.onLanguageChanged});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _ipController = TextEditingController();
  final _codeController = TextEditingController();
  final _nameController = TextEditingController();
  
  final MqttService _mqttService = MqttService(log: diagnosticLog);
  TelemetryData _telemetry = TelemetryData();

  String? _printerName;
  String? _appVersion; // e.g. "1.2.6 (13)", read from the installed app
  bool _showSettings = true; 
  bool _obscureCode = true;
  String? _ipErrorKey;   // localization key of the IP field error, if any
  String? _codeErrorKey; // localization key of the access code field error, if any
  MqttConnectionStateStatus _mqttStatus = MqttConnectionStateStatus.disconnected;
  ConnectionFailure _connectionFailure = ConnectionFailure.none;

  static String? currentOverrideLang;

  // Saved theme choice: 'system', 'light' or 'dark'. Without a saved choice
  // the app follows the system theme.
  static String? currentThemeMode;

  static ThemeMode themeModeFromName(String? name) {
    switch (name) {
      case 'system':
        return ThemeMode.system;
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }

  // The printer access code is a credential, so it is kept in the platform's
  // secure storage (the Android Keystore) and not in
  // plain shared_preferences.
  static const _secureStorage = FlutterSecureStorage();
  static const _accessCodeKey = 'bambu_code';

  StreamSubscription? _statusSubscription;
  StreamSubscription? _telemetrySubscription;

  @override
  void initState() {
    super.initState();
    
    _statusSubscription = _mqttService.statusStream.listen((status) {
      setState(() {
        _mqttStatus = status;
        _connectionFailure = _mqttService.lastFailure;
      });
    });

    _telemetrySubscription = _mqttService.telemetryStream.listen((telemetry) {
      setState(() {
        _telemetry = telemetry;
      });
    });

    _loadAppVersion();
    _loadSavedData();
  }

  @override
  void dispose() {
    _statusSubscription?.cancel();
    _telemetrySubscription?.cancel();
    _mqttService.dispose();
    _ipController.dispose();
    _codeController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  /// Opens the diagnostics page (the communication log with the printer).
  void _openDiagnostics() {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => DiagnosticsScreen(
        log: diagnosticLog,
        mqttService: _mqttService,
      ),
    ));
  }

  /// Reads the version of the installed app (version name and build number
  /// from the APK), so the version shown is always the one on the phone.
  Future<void> _loadAppVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (!mounted) return;
      setState(() {
        _appVersion = '${info.version} (${info.buildNumber})';
      });
    } catch (_) {
      // The version is informational only; without it the field is left out.
    }
  }

  /// Reads the access code from secure storage. A code saved by an older
  /// version of the app (plain shared_preferences) is moved there once and
  /// removed from shared_preferences.
  Future<String> _loadAccessCode(SharedPreferences prefs) async {
    try {
      final stored = await _secureStorage.read(key: _accessCodeKey);
      if (stored != null && stored.isNotEmpty) return stored;

      final legacy = prefs.getString(_accessCodeKey);
      if (legacy != null && legacy.isNotEmpty) {
        await _secureStorage.write(key: _accessCodeKey, value: legacy);
        await prefs.remove(_accessCodeKey);
        return legacy;
      }
    } catch (_) {
      // Secure storage can be unreadable (e.g. keystore reset after a restore);
      // the user simply has to enter the access code again.
    }
    return '';
  }

  Future<void> _loadSavedData() async {
    final prefs = await SharedPreferences.getInstance();
    final accessCode = await _loadAccessCode(prefs);
    if (!mounted) return;

    setState(() {
      _ipController.text = prefs.getString('bambu_ip') ?? '';
      _codeController.text = accessCode;

      final savedName = prefs.getString('bambu_name') ?? '';
      _nameController.text = savedName;
      if (savedName.isNotEmpty) {
        _printerName = savedName;
      }

      currentOverrideLang = prefs.getString('app_language');

      if (_ipController.text.isNotEmpty) {
        _showSettings = false;
      }
    });

    if (_ipController.text.isNotEmpty) {
      _connectToBambu();
    }
  }

  Future<void> _saveData(String ip, String code) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('bambu_ip', ip);
    try {
      await _secureStorage.write(key: _accessCodeKey, value: code);
      await prefs.remove(_accessCodeKey); // drop any old plain-text copy
    } catch (_) {
      // Not being able to remember the code must not block connecting.
    }

    final typedName = _nameController.text.trim();
    await prefs.setString('bambu_name', typedName);
    
    setState(() {
      if (typedName.isNotEmpty) {
        _printerName = typedName;
      }
    });
  }

  static bool _isValidIpv4(String value) {
    final parts = value.split('.');
    if (parts.length != 4) return false;
    final digitsOnly = RegExp(r'^\d{1,3}$');
    return parts.every((part) {
      if (!digitsOnly.hasMatch(part)) return false;
      return int.parse(part) <= 255;
    });
  }

  Future<void> _forgetPrinter() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: Text(AppLocalizations.of(dialogContext, 'btn_forget')),
          content: Text(AppLocalizations.of(dialogContext, 'forget_confirm')),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(AppLocalizations.of(dialogContext, 'btn_cancel')),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(AppLocalizations.of(dialogContext, 'btn_forget')),
            ),
          ],
        );
      },
    );
    if (confirmed != true) return;

    _mqttService.disconnect();

    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('bambu_ip');
    await prefs.remove('bambu_name');
    await prefs.remove(_accessCodeKey); // legacy plain-text copy, if any
    try {
      await _secureStorage.delete(key: _accessCodeKey);
    } catch (_) {
      // Nothing more we can do; the code is no longer used by the app.
    }
    if (!mounted) return;

    setState(() {
      _ipController.clear();
      _codeController.clear();
      _nameController.clear();
      _printerName = null;
      _telemetry = TelemetryData();
      _ipErrorKey = null;
      _codeErrorKey = null;
      _showSettings = true;
    });
  }

  Future<void> _connectToBambu() async {
    final ip = _ipController.text.trim();
    final accessCode = _codeController.text.trim();

    final ipErrorKey = _isValidIpv4(ip) ? null : 'error_ip_invalid';
    final codeErrorKey = accessCode.isEmpty ? 'error_code_required' : null;
    if (ipErrorKey != null || codeErrorKey != null) {
      if (!mounted) return;
      setState(() {
        _ipErrorKey = ipErrorKey;
        _codeErrorKey = codeErrorKey;
        _showSettings = true; // let the user fix the values
      });
      return;
    }

    await _saveData(ip, accessCode);

    // The status card replaces the settings, so the result of connecting is
    // visible right after "Save".
    if (!mounted) return;
    setState(() {
      _ipErrorKey = null;
      _codeErrorKey = null;
      _showSettings = false;
    });

    _mqttService.connect(
      ip: ip,
      accessCode: accessCode,
      onError: () {
        // The settings are not opened here: with details that were saved
        // earlier the printer is usually just switched off. The card shows the
        // error and "Try again"; the settings can be opened with the gear.
        if (!mounted) return;
        final String messageKey;
        switch (_mqttService.lastFailure) {
          case ConnectionFailure.wrongAccessCode:
            messageKey = 'error_wrong_access_code';
          case ConnectionFailure.unreachable:
            messageKey = 'error_unreachable';
          case ConnectionFailure.none:
          case ConnectionFailure.other:
            messageKey = 'error_connect_failed';
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context, messageKey)),
          ),
        );
      },
    );
  }

  Future<void> _setThemeMode(ThemeMode mode) async {
    final name = mode.name; // 'system' | 'light' | 'dark'
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('app_theme', name);
    if (!mounted) return;
    setState(() {
      currentThemeMode = name;
    });
    widget.onLanguageChanged(); // rebuilds MaterialApp, which applies the theme
  }

  void _showLanguageDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: Text(AppLocalizations.of(context, 'settings_language')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: supportedLanguages.map((AppLanguage lang) {
              return ListTile(
                title: Text(lang.nativeName),
                onTap: () async {
                  Navigator.pop(dialogContext);
                  final prefs = await SharedPreferences.getInstance();
                  await prefs.setString('app_language', lang.code);
                  setState(() {
                    currentOverrideLang = lang.code;
                  });
                  widget.onLanguageChanged();
                },
              );
            }).toList(),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentLangCode = currentOverrideLang ?? Localizations.localeOf(context).languageCode;
    final currentLang = supportedLanguages.firstWhere(
      (lang) => lang.code == currentLangCode,
      orElse: () => supportedLanguages.first,
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(AppLocalizations.of(context, 'title')),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: () {
              setState(() {
                _showSettings = !_showSettings; 
              });
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        // The bottom padding includes the system navigation bar, so that the
        // last element can be scrolled above it (the app is drawn edge to edge
        // on newer Android versions).
        padding: EdgeInsets.fromLTRB(
            16.0, 16.0, 16.0, 16.0 + MediaQuery.paddingOf(context).bottom),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_showSettings) ...[
              InkWell(
                onTap: () => _showLanguageDialog(context),
                borderRadius: BorderRadius.circular(4.0),
                child: InputDecorator(
                  decoration: InputDecoration(
                    labelText: AppLocalizations.of(context, 'settings_language'),
                    border: const OutlineInputBorder(),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(currentLang.nativeName),
                      const Icon(Icons.arrow_drop_down),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),

              InputDecorator(
                decoration: InputDecoration(
                  labelText: AppLocalizations.of(context, 'settings_theme'),
                  border: const OutlineInputBorder(),
                ),
                child: SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<ThemeMode>(
                    showSelectedIcon: false,
                    segments: [
                      ButtonSegment(
                        value: ThemeMode.system,
                        label: Text(AppLocalizations.of(context, 'theme_system')),
                      ),
                      ButtonSegment(
                        value: ThemeMode.light,
                        label: Text(AppLocalizations.of(context, 'theme_light')),
                      ),
                      ButtonSegment(
                        value: ThemeMode.dark,
                        label: Text(AppLocalizations.of(context, 'theme_dark')),
                      ),
                    ],
                    selected: {themeModeFromName(currentThemeMode)},
                    onSelectionChanged: (selection) => _setThemeMode(selection.first),
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // The printer details and Save form one unit: they are framed together
              // (the same kind of frame as the one around Theme). Language and
              // Theme are outside it because they apply as soon as they are chosen.
              InputDecorator(
                decoration: InputDecoration(
                  labelText: AppLocalizations.of(context, 'label_printer_group'),
                  border: const OutlineInputBorder(),
                  contentPadding:
                      const EdgeInsets.fromLTRB(12.0, 20.0, 12.0, 16.0),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Space between the frame's label and the floating label of the
                    // first field (a larger top contentPadding had no visible effect).
                    const SizedBox(height: 10),
                    TextField(
                      controller: _nameController,
                      decoration: InputDecoration(
                        labelText: AppLocalizations.of(context, 'label_printer_name'),
                        hintText: 'X1E',
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 16),

                    TextField(
                      controller: _ipController,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) {
                        if (_ipErrorKey != null) setState(() => _ipErrorKey = null);
                      },
                      decoration: InputDecoration(
                        labelText: AppLocalizations.of(context, 'ip_label'),
                        hintText: AppLocalizations.of(context, 'ip_hint'),
                        errorText: _ipErrorKey == null
                            ? null
                            : AppLocalizations.of(context, _ipErrorKey!),
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 16),

                    TextField(
                      controller: _codeController,
                      obscureText: _obscureCode,
                      onChanged: (_) {
                        if (_codeErrorKey != null) setState(() => _codeErrorKey = null);
                      },
                      decoration: InputDecoration(
                        labelText: AppLocalizations.of(context, 'code_label'),
                        errorText: _codeErrorKey == null
                            ? null
                            : AppLocalizations.of(context, _codeErrorKey!),
                        border: const OutlineInputBorder(),
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscureCode ? Icons.visibility_off : Icons.visibility,
                          ),
                          onPressed: () {
                            setState(() {
                              _obscureCode = !_obscureCode;
                            });
                          },
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Informational only: the serial number is learned from the
                    // printer's messages, so it is shown once the printer has
                    // answered.
                    if (_telemetry.serialNumber != null) ...[
                      InputDecorator(
                        decoration: InputDecoration(
                          labelText:
                              AppLocalizations.of(context, 'label_serial_number'),
                          border: const OutlineInputBorder(),
                        ),
                        child: SelectableText(_telemetry.serialNumber!),
                      ),
                      const SizedBox(height: 16),
                    ],

                    const SizedBox(height: 8),
                    // Green like the "Connected" and "Printing" colours of the card;
                    // a dark shade (700) so that the white text is easy to read.
                    FilledButton(
                      onPressed: _connectToBambu,
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.green.shade700,
                        foregroundColor: Colors.white,
                      ),
                      child: Text(AppLocalizations.of(context, 'btn_connect')),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              if (_appVersion != null) ...[
                InputDecorator(
                  decoration: InputDecoration(
                    labelText: AppLocalizations.of(context, 'label_app_version'),
                    border: const OutlineInputBorder(),
                  ),
                  child: SelectableText(_appVersion!),
                ),
                const SizedBox(height: 24),
              ],

              // Rarely used buttons: text only, side by side (they wrap into two
              // rows on a very narrow screen).
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8.0,
                runSpacing: 4.0,
                children: [
                  TextButton.icon(
                    onPressed: _openDiagnostics,
                    icon: const Icon(Icons.bug_report_outlined, size: 18),
                    label: Text(AppLocalizations.of(context, 'btn_diagnostics')),
                  ),
                  TextButton.icon(
                    onPressed: () => showLicensePage(
                      context: context,
                      applicationName: 'PrintGlance',
                      applicationVersion: _appVersion,
                      applicationLegalese: appLegalese,
                    ),
                    icon: const Icon(Icons.description_outlined, size: 18),
                    label: Text(AppLocalizations.of(context, 'btn_licenses')),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Forget is a filled button like Save, but red because it is
              // destructive (a dark shade, like the green of Save, so that the
              // white text is easy to read). A confirmation dialog follows.
              // It is as wide as Save, which sits inside the Printer frame: the
              // 16 logical pixels on both sides are the frame's border and padding
              // (measured on the author's screenshots, not computed).
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0),
                child: FilledButton(
                  onPressed: _forgetPrinter,
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.red.shade700,
                    foregroundColor: Colors.white,
                  ),
                  child: Text(AppLocalizations.of(context, 'btn_forget')),
                ),
              ),
              const SizedBox(height: 24),

              Text(
                AppLocalizations.of(context, 'disclaimer'),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ] else ...[
              PrinterCard(
                printerName: _printerName ?? '-',
                taskName: _telemetry.taskName ?? '-',
                gcodeState: _telemetry.rawGcodeState,
                hasJob: _telemetry.hasJob,
                printError: _telemetry.printError,
                failReason: _telemetry.failReason,
                progressValue: _telemetry.progressValue,
                percentText: (_telemetry.progressValue * 100).toInt().toString(),
                nozzleTemp: _telemetry.nozzleTemp,
                nozzleTargetTemp: _telemetry.nozzleTargetTemp,
                bedTemp: _telemetry.bedTemp,
                bedTargetTemp: _telemetry.bedTargetTemp,
                remainingMinutes: _telemetry.remainingMinutes,
                hasData: _telemetry.hasData,
                mqttStatus: _mqttStatus,
                connectionFailure: _connectionFailure,
                onRetry: _connectToBambu,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class AppLocalizations {
  static const Map<String, Map<String, String>> values = {
    'en': enTranslations,
    'cs': csTranslations,
  };
  static String of(BuildContext context, String key) {
    final String lang = Localizations.localeOf(context).languageCode;
    final String finalLang = values.containsKey(lang) ? lang : 'en';
    return values[finalLang]![key] ?? key;
  }
}