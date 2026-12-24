import 'dart:io';
import 'package:flutter/material.dart';
import '../../../../core/localization/l10n_context.dart';
import '../../data/datasources/backup_service.dart';

class ImportProgressScreen extends StatefulWidget {
  final File file;
  final VoidCallback onImportSuccess;

  const ImportProgressScreen({
    super.key,
    required this.file,
    required this.onImportSuccess,
  });

  @override
  State<ImportProgressScreen> createState() => _ImportProgressScreenState();
}

class _ImportProgressScreenState extends State<ImportProgressScreen> {
  final BackupService _backupService = BackupService();
  int _current = 0;
  int _total = 0;
  bool _isFinished = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _startImport();
  }

  Future<void> _startImport() async {
    try {
      final length = await widget.file.length();
      if (length > BackupService.maxImportFileBytes) {
        throw FormatException(
          mounted
              ? context.l10n.entryImportFileTooLarge
              : 'Selected backup file is too large (maximum allowed size is 25 MB).',
        );
      }
      final content = await widget.file.readAsString();
      final count = await _backupService.importFromJson(
        content,
        onProgress: (current, total) {
          if (mounted) {
            setState(() {
              _current = current;
              _total = total;
            });
          }
        },
      );

      if (mounted) {
        setState(() {
          _isFinished = true;
          _current = _total;
        });
        widget.onImportSuccess();
        await Future.delayed(const Duration(milliseconds: 400));
        if (mounted) {
          _showCompletionDialog(count);
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.toString();
        });
      }
    }
  }

  void _showCompletionDialog(int count) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Row(
          children: [
            const Icon(Icons.check_circle_rounded, color: Colors.green),
            const SizedBox(width: 10),
            Text(context.l10n.entryImportCompleteTitle),
          ],
        ),
        content: Text(context.l10n.entryImportSuccessCount(count)),
        actions: [
          FilledButton(
            onPressed: () {
              Navigator.pop(ctx); // Close dialog
              Navigator.pop(context); // Close ImportProgressScreen
            },
            child: Text(context.l10n.entryOkButton),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final progress = _total > 0 ? (_current / _total).clamp(0.0, 1.0) : null;

    return PopScope(
      canPop: _isFinished || _errorMessage != null,
      child: Scaffold(
        appBar: AppBar(
          title: Text(context.l10n.entryImportDataTitle),
          automaticallyImplyLeading: _isFinished || _errorMessage != null,
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: _errorMessage != null
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.error_outline_rounded,
                          color: Colors.red, size: 48),
                      const SizedBox(height: 16),
                      Text(
                        context.l10n.entryImportFailedTitle,
                        style: theme.textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _errorMessage!,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            color: theme.colorScheme.onSurfaceVariant,
                            fontSize: 13),
                      ),
                      const SizedBox(height: 24),
                      FilledButton(
                        onPressed: () => Navigator.pop(context),
                        child: Text(context.l10n.entryBackToSettings),
                      ),
                    ],
                  )
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Linear progress bar matching reference screenshot
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: SizedBox(
                          height: 6,
                          child: LinearProgressIndicator(
                            value: progress,
                            backgroundColor:
                                theme.colorScheme.surfaceContainerHighest,
                            valueColor: AlwaysStoppedAnimation<Color>(
                                theme.colorScheme.primary),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),

                      // Item count "$current / $total"
                      Text(
                        _total > 0
                            ? '$_current / $_total'
                            : context.l10n.entryReadingFile,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 18),

                      // Status label
                      Center(
                        child: Text(
                          _isFinished
                              ? context.l10n.entryFinished
                              : context.l10n.entryImportingData,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: theme.colorScheme.onSurface,
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
