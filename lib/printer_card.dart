import 'package:flutter/material.dart';
import 'main.dart'; // Aby karta viděla na třídu AppLocalizations

class PrinterCard extends StatelessWidget {
  final String printerName;
  final String serialNumber; // Sériové číslo tiskárny
  final String gcodeState;
  final bool isPrinting;
  final double progressValue;
  final String percentText;

  const PrinterCard({
    super.key,
    required this.printerName,
    required this.serialNumber,
    required this.gcodeState,
    required this.isPrinting,
    required this.progressValue,
    required this.percentText,
  });

  // Pomocná funkce pro barvy stavů podle surového řetězce z MQTT
  Color _getStateColor(String state) {
    switch (state.toUpperCase()) {
      case 'RUNNING':
        return Colors.green;       // Jasně zelená pro probíhající tisk
      case 'FINISH':
        return Colors.green;       // Zelená pro úspěšně dokončený tisk
      case 'PREPARE':
        return Colors.teal;        // Modrozelená pro zahřívání a přípravu
      case 'PAUSE':
        return Colors.orange;      // Oranžová pro pozastavený tisk
      case 'FAILED':
        return Colors.red;         // Červená pro selhání tisku
      case 'IDLE':
      default:
        return Colors.grey;        // Klidná šedá, když tiskárna odpočívá
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      color: const Color(0xFF2C2C2C),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. ŘÁDEK: Lokalizovaný popisek "Název tiskárny:" + tvé zadané jméno
            Row(
              children: [
                Text(
                  '${AppLocalizations.of(context, 'label_printer_name')}: ',
                  style: const TextStyle(fontSize: 16, color: Colors.grey),
                ),
                Text(
                  printerName,
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            
            // NOVÝ 2. ŘÁDEK: Lokalizovaný popisek "Sériové číslo:" + číslo (ukáže se jen když dorazí z MQTT)
            if (serialNumber != '-') ...[
              const SizedBox(height: 6),
              Row(
                children: [
                  Text(
                    '${AppLocalizations.of(context, 'label_serial_number')}: ',
                    style: const TextStyle(fontSize: 14, color: Colors.grey),
                  ),
                  Text(
                    serialNumber,
                    style: const TextStyle(fontSize: 14, fontStyle: FontStyle.italic),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            
            // 3. ŘÁDEK: Lokalizovaný popisek "Stav:" + lokalizovaný stav + (procenta v závorce)
            Row(
              children: [
                Text(
                  '${AppLocalizations.of(context, 'label_printer_status')}: ',
                  style: const TextStyle(fontSize: 16, color: Colors.grey),
                ),
                Text(
                  AppLocalizations.of(context, 'state_${gcodeState.toLowerCase()}') + 
                  (isPrinting ? " ($percentText %)" : ""),
                  style: TextStyle(
                    fontSize: 16, 
                    fontWeight: FontWeight.bold, 
                    color: _getStateColor(gcodeState),
                  ),
                ),
              ],
            ),
            
            // Progress bar se pod řádky ukáže jen při aktivním tisku
            if (isPrinting) ...[
              const SizedBox(height: 16),
              LinearProgressIndicator(
                value: progressValue,
                backgroundColor: Colors.grey,
                color: Colors.green,
                minHeight: 8,
                borderRadius: BorderRadius.circular(4),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
