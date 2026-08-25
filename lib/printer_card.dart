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
  
  final double nozzleTemp;
  final double nozzleTargetTemp;
  final double bedTemp;
  final double bedTargetTemp;

  const PrinterCard({
    super.key,
    required this.printerName,
    required this.serialNumber,
    required this.taskName, 
    required this.gcodeState,
    required this.isPrinting,
    required this.progressValue,
    required this.percentText,
    required this.nozzleTemp,
    required this.nozzleTargetTemp,
    required this.bedTemp,
    required this.bedTargetTemp,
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
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Název tiskárny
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
                    
                    // Sériové číslo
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

                    // Úloha / Soubor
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

                    // Teplota trysky
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Icon(Icons.local_fire_department, size: 16, color: Colors.orangeAccent),
                        const SizedBox(width: 4),
                        Text(
                          '${AppLocalizations.of(context, 'label_nozzle_temp')}: ',
                          style: const TextStyle(fontSize: 14, color: Colors.grey),
                        ),
                        Text(
                          '${nozzleTemp.round()}°C',
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                        ),
                        if (nozzleTargetTemp > 0)
                          Text(
                            ' / ${nozzleTargetTemp.round()}°C',
                            style: const TextStyle(fontSize: 14, color: Colors.grey),
                          ),
                      ],
                    ),

                    // Teplota podložky
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(Icons.grid_on, size: 16, color: Colors.blueAccent),
                        const SizedBox(width: 4),
                        Text(
                          '${AppLocalizations.of(context, 'label_bed_temp')}: ',
                          style: const TextStyle(fontSize: 14, color: Colors.grey),
                        ),
                        Text(
                          '${bedTemp.round()}°C',
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                        ),
                        if (bedTargetTemp > 0)
                          Text(
                            ' / ${bedTargetTemp.round()}°C',
                            style: const TextStyle(fontSize: 14, color: Colors.grey),
                          ),
                      ],
                    ),

                    // Stav tiskárny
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
                
                // Kruhový graf s procenty
                if (isPrinting) ...[
                  const SizedBox(width: 24), 
                  Stack(
                    alignment: Alignment.center, 
                    children: [
                      SizedBox(
                        width: 55, 
                        height: 55,
                        child: CircularProgressIndicator(
                          value: progressValue,
                          backgroundColor: Colors.grey,
                          color: _getStateColor(gcodeState), 
                          strokeWidth: 5,
                        ),
                      ),
                      Text(
                        '$percentText%',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: _getStateColor(gcodeState), 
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