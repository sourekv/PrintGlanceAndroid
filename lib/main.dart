import 'dart:convert';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:mqtt_client/mqtt_server_client.dart';
import 'package:mqtt_client/mqtt_client.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'package:print_glance_android/printer_card.dart';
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
  String _rawGcodeState = "IDLE"; 
  double _progressValue = 0.0; 

  bool _showSettings = true; 
  bool _isPrinting = false; 

  static String? currentOverrideLang; 

  MqttServerClient? client;
  Timer? _updateTimer;

  @override
  void initState() {
    super.initState();
    _loadSavedData();
  }

  @override
  void dispose() {
    _updateTimer?.cancel();
    _ipController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _loadSavedData() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _ipController.text = prefs.getString('bambu_ip') ?? '';
      _codeController.text = prefs.getString('bambu_code') ?? '';
      currentOverrideLang = prefs.getString('app_language');
      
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

  void _requestImmediateUpdate() {
    if (client == null || client!.connectionStatus!.state != MqttConnectionState.connected) return;

    final Map<String, dynamic> requestJson = {
      "pushing": {
        "sequence_id": "0",
        "command": "pushall"
      }
    };

    final builder = MqttClientPayloadBuilder();
    builder.addString(jsonEncode(requestJson));
    
    client!.publishMessage('device/request', MqttQos.atMostOnce, builder.payload!);
  }

  void _startUpdateTimer() {
    _updateTimer?.cancel(); 
    _updateTimer = Timer.periodic(const Duration(seconds: 10), (timer) {
      _requestImmediateUpdate();
    });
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
        _showSettings = false; 
      });

      const topic = 'device/+/report'; 
      client!.subscribe(topic, MqttQos.atMostOnce);

      Future.delayed(const Duration(milliseconds: 500), () {
        _requestImmediateUpdate();
        _startUpdateTimer();
      });

      client!.updates!.listen((List<MqttReceivedMessage<MqttMessage?>>? c) {
        if (c != null && c.isNotEmpty) {
          final MqttPublishMessage recMess = c.first.payload as MqttPublishMessage;
          final pt = MqttPublishPayload.bytesToStringAsString(recMess.payload.message);

          try {
            final Map<String, dynamic> data = jsonDecode(pt);
            
            if (data.containsKey('print') && data['print'].containsKey('mc_percent')) {
              final int percent = data['print']['mc_percent'];
              final String gcodeState = data['print']['gcode_state'] ?? "IDLE";
              final String printerName = data['print']['dev_name'] ?? "X1E";

              String stateUpper = gcodeState.toUpperCase();
              bool currentlyPrinting = (stateUpper == "RUNNING" || stateUpper == "PREPARE");

              setState(() {
                _progressValue = percent / 100.0; 
                _isPrinting = currentlyPrinting; 
                _rawGcodeState = stateUpper; 
                _customStatusKey = 'status_printer_data';
                
                _dynamicParam = "\n${AppLocalizations.of(context, 'status_printer_name')} $printerName";
                
                if (currentlyPrinting) {
                  _dynamicParam = "${_dynamicParam!}\n${AppLocalizations.of(context, 'status_done')} $percent %";
                }
              });
            }
          } catch (jsonError) {
            // Ignorujeme jiné zprávy
          }
        }
      });

    } catch (e) {
      setState(() {
        _customStatusKey = 'status_error_fail';
        _dynamicParam = null;
        _showSettings = true; 
      });
      _updateTimer?.cancel(); 
      client?.disconnect();
    }
  }

  @override
  Widget build(BuildContext context) {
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
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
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
              const SizedBox(height: 24), 

              Text(
                AppLocalizations.of(context, 'settings_language') + ':',
                style: const TextStyle(fontSize: 14, color: Colors.grey),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        backgroundColor: currentOverrideLang == 'cs' ? Colors.green.withOpacity(0.2) : null,
                        side: BorderSide(color: currentOverrideLang == 'cs' ? Colors.green : Colors.grey),
                      ),
                      onPressed: () async {
                        final prefs = await SharedPreferences.getInstance();
                        await prefs.setString('app_language', 'cs');
                        setState(() {
                          currentOverrideLang = 'cs';
                        });
                      },
                      child: Text(AppLocalizations.of(context, 'lang_cs')),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        backgroundColor: currentOverrideLang == 'en' ? Colors.green.withOpacity(0.2) : null,
                        side: BorderSide(color: currentOverrideLang == 'en' ? Colors.green : Colors.grey),
                      ),
                      onPressed: () async {
                        final prefs = await SharedPreferences.getInstance();
                        await prefs.setString('app_language', 'en');
                        setState(() {
                          currentOverrideLang = 'en';
                        });
                      },
                      child: Text(AppLocalizations.of(context, 'lang_en')),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
            ],

            PrinterCard(
              printerName: _ipController.text.isNotEmpty ? "X1E" : AppLocalizations.of(context, 'printer_unknown'),
              gcodeState: _rawGcodeState,
              isPrinting: _isPrinting,
              progressValue: _progressValue,
            ),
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
    String lang = _HomeScreenState.currentOverrideLang ?? '';
    if (lang.isEmpty) {
      lang = Localizations.localeOf(context).languageCode;
    }
    String finalLang = values.containsKey(lang) ? lang : 'en';
    return values[finalLang]?[key] ?? key;
  }
}
