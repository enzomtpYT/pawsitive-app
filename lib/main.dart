import 'dart:async';
import 'package:flutter/material.dart';
import 'package:dynamic_color/dynamic_color.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'core/theme/app_theme.dart';
import 'core/network/sync_service.dart';
import 'features/entry/domain/models/mood_score.dart';
import 'features/entry/domain/models/day_entry.dart';
import 'features/entry/domain/models/category_item.dart';
import 'features/entry/data/datasources/custom_palette_service.dart';
import 'features/entry/data/repositories/entry_repository.dart';
import 'features/entry/data/repositories/tag_repository.dart';
import 'features/entry/presentation/widgets/year_grid_widget.dart';
import 'features/entry/presentation/widgets/month_calendar_widget.dart';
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
import 'core/notifications/reminder_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const PawsitiveApp());
}

class PawsitiveApp extends StatefulWidget {
  const PawsitiveApp({super.key});

  @override
  State<PawsitiveApp> createState() => _PawsitiveAppState();
}

class _PawsitiveAppState extends State<PawsitiveApp> with WidgetsBindingObserver {
  MoodPalette _currentPalette = MoodPalette.classic;
  AppThemeMode _themeMode = AppThemeMode.system;
  final CustomPaletteService _customPaletteService = CustomPaletteService();
  final BiometricService _biometricService = BiometricService.instance;
  bool _isLocked = false;
  bool _shouldLockOnResume = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadInitialPreferences();
    _checkInitialLock();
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

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      if (!_biometricService.isSuppressingLock) {
        _shouldLockOnResume = true;
        _engageLockOnBackground();
      }
    } else if (state == AppLifecycleState.resumed) {
      if (_biometricService.isSuppressingLock) {
        _shouldLockOnResume = false;
        return;
      }
      if (_shouldLockOnResume) {
        _shouldLockOnResume = false;
        _checkLockOnResume();
      }
    }
  }

  Future<void> _checkInitialLock() async {
    final enabled = await _biometricService.isLockEnabled();
    if (enabled && mounted) {
      setState(() => _isLocked = true);
      _authenticate();
    }
  }

  Future<void> _engageLockOnBackground() async {
    final enabled = await _biometricService.isLockEnabled();
    if (enabled && mounted && !_biometricService.isSuppressingLock && !_isLocked) {
      FocusManager.instance.primaryFocus?.unfocus();
      setState(() => _isLocked = true);
    }
  }

  Future<void> _checkLockOnResume() async {
    final enabled = await _biometricService.isLockEnabled();
    if (enabled && mounted && !_biometricService.isSuppressingLock) {
      if (!_isLocked) {
        FocusManager.instance.primaryFocus?.unfocus();
        setState(() => _isLocked = true);
      }
      _authenticate();
    }
  }

  Future<void> _authenticate() async {
    final success = await _biometricService.authenticate(
      reason: 'Authenticate to access Pawsitive',
    );
    if (mounted && success) {
      setState(() => _isLocked = false);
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
    await prefs.setInt('settings_updated_at', DateTime.now().toUtc().millisecondsSinceEpoch);
    await prefs.setBool('settings_is_synced', false);
  }

  void _updatePalette(MoodPalette palette) async {
    setState(() {
      _currentPalette = palette;
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('active_palette_id', palette.id);
    await prefs.setInt('settings_updated_at', DateTime.now().toUtc().millisecondsSinceEpoch);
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

        return MaterialApp(
          title: 'Pawsitive',
          debugShowCheckedModeBanner: false,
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
          home: HomeScreen(
            currentThemeMode: _themeMode,
            onThemeModeChanged: _updateThemeMode,
            currentPalette: _currentPalette,
            onPaletteChanged: _updatePalette,
            onReloadPreferences: _loadInitialPreferences,
          ),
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
  final SyncService _syncService = SyncService();
  Timer? _autoSyncTimer;
  bool _isAutoSyncing = false;
  DateTime? _pendingNotificationDate;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _pageController = PageController(initialPage: _currentIndex);
    _initReminders();
    _bootAndLoad();
  }

  Future<void> _bootAndLoad() async {
    await E2eeService.instance.boot();
    await _loadEntries();
    if (!mounted) return;
    _checkFirstBoot();
    _startAutoSyncTimer();
    _runAutoSync();
  }

  void _startAutoSyncTimer() {
    _autoSyncTimer?.cancel();
    _autoSyncTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      _runAutoSync();
    });
  }

  Future<void> _runAutoSync() async {
    if (_isAutoSyncing || !mounted) return;
    _isAutoSyncing = true;
    try {
      final syncResult = await _syncService.syncIfChanged();
      if (syncResult.hasChanges && mounted) {
        await _loadEntries();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Cloud sync complete: Entries updated'),
            duration: Duration(seconds: 2),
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
    WidgetsBinding.instance.removeObserver(this);
    _autoSyncTimer?.cancel();
    _pageController.dispose();
    _gridScrollController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      // Stop periodic 30s background polling while app is not visible (saves battery & radio)
      _autoSyncTimer?.cancel();
      _autoSyncTimer = null;
    } else if (state == AppLifecycleState.resumed) {
      // Resume periodic polling and sync immediately when returning to foreground
      _startAutoSyncTimer();
      _runAutoSync();
      // Keep the rolling per-date reminder horizon topped up once per day
      ReminderService.instance.rescheduleAllActiveIfStale();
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
      if (_pendingNotificationDate != null) {
        final pendingDate = _pendingNotificationDate!;
        _pendingNotificationDate = null;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            _openDayFromNotification(pendingDate);
          }
        });
      }
    }
  }

  Future<void> _initReminders() async {
    await ReminderService.instance.initialize(
      onOpenDate: _openDayFromNotification,
    );
  }

  void _openDayFromNotification(DateTime targetDate) {
    final normalized = DateTime(targetDate.year, targetDate.month, targetDate.day);
    if (!mounted) return;
    if (_isLoading) {
      _pendingNotificationDate = normalized;
      return;
    }
    final key = ReminderService.formatDateKey(normalized);
    _openDayEditor(normalized, _entriesMap[key], startInEditMode: true);
  }

  void _openTodayEditor() {
    final now = DateTime.now();
    final todayKey = ReminderService.formatDateKey(now);
    _openDayEditor(now, _entriesMap[todayKey]);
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
          },
          onDeleteDate: (dateStr) {
            // DayDetailScreen already soft-deleted in SQLite; patch in-memory state incrementally
            if (!mounted) return;
            setState(() {
              final nextMap = Map<String, DayEntry>.from(_entriesMap)..remove(dateStr);
              _entriesMap = nextMap;
              _entriesList = _entriesList.where((e) => e.date != dateStr).toList();
            });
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
          title: Text(_isMonthView ? 'Month View' : 'Pawsitive'),
          actions: [
            // Dual View Toggle Pill (Infinite Continuous Calendar <-> Single Month Focus)
            IconButton.filledTonal(
              icon: Icon(_isMonthView ? Icons.calendar_view_day_rounded : Icons.calendar_month_rounded),
              onPressed: () {
                setState(() {
                  _isMonthView = !_isMonthView;
                });
              },
              tooltip: _isMonthView ? 'Switch to Continuous Calendar' : 'Switch to Single Month',
            ),
            IconButton(
              icon: const Icon(Icons.refresh_rounded),
              onPressed: _loadEntries,
              tooltip: 'Reload',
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
                        _selectedMonth = DateTime(_selectedMonth.year, _selectedMonth.month - 1, 1);
                      });
                    },
                    onNextMonth: () {
                      setState(() {
                        _selectedMonth = DateTime(_selectedMonth.year, _selectedMonth.month + 1, 1);
                      });
                    },
                  ),
                  YearGridWidget(
                    scrollController: _gridScrollController,
                    entriesMap: _entriesMap,
                    palette: widget.currentPalette,
                    onDayTap: _openDayEditor,
                  ),
                ],
              ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _openTodayEditor,
          icon: const Icon(Icons.add_rounded),
          label: const Text('Today'),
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
          if (parts.length == 3 && parts[0] != null && parts[1] != null && parts[2] != null) {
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
        child: Scaffold(
          body: PageView(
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
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _currentIndex,
            labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
            onDestinationSelected: (index) {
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
            },
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.calendar_month_outlined),
                selectedIcon: Icon(Icons.calendar_month_rounded),
                label: 'Calendar',
              ),
              NavigationDestination(
                icon: Icon(Icons.auto_stories_outlined),
                selectedIcon: Icon(Icons.auto_stories_rounded),
                label: 'Diary',
              ),
              NavigationDestination(
                icon: Icon(Icons.insights_outlined),
                selectedIcon: Icon(Icons.insights_rounded),
                label: 'Stats',
              ),
              NavigationDestination(
                icon: Icon(Icons.favorite_outline_rounded),
                selectedIcon: Icon(Icons.favorite_rounded),
                label: 'Heart Rate',
              ),
              NavigationDestination(
                icon: Icon(Icons.settings_outlined),
                selectedIcon: Icon(Icons.settings_rounded),
                label: 'Settings',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
