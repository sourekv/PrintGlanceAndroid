import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:mqtt_client/mqtt_server_client.dart';
import 'package:mqtt_client/mqtt_client.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

// Načtení našich jazykových slovníků
import 'l10n/cs.dart';
import 'l10n/en.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const PrintGlanceApp());
}

class PrintGlanceApp extends StatelessWidget {
  const PrintGlanceApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PrintGlance Android',
      theme: ThemeData(
        brightness: Brightness.dark,
        primarySwatch: Colors.green,
        useMaterial3: true,
      ),
      supportedLocales: const [
        Locale('cs', ''), 
        Locale('en', ''), 
      ],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: const HomeScreen(),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _ipController = TextEditingController();
  final _codeController = TextEditingController();
  
  String? _customStatusKey; 
  String? _dynamicParam;
  double _progressValue = 0.0; 

  // NOVÉ: Přepínač pro zobrazení nebo skrytí panelu nastavení
  bool _showSettings = true; 

  MqttServerClient? client;

  @override
  void initState() {
    super.initState();
    _loadSavedData();
  }

  String _getPrintStatusText(BuildContext context) {
    if (_customStatusKey != null) {
      if (_dynamicParam != null) {
        return "${AppLocalizations.of(context, _customStatusKey!)} $_dynamicParam";
      }
      return AppLocalizations.of(context, _customStatusKey!);
    }
    return AppLocalizations.of(context, 'status_not_connected');
  }

  Future<void> _loadSavedData() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _ipController.text = prefs.getString('bambu_ip') ?? '';
      _codeController.text = prefs.getString('bambu_code') ?? '';
      if (_ipController.text.isNotEmpty) {
        _customStatusKey = 'status_loaded';
      }
    });
  }

  Future<void> _saveData(String ip, String code) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('bambu_ip', ip);
    await prefs.setString('bambu_code', code);
  }

  Future<void> _connectToBambu() async {
    final ip = _ipController.text.trim();
    final accessCode = _codeController.text.trim();

    if (ip.isEmpty || accessCode.isEmpty) {
      setState(() {
        _customStatusKey = 'status_error_empty';
        _dynamicParam = null;
      });
      return;
    }

    await _saveData(ip, accessCode);

    setState(() {
      _customStatusKey = 'status_connecting';
      _dynamicParam = "($ip)...";
    });

    client = MqttServerClient.withPort(ip, 'flutter_client', 8883);
    client!.logging(on: true); 
    client!.keepAlivePeriod = 20;
    client!.connectTimeoutPeriod = 5000;

    client!.secure = true;
    client!.onBadCertificate = (dynamic certificate) => true;

    final connMessage = MqttConnectMessage()
        .withClientIdentifier('flutter_client')
        .authenticateAs('bblp', accessCode)
        .startClean();
    client!.connectionMessage = connMessage;

    try {
      await client!.connect();
      
      setState(() {
        _customStatusKey = 'status_connected';
        _dynamicParam = null;
        // NOVÉ: Jakmile se úspěšně připojíme, schováme formulář nastavení
        _showSettings = false; 
      });

      const topic = 'device/+/report'; 
      client!.subscribe(topic, MqttQos.atMostOnce);

      client!.updates!.listen((List<MqttReceivedMessage<MqttMessage?>>? c) {
        final MqttPublishMessage recMess = c![0].payload as MqttPublishMessage;
        final pt = MqttPublishPayload.bytesToStringAsString(recMess.payload.message);

        try {
          final Map<String, dynamic> data = jsonDecode(pt);
          
          if (data.containsKey('print') && data['print'].containsKey('mc_percent')) {
            final int percent = data['print']['mc_percent'];
            final String gcodeState = data['print']['gcode_state'] ?? "Neznámý";
            final String printerName = data['print']['dev_name'] ?? "Bambu Lab X1E";

            setState(() {
              _progressValue = percent / 100.0; 
              _customStatusKey = 'status_printer_data';
              _dynamicParam = "\n${AppLocalizations.of(context, 'status_printer_name')} $printerName\n${AppLocalizations.of(context, 'status_state')} $gcodeState\n${AppLocalizations.of(context, 'status_done')} $percent %";
            });
          }
        } catch (jsonError) {
          // Ignorujeme jiné zprávy
        }
      });

    } catch (e) {
      setState(() {
        _customStatusKey = 'status_error_fail';
        _dynamicParam = null;
        // Pokud připojení selže, pro jistotu nastavení necháme zobrazené
        _showSettings = true; 
      });
      client?.disconnect();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(AppLocalizations.of(context, 'title')),
        centerTitle: true,
        // NOVÉ: Tlačítko nastavení (ozubené kolečko) v horní liště aplikace
        actions: [
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: () {
              setState(() {
                // Přepne stav (pokud bylo schované, ukáže ho a naopak)
                _showSettings = !_showSettings; 
              });
            },
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // NOVÉ: Pokud je _showSettings pravda, tato sekce se zobrazí. Pokud ne, úplně zmizí.
            if (_showSettings) ...[
              TextField(
                controller: _ipController,
                decoration: InputDecoration(
                  labelText: AppLocalizations.of(context, 'ip_label'),
                  hintText: AppLocalizations.of(context, 'ip_hint'),
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              
              TextField(
                controller: _codeController,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: AppLocalizations.of(context, 'code_label'),
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 24),

              ElevatedButton(
                onPressed: _connectToBambu, 
                child: Text(AppLocalizations.of(context, 'btn_connect')),
              ),
              const SizedBox(height: 24), // Mezera pod tlačítkem, pokud je panel venku
            ],

            // Karta se stavem tisku (ta zůstává viditelná vždy)
            Expanded(
              child: Card(
                color: Colors.grey[900], // Příjemné tmavé pozadí přes celý zbytek displeje
                child: Padding(
                  padding: const EdgeInsets.all(24.0),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center, // Vycentruje texty na střed karty
                    children: [
                      Text(
                        AppLocalizations.of(context, 'status_title'),
                        style: const TextStyle(fontSize: 18, color: Colors.grey),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        _getPrintStatusText(context),
                        style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                        textAlign: TextAlign.center,
                      ),
                      
                      if (_customStatusKey == 'status_printer_data') ...[
                        const SizedBox(height: 30),
                        LinearProgressIndicator(
                          value: _progressValue,
                          backgroundColor: Colors.grey[800],
                          color: Colors.green,
                          minHeight: 12,
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class AppLocalizations {
  static const Map<String, Map<String, String>> _localizedValues = {
    'en': enTranslations, 
    'cs': csTranslations, 
  };

  static String of(BuildContext context, String key) {
    final locale = Localizations.localeOf(context);
    final lang = _localizedValues.containsKey(locale.languageCode) ? locale.languageCode : 'en';
    return _localizedValues[lang]![key] ?? key;
  }
}
