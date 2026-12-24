import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../../../core/localization/locale_controller.dart';
import '../../../../core/localization/l10n_context.dart';
import '../../../../l10n/app_localizations.dart';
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
  final HealthConnectService _healthConnectService =
      HealthConnectService.instance;

  @override
  bool get wantKeepAlive => true;

  bool _biometricLockEnabled = false;
  bool _blockScreenshotsEnabled = false;
  bool _healthConnectEnabled = false;
  bool _isImportingHealth = false;
  int? _healthLastImportMs;
  HealthConnectAvailability _healthAvailability =
      HealthConnectAvailability.unavailable;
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
    final blockScreenshots =
        await _biometricService.isScreenshotBlockingEnabled();
    final hcEnabled = await _healthConnectService.isEnabled();
    final hcAvail = await _healthConnectService.checkAvailability();
    final hcLastMs = await _healthConnectService.getLastImportMs();
    final reminders = await _reminderService.getReminders();
    final activeCount = reminders.where((r) => r.isEnabled).length;
    await E2eeService.instance.boot();
    if (url.isNotEmpty && token != null && token.isNotEmpty) {
      await E2eeService.instance
          .checkServerRegistry(baseUrl: url, token: token);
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
    final l10n = context.l10n;
    if (enable) {
      final available = await _biometricService.isBiometricAvailable();
      if (!available) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(l10n.setBBiometricsUnavailable)),
          );
        }
        return;
      }

      final authenticated = await _biometricService.authenticate(
        reason: l10n.setBAuthReasonEnable,
      );
      if (!authenticated) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(l10n.setBAuthFailedNotEnabled)),
          );
        }
        return;
      }
    } else {
      // H9: Require biometric re-authentication before disabling app lock
      final authenticated = await _biometricService.authenticate(
        reason: l10n.setBAuthReasonDisable,
      );
      if (!authenticated) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(l10n.setBAuthFailedRemainsEnabled)),
          );
        }
        return;
      }
    }

    await _biometricService.setLockEnabled(enable);
    final effectiveBlock =
        await _biometricService.isScreenshotBlockingEnabled();
    if (mounted) {
      setState(() {
        _biometricLockEnabled = enable;
        _blockScreenshotsEnabled = effectiveBlock;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(enable ? l10n.setBLockEnabled : l10n.setBLockDisabled),
        ),
      );
    }
  }

  bool get _isIos => defaultTargetPlatform == TargetPlatform.iOS;
  String get _healthPlatformName => _isIos ? 'Apple Health' : 'Health Connect';

  Future<void> _toggleBlockScreenshots(bool enable) async {
    final l10n = context.l10n;
    await _biometricService.setScreenshotBlockingEnabled(enable);
    if (mounted) {
      setState(() => _blockScreenshotsEnabled = enable);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            enable
                ? (_isIos
                    ? l10n.setBPrivacyEnabledIos
                    : l10n.setBScreenshotsBlocked)
                : (_isIos
                    ? l10n.setBPrivacyDisabledIos
                    : l10n.setBScreenshotsAllowed),
          ),
        ),
      );
    }
  }

  Future<void> _toggleHealthConnect(bool enable) async {
    final l10n = context.l10n;
    if (enable) {
      final avail = await _healthConnectService.checkAvailability();
      if (avail != HealthConnectAvailability.available) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                avail == HealthConnectAvailability.updateRequired
                    ? l10n.setBHealthInstallUpdate
                    : l10n.setBHealthNotAvailable(_healthPlatformName),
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
              content:
                  Text(l10n.setBHealthPermissionsDenied(_healthPlatformName)),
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
          SnackBar(
              content:
                  Text(l10n.setBHealthAutoImportDisabled(_healthPlatformName))),
        );
      }
    }
  }

  Future<void> _importHealthConnectNow({int days = 7}) async {
    if (_isImportingHealth) return;
    final l10n = context.l10n;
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
                  ? l10n.setBHealthImported(
                      result.daysWithData,
                      _healthPlatformName,
                      result.entriesUpdated,
                    )
                  : l10n.setBHealthNoRecords(_healthPlatformName, days),
            ),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isImportingHealth = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(l10n.setBHealthReadFailed(_healthPlatformName))),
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
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  ctx.l10n.setBImportHistoryTitle,
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w600),
                ),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.today_rounded),
              title: Text(ctx.l10n.setBLast7Days),
              onTap: () => Navigator.pop(ctx, 7),
            ),
            ListTile(
              leading: const Icon(Icons.date_range_rounded),
              title: Text(ctx.l10n.setBLast30Days),
              subtitle: Text(ctx.l10n.setBLast30DaysHint),
              onTap: () => Navigator.pop(ctx, 30),
            ),
            ListTile(
              leading: const Icon(Icons.calendar_month_rounded),
              title: Text(ctx.l10n.setBLast90Days),
              subtitle: Text(ctx.l10n.setBLast90DaysHint),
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
    final l10n = context.l10n;
    if (_healthAvailability == HealthConnectAvailability.updateRequired) {
      return l10n.setBHealthUpdateRequired;
    }
    if (_healthAvailability == HealthConnectAvailability.unavailable) {
      return _isIos ? l10n.setBHealthDescIos : l10n.setBHealthDescAndroid;
    }
    if (!_healthConnectEnabled) {
      return l10n.setBHealthOptIn;
    }
    if (_healthLastImportMs == null) {
      return l10n.setBHealthReady;
    }
    final dt =
        DateTime.fromMillisecondsSinceEpoch(_healthLastImportMs!).toLocal();
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return l10n.setBHealthLastImport('${dt.month}/${dt.day} $hh:$mm');
  }

  Future<void> _showLanguageDialog(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final currentCode = LocaleController.instance.locale?.languageCode;
    await showDialog<void>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(l10n?.settingsLanguage ?? 'Language'),
        children: [
          RadioListTile<String?>(
            title: Text(l10n?.settingsLanguageSystem ?? 'System Default'),
            value: null,
            groupValue: currentCode,
            onChanged: (val) {
              LocaleController.instance.setLocale(null);
              Navigator.pop(ctx);
            },
          ),
          RadioListTile<String?>(
            title: Text(l10n?.settingsLanguageEn ?? 'English'),
            value: 'en',
            groupValue: currentCode,
            onChanged: (val) {
              LocaleController.instance.setLocale(const Locale('en'));
              Navigator.pop(ctx);
            },
          ),
          RadioListTile<String?>(
            title: Text(l10n?.settingsLanguageFr ?? 'Français'),
            value: 'fr',
            groupValue: currentCode,
            onChanged: (val) {
              LocaleController.instance.setLocale(const Locale('fr'));
              Navigator.pop(ctx);
            },
          ),
        ],
      ),
    );
  }

  String _themeLabel(AppThemeMode mode) => switch (mode) {
        AppThemeMode.system => context.l10n.setBThemeSystem,
        AppThemeMode.light => context.l10n.setBThemeLight,
        AppThemeMode.dark => context.l10n.setBThemeDark,
        AppThemeMode.amoled => context.l10n.setBThemeAmoled,
      };

  String _syncSummary() {
    final l10n = context.l10n;
    if (_serverUrl.trim().isEmpty) return l10n.setBNotConfigured;
    if (_lastSyncTs <= 0) return l10n.setBConfiguredNeverSynced;
    final dt = DateTime.fromMillisecondsSinceEpoch(_lastSyncTs).toLocal();
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return l10n.setBSyncedAt('${dt.month}/${dt.day} $hh:$mm');
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.settingsTitle)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        children: [
          _buildSectionHeader(theme, context.l10n.setBPersonalization),
          Card(
            clipBehavior: Clip.antiAlias,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
            child: Column(
              children: [
                _buildNavTile(
                  context,
                  icon: Icons.palette_rounded,
                  title: context.l10n.settingsAppearance,
                  subtitle:
                      '${_themeLabel(widget.currentThemeMode)} · ${widget.currentPalette.name}',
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
                Divider(
                    height: 1,
                    indent: 68,
                    color: scheme.outlineVariant.withValues(alpha: 0.4)),
                ListenableBuilder(
                  listenable: LocaleController.instance,
                  builder: (context, _) {
                    final l10n = AppLocalizations.of(context);
                    final currentCode =
                        LocaleController.instance.locale?.languageCode;
                    final langLabel = currentCode == 'fr'
                        ? (l10n?.settingsLanguageFr ?? 'Français')
                        : currentCode == 'en'
                            ? (l10n?.settingsLanguageEn ?? 'English')
                            : (l10n?.settingsLanguageSystem ??
                                'System Default');
                    return _buildNavTile(
                      context,
                      icon: Icons.language_rounded,
                      title: l10n?.settingsLanguage ?? 'Language',
                      subtitle: langLabel,
                      onTap: () => _showLanguageDialog(context),
                    );
                  },
                ),
                Divider(
                    height: 1,
                    indent: 68,
                    color: scheme.outlineVariant.withValues(alpha: 0.4)),
                _buildNavTile(
                  context,
                  icon: Icons.category_rounded,
                  title: context.l10n.settingsTagsCategories,
                  subtitle: context.l10n.settingsTagsCategoriesSubtitle,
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
                Divider(
                    height: 1,
                    indent: 68,
                    color: scheme.outlineVariant.withValues(alpha: 0.4)),
                _buildNavTile(
                  context,
                  icon: Icons.alarm_rounded,
                  title: context.l10n.setBDailyReminders,
                  subtitle: _activeRemindersCount > 0
                      ? context.l10n.setBActiveReminders(_activeRemindersCount)
                      : context.l10n.setBOff,
                  onTap: () async {
                    await Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const DailyRemindersScreen()),
                    );
                    _loadSettings();
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          _buildSectionHeader(theme, context.l10n.setBSyncSecurity),
          Card(
            clipBehavior: Clip.antiAlias,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
            child: Column(
              children: [
                _buildNavTile(
                  context,
                  icon: Icons.cloud_sync_rounded,
                  title: context.l10n.settingsCloudSync,
                  subtitle: _syncSummary(),
                  onTap: () async {
                    await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => CloudSyncScreen(
                            onDataChanged: widget.onDataChanged),
                      ),
                    );
                    _loadSettings();
                  },
                ),
                Divider(
                    height: 1,
                    indent: 68,
                    color: scheme.outlineVariant.withValues(alpha: 0.4)),
                ValueListenableBuilder<VaultStatus>(
                  valueListenable: E2eeService.instance.statusNotifier,
                  builder: (ctx, status, _) {
                    final String label = switch (status) {
                      VaultStatus.unlocked => ctx.l10n.setBVaultUnlocked,
                      VaultStatus.locked => ctx.l10n.setBVaultLocked,
                      VaultStatus.off => ctx.l10n.setBVaultOff,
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
                      title: ctx.l10n.setBE2ee,
                      subtitle: label,
                      subtitleColor:
                          status == VaultStatus.off ? null : badgeColor,
                      onTap: () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => E2eeVaultScreen(
                                onDataChanged: widget.onDataChanged),
                          ),
                        );
                        _loadSettings();
                      },
                    );
                  },
                ),
                Divider(
                    height: 1,
                    indent: 68,
                    color: scheme.outlineVariant.withValues(alpha: 0.4)),
                _buildNavTile(
                  context,
                  icon: Icons.vpn_key_rounded,
                  title: context.l10n.setBTokensSessions,
                  subtitle: context.l10n.setBTokensSessionsSubtitle,
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const AccountSecurityScreen()),
                    );
                  },
                ),
                Divider(
                    height: 1,
                    indent: 68,
                    color: scheme.outlineVariant.withValues(alpha: 0.4)),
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
                  title: Text(
                    context.l10n.setBBiometricLock,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(context.l10n.setBBiometricLockSubtitle),
                  value: _biometricLockEnabled,
                  onChanged: _toggleBiometricLock,
                ),
                Divider(
                    height: 1,
                    indent: 68,
                    color: scheme.outlineVariant.withValues(alpha: 0.4)),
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
                    _isIos
                        ? context.l10n.setBPrivacyScreen
                        : context.l10n.setBBlockScreenshots,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    _isIos
                        ? context.l10n.setBPrivacyScreenSubtitleIos
                        : context.l10n.setBBlockScreenshotsSubtitle,
                  ),
                  value: _blockScreenshotsEnabled,
                  onChanged: _toggleBlockScreenshots,
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          _buildSectionHeader(theme, context.l10n.setBData),
          Card(
            clipBehavior: Clip.antiAlias,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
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
                  Divider(
                      height: 1,
                      indent: 68,
                      color: scheme.outlineVariant.withValues(alpha: 0.4)),
                  ListTile(
                    leading: const SizedBox(width: 38),
                    title: Text(
                      context.l10n.setBImportHealthData,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      context.l10n.setBImportHealthDataSubtitle,
                      style: const TextStyle(fontSize: 12),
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
                            child: Text(context.l10n.setBSyncNow),
                          ),
                  ),
                ],
                Divider(
                    height: 1,
                    indent: 68,
                    color: scheme.outlineVariant.withValues(alpha: 0.4)),
                _buildNavTile(
                  context,
                  icon: Icons.folder_zip_outlined,
                  title: context.l10n.setBBackupRestore,
                  subtitle: context.l10n.setBBackupRestoreSubtitle,
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => BackupRestoreScreen(
                            onDataChanged: widget.onDataChanged),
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
      badgeBg =
          theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5);
      badgeTextColor = theme.colorScheme.onSurfaceVariant;
      badgeBorderColor = theme.colorScheme.outlineVariant;
      badgeIcon = Icons.hourglass_empty_rounded;
      badgeLabel = context.l10n.setBCheckingServer;
    } else if (!_serverCompat!.reachable) {
      badgeBg =
          theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5);
      badgeTextColor = theme.colorScheme.onSurfaceVariant;
      badgeBorderColor = theme.colorScheme.outlineVariant;
      badgeIcon = Icons.cloud_off_rounded;
      badgeLabel = context.l10n.setBOfflineMode;
    } else if (_serverCompat!.status == ServerCompatibilityStatus.match) {
      badgeBg = Colors.green.withValues(alpha: 0.12);
      badgeTextColor = Colors.green.shade600;
      badgeBorderColor = Colors.green.withValues(alpha: 0.3);
      badgeIcon = Icons.check_circle_rounded;
      badgeLabel = context.l10n.setBServerMatched(_serverCompat!.serverVersion ?? '');
    } else if (_serverCompat!.status == ServerCompatibilityStatus.compatible) {
      badgeBg = Colors.orange.withValues(alpha: 0.12);
      badgeTextColor = Colors.orange.shade700;
      badgeBorderColor = Colors.orange.withValues(alpha: 0.3);
      badgeIcon = Icons.sync_problem_rounded;
      badgeLabel =
          context.l10n.setBServerCompatible(_serverCompat!.serverVersion ?? '');
    } else {
      badgeBg = Colors.red.withValues(alpha: 0.12);
      badgeTextColor = Colors.red.shade600;
      badgeBorderColor = Colors.red.withValues(alpha: 0.3);
      badgeIcon = Icons.cancel_rounded;
      badgeLabel =
          context.l10n.setBServerMismatched(_serverCompat!.serverVersion ?? '');
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
            color: theme.colorScheme.outlineVariant.withValues(alpha: 0.4)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                context.l10n.setBAppVersion('1.3.0', '5'),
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
                context.l10n.setBProtocol('1'),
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
                            valueColor:
                                AlwaysStoppedAnimation<Color>(badgeTextColor),
                          ),
                        )
                      : Icon(Icons.refresh_rounded,
                          size: 12, color: badgeTextColor),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
