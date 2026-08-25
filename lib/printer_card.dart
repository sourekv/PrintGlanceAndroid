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
    return Center(
      child: IntrinsicWidth(
        child: Card(
          color: const Color(0xFF2C2C2C),
          child: Padding(
            padding: const EdgeInsets.all(20.0),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // LEVÁ STRANA: Texty
                Column(
                  mainAxisSize: MainAxisSize.min,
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
                    
                    // 2. ŘÁDEK: Sériové číslo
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

                    // 3. ŘÁDEK: Název tiskové úlohy
                    if (isPrinting && taskName != '-') ...[
                      const SizedBox(height: 8),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${AppLocalizations.of(context, 'label_subtask_name')}: ',
                            style: const TextStyle(fontSize: 14, color: Colors.grey),
                          ),
                          Text(
                            taskName, 
                            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                          ),
                        ],
                      ),
                    ],
                    
                    // 4. ŘÁDEK: Stav tiskárny (UPRAVENO: Procenta v závorce jsou pryč)
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Text(
                          '${AppLocalizations.of(context, 'label_printer_status')}: ',
                          style: const TextStyle(fontSize: 16, color: Colors.grey),
                        ),
                        Text(
                          AppLocalizations.of(context, 'state_${gcodeState.toLowerCase()}'),
                          style: TextStyle(
                            fontSize: 16, 
                            fontWeight: FontWeight.bold, 
                            color: _getStateColor(gcodeState),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),

                // PRAVÁ STRANA: Kruhový graf s procenty uvnitř
                if (isPrinting) ...[
                  const SizedBox(width: 24), 
                  Stack(
                    alignment: Alignment.center, // Vycentruje text přesně doprostřed kruhu
                    children: [
                      SizedBox(
                        width: 55, // Mírně zvětšeno, aby se text hezky vešel
                        height: 55,
                        child: CircularProgressIndicator(
                          value: progressValue,
                          backgroundColor: Colors.grey[700],
                          color: Colors.green,
                          strokeWidth: 5,
                        ),
                      ),
                      // Text s procenty uprostřed kruhu
                      Text(
                        '$percentText%',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
