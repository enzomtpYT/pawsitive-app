import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../entry/domain/models/mood_score.dart';
import '../../../entry/data/datasources/backup_service.dart';
import '../../../entry/presentation/screens/categories_management_screen.dart';
import '../../../entry/presentation/screens/import_progress_screen.dart';
import '../../../entry/presentation/widgets/onboarding_dialog.dart';
import '../../../../core/network/sync_service.dart';
import '../../../../core/security/biometric_service.dart';
import '../../../../core/notifications/reminder_service.dart';
import '../../../reminders/presentation/screens/daily_reminders_screen.dart';
import 'appearance_screen.dart';

class SettingsScreen extends StatefulWidget {
  final AppThemeMode currentThemeMode;
  final ValueChanged<AppThemeMode> onThemeModeChanged;
  final MoodPalette currentPalette;
  final ValueChanged<MoodPalette> onPaletteChanged;
  final VoidCallback onDataChanged;

  const SettingsScreen({
    super.key,
    required this.currentThemeMode,
    required this.onThemeModeChanged,
    required this.currentPalette,
    required this.onPaletteChanged,
    required this.onDataChanged,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final SyncService _syncService = SyncService();
  final BackupService _backupService = BackupService();
  final BiometricService _biometricService = BiometricService.instance;
  final ReminderService _reminderService = ReminderService.instance;
  final TextEditingController _urlController = TextEditingController();
  final TextEditingController _tokenController = TextEditingController();

  bool _isSyncing = false;
  String _syncStatus = 'Not synced';
  bool _biometricLockEnabled = false;
  int _activeRemindersCount = 0;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final url = await _syncService.getBaseUrl();
    final token = await _syncService.getToken();
    final lockEnabled = await _biometricService.isLockEnabled();
    final reminders = await _reminderService.getReminders();
    final activeCount = reminders.where((r) => r.isEnabled).length;
    if (mounted) {
      setState(() {
        _urlController.text = url;
        _tokenController.text = token ?? '';
        _biometricLockEnabled = lockEnabled;
        _activeRemindersCount = activeCount;
      });
    }
  }

  Future<void> _toggleBiometricLock(bool enable) async {
    if (enable) {
      final available = await _biometricService.isBiometricAvailable();
      if (!available) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Biometrics or device credentials not available on this device')),
          );
        }
        return;
      }

      final authenticated = await _biometricService.authenticate(
        reason: 'Authenticate to enable biometric app lock',
      );
      if (!authenticated) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Authentication failed. Lock not enabled.')),
          );
        }
        return;
      }
    }

    await _biometricService.setLockEnabled(enable);
    if (mounted) {
      setState(() {
        _biometricLockEnabled = enable;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(enable ? 'Biometric app lock enabled' : 'Biometric app lock disabled')),
      );
    }
  }

  @override
  void dispose() {
    _urlController.dispose();
    _tokenController.dispose();
    super.dispose();
  }

  Future<void> _triggerSync({bool forceFull = false}) async {
    final url = _urlController.text.trim();
    final token = _tokenController.text.trim();
    if (url.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter your Server URL in Cloud Sync settings.')),
      );
      return;
    }
    if (token.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter your Auth Token / API Key.')),
      );
      return;
    }
    await _syncService.setBaseUrl(url);
    await _syncService.setToken(token);

    setState(() {
      _isSyncing = true;
      _syncStatus = forceFull ? 'Full Syncing...' : 'Syncing...';
    });

    try {
      final result = await _syncService.syncNow(forceFullSync: forceFull);
      final success = result.success;
      if (mounted) {
        setState(() {
          _isSyncing = false;
          _syncStatus = success ? 'Sync Complete!' : 'Sync Failed';
        });
        if (success) {
          widget.onDataChanged();
          await _loadSettings();
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  forceFull
                      ? 'Full sync complete! All entries and settings synchronized.'
                      : 'Sync successful! Entries updated.',
                ),
              ),
            );
          }
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSyncing = false;
          _syncStatus = 'Error: $e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
      ),
      body: ListView(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 16,
          bottom: 40 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          // Customization Section
          Text(
            'Customization',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
              color: theme.colorScheme.primary,
            ),
          ),
          const SizedBox(height: 12),

          // Appearance Sub-menu
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
            child: ListTile(
              leading: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.palette_rounded, color: theme.colorScheme.onPrimaryContainer),
              ),
              title: const Text('Appearance', style: TextStyle(fontWeight: FontWeight.bold)),
              subtitle: const Text('Theme mode, AMOLED, and mood palettes'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => AppearanceScreen(
                      currentThemeMode: widget.currentThemeMode,
                      onThemeModeChanged: widget.onThemeModeChanged,
                      currentPalette: widget.currentPalette,
                      onPaletteChanged: widget.onPaletteChanged,
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 8),

          // Tags & Categories Sub-menu
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
            child: ListTile(
              leading: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.category_rounded, color: theme.colorScheme.onPrimaryContainer),
              ),
              title: const Text('Tags & Categories', style: TextStyle(fontWeight: FontWeight.bold)),
              subtitle: const Text('Add, edit, or remove custom emotions, activities & habits'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => CategoriesManagementScreen(
                      onModified: widget.onDataChanged,
                    ),
                  ),
                );
              },
            ),
          ),
          // Security Section
          Text(
            'Security',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
              color: theme.colorScheme.primary,
            ),
          ),
          const SizedBox(height: 12),
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
            child: SwitchListTile(
              secondary: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.fingerprint_rounded, color: theme.colorScheme.onPrimaryContainer),
              ),
              title: const Text('Biometric App Lock', style: TextStyle(fontWeight: FontWeight.bold)),
              subtitle: const Text('Require fingerprint, face, or PIN to open the app'),
              value: _biometricLockEnabled,
              onChanged: _toggleBiometricLock,
            ),
          ),
          const SizedBox(height: 24),

          // Reminders Section
          Text(
            'Reminders',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
              color: theme.colorScheme.primary,
            ),
          ),
          const SizedBox(height: 12),
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
            child: ListTile(
              leading: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.alarm_rounded, color: theme.colorScheme.onPrimaryContainer),
              ),
              title: const Text('Daily Reminders', style: TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text(
                _activeRemindersCount > 0
                    ? '$_activeRemindersCount active reminder${_activeRemindersCount > 1 ? 's' : ''}'
                    : 'Disabled',
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const DailyRemindersScreen()),
                );
                _loadSettings();
              },
            ),
          ),
          const SizedBox(height: 24),

          // Backup / Restore Section
          Text(
            'Backup / Restore',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
              color: theme.colorScheme.primary,
            ),
          ),
          const SizedBox(height: 12),
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Import or export your complete journal, moods, and categories as standard JSON files.',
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
                  OutlinedButton.icon(
                    icon: const Icon(Icons.file_download_rounded),
                    label: const Text('Export JSON Backup'),
                    onPressed: () async {
                      try {
                        final file = await _backupService.exportToFile();
                        if (!context.mounted) return;
                        _showExportSuccessDialog(file);
                      } catch (e) {
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Export error: $e')),
                        );
                      }
                    },
                  ),
                  const SizedBox(height: 10),
                  TextButton.icon(
                    icon: const Icon(Icons.tune_rounded),
                    label: const Text('Re-run Initial Setup Wizard'),
                    onPressed: () {
                      OnboardingDialog.show(
                        context,
                        onCompleted: widget.onDataChanged,
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),

          // Cloud Sync Section
          Text(
            'Cloud Sync',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
              color: theme.colorScheme.primary,
            ),
          ),
          const SizedBox(height: 12),
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                children: [
                  TextField(
                    controller: _urlController,
                    decoration: InputDecoration(
                      labelText: 'Server URL',
                      hintText: 'https://api.yourdomain.com',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _tokenController,
                    obscureText: true,
                    decoration: InputDecoration(
                      labelText: 'Auth Token / API Key',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          _syncStatus,
                          style: TextStyle(
                            color: _syncStatus.contains('Complete')
                                ? Colors.green
                                : theme.colorScheme.onSurfaceVariant,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          OutlinedButton.icon(
                            onPressed: _isSyncing ? null : () => _triggerSync(forceFull: true),
                            icon: const Icon(Icons.cloud_upload_rounded, size: 18),
                            label: const Text('Full Sync'),
                          ),
                          const SizedBox(width: 8),
                          FilledButton.icon(
                            onPressed: _isSyncing ? null : () => _triggerSync(forceFull: false),
                            icon: _isSyncing
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(strokeWidth: 2),
                                  )
                                : const Icon(Icons.sync_rounded),
                            label: const Text('Sync Now'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }


  void _showExportSuccessDialog(File file) async {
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
              child: Icon(Icons.check_circle_outline_rounded, color: Theme.of(ctx).colorScheme.onPrimaryContainer),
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
              'Your Pawsitive backup file has been saved to device storage (${fileSizeKb.toStringAsFixed(1)} KB):',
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
              'You can find this file in your Downloads or device file manager.',
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(ctx).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        actions: [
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
}
