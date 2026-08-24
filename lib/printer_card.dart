import 'package:flutter/material.dart';
import 'main.dart';

class PrinterCard extends StatelessWidget {
  final String printerName;
  final String serialNumber;
  final String taskName; 
  final String gcodeState;
  final bool isPrinting;
  final double progressValue;
  final String percentText;

  const PrinterCard({
    super.key,
    required this.printerName,
    required this.serialNumber,
    required this.taskName, 
    required this.gcodeState,
    required this.isPrinting,
    required this.progressValue,
    required this.percentText,
  });

  Color _getStateColor(String state) {
    switch (state.toUpperCase()) {
      case 'RUNNING':
        return Colors.green;
      case 'FINISH':
        return Colors.green;
      case 'PREPARE':
        return Colors.teal;
      case 'PAUSE':
        return Colors.orange;
      case 'FAILED':
        return Colors.red;
      case 'IDLE':
      default:
        return Colors.grey;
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
            // 1. ŘÁDEK: Uživatelský název tiskárny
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
            
            // 2. ŘÁDEK: Sériové číslo (Sjednocená mezera 8)
            if (serialNumber != '-') ...[
              const SizedBox(height: 8),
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

            // 3. ŘÁDEK: Název tiskové úlohy (Sjednocená mezera 8)
            if (isPrinting && taskName != '-') ...[
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${AppLocalizations.of(context, 'label_subtask_name')}: ',
                    style: const TextStyle(fontSize: 14, color: Colors.grey),
                  ),
                  Expanded(
                    child: Text(
                      taskName, 
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                    ),
                  ),
                ],
              ),
            ],
            
            // 4. ŘÁDEK: Stav tiskárny (Sjednocená mezera 8)
            const SizedBox(height: 8),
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
            
            // Progress bar (Zde ponecháme 16, ať je proužek vizuálně oddělený)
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
