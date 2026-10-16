import 'package:flutter/material.dart';
import 'package:dynamic_color/dynamic_color.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'core/theme/app_theme.dart';
import 'features/entry/domain/models/mood_score.dart';
import 'features/entry/domain/models/day_entry.dart';
import 'features/entry/data/repositories/entry_repository.dart';
import 'features/entry/data/repositories/tag_repository.dart';
import 'features/entry/presentation/widgets/year_grid_widget.dart';
import 'features/entry/presentation/widgets/month_calendar_widget.dart';
import 'features/entry/presentation/widgets/onboarding_dialog.dart';
import 'features/entry/presentation/screens/day_detail_screen.dart';
import 'features/stats/presentation/screens/stats_screen.dart';
import 'features/diary/presentation/screens/diary_screen.dart';
import 'features/settings/presentation/screens/settings_screen.dart';
import 'features/entry/presentation/widgets/fade_indexed_stack.dart';
import 'core/security/biometric_service.dart';
import 'core/security/app_lock_barrier.dart';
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

class _PawsitiveAppState extends State<PawsitiveApp> {
  MoodPalette _currentPalette = MoodPalette.classic;
  AppThemeMode _themeMode = AppThemeMode.system;

  @override
  void initState() {
    super.initState();
    _loadInitialPreferences();
  }

  Future<void> _loadInitialPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    final savedMode = prefs.getString('app_theme_mode');
    if (savedMode != null && mounted) {
      final matched = AppThemeMode.values.where((m) => m.name == savedMode);
      if (matched.isNotEmpty) {
        setState(() {
          _themeMode = matched.first;
        });
      }
    }
  }

  void _updateThemeMode(AppThemeMode mode) async {
    setState(() {
      _themeMode = mode;
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('app_theme_mode', mode.name);
  }

  void _updatePalette(MoodPalette palette) {
    setState(() {
      _currentPalette = palette;
    });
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
          home: HomeScreen(
            currentThemeMode: _themeMode,
            onThemeModeChanged: _updateThemeMode,
            currentPalette: _currentPalette,
            onPaletteChanged: _updatePalette,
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

  const HomeScreen({
    super.key,
    required this.currentThemeMode,
    required this.onThemeModeChanged,
    required this.currentPalette,
    required this.onPaletteChanged,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  int _currentIndex = 0;
  final List<int> _tabHistory = [0];
  final EntryRepository _entryRepo = EntryRepository();
  final TagRepository _tagRepo = TagRepository();
  final BiometricService _biometricService = BiometricService.instance;
  late final PageController _pageController;

  Map<String, DayEntry> _entriesMap = {};
  List<DayEntry> _entriesList = [];
  bool _isLoading = true;
  bool _isMonthView = false;
  DateTime _selectedMonth = DateTime.now();
  final ScrollController _gridScrollController = ScrollController();
  bool _isLocked = false;
  bool _shouldLockOnResume = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _pageController = PageController(initialPage: _currentIndex);
    _checkInitialLock();
    _initReminders();
    _loadEntries().then((_) => _checkFirstBoot());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pageController.dispose();
    _gridScrollController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      if (!_biometricService.isAuthenticating) {
        _shouldLockOnResume = true;
      }
    } else if (state == AppLifecycleState.resumed) {
      if (_biometricService.isAuthenticating) {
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

  Future<void> _checkLockOnResume() async {
    final enabled = await _biometricService.isLockEnabled();
    if (enabled && mounted && !_isLocked) {
      setState(() => _isLocked = true);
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
    final list = await _entryRepo.getAllEntries();
    final map = <String, DayEntry>{};
    for (var e in list) {
      map[e.date] = e;
    }
    if (mounted) {
      setState(() {
        _entriesList = list;
        _entriesMap = map;
        _isLoading = false;
      });
    }
  }

  Future<void> _initReminders() async {
    await ReminderService.instance.initialize(
      onOpenToday: () {
        if (mounted) {
          _openTodayEditor();
        }
      },
    );
  }

  void _openTodayEditor() {
    final now = DateTime.now();
    final todayKey =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    _openDayEditor(now, _entriesMap[todayKey]);
  }

  void _openDayEditor(DateTime date, DayEntry? initial) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => DayDetailScreen(
          date: date,
          initialEntry: initial,
          palette: widget.currentPalette,
          onSave: (entry) async {
            await _entryRepo.saveEntry(entry);
            await _loadEntries();
          },
          onDeleteDate: (dateStr) async {
            await _entryRepo.deleteEntry(dateStr);
            await _loadEntries();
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
      StatsScreen(
        entries: _entriesList,
        palette: widget.currentPalette,
      ),
      DiaryScreen(
        entries: _entriesList,
        palette: widget.currentPalette,
        onEntryTap: (date, entry) => _openDayEditor(date, entry),
      ),
      SettingsScreen(
        currentThemeMode: widget.currentThemeMode,
        onThemeModeChanged: widget.onThemeModeChanged,
        currentPalette: widget.currentPalette,
        onPaletteChanged: widget.onPaletteChanged,
        onDataChanged: _loadEntries,
      ),
    ];

    if (_isLocked) {
      return AppLockBarrier(onUnlock: _authenticate);
    }

    return PopScope(
      canPop: _tabHistory.length <= 1,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (_tabHistory.length > 1) {
          setState(() {
            _tabHistory.removeLast();
            _currentIndex = _tabHistory.last;
            _pageController.animateToPage(
              _currentIndex,
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeInOut,
            );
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
            onDestinationSelected: (index) {
              if (_currentIndex == index) return;
              setState(() {
                _currentIndex = index;
                _tabHistory.add(index);
              });
              _pageController.animateToPage(
                index,
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeInOut,
              );
            },
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.calendar_month_outlined),
                selectedIcon: Icon(Icons.calendar_month_rounded),
                label: 'Calendar',
              ),
              NavigationDestination(
                icon: Icon(Icons.insights_outlined),
                selectedIcon: Icon(Icons.insights_rounded),
                label: 'Stats',
              ),
              NavigationDestination(
                icon: Icon(Icons.auto_stories_outlined),
                selectedIcon: Icon(Icons.auto_stories_rounded),
                label: 'Diary',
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
