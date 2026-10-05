import 'package:flutter/material.dart';
import 'mqtt_service.dart';
import 'main.dart';

class PrinterCard extends StatelessWidget {
  final String printerName;
  final String taskName; 
  final String gcodeState;
  final bool isPrinting;
  final double progressValue;
  final String percentText;
  
  final double nozzleTemp;
  final double nozzleTargetTemp;
  final double bedTemp;
  final double bedTargetTemp;
  final int remainingMinutes;
  final bool hasData; // false: no data received yet, temperatures are shown as "-"

  final MqttConnectionStateStatus mqttStatus;
  final VoidCallback? onRetry; // shown as a button while the status is an error

  const PrinterCard({
    super.key,
    required this.printerName,
    required this.taskName, 
    required this.gcodeState,
    required this.isPrinting,
    required this.progressValue,
    required this.percentText,
    required this.nozzleTemp,
    required this.nozzleTargetTemp,
    required this.bedTemp,
    required this.bedTargetTemp,
    required this.remainingMinutes,
    required this.hasData,
    required this.mqttStatus,
    this.onRetry,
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

  Color _getMqttStatusColor() {
    switch (mqttStatus) {
      case MqttConnectionStateStatus.connected:
        return Colors.green;
      case MqttConnectionStateStatus.connecting:
        return Colors.orange;
      case MqttConnectionStateStatus.error:
        return Colors.red;
      case MqttConnectionStateStatus.disconnected:
        return Colors.grey;
    }
  }

  String _getMqttStatusText(BuildContext context) {
    switch (mqttStatus) {
      case MqttConnectionStateStatus.connected:
        return AppLocalizations.of(context, 'mqtt_status_connected');
      case MqttConnectionStateStatus.connecting:
        return AppLocalizations.of(context, 'mqtt_status_connecting');
      case MqttConnectionStateStatus.error:
        return AppLocalizations.of(context, 'mqtt_status_error');
      case MqttConnectionStateStatus.disconnected:
        return AppLocalizations.of(context, 'mqtt_status_disconnected');
    }
  }

  String _formatRemainingTime(BuildContext context, int totalMinutes) {
    if (totalMinutes <= 0) return '-';
    
    final int hours = totalMinutes ~/ 60;
    final int minutes = totalMinutes % 60;

    final String hUnit = AppLocalizations.of(context, 'unit_hours');
    final String mUnit = AppLocalizations.of(context, 'unit_minutes');

    if (hours > 0) {
      return '$hours $hUnit $minutes $mUnit';
    } else {
      return '$minutes $mUnit';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: IntrinsicWidth(
        child: Card(
          // Dark card in the dark theme; the theme's default card color otherwise.
          color: Theme.of(context).brightness == Brightness.dark
              ? const Color(0xFF2C2C2C)
              : null,
          child: Padding(
            padding: const EdgeInsets.all(20.0),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Flexible: the text column takes the width left of the ring, so
                // a long value can wrap but never pushes the ring out.
                Flexible(
                  child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Indikátor MQTT připojení
                    Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: _getMqttStatusColor(),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          _getMqttStatusText(context),
                          style: TextStyle(
                            fontSize: 12,
                            color: _getMqttStatusColor(),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),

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
                          // A long job name wraps to at most two lines (then
                          // ends with "...") instead of pushing the progress
                          // ring out of the card.
                          Flexible(
                            child: Text(
                              taskName,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                            ),
                          ),
                        ],
                      ),
                    ],

                    // Zbývající čas tisku
                    if (isPrinting && remainingMinutes > 0) ...[
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          const Icon(Icons.timer_outlined, size: 16, color: Colors.grey),
                          const SizedBox(width: 4),
                          Text(
                            '${AppLocalizations.of(context, 'label_remaining_time')}: ',
                            style: const TextStyle(fontSize: 14, color: Colors.grey),
                          ),
                          Text(
                            _formatRemainingTime(context, remainingMinutes),
                            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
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
                          hasData ? '${nozzleTemp.round()}°C' : '-',
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                        ),
                        if (hasData && nozzleTargetTemp > 0)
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
                          hasData ? '${bedTemp.round()}°C' : '-',
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                        ),
                        if (hasData && bedTargetTemp > 0)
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

                    // Ruční opakování po vyčerpání automatických pokusů
                    if (mqttStatus == MqttConnectionStateStatus.error && onRetry != null) ...[
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: onRetry,
                        icon: const Icon(Icons.refresh, size: 18),
                        label: Text(AppLocalizations.of(context, 'btn_retry')),
                      ),
                    ],
                  ],
                  ),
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