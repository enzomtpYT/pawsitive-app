import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../../../core/crypto/e2ee_service.dart';
import '../../../../core/health/health_connect_service.dart';
import '../../../../core/network/sync_service.dart';
import '../../../../core/notifications/reminder_service.dart';
import '../../../../core/security/biometric_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../entry/domain/models/mood_score.dart';
import '../../../entry/presentation/screens/categories_management_screen.dart';
import '../../../reminders/presentation/screens/daily_reminders_screen.dart';
import 'account_security_screen.dart';
import 'appearance_screen.dart';
import 'backup_restore_screen.dart';
import 'cloud_sync_screen.dart';
import 'e2ee_vault_screen.dart';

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

class _SettingsScreenState extends State<SettingsScreen>
    with AutomaticKeepAliveClientMixin {
  final SyncService _syncService = SyncService.instance;
  final BiometricService _biometricService = BiometricService.instance;
  final ReminderService _reminderService = ReminderService.instance;
  final HealthConnectService _healthConnectService = HealthConnectService.instance;

  @override
  bool get wantKeepAlive => true;

  bool _biometricLockEnabled = false;
  bool _blockScreenshotsEnabled = false;
  bool _healthConnectEnabled = false;
  bool _isImportingHealth = false;
  int? _healthLastImportMs;
  HealthConnectAvailability _healthAvailability = HealthConnectAvailability.unavailable;
  int _activeRemindersCount = 0;
  String _serverUrl = '';
  int _lastSyncTs = 0;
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
    final lastTs = await _syncService.getLastSync();
    final lockEnabled = await _biometricService.isLockEnabled();
    final blockScreenshots = await _biometricService.isScreenshotBlockingEnabled();
    final hcEnabled = await _healthConnectService.isEnabled();
    final hcAvail = await _healthConnectService.checkAvailability();
    final hcLastMs = await _healthConnectService.getLastImportMs();
    final reminders = await _reminderService.getReminders();
    final activeCount = reminders.where((r) => r.isEnabled).length;
    await E2eeService.instance.boot();
    if (url.isNotEmpty && token != null && token.isNotEmpty) {
      await E2eeService.instance.checkServerRegistry(baseUrl: url, token: token);
    }
    _checkServerCompat();
    if (mounted) {
      setState(() {
        _serverUrl = url;
        _lastSyncTs = lastTs;
        _biometricLockEnabled = lockEnabled;
        _blockScreenshotsEnabled = blockScreenshots;
        _healthConnectEnabled = hcEnabled;
        _healthAvailability = hcAvail;
        _healthLastImportMs = hcLastMs;
        _activeRemindersCount = activeCount;
      });
    }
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

  Future<void> _toggleBiometricLock(bool enable) async {
    if (enable) {
      final available = await _biometricService.isBiometricAvailable();
      if (!available) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Biometrics or device credentials not available on this device'),
            ),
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
    } else {
      // H9: Require biometric re-authentication before disabling app lock
      final authenticated = await _biometricService.authenticate(
        reason: 'Authenticate to disable biometric app lock',
      );
      if (!authenticated) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Authentication failed. Lock remains enabled.')),
          );
        }
        return;
      }
    }

    await _biometricService.setLockEnabled(enable);
    final effectiveBlock = await _biometricService.isScreenshotBlockingEnabled();
    if (mounted) {
      setState(() {
        _biometricLockEnabled = enable;
        _blockScreenshotsEnabled = effectiveBlock;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(enable ? 'Biometric app lock enabled' : 'Biometric app lock disabled'),
        ),
      );
    }
  }

  bool get _isIos => defaultTargetPlatform == TargetPlatform.iOS;
  String get _healthPlatformName => _isIos ? 'Apple Health' : 'Health Connect';

  Future<void> _toggleBlockScreenshots(bool enable) async {
    await _biometricService.setScreenshotBlockingEnabled(enable);
    if (mounted) {
      setState(() => _blockScreenshotsEnabled = enable);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            enable
                ? (_isIos
                    ? 'Privacy screen enabled for App Switcher & screen recording'
                    : 'Screenshots & screen capture blocked')
                : (_isIos
                    ? 'Privacy screen disabled'
                    : 'Screenshots allowed in Pawsitive'),
          ),
        ),
      );
    }
  }

  Future<void> _toggleHealthConnect(bool enable) async {
    if (enable) {
      final avail = await _healthConnectService.checkAvailability();
      if (avail != HealthConnectAvailability.available) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                avail == HealthConnectAvailability.updateRequired
                    ? 'Please install or update Android Health Connect first.'
                    : '$_healthPlatformName is not available on this device.',
              ),
            ),
          );
        }
        return;
      }
      final granted = await _healthConnectService.requestPermissions();
      if (!granted) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('$_healthPlatformName read permissions were not granted.'),
            ),
          );
        }
        return;
      }
      await _healthConnectService.setEnabled(true);
      if (mounted) setState(() => _healthConnectEnabled = true);
      await _importHealthConnectNow();
    } else {
      await _healthConnectService.setEnabled(false);
      if (mounted) {
        setState(() => _healthConnectEnabled = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$_healthPlatformName auto-import disabled')),
        );
      }
    }
  }

  Future<void> _importHealthConnectNow({int days = 7}) async {
    if (_isImportingHealth) return;
    setState(() => _isImportingHealth = true);
    try {
      final result = await _healthConnectService.importRecentDays(days: days);
      final lastMs = await _healthConnectService.getLastImportMs();
      if (result.entriesUpdated > 0) {
        widget.onDataChanged();
      }
      if (mounted) {
        setState(() {
          _healthLastImportMs = lastMs;
          _isImportingHealth = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              result.daysWithData > 0
                  ? 'Imported ${result.daysWithData} day(s) from $_healthPlatformName (${result.entriesUpdated} entry updated)'
                  : 'No $_healthPlatformName sleep, step, or HRV records found in the last $days days.',
            ),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isImportingHealth = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to read $_healthPlatformName data.')),
        );
      }
    }
  }

  Future<void> _pickHealthImportRange() async {
    final days = await showModalBottomSheet<int>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Import Health History',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                ),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.today_rounded),
              title: const Text('Last 7 days'),
              onTap: () => Navigator.pop(ctx, 7),
            ),
            ListTile(
              leading: const Icon(Icons.date_range_rounded),
              title: const Text('Last 30 days'),
              subtitle: const Text('Standard Health Connect history limit'),
              onTap: () => Navigator.pop(ctx, 30),
            ),
            ListTile(
              leading: const Icon(Icons.calendar_month_rounded),
              title: const Text('Last 90 days'),
              subtitle: const Text('Requires historical access if older than 30 days'),
              onTap: () => Navigator.pop(ctx, 90),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (days != null && mounted) {
      await _importHealthConnectNow(days: days);
    }
  }

  String _healthConnectSubtitle() {
    if (_healthAvailability == HealthConnectAvailability.updateRequired) {
      return 'Health Connect update required';
    }
    if (_healthAvailability == HealthConnectAvailability.unavailable) {
      return _isIos
          ? 'Sleep, steps, calories & HRV (Apple Health)'
          : 'Sleep, steps, calories & HRV (Android Health Connect)';
    }
    if (!_healthConnectEnabled) {
      return 'Opt-in import of sleep, steps, resting HR & HRV';
    }
    if (_healthLastImportMs == null) {
      return 'Enabled · Ready to import';
    }
    final dt = DateTime.fromMillisecondsSinceEpoch(_healthLastImportMs!).toLocal();
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return 'Enabled · Last import ${dt.month}/${dt.day} $hh:$mm';
  }

  String _themeLabel(AppThemeMode mode) => switch (mode) {
        AppThemeMode.system => 'System',
        AppThemeMode.light => 'Light',
        AppThemeMode.dark => 'Dark',
        AppThemeMode.amoled => 'AMOLED',
      };

  String _syncSummary() {
    if (_serverUrl.trim().isEmpty) return 'Not configured';
    if (_lastSyncTs <= 0) return 'Configured · Never synced';
    final dt = DateTime.fromMillisecondsSinceEpoch(_lastSyncTs).toLocal();
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return 'Synced ${dt.month}/${dt.day} $hh:$mm';
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        children: [
          _buildSectionHeader(theme, 'Personalization'),
          Card(
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
            child: Column(
              children: [
                _buildNavTile(
                  context,
                  icon: Icons.palette_rounded,
                  title: 'Appearance',
                  subtitle: '${_themeLabel(widget.currentThemeMode)} · ${widget.currentPalette.name}',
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
                Divider(height: 1, indent: 68, color: scheme.outlineVariant.withValues(alpha: 0.4)),
                _buildNavTile(
                  context,
                  icon: Icons.category_rounded,
                  title: 'Tags & Categories',
                  subtitle: 'Activities, emotions, counter & duration habits',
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
                Divider(height: 1, indent: 68, color: scheme.outlineVariant.withValues(alpha: 0.4)),
                _buildNavTile(
                  context,
                  icon: Icons.alarm_rounded,
                  title: 'Daily Reminders',
                  subtitle: _activeRemindersCount > 0
                      ? '$_activeRemindersCount active reminder${_activeRemindersCount > 1 ? 's' : ''}'
                      : 'Off',
                  onTap: () async {
                    await Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const DailyRemindersScreen()),
                    );
                    _loadSettings();
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          _buildSectionHeader(theme, 'Sync & Security'),
          Card(
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
            child: Column(
              children: [
                _buildNavTile(
                  context,
                  icon: Icons.cloud_sync_rounded,
                  title: 'Cloud Sync',
                  subtitle: _syncSummary(),
                  onTap: () async {
                    await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => CloudSyncScreen(onDataChanged: widget.onDataChanged),
                      ),
                    );
                    _loadSettings();
                  },
                ),
                Divider(height: 1, indent: 68, color: scheme.outlineVariant.withValues(alpha: 0.4)),
                ValueListenableBuilder<VaultStatus>(
                  valueListenable: E2eeService.instance.statusNotifier,
                  builder: (ctx, status, _) {
                    final String label = switch (status) {
                      VaultStatus.unlocked => 'Unlocked · AES-256-GCM',
                      VaultStatus.locked => 'Locked · Passphrase required',
                      VaultStatus.off => 'Inactive · Plaintext sync',
                    };
                    final Color badgeColor = switch (status) {
                      VaultStatus.unlocked => Colors.green,
                      VaultStatus.locked => Colors.amber,
                      VaultStatus.off => scheme.onSurfaceVariant,
                    };
                    return _buildNavTile(
                      context,
                      icon: status == VaultStatus.unlocked
                          ? Icons.verified_user_rounded
                          : Icons.enhanced_encryption_rounded,
                      title: 'End-to-End Encryption',
                      subtitle: label,
                      subtitleColor: status == VaultStatus.off ? null : badgeColor,
                      onTap: () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => E2eeVaultScreen(onDataChanged: widget.onDataChanged),
                          ),
                        );
                        _loadSettings();
                      },
                    );
                  },
                ),
                Divider(height: 1, indent: 68, color: scheme.outlineVariant.withValues(alpha: 0.4)),
                _buildNavTile(
                  context,
                  icon: Icons.vpn_key_rounded,
                  title: 'Tokens & Sessions',
                  subtitle: 'Manage Personal Access Tokens & active sessions',
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const AccountSecurityScreen()),
                    );
                  },
                ),
                Divider(height: 1, indent: 68, color: scheme.outlineVariant.withValues(alpha: 0.4)),
                SwitchListTile(
                  secondary: Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: scheme.primaryContainer,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.fingerprint_rounded,
                      color: scheme.onPrimaryContainer,
                      size: 20,
                    ),
                  ),
                  title: const Text(
                    'Biometric App Lock',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: const Text('Require fingerprint, face, or PIN on open'),
                  value: _biometricLockEnabled,
                  onChanged: _toggleBiometricLock,
                ),
                Divider(height: 1, indent: 68, color: scheme.outlineVariant.withValues(alpha: 0.4)),
                SwitchListTile(
                  secondary: Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: scheme.secondaryContainer,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.screenshot_monitor_rounded,
                      color: scheme.onSecondaryContainer,
                      size: 20,
                    ),
                  ),
                  title: Text(
                    _isIos ? 'Privacy Screen' : 'Block Screenshots',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    _isIos
                        ? 'Blur journal in App Switcher & during screen recording'
                        : 'Prevent screenshots & screen recording on this device',
                  ),
                  value: _blockScreenshotsEnabled,
                  onChanged: _toggleBlockScreenshots,
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          _buildSectionHeader(theme, 'Data'),
          Card(
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
            child: Column(
              children: [
                SwitchListTile(
                  secondary: Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: scheme.primaryContainer,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.health_and_safety_rounded,
                      color: scheme.onPrimaryContainer,
                      size: 20,
                    ),
                  ),
                  title: Text(
                    _healthPlatformName,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    _healthConnectSubtitle(),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  value: _healthConnectEnabled,
                  onChanged: _toggleHealthConnect,
                ),
                if (_healthConnectEnabled) ...[
                  Divider(height: 1, indent: 68, color: scheme.outlineVariant.withValues(alpha: 0.4)),
                  ListTile(
                    leading: const SizedBox(width: 38),
                    title: const Text(
                      'Import Health Data',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: const Text(
                      'Auto-syncs daily (24h cooldown). Tap for 7d / 30d / 90d range.',
                      style: TextStyle(fontSize: 12),
                    ),
                    onTap: _isImportingHealth ? null : _pickHealthImportRange,
                    trailing: _isImportingHealth
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : FilledButton.tonal(
                            onPressed: () => _importHealthConnectNow(days: 7),
                            child: const Text('Sync Now'),
                          ),
                  ),
                ],
                Divider(height: 1, indent: 68, color: scheme.outlineVariant.withValues(alpha: 0.4)),
                _buildNavTile(
                  context,
                  icon: Icons.folder_zip_outlined,
                  title: 'Backup & Restore',
                  subtitle: 'Import or export portable JSON backups & setup wizard',
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => BackupRestoreScreen(onDataChanged: widget.onDataChanged),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          _buildVersionFooter(context, theme),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(ThemeData theme, String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        title,
        style: theme.textTheme.labelLarge?.copyWith(
          fontWeight: FontWeight.bold,
          color: theme.colorScheme.primary,
          letterSpacing: 0.2,
        ),
      ),
    );
  }

  Widget _buildNavTile(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    Color? subtitleColor,
    required VoidCallback onTap,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      leading: Container(
        padding: const EdgeInsets.all(9),
        decoration: BoxDecoration(
          color: scheme.primaryContainer,
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: scheme.onPrimaryContainer, size: 20),
      ),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Text(
        subtitle,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: subtitleColor != null
            ? TextStyle(color: subtitleColor, fontWeight: FontWeight.w600)
            : null,
      ),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: onTap,
    );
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
      badgeTextColor = Colors.green.shade600;
      badgeBorderColor = Colors.green.withValues(alpha: 0.3);
      badgeIcon = Icons.check_circle_rounded;
      badgeLabel = 'Server v${_serverCompat!.serverVersion} (Matched)';
    } else if (_serverCompat!.status == ServerCompatibilityStatus.compatible) {
      badgeBg = Colors.orange.withValues(alpha: 0.12);
      badgeTextColor = Colors.orange.shade700;
      badgeBorderColor = Colors.orange.withValues(alpha: 0.3);
      badgeIcon = Icons.sync_problem_rounded;
      badgeLabel = 'Server v${_serverCompat!.serverVersion} (Compatible)';
    } else {
      badgeBg = Colors.red.withValues(alpha: 0.12);
      badgeTextColor = Colors.red.shade600;
      badgeBorderColor = Colors.red.withValues(alpha: 0.3);
      badgeIcon = Icons.cancel_rounded;
      badgeLabel = 'Server v${_serverCompat!.serverVersion} (Mismatched)';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: theme.colorScheme.outlineVariant.withValues(alpha: 0.4)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                'Pawsitive App v1.3.0 (Build 5)',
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
}
