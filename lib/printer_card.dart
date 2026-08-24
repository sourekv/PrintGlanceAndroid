import 'package:flutter/material.dart';

class PrinterCard extends StatelessWidget {
  final String printerName;
  final String gcodeState;
  final bool isPrinting;
  final double progressValue;

  const PrinterCard({
    super.key,
    required this.printerName,
    required this.gcodeState,
    required this.isPrinting,
    required this.progressValue,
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
            // 1. ŘÁDEK: Jméno tiskárny + skutečný název vedle sebe
            Row(
              children: [
                const Text(
                  'Jméno tiskárny: ',
                  style: TextStyle(fontSize: 16, color: Colors.grey),
                ),
                Text(
                  printerName,
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 12),
            
            // 2. ŘÁDEK: Stav tisku + barevný stav vedle sebe
            Row(
              children: [
                const Text(
                  'Stav tisku: ',
                  style: TextStyle(fontSize: 16, color: Colors.grey),
                ),
                Text(
                  gcodeState,
                  style: TextStyle(
                    fontSize: 16, 
                    fontWeight: FontWeight.bold, 
                    color: _getStateColor(gcodeState),
                  ),
                ),
              ],
            ),
            
            // Progress bar se ukáže pod tím jen při aktivním tisku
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
