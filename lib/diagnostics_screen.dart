import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_file_dialog/flutter_file_dialog.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'diagnostic_log.dart';
import 'main.dart' show AppLocalizations;
import 'mqtt_service.dart';

/// The preference that keeps the choice of writing the log to a file.
const String diagLogEnabledKey = 'diag_log_enabled';

/// The diagnostics page (opened from the settings): the communication log with
/// the printer, its file, and ways to get the log off the phone.
class DiagnosticsScreen extends StatefulWidget {
  const DiagnosticsScreen({
    super.key,
    required this.log,
    required this.mqttService,
  });

  final DiagnosticLog log;
  final MqttService mqttService;

  @override
  State<DiagnosticsScreen> createState() => _DiagnosticsScreenState();
}

class _DiagnosticsScreenState extends State<DiagnosticsScreen> {
  final ScrollController _scroll = ScrollController();
  int? _sizeBytes;
  bool _followEnd = true; // keep the newest line in view until the user scrolls up

  @override
  void initState() {
    super.initState();
    widget.log.addListener(_onLogChanged);
    _scroll.addListener(() {
      if (!_scroll.hasClients) return;
      _followEnd =
          _scroll.position.pixels >= _scroll.position.maxScrollExtent - 24;
    });
    _refreshSize();
    _jumpToEnd();
  }

  @override
  void dispose() {
    widget.log.removeListener(_onLogChanged);
    _scroll.dispose();
    super.dispose();
  }

  void _onLogChanged() {
    if (!mounted) return;
    setState(() {});
    _refreshSize();
    if (_followEnd) _jumpToEnd();
  }

  void _jumpToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.jumpTo(_scroll.position.maxScrollExtent);
      }
    });
  }

  Future<void> _refreshSize() async {
    final size = await widget.log.sizeOnDisk();
    if (mounted && size != _sizeBytes) setState(() => _sizeBytes = size);
  }

  String _t(String key) => AppLocalizations.of(context, key);

  void _snack(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  static String _formatSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    return '${(bytes / 1024).toStringAsFixed(0)} kB';
  }

  static String _stampForFileName() {
    final t = DateTime.now();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${t.year}${two(t.month)}${two(t.day)}-${two(t.hour)}${two(t.minute)}';
  }

  Future<void> _setEnabled(bool value) async {
    widget.log.enabled = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(diagLogEnabledKey, value);
  }

  /// The log text to hand over: both files, or the lines in memory when
  /// nothing has been written to a file.
  Future<String> _logText() async {
    final text = await widget.log.readAll();
    if (text.isNotEmpty) return text;
    return widget.log.lines.isEmpty ? '' : '${widget.log.lines.join('\n')}\n';
  }

  Future<void> _share() async {
    final text = await _logText();
    if (text.isEmpty) {
      _snack(_t('diag_log_empty'));
      return;
    }
    final name = 'printglance-log-${_stampForFileName()}.txt';
    await SharePlus.instance.share(ShareParams(
      files: [
        XFile.fromData(utf8.encode(text), mimeType: 'text/plain', name: name),
      ],
      fileNameOverrides: [name],
      subject: 'PrintGlance log',
    ));
  }

  Future<void> _saveCopy() async {
    final text = await _logText();
    if (text.isEmpty) {
      _snack(_t('diag_log_empty'));
      return;
    }
    try {
      // The system's own dialog (Storage Access Framework): the user picks
      // the folder, e.g. Downloads; no storage permission is needed.
      final path = await FlutterFileDialog.saveFile(
        params: SaveFileDialogParams(
          data: utf8.encode(text),
          fileName: 'printglance-log-${_stampForFileName()}.txt',
          mimeTypesFilter: const ['text/plain'],
        ),
      );
      if (path != null && mounted) _snack(_t('diag_log_saved'));
    } catch (e) {
      if (mounted) _snack('${_t('diag_log_save_failed')} ($e)');
    }
  }

  Future<void> _clear() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(AppLocalizations.of(dialogContext, 'btn_diag_clear')),
        content: Text(AppLocalizations.of(dialogContext, 'diag_clear_confirm')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(AppLocalizations.of(dialogContext, 'btn_cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(AppLocalizations.of(dialogContext, 'btn_diag_clear')),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await widget.log.clear();
    await _refreshSize();
  }

  /// The earlier diagnostics: the history of the status fields and a recent
  /// report, copied to the clipboard.
  Future<void> _copyStatusHistory() async {
    final report = widget.mqttService.diagnostics;
    if (report == null) {
      _snack(_t('diag_empty'));
      return;
    }
    await Clipboard.setData(ClipboardData(text: report));
    if (mounted) _snack(_t('diag_copied'));
  }

  @override
  Widget build(BuildContext context) {
    final lines = widget.log.lines;
    final filePath = widget.log.file?.path;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(_t('diag_title')), centerTitle: true),
      body: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(_t('diag_log_to_file')),
                value: widget.log.enabled,
                onChanged: filePath == null ? null : _setEnabled,
              ),
              if (filePath != null) ...[
                Text(_t('diag_file'), style: theme.textTheme.labelMedium),
                SelectableText(filePath, style: theme.textTheme.bodySmall),
                const SizedBox(height: 4),
                Text(
                  '${_t('diag_size')}: ${_sizeBytes == null ? '-' : _formatSize(_sizeBytes!)} '
                  '(${_t('diag_size_limit')} 2 x ${_formatSize(widget.log.maxFileBytes)})',
                  style: theme.textTheme.bodySmall,
                ),
              ] else
                Text(_t('diag_no_file'), style: theme.textTheme.bodySmall),
              const SizedBox(height: 12),
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    border: Border.all(color: theme.colorScheme.outlineVariant),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: lines.isEmpty
                      ? Center(child: Text(_t('diag_log_empty')))
                      : Scrollbar(
                          controller: _scroll,
                          child: ListView.builder(
                            controller: _scroll,
                            padding: const EdgeInsets.all(8),
                            itemCount: lines.length,
                            itemBuilder: (context, i) => Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: SelectableText(
                                lines[i],
                                style: const TextStyle(
                                    fontFamily: 'monospace', fontSize: 11),
                              ),
                            ),
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _t('diag_privacy'),
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 8),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: [
                  TextButton.icon(
                    onPressed: _share,
                    icon: const Icon(Icons.share, size: 18),
                    label: Text(_t('btn_diag_share')),
                  ),
                  TextButton.icon(
                    onPressed: _saveCopy,
                    icon: const Icon(Icons.save_alt, size: 18),
                    label: Text(_t('btn_diag_save')),
                  ),
                  TextButton.icon(
                    onPressed: _clear,
                    icon: const Icon(Icons.delete_outline, size: 18),
                    label: Text(_t('btn_diag_clear')),
                  ),
                  TextButton.icon(
                    onPressed: _copyStatusHistory,
                    icon: const Icon(Icons.copy, size: 18),
                    label: Text(_t('btn_copy_report')),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
