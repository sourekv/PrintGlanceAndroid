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

  @override
  Widget build(BuildContext context) {
    return Card(
      color: const Color(0xFF2C2C2C),
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          children: [
            // 1. ŘÁDEK: Obyčejný text
            const Text(
              'Jméno tiskárny:',
              style: TextStyle(fontSize: 16, color: Colors.grey),
            ),
            const SizedBox(height: 4),
            // 2. ŘÁDEK: Tučné skutečné jméno tiskárny
            Text(
              printerName,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 20),
            // 3. ŘÁDEK: Popisek a velký stav tiskárny (IDLE / FINISH...)
            const Text(
              'Stav tisku:',
              style: TextStyle(fontSize: 14, color: Colors.grey),
            ),
            const SizedBox(height: 6),
            Text(
              gcodeState,
              style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Colors.white),
            ),
            // Progress bar se ukáže jen při tisku
            if (isPrinting) ...[
              const SizedBox(height: 24),
              LinearProgressIndicator(
                value: progressValue,
                backgroundColor: Colors.grey[700],
                color: Colors.green,
                minHeight: 12,
                borderRadius: BorderRadius.circular(6),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
