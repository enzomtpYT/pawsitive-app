import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import '../../../../core/crypto/e2ee_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../entry/domain/models/mood_score.dart';
import '../../../entry/data/datasources/backup_service.dart';
import '../../../entry/presentation/screens/categories_management_screen.dart';
import '../../../entry/presentation/screens/import_progress_screen.dart';
import '../../../entry/presentation/widgets/onboarding_dialog.dart';
import '../../../../core/network/sync_service.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import '../../../../core/network/telemetry_service.dart';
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
  final TelemetryService _telemetryService = TelemetryService.instance;
  final BackupService _backupService = BackupService();
  final BiometricService _biometricService = BiometricService.instance;
  final ReminderService _reminderService = ReminderService.instance;
  final TextEditingController _urlController = TextEditingController();
  final TextEditingController _tokenController = TextEditingController();

  bool _isSyncing = false;
  String _syncStatus = 'Not synced';
  bool _biometricLockEnabled = false;
  int _activeRemindersCount = 0;
  ServerCompatibilityResult? _serverCompat;
  bool _isCheckingCompat = false;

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
    await E2eeService.instance.boot();
    if (url.isNotEmpty && token != null && token.isNotEmpty) {
      await E2eeService.instance.checkServerRegistry(baseUrl: url, token: token);
    }
    _checkServerCompat();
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
          const SizedBox(height: 24),

          // Wearable & Heart Rate Telemetry Section
          Text(
            'Wearable & Heart Rate Telemetry',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
              color: theme.colorScheme.primary,
            ),
          ),
          const SizedBox(height: 12),
          _buildTelemetryCard(context, theme),
          const SizedBox(height: 24),

          // End-to-End Encryption (E2EE) Vault Section
          Text(
            'End-to-End Encryption',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
              color: theme.colorScheme.primary,
            ),
          ),
          const SizedBox(height: 12),
          _buildE2eeCard(context, theme),
          _buildVersionFooter(context, theme),
        ],
      ),
    );
  }

  Widget _buildTelemetryCard(BuildContext context, ThemeData theme) {
    return ValueListenableBuilder<TelemetryState>(
      valueListenable: _telemetryService.stateNotifier,
      builder: (ctx, state, _) {
        return Card(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.redAccent.withValues(alpha: 0.14),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.favorite_rounded,
                        color: Colors.redAccent,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            state.latestBpm != null
                                ? '${state.latestBpm} BPM'
                                : 'No Live Signal',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            state.batteryPercent != null
                                ? 'Battery: ${state.batteryPercent}% • ${state.ingestionPaused ? "Paused" : "Active"}'
                                : state.statusMessage,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.tonalIcon(
                      icon: Icon(
                        state.bleStreaming
                            ? Icons.bluetooth_connected_rounded
                            : Icons.bluetooth_searching_rounded,
                        size: 18,
                      ),
                      label: Text(
                        state.bleStreaming
                            ? 'Disconnect ${state.deviceName ?? "BLE"}'
                            : 'Start BLE Monitor (0x180D)',
                      ),
                      onPressed: () async {
                        final url = _urlController.text.trim();
                        final token = _tokenController.text.trim();
                        if (url.isNotEmpty) await _syncService.setBaseUrl(url);
                        if (token.isNotEmpty) await _syncService.setToken(token);
                        if (!mounted) return;
                        if (state.bleStreaming) {
                          await _telemetryService.disconnectBleDevice();
                        } else {
                          _showBleDevicePicker(this.context);
                        }
                      },
                    ),
                    OutlinedButton.icon(
                      icon: Icon(
                        state.ingestionPaused
                            ? Icons.play_arrow_rounded
                            : Icons.pause_rounded,
                        size: 18,
                      ),
                      label: Text(
                        state.ingestionPaused ? 'Resume Stream' : 'Pause Stream',
                      ),
                      onPressed: () async {
                        final messenger = ScaffoldMessenger.of(context);
                        final url = _urlController.text.trim();
                        final token = _tokenController.text.trim();
                        if (url.isNotEmpty) await _syncService.setBaseUrl(url);
                        if (token.isNotEmpty) await _syncService.setToken(token);
                        final success = await _telemetryService.setIngestionPaused(
                          !state.ingestionPaused,
                        );
                        if (!mounted) return;
                        messenger.showSnackBar(
                          SnackBar(
                            content: Text(
                              success
                                  ? (!state.ingestionPaused ? 'Telemetry Stream Paused' : 'Telemetry Stream Resumed')
                                  : 'Failed to toggle stream pause (check server connection)',
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showBleDevicePicker(BuildContext context) {
    _telemetryService.startScan();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(sheetCtx).height * 0.7,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Bluetooth LE Heart Rate Monitors',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  ValueListenableBuilder<TelemetryState>(
                    valueListenable: _telemetryService.stateNotifier,
                    builder: (_, state, __) {
                      return state.isScanning
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : IconButton(
                              icon: const Icon(Icons.refresh_rounded),
                              onPressed: () => _telemetryService.startScan(),
                            );
                    },
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Select your standard Heart Rate strap, armband, or sensor (0x180D GATT):',
                style: TextStyle(
                  fontSize: 12.5,
                  color: Theme.of(sheetCtx).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: StreamBuilder<List<ScanResult>>(
                  stream: _telemetryService.scanResults,
                  builder: (ctx, snapshot) {
                    final results = (snapshot.data ?? [])
                        .where((r) =>
                            r.device.platformName.isNotEmpty ||
                            r.advertisementData.advName.isNotEmpty)
                        .toList();

                    if (results.isEmpty) {
                      return Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.bluetooth_searching_rounded, size: 40, color: Colors.grey),
                            const SizedBox(height: 10),
                            Text(
                              'Scanning for nearby BLE devices...',
                              style: TextStyle(color: Theme.of(sheetCtx).colorScheme.onSurfaceVariant),
                            ),
                          ],
                        ),
                      );
                    }

                    return ListView.separated(
                      itemCount: results.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (ctx, index) {
                        final r = results[index];
                        final name = r.device.platformName.isNotEmpty
                            ? r.device.platformName
                            : r.advertisementData.advName;
                        final isHr = r.advertisementData.serviceUuids.contains(TelemetryService.heartRateServiceUuid);

                        return ListTile(
                          leading: Icon(
                            isHr ? Icons.favorite_rounded : Icons.bluetooth_rounded,
                            color: isHr ? Colors.redAccent : null,
                          ),
                          title: Text(name, style: const TextStyle(fontWeight: FontWeight.w600)),
                          subtitle: Text(
                            'RSSI: ${r.rssi} dBm • ${r.device.remoteId.str}',
                            style: const TextStyle(fontSize: 11),
                          ),
                          trailing: FilledButton.tonal(
                            child: const Text('Connect'),
                            onPressed: () async {
                              final messenger = ScaffoldMessenger.of(context);
                              Navigator.pop(sheetCtx);
                              final ok = await _telemetryService.connectToBleDevice(r.device);
                              if (!mounted) return;
                              messenger.showSnackBar(
                                SnackBar(
                                  content: Text(
                                    ok
                                        ? 'Connected to $name! Streaming live telemetry.'
                                        : 'Failed to connect to $name.',
                                  ),
                                ),
                              );
                            },
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    ).whenComplete(() => _telemetryService.stopScan());
  }

  Future<void> _checkServerCompat() async {
    if (!mounted) return;
    setState(() => _isCheckingCompat = true);
    final res = await _syncService.checkServerCompatibility();
    if (mounted) {
      setState(() {
        _serverCompat = res;
        _isCheckingCompat = false;
      });
    }
  }

  Widget _buildVersionFooter(BuildContext context, ThemeData theme) {
    Color badgeBg;
    Color badgeTextColor;
    Color badgeBorderColor;
    IconData badgeIcon;
    String badgeLabel;

    if (_serverCompat == null) {
      badgeBg = theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5);
      badgeTextColor = theme.colorScheme.onSurfaceVariant;
      badgeBorderColor = theme.colorScheme.outlineVariant;
      badgeIcon = Icons.hourglass_empty_rounded;
      badgeLabel = 'Checking Server...';
    } else if (!_serverCompat!.reachable) {
      badgeBg = theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5);
      badgeTextColor = theme.colorScheme.onSurfaceVariant;
      badgeBorderColor = theme.colorScheme.outlineVariant;
      badgeIcon = Icons.cloud_off_rounded;
      badgeLabel = 'Offline Mode (Local)';
    } else if (_serverCompat!.status == ServerCompatibilityStatus.match) {
      badgeBg = Colors.green.withValues(alpha: 0.12);
      badgeTextColor = Colors.green.shade700;
      badgeBorderColor = Colors.green.withValues(alpha: 0.3);
      badgeIcon = Icons.check_circle_rounded;
      badgeLabel = 'Server v${_serverCompat!.serverVersion} (Matched)';
    } else if (_serverCompat!.status == ServerCompatibilityStatus.compatible) {
      badgeBg = Colors.orange.withValues(alpha: 0.12);
      badgeTextColor = Colors.orange.shade800;
      badgeBorderColor = Colors.orange.withValues(alpha: 0.3);
      badgeIcon = Icons.sync_problem_rounded;
      badgeLabel = 'Server v${_serverCompat!.serverVersion} (Compatible)';
    } else {
      badgeBg = Colors.red.withValues(alpha: 0.12);
      badgeTextColor = Colors.red.shade700;
      badgeBorderColor = Colors.red.withValues(alpha: 0.3);
      badgeIcon = Icons.cancel_rounded;
      badgeLabel = 'Server v${_serverCompat!.serverVersion} (Mismatched)';
    }

    return Container(
      margin: const EdgeInsets.only(top: 12, bottom: 32),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.colorScheme.outlineVariant.withValues(alpha: 0.4)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                'Pawsitive App v1.2.0 (Build 4)',
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: theme.colorScheme.onSurface,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                width: 4,
                height: 4,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: theme.colorScheme.outline,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'Protocol v1',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          InkWell(
            onTap: _isCheckingCompat ? null : _checkServerCompat,
            borderRadius: BorderRadius.circular(20),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: BoxDecoration(
                color: badgeBg,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: badgeBorderColor),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(badgeIcon, size: 14, color: badgeTextColor),
                  const SizedBox(width: 6),
                  Text(
                    badgeLabel,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: badgeTextColor,
                    ),
                  ),
                  const SizedBox(width: 6),
                  _isCheckingCompat
                      ? SizedBox(
                          width: 10,
                          height: 10,
                          child: CircularProgressIndicator(
                            strokeWidth: 1.5,
                            valueColor: AlwaysStoppedAnimation<Color>(badgeTextColor),
                          ),
                        )
                      : Icon(Icons.refresh_rounded, size: 12, color: badgeTextColor),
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

  Widget _buildE2eeCard(BuildContext context, ThemeData theme) {
    return ValueListenableBuilder<VaultStatus>(
      valueListenable: E2eeService.instance.statusNotifier,
      builder: (ctx, status, _) {
        final isUnlocked = status == VaultStatus.unlocked;
        final isLocked = status == VaultStatus.locked;

        Color statusColor;
        IconData statusIcon;
        String statusTitle;
        String statusDesc;

        if (isUnlocked) {
          statusColor = Colors.green;
          statusIcon = Icons.verified_user_rounded;
          statusTitle = 'Vault Unlocked & Active';
          statusDesc =
              'Zero-knowledge encryption (AES-GCM-256). All journal notes, moods, photos, tags, categories, and reminders are stored as encrypted blobs.';
        } else if (isLocked) {
          statusColor = Colors.amber;
          statusIcon = Icons.lock_clock_rounded;
          statusTitle = 'Vault Locked';
          statusDesc =
              'An E2EE vault exists on the server for your account, but is locked on this phone. Sync is paused until unlocked to protect your privacy.';
        } else {
          statusColor = theme.colorScheme.onSurfaceVariant;
          statusIcon = Icons.lock_open_rounded;
          statusTitle = 'Vault Inactive';
          statusDesc =
              'End-to-End Encryption is not enabled. Your database administrator or self-hoster could potentially read journal entries in plaintext.';
        }

        return Card(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: 0.15),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(statusIcon, color: statusColor, size: 24),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            statusTitle,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            isUnlocked
                                ? 'E2EE AES-256 Active'
                                : isLocked
                                    ? 'Requires Passphrase / Kit'
                                    : 'Plaintext Sync',
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: statusColor,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  statusDesc,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 16),
                if (!isUnlocked && !isLocked) ...[
                  FilledButton.icon(
                    icon: const Icon(Icons.shield_rounded),
                    label: const Text('Enable E2EE Vault'),
                    onPressed: _showEnableE2eeDialog,
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.vpn_key_rounded),
                    label: const Text('Link Existing Vault'),
                    onPressed: _showLinkE2eeDialog,
                  ),
                ] else if (isLocked) ...[
                  FilledButton.icon(
                    icon: const Icon(Icons.key_rounded),
                    label: const Text('Unlock Vault'),
                    onPressed: _showUnlockE2eeDialog,
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.vpn_key_rounded),
                    label: const Text('Unlock with Recovery Kit'),
                    onPressed: _showLinkE2eeDialog,
                  ),
                ] else ...[
                  OutlinedButton.icon(
                    icon: const Icon(Icons.file_download_outlined),
                    label: const Text('Export / View Recovery Kit'),
                    onPressed: _showRecoveryKitDialog,
                  ),
                  const SizedBox(height: 8),
                  TextButton.icon(
                    icon: const Icon(Icons.lock_outline_rounded),
                    label: const Text('Lock Vault on this Device'),
                    onPressed: () async {
                      final messenger = ScaffoldMessenger.of(context);
                      await E2eeService.instance.lock();
                      if (mounted) {
                        messenger.showSnackBar(
                          const SnackBar(content: Text('Vault locked on this device.')),
                        );
                      }
                    },
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  void _showEnableE2eeDialog() {
    final passController = TextEditingController();
    final confirmController = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Enable E2EE Vault'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Choose a strong passphrase (minimum 8 characters). '
              'Save this passphrase securely — the server cannot recover your journal without it or your recovery kit.',
            ),
            const SizedBox(height: 16),
            TextField(
              controller: passController,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Passphrase',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: confirmController,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Confirm Passphrase',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              final p1 = passController.text.trim();
              final p2 = confirmController.text.trim();
              if (p1.length < 8) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  const SnackBar(content: Text('Passphrase must be at least 8 characters')),
                );
                return;
              }
              if (p1 != p2) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  const SnackBar(content: Text('Passphrases do not match')),
                );
                return;
              }
              Navigator.pop(ctx);
              setState(() {
                _isSyncing = true;
                _syncStatus = 'Encrypting & syncing...';
              });
              try {
                await _syncService.enableJournalEncryption(p1);
                if (mounted) {
                  setState(() {
                    _isSyncing = false;
                    _syncStatus = 'Vault enabled & synced!';
                  });
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('E2EE Vault created and synced!')),
                  );
                }
              } catch (e) {
                if (mounted) {
                  setState(() {
                    _isSyncing = false;
                    _syncStatus = 'Failed: $e';
                  });
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Failed to enable vault: $e')),
                  );
                }
              }
            },
            child: const Text('Enable'),
          ),
        ],
      ),
    );
  }

  void _showUnlockE2eeDialog() {
    final passController = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Unlock E2EE Vault'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Enter your vault passphrase to unlock your journal on this device:'),
            const SizedBox(height: 16),
            TextField(
              controller: passController,
              obscureText: true,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Passphrase',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              final p = passController.text.trim();
              if (p.isEmpty) return;
              Navigator.pop(ctx);
              final url = _urlController.text.trim();
              final token = _tokenController.text.trim();
              final ok = await E2eeService.instance.unlockWithPassphrase(
                baseUrl: url,
                token: token,
                passphrase: p,
              );
              if (mounted) {
                if (ok) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Vault unlocked! Synchronizing...')),
                  );
                  _triggerSync(forceFull: true);
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Incorrect passphrase or unable to reach server')),
                  );
                }
              }
            },
            child: const Text('Unlock'),
          ),
        ],
      ),
    );
  }

  void _showLinkE2eeDialog() {
    final kitController = TextEditingController();
    final passController = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Link Vault with Recovery Kit'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Paste your Recovery Kit JSON downloaded from the Web Dashboard or another device, and enter the vault passphrase:',
              ),
              const SizedBox(height: 14),
              TextField(
                controller: kitController,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Recovery Kit JSON',
                  hintText: '{"version": 1, "phrase": { ... }}',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: passController,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Passphrase',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              final kitJson = kitController.text.trim();
              final p = passController.text.trim();
              if (kitJson.isEmpty || p.isEmpty) return;
              Navigator.pop(ctx);
              final ok = await E2eeService.instance.unlockWithRecoveryKit(
                recoveryKitJson: kitJson,
                passphrase: p,
              );
              if (mounted) {
                if (ok) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Vault linked and unlocked! Syncing...')),
                  );
                  _triggerSync(forceFull: true);
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Failed to unlock with provided kit/passphrase')),
                  );
                }
              }
            },
            child: const Text('Link & Unlock'),
          ),
        ],
      ),
    );
  }

  void _showRecoveryKitDialog() async {
    final url = _urlController.text.trim();
    final token = _tokenController.text.trim();
    try {
      final normalizedBase = url.endsWith('/') ? url.substring(0, url.length - 1) : url;
      final uri = Uri.parse('$normalizedBase/api/v1/e2ee/slots');
      final res = await http.get(uri, headers: {'Authorization': 'Bearer $token'});
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        final slots = (data['slots'] as List<dynamic>?) ?? [];
        final phraseSlot = slots.firstWhere((s) => s['slot'] == 'phrase', orElse: () => null);
        if (phraseSlot != null) {
          final kit = {
            'version': 1,
            'created_at': DateTime.now().millisecondsSinceEpoch,
            'kdf': 'PBKDF2-SHA-256',
            'iterations': (phraseSlot['data']['iterations'] as num?)?.toInt() ?? 650000,
            'phrase': phraseSlot['data'],
          };
          final kitStr = const JsonEncoder.withIndent('  ').convert(kit);
          if (!mounted) return;
          showDialog(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text('Recovery Kit'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Save this JSON snippet in a password manager or secure notes:'),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Theme.of(ctx).colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: SelectableText(
                        kitStr,
                        style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton.icon(
                  icon: const Icon(Icons.copy_rounded, size: 16),
                  label: const Text('Copy JSON'),
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: kitStr));
                    ScaffoldMessenger.of(ctx).showSnackBar(
                      const SnackBar(content: Text('Recovery kit copied to clipboard')),
                    );
                  },
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Close'),
                ),
              ],
            ),
          );
          return;
        }
      }
    } catch (_) {}
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to load recovery kit from server')),
      );
    }
  }
}
