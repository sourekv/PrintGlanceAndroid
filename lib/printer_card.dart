import 'package:flutter/material.dart';
import 'mqtt_service.dart';
import 'main.dart';

class PrinterCard extends StatelessWidget {
  final String printerName;
  final String taskName; 
  final String gcodeState;
  final bool hasJob;
  final int printError; // print_error of the printer; see _displayState
  final int failReason; // fail_reason of the printer; see _displayState
  final double progressValue;
  final String percentText;
  
  final double nozzleTemp;
  final double nozzleTargetTemp;
  final double bedTemp;
  final double bedTargetTemp;
  final int remainingMinutes;
  final bool hasData; // false: no data received yet, temperatures are shown as "-"

  final MqttConnectionStateStatus mqttStatus;
  final ConnectionFailure connectionFailure; // why the status is an error
  final VoidCallback? onRetry; // shown as a button while the status is an error

  const PrinterCard({
    super.key,
    required this.printerName,
    required this.taskName, 
    required this.gcodeState,
    required this.hasJob,
    required this.printError,
    required this.failReason,
    required this.progressValue,
    required this.percentText,
    required this.nozzleTemp,
    required this.nozzleTargetTemp,
    required this.bedTemp,
    required this.bedTargetTemp,
    required this.remainingMinutes,
    required this.hasData,
    required this.mqttStatus,
    this.connectionFailure = ConnectionFailure.none,
    this.onRetry,
  });

  // The number reported by the printer when the user cancels a print ("The task
  // was canceled", 0x0300400C). The state is then FAILED, but it is not a
  // failure. It arrives first in print_error and a few seconds later in
  // fail_reason (print_error then returns to 0), so either one counts. Any other
  // FAILED stays "Failed". Seen on a Bambu Lab X1E.
  static const int _cancelledCode = 50348044;

  // The state as the card shows it: FAILED with the "cancelled" error becomes
  // CANCELLED, everything else is the state reported by the printer.
  String get _displayState =>
      (gcodeState == 'FAILED' &&
          (failReason == _cancelledCode || printError == _cancelledCode))
          ? 'CANCELLED'
          : gcodeState;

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
      case 'CANCELLED':
        return Colors.blueGrey;         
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
        switch (connectionFailure) {
          case ConnectionFailure.wrongAccessCode:
            return AppLocalizations.of(context, 'mqtt_status_wrong_code');
          case ConnectionFailure.unreachable:
            return AppLocalizations.of(context, 'mqtt_status_unreachable');
          case ConnectionFailure.none:
          case ConnectionFailure.other:
            return AppLocalizations.of(context, 'mqtt_status_error');
        }
      case MqttConnectionStateStatus.disconnected:
        return AppLocalizations.of(context, 'mqtt_status_disconnected');
    }
  }

  // The remaining time is shown while the print is running (PREPARE: only with
  // a known time). A printer reporting 0 minutes while RUNNING is taken as "less
  // than one minute left".
  bool get _showRemainingTime =>
      (gcodeState == 'RUNNING') ||
      (gcodeState == 'PREPARE' && remainingMinutes > 0);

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

  // One temperature: an icon, the current value and, in grey, the target value
  // when it is greater than 0. The words "Nozzle" / "Bed" are only read by
  // screen readers.
  Widget _buildTemperature(
    BuildContext context, {
    required IconData icon,
    required Color iconColor,
    required String label,
    required double temp,
    required double target,
    double gapAfter = 0,
  }) {
    final String value = hasData ? '${temp.round()}°C' : '-';
    final bool showTarget = hasData && target > 0;
    return Semantics(
      label: '$label: $value${showTarget ? ' / ${target.round()}°C' : ''}',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: iconColor),
          const SizedBox(width: 4),
          Text(
            value,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
          ),
          if (showTarget)
            Text(
              ' / ${target.round()}°C',
              style: const TextStyle(fontSize: 14, color: Colors.grey),
            ),
          // The gap is part of the item, not of the Wrap: the Wrap's spacing is
          // not counted in its intrinsic width (the card is an IntrinsicWidth).
          SizedBox(width: gapAfter),
        ],
      ),
    );
  }

  // The progress bar is drawn by hand: LinearProgressIndicator reports an
  // infinite intrinsic width and would break the IntrinsicWidth of the card.
  Widget _buildProgressBar() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: SizedBox(
        height: 8,
        child: Stack(
          children: [
            const Positioned.fill(child: ColoredBox(color: Colors.grey)),
            Positioned.fill(
              child: FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: progressValue.clamp(0.0, 1.0),
                child: ColoredBox(color: _getStateColor(_displayState)),
              ),
            ),
          ],
        ),
      ),
    );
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
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Hlavička: tečka připojení, název tiskárny a stav na jednom
                // řádku ("● X1E – Tiskne"). Dlouhý název se zkrátí na "...".
                Semantics(
                  label: '${AppLocalizations.of(context, 'label_printer_name')}: '
                      '$printerName, '
                      '${AppLocalizations.of(context, 'label_printer_status')}: '
                      '${AppLocalizations.of(context, 'state_${_displayState.toLowerCase()}')}',
                  excludeSemantics: true,
                  child: Row(
                    children: [
                      Container(
                        width: 9,
                        height: 9,
                        decoration: BoxDecoration(
                          color: _getMqttStatusColor(),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          printerName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                      ),
                      const Text(
                        ' – ',
                        style: TextStyle(fontSize: 18, color: Colors.grey),
                      ),
                      Text(
                        AppLocalizations.of(context, 'state_${_displayState.toLowerCase()}'),
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: _getStateColor(_displayState),
                        ),
                      ),
                    ],
                  ),
                ),

                // Stav připojení jako text jen když něco není v pořádku; při
                // připojení stačí zelená tečka v hlavičce.
                if (mqttStatus != MqttConnectionStateStatus.connected) ...[
                  const SizedBox(height: 6),
                  Text(
                    _getMqttStatusText(context),
                    style: TextStyle(
                      fontSize: 12,
                      color: _getMqttStatusColor(),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],

                // Úloha / Soubor (bez popisku; prázdný název z tiskárny je "bez názvu")
                if (hasJob && taskName != '-') ...[
                  const SizedBox(height: 8),
                  Semantics(
                    label: '${AppLocalizations.of(context, 'label_subtask_name')}: '
                        '${taskName.trim().isEmpty ? AppLocalizations.of(context, 'label_no_task_name') : taskName}',
                    excludeSemantics: true,
                    // A long job name wraps to at most two lines (then ends with
                    // "...") instead of widening the card.
                    child: taskName.trim().isEmpty
                        ? Text(
                            AppLocalizations.of(context, 'label_no_task_name'),
                            style: const TextStyle(fontSize: 14, color: Colors.grey),
                          )
                        : Text(
                            taskName,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                          ),
                  ),
                ],

                // Zbývající čas jako hlavní údaj: velké číslo a za ním malý šedý
                // popisek ("zbývá" / "left") na stejné účaří. Jen během tisku, jinak je
                // zbývající čas bezvýznamný. Je to jeden Text.rich, takže se
                // popisek na úzké obrazovce zalomí pod číslo.
                if (hasJob && _showRemainingTime) ...[
                  const SizedBox(height: 12),
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: remainingMinutes > 0
                              ? _formatRemainingTime(context, remainingMinutes)
                              : '< 1 ${AppLocalizations.of(context, 'unit_minutes')}',
                          style: const TextStyle(fontSize: 34, fontWeight: FontWeight.bold),
                        ),
                        TextSpan(
                          text: '  ${AppLocalizations.of(context, 'label_remaining_time')}',
                          style: const TextStyle(fontSize: 14, color: Colors.grey),
                        ),
                      ],
                    ),
                  ),
                ],

                // Průběh tisku: pruh přes šířku karty a vpravo od něj procenta.
                if (hasJob) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(child: _buildProgressBar()),
                      const SizedBox(width: 10),
                      Text(
                        '$percentText%',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: _getStateColor(_displayState),
                        ),
                      ),
                    ],
                  ),
                ],

                // Teploty na jednom řádku, jen s ikonami; na úzké obrazovce se
                // druhá dvojice zalomí pod první.
                const SizedBox(height: 10),
                Wrap(
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _buildTemperature(
                      context,
                      icon: Icons.local_fire_department,
                      iconColor: Colors.orangeAccent,
                      label: AppLocalizations.of(context, 'label_nozzle_temp'),
                      temp: nozzleTemp,
                      target: nozzleTargetTemp,
                      gapAfter: 16,
                    ),
                    _buildTemperature(
                      context,
                      icon: Icons.grid_on,
                      iconColor: Colors.blueAccent,
                      label: AppLocalizations.of(context, 'label_bed_temp'),
                      temp: bedTemp,
                      target: bedTargetTemp,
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
        ),
      ),
    );
  }
}