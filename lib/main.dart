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
import 'l10n/languages.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  final prefs = await SharedPreferences.getInstance();
  _HomeScreenState.currentOverrideLang = prefs.getString('app_language');

  runApp(const PrintGlanceApp());
}

enum MqttConnectionStateStatus {
  disconnected,
  connecting,
  connected,
  error,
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
        brightness: Brightness.dark,
        primarySwatch: Colors.green,
        useMaterial3: true,
      ),
      locale: _HomeScreenState.currentOverrideLang != null 
          ? Locale(_HomeScreenState.currentOverrideLang!, '') 
          : null,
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
  
  String _rawGcodeState = "IDLE"; 
  double _progressValue = 0.0; 
  String? _printerName;
  String? _serialNumber; 
  String? _taskName;

  double _nozzleTemp = 0.0;
  double _nozzleTargetTemp = 0.0;
  double _bedTemp = 0.0;
  double _bedTargetTemp = 0.0;

  int _remainingMinutes = 0;

  bool _showSettings = true; 
  bool _isPrinting = false; 

  // Stav MQTT připojení
  MqttConnectionStateStatus _mqttStatus = MqttConnectionStateStatus.disconnected;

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
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _loadSavedData() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _ipController.text = prefs.getString('bambu_ip') ?? '';
      _codeController.text = prefs.getString('bambu_code') ?? '';
      
      final savedName = prefs.getString('bambu_name') ?? '';
      _nameController.text = savedName;
      if (savedName.isNotEmpty) {
        _printerName = savedName;
      }
      
      currentOverrideLang = prefs.getString('app_language');
      
      if (_ipController.text.isNotEmpty) {
        _showSettings = false; 
        _connectToBambu();     
      }
    });
  }

  Future<void> _saveData(String ip, String code) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('bambu_ip', ip);
    await prefs.setString('bambu_code', code);
    
    final typedName = _nameController.text.trim();
    await prefs.setString('bambu_name', typedName);
    
    setState(() {
      if (typedName.isNotEmpty) {
        _printerName = typedName;
      }
    });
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
      return;
    }

    await _saveData(ip, accessCode);

    setState(() {
      _mqttStatus = MqttConnectionStateStatus.connecting;
    });

    client = MqttServerClient.withPort(ip, 'flutter_client', 8883);
    client!.logging(on: true); 
    client!.keepAlivePeriod = 20;
    client!.connectTimeoutPeriod = 5000;

    client!.secure = true;
    client!.onBadCertificate = (dynamic certificate) => true;

    // Callbacky pro udržování přehledu o stavu
    client!.onConnected = () {
      setState(() {
        _mqttStatus = MqttConnectionStateStatus.connected;
      });
    };

    client!.onDisconnected = () {
      setState(() {
        _mqttStatus = MqttConnectionStateStatus.disconnected;
      });
    };

    final connMessage = MqttConnectMessage()
        .withClientIdentifier('flutter_client')
        .authenticateAs('bblp', accessCode)
        .startClean();
    client!.connectionMessage = connMessage;

    try {
      await client!.connect();
      
      setState(() {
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
            
            if (data.containsKey('print')) {
              final printData = data['print'];

            setState(() {
                // Opraveno: odstranění nepravých 'mc_' předpon u teplot
                if (printData.containsKey('nozzle_temper')) {
                  _nozzleTemp = (printData['nozzle_temper'] as num).toDouble();
                }
                if (printData.containsKey('nozzle_target_temper')) {
                  _nozzleTargetTemp = (printData['nozzle_target_temper'] as num).toDouble();
                }
                if (printData.containsKey('bed_temper')) {
                  _bedTemp = (printData['bed_temper'] as num).toDouble();
                }
                if (printData.containsKey('bed_target_temper')) {
                  _bedTargetTemp = (printData['bed_target_temper'] as num).toDouble();
                }

                if (printData.containsKey('mc_remaining_time')) {
                  _remainingMinutes = printData['mc_remaining_time'] ?? 0;
                }

                if (printData.containsKey('mc_percent')) {
                  final int percent = printData['mc_percent'];
                  final String gcodeState = printData['gcode_state'] ?? "IDLE";

                  String stateUpper = gcodeState.toUpperCase();
                  bool currentlyPrinting = (stateUpper == "RUNNING" || stateUpper == "PREPARE");

                  _progressValue = percent / 100.0; 
                  _isPrinting = currentlyPrinting; 
                  _rawGcodeState = stateUpper; 
                  
                  final String currentTopic = c.first.topic;
                  final List<String> parts = currentTopic.split('/');
                  if (parts.length > 1) {
                    _serialNumber = parts[1]; 
                  }

                  if (printData.containsKey('subtask_name')) {
                    _taskName = printData['subtask_name'];
                  }
                }
              });
            }
          } catch (jsonError) {
            // Ignorujeme
          }
        }
      });

    } catch (e) {
      setState(() {
        _showSettings = true; 
        _mqttStatus = MqttConnectionStateStatus.error;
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

              DropdownButtonFormField<String>(
                value: currentOverrideLang ?? Localizations.localeOf(context).languageCode,
                decoration: InputDecoration(
                  labelText: AppLocalizations.of(context, 'settings_language'),
                  border: const OutlineInputBorder(),
                ),
                items: supportedLanguages.map((AppLanguage lang) {
                  return DropdownMenuItem<String>(
                    value: lang.code,
                    child: Text(lang.nativeName),
                  );
                }).toList(),
                onChanged: (String? newValue) async {
                  if (newValue != null) {
                    final prefs = await SharedPreferences.getInstance();
                    await prefs.setString('app_language', newValue);
                    setState(() {
                      currentOverrideLang = newValue;
                    });
                    widget.onLanguageChanged();
                  }
                },
              ),
              const SizedBox(height: 24),
            ],
            PrinterCard(
              printerName: _printerName ?? '-',
              serialNumber: _serialNumber ?? '-',
              taskName: _taskName ?? '-',
              gcodeState: _rawGcodeState,
              isPrinting: _isPrinting,
              progressValue: _progressValue,
              percentText: (_progressValue * 100).toInt().toString(),
              nozzleTemp: _nozzleTemp,
              nozzleTargetTemp: _nozzleTargetTemp,
              bedTemp: _bedTemp,
              bedTargetTemp: _bedTargetTemp,
              remainingMinutes: _remainingMinutes,
              mqttStatus: _mqttStatus,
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
    final String lang = Localizations.localeOf(context).languageCode;
    final String finalLang = values.containsKey(lang) ? lang : 'en';
    return values[finalLang]![key] ?? key;
  }
}