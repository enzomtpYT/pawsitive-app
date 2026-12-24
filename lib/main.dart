import 'dart:async';
import 'package:flutter/material.dart';
import 'package:dynamic_color/dynamic_color.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'core/theme/app_theme.dart';
import 'core/network/sync_service.dart';
import 'core/network/telemetry_service.dart';
import 'core/platform/home_widget_service.dart';
import 'core/wear/wear_companion_service.dart';
import 'features/entry/domain/models/mood_score.dart';
import 'features/entry/domain/models/day_entry.dart';
import 'features/entry/domain/models/category_item.dart';
import 'features/entry/data/datasources/custom_palette_service.dart';
import 'features/entry/data/repositories/entry_repository.dart';
import 'features/entry/data/repositories/tag_repository.dart';
import 'features/entry/presentation/widgets/year_grid_widget.dart';
import 'features/entry/presentation/widgets/month_calendar_widget.dart';
import 'features/entry/presentation/widgets/mood_logger_sheet.dart';
import 'features/entry/presentation/widgets/onboarding_dialog.dart';
import 'features/entry/presentation/screens/day_detail_screen.dart';
import 'features/stats/presentation/screens/stats_screen.dart';
import 'features/diary/presentation/screens/diary_screen.dart';
import 'features/heart_rate/presentation/screens/heart_rate_screen.dart';
import 'features/settings/presentation/screens/settings_screen.dart';
import 'features/entry/presentation/widgets/fade_indexed_stack.dart';
import 'core/security/biometric_service.dart';
import 'core/security/app_lock_barrier.dart';
import 'core/crypto/e2ee_service.dart';
import 'core/health/health_connect_service.dart';
import 'core/notifications/reminder_service.dart';
import 'core/localization/locale_controller.dart';
import 'core/localization/l10n_context.dart';
import 'l10n/app_localizations.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final initialLocked = await BiometricService.instance.initialize();
  runApp(PawsitiveApp(initiallyLocked: initialLocked));
}

class PawsitiveApp extends StatefulWidget {
  final bool initiallyLocked;

  const PawsitiveApp({
    super.key,
    this.initiallyLocked = false,
  });

  @override
  State<PawsitiveApp> createState() => _PawsitiveAppState();
}

class _PawsitiveAppState extends State<PawsitiveApp>
    with WidgetsBindingObserver {
  MoodPalette _currentPalette = MoodPalette.classic;
  AppThemeMode _themeMode = AppThemeMode.system;
  final CustomPaletteService _customPaletteService = CustomPaletteService();
  final BiometricService _biometricService = BiometricService.instance;
  final LocaleController _localeController = LocaleController.instance;
  late bool _isLocked;
  late bool _hasUnlockedInitially;
  bool _shouldLockOnResume = false;

  @override
  void initState() {
    super.initState();
    _isLocked = widget.initiallyLocked;
    _hasUnlockedInitially = !widget.initiallyLocked;
    _biometricService.isAppLockedNotifier.value = _isLocked;
    WidgetsBinding.instance.addObserver(this);
    _localeController.load();
    _loadInitialPreferences();
    if (_isLocked) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _isLocked) {
          _authenticate();
        }
      });
    } else {
      _checkInitialLock();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Future<bool> didPopRoute() async {
    if (_isLocked) {
      // Consume back gestures/presses while locked so underlying routes (e.g. DayDetailScreen) cannot be popped or exposed.
      return true;
    }
    return super.didPopRoute();
  }

  void _setLockedState(bool locked) {
    _biometricService.isAppLockedNotifier.value = locked;
    if (!mounted) return;
    if (_isLocked != locked || (!locked && !_hasUnlockedInitially)) {
      setState(() {
        _isLocked = locked;
        if (!locked) {
          _hasUnlockedInitially = true;
        }
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      // H9: Lock synchronously on `inactive` using cached flag so no Recents frame leaks.
      if (_biometricService.isLockEnabledSync &&
          !_biometricService.isSuppressingLock) {
        _shouldLockOnResume = true;
        if (!_isLocked) {
          FocusManager.instance.primaryFocus?.unfocus();
          _setLockedState(true);
        }
      }
    } else if (state == AppLifecycleState.resumed) {
      if (_biometricService.isSuppressingLock) {
        _shouldLockOnResume = false;
        return;
      }
      if (_shouldLockOnResume ||
          (_isLocked && _biometricService.isLockEnabledSync)) {
        _shouldLockOnResume = false;
        _checkLockOnResume();
      }
    }
  }

  Future<void> _checkInitialLock() async {
    final enabled = await _biometricService.isLockEnabled();
    await _biometricService.setSecureScreen(enabled);
    if (enabled && mounted) {
      _setLockedState(true);
      _authenticate();
    }
  }

  Future<void> _checkLockOnResume() async {
    final enabled = await _biometricService.isLockEnabled();
    if (enabled && mounted && !_biometricService.isSuppressingLock) {
      if (!_isLocked) {
        FocusManager.instance.primaryFocus?.unfocus();
        _setLockedState(true);
      }
      _authenticate();
    }
  }

  AppLocalizations _resolveAppL10n() {
    final target = _localeController.locale ??
        WidgetsBinding.instance.platformDispatcher.locale;
    final supported = AppLocalizations.supportedLocales
        .any((l) => l.languageCode == target.languageCode);
    return lookupAppLocalizations(
      supported ? Locale(target.languageCode) : const Locale('en'),
    );
  }

  Future<void> _authenticate() async {
    final success = await _biometricService.authenticate(
      reason: _resolveAppL10n().setBAuthReasonAccess,
    );
    if (mounted && success) {
      _setLockedState(false);
    }
  }

  Future<void> _loadInitialPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    final savedMode = prefs.getString('app_theme_mode');
    final savedPaletteId = prefs.getString('active_palette_id');
    final customPalettes = await _customPaletteService.loadCustomPalettes();
    if (!mounted) return;

    setState(() {
      if (savedMode != null) {
        final matched = AppThemeMode.values.where((m) => m.name == savedMode);
        if (matched.isNotEmpty) {
          _themeMode = matched.first;
        }
      }
      if (savedPaletteId != null && savedPaletteId.isNotEmpty) {
        _currentPalette = MoodPalette.getById(savedPaletteId, customPalettes);
      }
    });
  }

  void _updateThemeMode(AppThemeMode mode) async {
    setState(() {
      _themeMode = mode;
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('app_theme_mode', mode.name);
    await prefs.setInt(
        'settings_updated_at', DateTime.now().toUtc().millisecondsSinceEpoch);
    await prefs.setBool('settings_is_synced', false);
  }

  void _updatePalette(MoodPalette palette) async {
    setState(() {
      _currentPalette = palette;
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('active_palette_id', palette.id);
    await prefs.setInt(
        'settings_updated_at', DateTime.now().toUtc().millisecondsSinceEpoch);
    await prefs.setBool('settings_is_synced', false);
  }

  @override
  Widget build(BuildContext context) {
    return DynamicColorBuilder(
      builder: (ColorScheme? lightDynamic, ColorScheme? darkDynamic) {
        final darkThemeData = _themeMode == AppThemeMode.amoled
            ? AppTheme.amoledTheme(darkDynamic)
            : AppTheme.darkTheme(darkDynamic);

        ThemeMode resolvedThemeMode;
        switch (_themeMode) {
          case AppThemeMode.light:
            resolvedThemeMode = ThemeMode.light;
            break;
          case AppThemeMode.dark:
          case AppThemeMode.amoled:
            resolvedThemeMode = ThemeMode.dark;
            break;
          case AppThemeMode.system:
            resolvedThemeMode = ThemeMode.system;
            break;
        }

        return ListenableBuilder(
          listenable: _localeController,
          builder: (context, _) {
            return MaterialApp(
              onGenerateTitle: (ctx) => ctx.l10n.appTitle,
              debugShowCheckedModeBanner: false,
              locale: _localeController.locale,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              theme: AppTheme.lightTheme(lightDynamic),
              darkTheme: darkThemeData,
              themeMode: resolvedThemeMode,
              builder: (context, child) {
                return Stack(
                  children: [
                    if (child != null)
                      Visibility(
                        visible: !_isLocked,
                        maintainState: true,
                        maintainAnimation: true,
                        maintainSize: true,
                        child: child,
                      ),
                    if (_isLocked)
                      Positioned.fill(
                        child: AppLockBarrier(onUnlock: _authenticate),
                      ),
                  ],
                );
              },
              home: (!_hasUnlockedInitially && _isLocked)
                  ? AppLockBarrier(onUnlock: _authenticate)
                  : HomeScreen(
                      currentThemeMode: _themeMode,
                      onThemeModeChanged: _updateThemeMode,
                      currentPalette: _currentPalette,
                      onPaletteChanged: _updatePalette,
                      onReloadPreferences: _loadInitialPreferences,
                    ),
            );
          },
        );
      },
    );
  }
}

class HomeScreen extends StatefulWidget {
  final AppThemeMode currentThemeMode;
  final ValueChanged<AppThemeMode> onThemeModeChanged;
  final MoodPalette currentPalette;
  final ValueChanged<MoodPalette> onPaletteChanged;
  final Future<void> Function() onReloadPreferences;

  const HomeScreen({
    super.key,
    required this.currentThemeMode,
    required this.onThemeModeChanged,
    required this.currentPalette,
    required this.onPaletteChanged,
    required this.onReloadPreferences,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  int _currentIndex = 0;
  int? _animatingTargetIndex;
  final List<int> _tabHistory = [0];
  final EntryRepository _entryRepo = EntryRepository();
  final TagRepository _tagRepo = TagRepository();
  late final PageController _pageController;

  Map<String, DayEntry> _entriesMap = {};
  List<DayEntry> _entriesList = [];
  List<CategoryItem> _categoriesList = [];
  bool _isLoading = true;
  bool _isMonthView = false;
  DateTime _selectedMonth = DateTime.now();
  final ScrollController _gridScrollController = ScrollController();
  final GlobalKey<YearGridWidgetState> _yearGridKey =
      GlobalKey<YearGridWidgetState>();
  final SyncService _syncService = SyncService.instance;
  Timer? _autoSyncTimer;
  bool _isAutoSyncing = false;
  DateTime? _pendingNotificationDate;
  String? _pendingShortcutAction;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    BiometricService.instance.isAppLockedNotifier
        .addListener(_onAppLockStateChanged);
    TelemetryService.instance.stateNotifier
        .addListener(_onTelemetryStateChanged);
    _pageController = PageController(initialPage: _currentIndex);
    _initReminders();
    _initPlatformIntegrations();
    _bootAndLoad();
  }

  void _onTelemetryStateChanged() {
    if (!mounted) return;
    final st = TelemetryService.instance.stateNotifier.value;
    if (st.latestBpm != null || st.latestHrv != null) {
      unawaited(
        HomeWidgetService.instance.syncWidgets(
          entries: _entriesList,
          latestBpm: st.latestBpm,
          latestHrv: st.latestHrv?.rmssdMs,
        ),
      );
    }
  }

  Future<void> _initPlatformIntegrations() async {
    HomeWidgetService.instance.setCallbacks(
      onShortcutLaunched: _handleShortcutAction,
      onWidgetMoodLogged: () async {
        final imported =
            await HomeWidgetService.instance.drainPendingWidgetMoods();
        if (imported > 0 && mounted) {
          await _loadEntries();
          _runAutoSync();
        }
      },
    );
    final initialShortcut =
        await HomeWidgetService.instance.consumeInitialShortcut();
    if (initialShortcut != null && initialShortcut.isNotEmpty) {
      _handleShortcutAction(initialShortcut);
    }
    await WearCompanionService.instance.initialize(
      onEntriesUpdatedCallback: () {
        if (mounted) {
          _loadEntries();
          _runAutoSync();
        }
      },
    );
    unawaited(_runHealthAutoImport());
  }

  Future<void> _runHealthAutoImport() async {
    final result = await HealthConnectService.instance.importIfStale(
      cooldown: const Duration(hours: 24),
      days: 7,
    );
    if (result != null && result.entriesUpdated > 0 && mounted) {
      await _loadEntries();
      _runAutoSync();
    }
  }

  void _handleShortcutAction(String action) {
    if (!mounted) return;
    if (_isLoading || BiometricService.instance.isAppLockedNotifier.value) {
      _pendingShortcutAction = action;
      return;
    }
    switch (action) {
      case 'log_mood':
        _openQuickMoodSheet();
        break;
      case 'voice_memo':
        final now = DateTime.now();
        final todayKey = ReminderService.formatDateKey(now);
        _openDayEditor(now, _entriesMap[todayKey], startInEditMode: true);
        break;
      case 'live_hr':
        _selectDestination(3);
        break;
    }
  }

  void _onAppLockStateChanged() {
    if (!mounted) return;
    final locked = BiometricService.instance.isAppLockedNotifier.value;
    if (!locked) {
      if (_pendingNotificationDate != null && !_isLoading) {
        final pendingDate = _pendingNotificationDate!;
        _pendingNotificationDate = null;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && !BiometricService.instance.isAppLockedNotifier.value) {
            _openDayFromNotification(pendingDate);
          }
        });
      }
      if (_pendingShortcutAction != null && !_isLoading) {
        final action = _pendingShortcutAction!;
        _pendingShortcutAction = null;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && !BiometricService.instance.isAppLockedNotifier.value) {
            _handleShortcutAction(action);
          }
        });
      }
    }
  }

  Future<void> _bootAndLoad() async {
    await E2eeService.instance.boot();
    await HomeWidgetService.instance.drainPendingWidgetMoods();
    await WearCompanionService.instance.drainAllPending();
    unawaited(WearCompanionService.instance.syncServerConfigToWatch());
    await _loadEntries();
    if (!mounted) return;
    _checkFirstBoot();
    _startAutoSyncTimer();
    if (!BiometricService.instance.isAppLockedNotifier.value) {
      _runAutoSync();
    }
  }

  void _startAutoSyncTimer() {
    _autoSyncTimer?.cancel();
    _autoSyncTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      _runAutoSync();
    });
  }

  Future<void> _runAutoSync({bool bypassBackoff = false}) async {
    if (_isAutoSyncing ||
        !mounted ||
        BiometricService.instance.isAppLockedNotifier.value) {
      return;
    }
    _isAutoSyncing = true;
    try {
      final syncResult =
          await _syncService.syncIfChanged(bypassBackoff: bypassBackoff);
      if (syncResult.hasChanges && mounted) {
        await _loadEntries();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(context.l10n.setBCloudSyncComplete),
            duration: const Duration(seconds: 2),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (_) {
      // Background auto-sync is silent and resilient
    } finally {
      _isAutoSyncing = false;
    }
  }

  @override
  void dispose() {
    TelemetryService.instance.stateNotifier
        .removeListener(_onTelemetryStateChanged);
    BiometricService.instance.isAppLockedNotifier
        .removeListener(_onAppLockStateChanged);
    WidgetsBinding.instance.removeObserver(this);
    _autoSyncTimer?.cancel();
    _pageController.dispose();
    _gridScrollController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      // Stop periodic 30s background polling while app is not visible (saves battery & radio)
      _autoSyncTimer?.cancel();
      _autoSyncTimer = null;
    } else if (state == AppLifecycleState.resumed) {
      // Resume periodic polling and sync immediately when returning to foreground
      _startAutoSyncTimer();
      unawaited(_drainExternalCheckinsAndRefresh());
      _runAutoSync();
      // Keep the rolling per-date reminder horizon topped up once per day
      ReminderService.instance.rescheduleAllActiveIfStale();
      unawaited(_runHealthAutoImport());
    }
  }

  Future<void> _drainExternalCheckinsAndRefresh() async {
    final wCount = await HomeWidgetService.instance.drainPendingWidgetMoods();
    await WearCompanionService.instance.drainAllPending();
    if (wCount > 0 && mounted) {
      await _loadEntries();
    }
  }

  Future<void> _checkFirstBoot() async {
    final prefs = await SharedPreferences.getInstance();
    final hasOnboarded = prefs.getBool('has_completed_onboarding') ?? false;
    final allCategories = await _tagRepo.getAllCategories();

    if (!hasOnboarded && allCategories.isEmpty && mounted) {
      await Future.delayed(const Duration(milliseconds: 300));
      if (!mounted) return;
      await OnboardingDialog.show(
        context,
        onCompleted: () async {
          await prefs.setBool('has_completed_onboarding', true);
          await _loadEntries();
        },
      );
    }
  }

  Future<void> _loadEntries() async {
    await widget.onReloadPreferences();
    final list = await _entryRepo.getAllEntries();
    final cats = await _tagRepo.getAllCategories();
    final map = <String, DayEntry>{};
    for (var e in list) {
      map[e.date] = e;
    }
    if (mounted) {
      setState(() {
        _entriesList = list;
        _categoriesList = cats;
        _entriesMap = map;
        _isLoading = false;
      });
      if (_pendingNotificationDate != null &&
          !BiometricService.instance.isAppLockedNotifier.value) {
        final pendingDate = _pendingNotificationDate!;
        _pendingNotificationDate = null;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && !BiometricService.instance.isAppLockedNotifier.value) {
            _openDayFromNotification(pendingDate);
          }
        });
      }
      if (_pendingShortcutAction != null &&
          !BiometricService.instance.isAppLockedNotifier.value) {
        final action = _pendingShortcutAction!;
        _pendingShortcutAction = null;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && !BiometricService.instance.isAppLockedNotifier.value) {
            _handleShortcutAction(action);
          }
        });
      }
    }
    _syncWidgetsAndStreakNudge(list, map);
  }

  void _syncWidgetsAndStreakNudge(
      List<DayEntry> list, Map<String, DayEntry> map) {
    final telemetryState = TelemetryService.instance.stateNotifier.value;
    final payload = HomeWidgetService.buildPayload(
      entries: list,
      latestBpm: telemetryState.latestBpm,
      latestHrv: telemetryState.latestHrv?.rmssdMs,
    );
    unawaited(HomeWidgetService.instance.adapter.updateWidgetState(payload));
    final todayKey = ReminderService.formatDateKey(DateTime.now());
    unawaited(
      ReminderService.instance.syncStreakAtRiskNudge(
        currentStreak: payload.streakDays,
        todayLogged: map.containsKey(todayKey),
      ),
    );
  }

  Future<void> _initReminders() async {
    await ReminderService.instance.initialize(
      onOpenDate: _openDayFromNotification,
      onQuickMoodLoggedCallback: () {
        if (mounted) _loadEntries();
      },
    );
  }

  void _openDayFromNotification(DateTime targetDate) {
    final normalized =
        DateTime(targetDate.year, targetDate.month, targetDate.day);
    if (!mounted) return;
    if (_isLoading || BiometricService.instance.isAppLockedNotifier.value) {
      _pendingNotificationDate = normalized;
      return;
    }
    final key = ReminderService.formatDateKey(normalized);
    _openDayEditor(normalized, _entriesMap[key], startInEditMode: true);
  }

  void _jumpToToday() {
    final now = DateTime.now();
    if (_isMonthView) {
      setState(() {
        _selectedMonth = DateTime(now.year, now.month, 1);
      });
    } else {
      _yearGridKey.currentState?.jumpToToday();
    }
  }

  void _openTodayEditor() {
    final now = DateTime.now();
    final todayKey = ReminderService.formatDateKey(now);
    _openDayEditor(now, _entriesMap[todayKey]);
  }

  void _openQuickMoodSheet() {
    final now = DateTime.now();
    final todayKey = ReminderService.formatDateKey(now);
    final existing = _entriesMap[todayKey];
    MoodLoggerSheet.show(
      context: context,
      date: now,
      existingEntry: existing,
      palette: widget.currentPalette,
      onQuickLog: (score, quickNote) async {
        final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
        final updatedScores =
            existing != null ? [...existing.scores, score] : <int>[score];
        final updatedTimestamps = existing != null
            ? [
                ...existing.scoreTimestamps,
                if (existing.scoreTimestamps.length < existing.scores.length)
                  ...List<int>.filled(
                    existing.scores.length - existing.scoreTimestamps.length,
                    0,
                  ),
                nowMs,
              ]
            : <int>[nowMs];
        final mergedNote = quickNote == null
            ? existing?.notes
            : (existing?.notes != null && existing!.notes!.trim().isNotEmpty
                ? '${existing.notes!.trim()}\n$quickNote'
                : quickNote);
        final nextEntry = existing != null
            ? existing.copyWith(
                score: score,
                scores: updatedScores,
                scoreTimestamps: updatedTimestamps,
                notes: mergedNote,
                isSynced: false,
                updatedAt: nowMs,
              )
            : DayEntry(
                date: todayKey,
                score: score,
                scores: updatedScores,
                scoreTimestamps: updatedTimestamps,
                paletteId: widget.currentPalette.id,
                notes: mergedNote,
                isSynced: false,
              );
        await _entryRepo.saveEntry(nextEntry);
        await ReminderService.instance.onEntryLoggedForDate(nextEntry.date);
        if (!mounted) return;
        setState(() {
          final nextMap = Map<String, DayEntry>.from(_entriesMap);
          nextMap[nextEntry.date] = nextEntry;
          _entriesMap = nextMap;
          final nextList = List<DayEntry>.from(_entriesList)
            ..removeWhere((e) => e.date == nextEntry.date)
            ..add(nextEntry)
            ..sort((a, b) => b.date.compareTo(a.date));
          _entriesList = nextList;
        });
        _syncWidgetsAndStreakNudge(_entriesList, _entriesMap);
        unawaited(_runAutoSync(bypassBackoff: true));
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.l10n.setBLoggedMoodToday(
                _localizedMoodLabel(context.l10n, MoodScore.fromValue(score)),
                score,
              ),
            ),
            duration: const Duration(seconds: 2),
            behavior: SnackBarBehavior.floating,
          ),
        );
      },
      onOpenFullEditor: _openTodayEditor,
    );
  }

  String _localizedMoodLabel(AppLocalizations l10n, MoodScore mood) =>
      switch (mood) {
        MoodScore.veryBad => l10n.setBMoodVeryBad,
        MoodScore.bad => l10n.setBMoodBad,
        MoodScore.neutral => l10n.setBMoodNeutral,
        MoodScore.good => l10n.setBMoodGood,
        MoodScore.veryGood => l10n.setBMoodVeryGood,
      };

  Widget _buildAppBarSyncPill(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ValueListenableBuilder<SyncStatusSnapshot>(
      valueListenable: _syncService.statusNotifier,
      builder: (context, snap, _) {
        if (snap.state == SyncBannerState.idle) {
          return const SizedBox.shrink();
        }
        final l10n = context.l10n;
        final (IconData icon, Color color, String label) = switch (snap.state) {
          SyncBannerState.syncing => (
              Icons.sync_rounded,
              scheme.primary,
              l10n.setBSyncStatusSyncing
            ),
          SyncBannerState.synced => (
              Icons.cloud_done_outlined,
              Colors.green,
              l10n.setBSyncStatusSynced
            ),
          SyncBannerState.offline => (
              Icons.cloud_off_rounded,
              scheme.onSurfaceVariant,
              snap.detail ?? l10n.setBSyncStatusOffline
            ),
          SyncBannerState.backoff => (
              Icons.sync_problem_rounded,
              Colors.orange,
              snap.detail ?? l10n.setBSyncStatusRetry
            ),
          SyncBannerState.idle => (
              Icons.cloud_outlined,
              scheme.onSurfaceVariant,
              ''
            ),
        };

        return Padding(
          padding: const EdgeInsets.only(right: 4),
          child: Semantics(
            button: true,
            label: l10n.setBSyncStatusSemantics(label),
            child: InkWell(
              onTap: () => _runAutoSync(bypassBackoff: true),
              borderRadius: BorderRadius.circular(99),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (snap.state == SyncBannerState.syncing)
                      SizedBox(
                        width: 11,
                        height: 11,
                        child: CircularProgressIndicator(
                          strokeWidth: 1.8,
                          valueColor: AlwaysStoppedAnimation<Color>(color),
                        ),
                      )
                    else
                      Icon(icon, size: 13, color: color),
                    const SizedBox(width: 4),
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: color,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  void _selectDestination(int index) {
    if (_currentIndex == index) return;
    setState(() {
      _currentIndex = index;
      _tabHistory.add(index);
      _animatingTargetIndex = index;
    });
    _pageController
        .animateToPage(
      index,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
    )
        .whenComplete(() {
      if (mounted && _animatingTargetIndex == index) {
        _animatingTargetIndex = null;
      }
    });
  }

  void _openDayEditor(
    DateTime date,
    DayEntry? initial, {
    bool startInEditMode = false,
  }) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => DayDetailScreen(
          date: date,
          initialEntry: initial,
          palette: widget.currentPalette,
          startInEditMode: startInEditMode,
          onSave: (entry) {
            // DayDetailScreen already persisted to SQLite; patch in-memory state incrementally
            if (!mounted) return;
            setState(() {
              final nextMap = Map<String, DayEntry>.from(_entriesMap);
              nextMap[entry.date] = entry;
              _entriesMap = nextMap;
              final nextList = List<DayEntry>.from(_entriesList)
                ..removeWhere((e) => e.date == entry.date)
                ..add(entry)
                ..sort((a, b) => b.date.compareTo(a.date));
              _entriesList = nextList;
            });
            unawaited(
                ReminderService.instance.onEntryLoggedForDate(entry.date));
            _syncWidgetsAndStreakNudge(_entriesList, _entriesMap);
            unawaited(_runAutoSync(bypassBackoff: true));
          },
          onDeleteDate: (dateStr) {
            // DayDetailScreen already soft-deleted in SQLite; patch in-memory state incrementally
            if (!mounted) return;
            setState(() {
              final nextMap = Map<String, DayEntry>.from(_entriesMap)
                ..remove(dateStr);
              _entriesMap = nextMap;
              _entriesList =
                  _entriesList.where((e) => e.date != dateStr).toList();
            });
            unawaited(_runAutoSync(bypassBackoff: true));
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      Scaffold(
        appBar: AppBar(
          title: Text(_isMonthView
              ? context.l10n.setBMonthView
              : context.l10n.appTitle),
          actions: [
            _buildAppBarSyncPill(context),
            IconButton(
              icon: const Icon(Icons.today_rounded),
              onPressed: _jumpToToday,
              tooltip: context.l10n.setBJumpToToday,
            ),
            // Dual View Toggle Pill (Infinite Continuous Calendar <-> Single Month Focus)
            IconButton.filledTonal(
              icon: Icon(_isMonthView
                  ? Icons.calendar_view_day_rounded
                  : Icons.calendar_month_rounded),
              onPressed: () {
                setState(() {
                  _isMonthView = !_isMonthView;
                });
              },
              tooltip: _isMonthView
                  ? context.l10n.setBSwitchToContinuous
                  : context.l10n.setBSwitchToSingleMonth,
            ),
            IconButton(
              icon: const Icon(Icons.refresh_rounded),
              onPressed: () {
                _loadEntries();
                _runAutoSync(bypassBackoff: true);
              },
              tooltip: context.l10n.setBReload,
            ),
          ],
        ),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : FadeIndexedStack(
                index: _isMonthView ? 0 : 1,
                duration: const Duration(milliseconds: 200),
                children: [
                  MonthCalendarWidget(
                    currentMonth: _selectedMonth,
                    entriesMap: _entriesMap,
                    palette: widget.currentPalette,
                    onDayTap: _openDayEditor,
                    onPrevMonth: () {
                      setState(() {
                        _selectedMonth = DateTime(
                            _selectedMonth.year, _selectedMonth.month - 1, 1);
                      });
                    },
                    onNextMonth: () {
                      setState(() {
                        _selectedMonth = DateTime(
                            _selectedMonth.year, _selectedMonth.month + 1, 1);
                      });
                    },
                  ),
                  YearGridWidget(
                    key: _yearGridKey,
                    scrollController: _gridScrollController,
                    entriesMap: _entriesMap,
                    palette: widget.currentPalette,
                    onDayTap: _openDayEditor,
                  ),
                ],
              ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _openQuickMoodSheet,
          icon: const Icon(Icons.add_rounded),
          label: Text(AppLocalizations.of(context)?.navToday ?? 'Today'),
        ),
      ),
      DiaryScreen(
        entries: _entriesList,
        palette: widget.currentPalette,
        onEntryTap: (date, entry) => _openDayEditor(date, entry),
      ),
      StatsScreen(
        entries: _entriesList,
        categories: _categoriesList,
        palette: widget.currentPalette,
        onSelectDate: (dateStr) {
          final parts = dateStr.split('-').map(int.tryParse).toList();
          if (parts.length == 3 &&
              parts[0] != null &&
              parts[1] != null &&
              parts[2] != null) {
            _openDayEditor(
              DateTime(parts[0]!, parts[1]!, parts[2]!),
              _entriesMap[dateStr],
            );
          }
        },
      ),
      const HeartRateScreen(),
      SettingsScreen(
        currentThemeMode: widget.currentThemeMode,
        onThemeModeChanged: widget.onThemeModeChanged,
        currentPalette: widget.currentPalette,
        onPaletteChanged: widget.onPaletteChanged,
        onDataChanged: _loadEntries,
      ),
    ];

    return PopScope(
      canPop: _tabHistory.length <= 1,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (_tabHistory.length > 1) {
          setState(() {
            _tabHistory.removeLast();
            _currentIndex = _tabHistory.last;
            _animatingTargetIndex = _currentIndex;
            _pageController
                .animateToPage(
              _currentIndex,
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeInOut,
            )
                .whenComplete(() {
              if (mounted && _animatingTargetIndex == _currentIndex) {
                _animatingTargetIndex = null;
              }
            });
          });
        }
      },
      child: SafeArea(
        top: false,
        bottom: false,
        child: Builder(
          builder: (context) {
            final useRail = MediaQuery.sizeOf(context).width >= 600;
            final pageView = PageView(
              controller: _pageController,
              physics: (_currentIndex == 0 && _isMonthView)
                  ? const NeverScrollableScrollPhysics()
                  : const PageScrollPhysics(),
              onPageChanged: (index) {
                if (_animatingTargetIndex != null) {
                  if (index == _animatingTargetIndex) {
                    _animatingTargetIndex = null;
                  }
                  return;
                }
                if (_currentIndex == index) return;
                setState(() {
                  _currentIndex = index;
                  _tabHistory.add(index);
                });
              },
              children: pages,
            );

            return Scaffold(
              body: useRail
                  ? Row(
                      children: [
                        NavigationRail(
                          selectedIndex: _currentIndex,
                          onDestinationSelected: _selectDestination,
                          labelType: NavigationRailLabelType.all,
                          destinations: [
                            NavigationRailDestination(
                              icon: const Icon(Icons.calendar_month_outlined),
                              selectedIcon:
                                  const Icon(Icons.calendar_month_rounded),
                              label: Text(
                                  AppLocalizations.of(context)?.navCalendar ??
                                      'Calendar'),
                            ),
                            NavigationRailDestination(
                              icon: const Icon(Icons.auto_stories_outlined),
                              selectedIcon:
                                  const Icon(Icons.auto_stories_rounded),
                              label: Text(
                                  AppLocalizations.of(context)?.navDiary ??
                                      'Diary'),
                            ),
                            NavigationRailDestination(
                              icon: const Icon(Icons.insights_outlined),
                              selectedIcon: const Icon(Icons.insights_rounded),
                              label: Text(
                                  AppLocalizations.of(context)?.navStats ??
                                      'Stats'),
                            ),
                            NavigationRailDestination(
                              icon: const Icon(Icons.favorite_outline_rounded),
                              selectedIcon: const Icon(Icons.favorite_rounded),
                              label: Text(
                                  AppLocalizations.of(context)?.navHeartRate ??
                                      'Heart Rate'),
                            ),
                            NavigationRailDestination(
                              icon: const Icon(Icons.settings_outlined),
                              selectedIcon: const Icon(Icons.settings_rounded),
                              label: Text(
                                  AppLocalizations.of(context)?.navSettings ??
                                      'Settings'),
                            ),
                          ],
                        ),
                        const VerticalDivider(thickness: 1, width: 1),
                        Expanded(child: pageView),
                      ],
                    )
                  : pageView,
              bottomNavigationBar: useRail
                  ? null
                  : NavigationBar(
                      selectedIndex: _currentIndex,
                      labelBehavior:
                          NavigationDestinationLabelBehavior.alwaysShow,
                      onDestinationSelected: _selectDestination,
                      destinations: [
                        NavigationDestination(
                          icon: const Icon(Icons.calendar_month_outlined),
                          selectedIcon:
                              const Icon(Icons.calendar_month_rounded),
                          label: AppLocalizations.of(context)?.navCalendar ??
                              'Calendar',
                        ),
                        NavigationDestination(
                          icon: const Icon(Icons.auto_stories_outlined),
                          selectedIcon: const Icon(Icons.auto_stories_rounded),
                          label:
                              AppLocalizations.of(context)?.navDiary ?? 'Diary',
                        ),
                        NavigationDestination(
                          icon: const Icon(Icons.insights_outlined),
                          selectedIcon: const Icon(Icons.insights_rounded),
                          label:
                              AppLocalizations.of(context)?.navStats ?? 'Stats',
                        ),
                        NavigationDestination(
                          icon: const Icon(Icons.favorite_outline_rounded),
                          selectedIcon: const Icon(Icons.favorite_rounded),
                          label: AppLocalizations.of(context)?.navHeartRate ??
                              'Heart Rate',
                        ),
                        NavigationDestination(
                          icon: const Icon(Icons.settings_outlined),
                          selectedIcon: const Icon(Icons.settings_rounded),
                          label: AppLocalizations.of(context)?.navSettings ??
                              'Settings',
                        ),
                      ],
                    ),
            );
          },
        ),
      ),
    );
  }
}
