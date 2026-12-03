import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../entry/data/datasources/backup_service.dart';
import '../../../entry/presentation/screens/import_progress_screen.dart';
import '../../../entry/presentation/widgets/onboarding_dialog.dart';

class BackupRestoreScreen extends StatefulWidget {
  final VoidCallback onDataChanged;

  const BackupRestoreScreen({
    super.key,
    required this.onDataChanged,
  });

  @override
  State<BackupRestoreScreen> createState() => _BackupRestoreScreenState();
}

class _BackupRestoreScreenState extends State<BackupRestoreScreen> {
  final BackupService _backupService = BackupService();

  Future<void> _showExportSuccessDialog(File file) async {
    final length = await file.length();
    final fileSizeKb = length / 1024;
    if (!mounted) return;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Theme.of(ctx).colorScheme.primaryContainer,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.check_circle_outline_rounded,
                color: Theme.of(ctx).colorScheme.onPrimaryContainer,
              ),
            ),
            const SizedBox(width: 12),
            const Text('Backup Exported'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Your Pawsitive backup file has been saved (${fileSizeKb.toStringAsFixed(1)} KB):',
              style: Theme.of(ctx).textTheme.bodyMedium,
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(ctx).colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(12),
              ),
              child: SelectableText(
                file.path,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'You can share this backup or save a copy to your device storage.',
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(ctx).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        actions: [
          TextButton.icon(
            icon: const Icon(Icons.share_rounded, size: 16),
            label: const Text('Share'),
            onPressed: () async {
              final ok = await _backupService.shareBackupFile(file);
              if (!ctx.mounted) return;
              if (!ok) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  const SnackBar(content: Text('Share sheet unavailable; copy file path instead')),
                );
              }
            },
          ),
          TextButton.icon(
            icon: const Icon(Icons.copy_rounded, size: 16),
            label: const Text('Copy Path'),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: file.path));
              ScaffoldMessenger.of(ctx).showSnackBar(
                const SnackBar(content: Text('File path copied to clipboard')),
              );
            },
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  Future<void> _exportBackup({required bool v2}) async {
    try {
      // Prefer native Android Storage Access Framework (SAF) save dialog when available
      final savedViaSaf = await _backupService.saveBackupViaSaf(v2: v2);
      if (savedViaSaf) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              v2 ? 'Full V2 backup saved to chosen location!' : 'Legacy V1 JSON backup saved!',
            ),
          ),
        );
        return;
      }

      // Fallback to Scoped-Storage-safe app exports directory + FileProvider Share Sheet
      final file = await _backupService.exportToFile(v2: v2);
      if (!mounted) return;
      await _showExportSuccessDialog(file);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Export error: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Backup & Restore')),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, 12, 16, 16 + MediaQuery.paddingOf(context).bottom),
        children: [
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Portable JSON Backups',
                    style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Import or export your complete journal, moods, tags, habits, and categories as standard JSON files.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.tonalIcon(
                    icon: const Icon(Icons.folder_open_rounded),
                    label: const Text('Pick & Import Backup File'),
                    onPressed: () async {
                      try {
                        final file = await _backupService.pickBackupFile();
                        if (!context.mounted || file == null) return;
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => ImportProgressScreen(
                              file: file,
                              onImportSuccess: widget.onDataChanged,
                            ),
                          ),
                        );
                      } catch (e) {
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Import error: $e')),
                        );
                      }
                    },
                  ),
                  const SizedBox(height: 10),
                  FilledButton.icon(
                    icon: const Icon(Icons.file_download_rounded),
                    label: const Text('Export Full Backup (V2)'),
                    onPressed: () => _exportBackup(v2: true),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.code_rounded),
                    label: const Text('Export Standard JSON (Legacy V1)'),
                    onPressed: () => _exportBackup(v2: false),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
              leading: Icon(Icons.tune_rounded, color: theme.colorScheme.primary),
              title: const Text('Initial Setup Wizard', style: TextStyle(fontWeight: FontWeight.bold)),
              subtitle: const Text('Re-import starter categories and mood templates'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () {
                OnboardingDialog.show(
                  context,
                  onCompleted: widget.onDataChanged,
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
