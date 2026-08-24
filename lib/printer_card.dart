import 'package:flutter/material.dart';
import 'main.dart'; // Aby karta viděla na třídu AppLocalizations

class PrinterCard extends StatelessWidget {
  final String printerName;
  final String gcodeState;
  final bool isPrinting;
  final double progressValue;
  final String percentText; // TADY: Přidána proměnná pro text procent

  const PrinterCard({
    super.key,
    required this.printerName,
    required this.gcodeState,
    required this.isPrinting,
    required this.progressValue,
    required this.percentText, // TADY: Vyžadujeme předání textu procent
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
            // 1. ŘÁDEK: Lokalizovaný popisek "Název tiskárny:" + název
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
            const SizedBox(height: 12),
            
            // 2. ŘÁDEK: Lokalizovaný popisek "Stav:" + lokalizovaný stav + (procenta v závorce)
            Row(
              children: [
                Text(
                  '${AppLocalizations.of(context, 'label_printer_status')}: ',
                  style: const TextStyle(fontSize: 16, color: Colors.grey),
                ),
                Text(
                  AppLocalizations.of(context, 'state_${gcodeState.toLowerCase()}') + 
                  (isPrinting ? " ($percentText %)" : ""), // Přidá procenta jen při aktivním tisku
                  style: TextStyle(
                    fontSize: 16, 
                    fontWeight: FontWeight.bold, 
                    color: _getStateColor(gcodeState), // Barva poslouchá surový stav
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
