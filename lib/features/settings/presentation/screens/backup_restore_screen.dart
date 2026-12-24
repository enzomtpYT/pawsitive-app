import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/localization/l10n_context.dart';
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
            Text(ctx.l10n.setABackupExportedTitle),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              ctx.l10n.setABackupSavedSize(fileSizeKb.toStringAsFixed(1)),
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
              ctx.l10n.setABackupShareHint,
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
            label: Text(ctx.l10n.setABackupShare),
            onPressed: () async {
              final ok = await _backupService.shareBackupFile(file);
              if (!ctx.mounted) return;
              if (!ok) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  SnackBar(content: Text(ctx.l10n.setABackupShareUnavailable)),
                );
              }
            },
          ),
          TextButton.icon(
            icon: const Icon(Icons.copy_rounded, size: 16),
            label: Text(ctx.l10n.setABackupCopyPath),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: file.path));
              ScaffoldMessenger.of(ctx).showSnackBar(
                SnackBar(content: Text(ctx.l10n.setABackupPathCopied)),
              );
            },
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(ctx.l10n.setABackupOk),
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
              v2
                  ? context.l10n.setABackupSavedV2
                  : context.l10n.setABackupSavedV1,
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
        SnackBar(content: Text(context.l10n.setABackupExportError('$e'))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.setABackupTitle)),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
            16, 12, 16, 16 + MediaQuery.paddingOf(context).bottom),
        children: [
          Card(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    context.l10n.setABackupPortableTitle,
                    style: theme.textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    context.l10n.setABackupPortableDesc,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.tonalIcon(
                    icon: const Icon(Icons.folder_open_rounded),
                    label: Text(context.l10n.setABackupImportButton),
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
                          SnackBar(
                              content: Text(
                                  context.l10n.setABackupImportError('$e'))),
                        );
                      }
                    },
                  ),
                  const SizedBox(height: 10),
                  FilledButton.icon(
                    icon: const Icon(Icons.file_download_rounded),
                    label: Text(context.l10n.setABackupExportV2Button),
                    onPressed: () => _exportBackup(v2: true),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.code_rounded),
                    label: Text(context.l10n.setABackupExportV1Button),
                    onPressed: () => _exportBackup(v2: false),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
            child: ListTile(
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
              leading:
                  Icon(Icons.tune_rounded, color: theme.colorScheme.primary),
              title: Text(
                context.l10n.setABackupSetupWizardTitle,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle: Text(context.l10n.setABackupSetupWizardSubtitle),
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
