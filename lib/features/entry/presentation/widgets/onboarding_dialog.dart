import 'package:flutter/material.dart';
import '../../../../core/localization/l10n_context.dart';
import '../../data/datasources/backup_service.dart';
import '../../data/datasources/template_loader_service.dart';

class OnboardingDialog extends StatefulWidget {
  final VoidCallback onCompleted;

  const OnboardingDialog({
    super.key,
    required this.onCompleted,
  });

  static Future<void> show(BuildContext context,
      {required VoidCallback onCompleted}) {
    return showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => PopScope(
        canPop: false,
        child: OnboardingDialog(onCompleted: onCompleted),
      ),
    );
  }

  @override
  State<OnboardingDialog> createState() => _OnboardingDialogState();
}

class _OnboardingDialogState extends State<OnboardingDialog> {
  bool _isLoading = false;
  String? _statusMessage;

  Future<void> _importBackup() async {
    final l10n = context.l10n;
    setState(() {
      _isLoading = true;
      _statusMessage = l10n.entrySelectingBackupFile;
    });
    try {
      final importedCount = await BackupService().pickAndImportBackup();
      if (importedCount != null && importedCount > 0) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
                content: Text(l10n.entryImportSuccessCount(importedCount))),
          );
          widget.onCompleted();
          Navigator.of(context).pop();
        }
      } else {
        if (mounted) {
          setState(() {
            _isLoading = false;
            _statusMessage = null;
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _statusMessage = l10n.entryImportError('$e');
        });
      }
    }
  }

  Future<void> _importTemplates() async {
    final l10n = context.l10n;
    final langCode = Localizations.localeOf(context).languageCode;
    setState(() {
      _isLoading = true;
      _statusMessage = l10n.entryLoadingStarterTemplates;
    });
    try {
      final count = await TemplateLoaderService().importAllStarterTemplates(
        languageCode: langCode,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.entryLoadedStarterTags(count))),
        );
        widget.onCompleted();
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _statusMessage = l10n.entryErrorLoadingTemplates('$e');
        });
      }
    }
  }

  void _startBlank() {
    widget.onCompleted();
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.88;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 440,
          maxHeight: maxHeight,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primaryContainer,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.palette_rounded,
                    color: theme.colorScheme.onPrimaryContainer,
                    size: 32,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                l10n.entryWelcomeTitle,
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                l10n.entryOnboardingSubtitle,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 24),
              if (_isLoading) ...[
                Center(
                  child: Column(
                    children: [
                      const CircularProgressIndicator(),
                      const SizedBox(height: 16),
                      Text(
                        _statusMessage ?? l10n.entryProcessing,
                        style: theme.textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ] else ...[
                // Option 1: Import Backup
                _buildOptionTile(
                  context: context,
                  icon: Icons.folder_open_rounded,
                  iconBgColor: theme.colorScheme.primaryContainer,
                  iconColor: theme.colorScheme.onPrimaryContainer,
                  title: l10n.entryImportBackupTitle,
                  subtitle: l10n.entryImportBackupSubtitle,
                  onTap: _importBackup,
                ),
                const SizedBox(height: 12),

                // Option 2: Starter Templates
                _buildOptionTile(
                  context: context,
                  icon: Icons.auto_awesome_rounded,
                  iconBgColor: theme.colorScheme.secondaryContainer,
                  iconColor: theme.colorScheme.onSecondaryContainer,
                  title: l10n.entryLoadStarterTitle,
                  subtitle: l10n.entryLoadStarterSubtitle,
                  onTap: _importTemplates,
                ),
                const SizedBox(height: 12),

                // Option 3: Start Blank
                _buildOptionTile(
                  context: context,
                  icon: Icons.edit_note_rounded,
                  iconBgColor: theme.colorScheme.tertiaryContainer,
                  iconColor: theme.colorScheme.onTertiaryContainer,
                  title: l10n.entryStartBlankTitle,
                  subtitle: l10n.entryStartBlankSubtitle,
                  onTap: _startBlank,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOptionTile({
    required BuildContext context,
    required IconData icon,
    required Color iconBgColor,
    required Color iconColor,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          border: Border.all(color: theme.colorScheme.outlineVariant),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: iconBgColor,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: iconColor, size: 24),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              Icons.chevron_right_rounded,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}
