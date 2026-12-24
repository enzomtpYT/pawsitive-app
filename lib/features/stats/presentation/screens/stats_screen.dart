import 'dart:io';
import 'dart:math' as math;
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import '../../../../core/localization/category_display_helper.dart';
import '../../../../core/localization/l10n_context.dart';
import '../../../../core/network/telemetry_service.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../core/security/biometric_service.dart';
import '../../../entry/domain/models/category_item.dart';
import '../../../entry/domain/models/day_entry.dart';
import '../../../entry/domain/models/mood_score.dart';
import '../../../entry/presentation/extensions/mood_palette_ui.dart';
import '../../domain/stats_analytics.dart';

enum _StatsSubTab { overview, drivers, habitsHr }

class StatsScreen extends StatefulWidget {
  final List<DayEntry> entries;
  final List<CategoryItem> categories;
  final MoodPalette palette;
  final ValueChanged<String>? onSelectDate;

  const StatsScreen({
    super.key,
    required this.entries,
    this.categories = const [],
    required this.palette,
    this.onSelectDate,
  });

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen>
    with AutomaticKeepAliveClientMixin {
  static const MethodChannel _filesChannel =
      MethodChannel('com.enzomtp.pawsitive/files');

  StatsTimeRange _timeRange = StatsTimeRange.days90;
  _StatsSubTab _activeTab = _StatsSubTab.overview;
  RecapPeriod _recapPeriod = RecapPeriod.weekly;

  // Global cross-filter state
  String? _selectedFilterTag;
  String? _selectedFilterEmotion;

  // Drivers tab controls
  bool _nextDayCarryover = false;
  int _minSamples = 2;

  // Habits & HR controls
  String? _selectedHabitId;
  bool _scatterUseRestingBpm = false;
  List<DailyHeartRatePoint> _dailyHr = const [];
  bool _loadingHr = false;
  bool _exporting = false;

  // Memoized analytics caches (recomputed only when underlying inputs change)
  List<DayEntry>? _cachedEntriesRef;
  List<DayEntry> _allSorted = const [];
  List<({String label, bool isEmotion, int count})> _filterOptions = const [];

  String? _cachedFilterKey;
  List<DayEntry> _filteredSorted = const [];

  StatsTimeRange? _cachedSliceRange;
  StatsRangeSlice? _sliceCache;
  StatsOverviewMetrics? _overviewCache;
  List<MoodTimelinePoint>? _timelineCache;
  List<WeekdayMetric>? _weekdaysCache;
  List<HeatmapDayCell>? _heatmapCache;
  TimeOfDayMoodResult? _timeOfDayCache;
  MoodRecoveryModel? _recoveryCache;
  RecapPeriod? _cachedRecapPeriod;
  String? _cachedLocaleTag;
  RecapDigest? _recapCache;

  int? _cachedMinSamples;
  List<DriverImpactMetric>? _driversCache;
  List<TagCoOccurrencePair>? _coOccurrenceCache;

  List<CategoryItem>? _cachedCategoriesRef;
  List<HabitInsightMetric>? _habitsCache;
  List<HabitCorrelationCell>? _habitMatrixCache;

  List<DailyHeartRatePoint>? _cachedDailyHrRef;
  BiometricSummaryMetrics? _biometricsCache;
  List<BiometricMetricCorrelation>? _healthCorrsCache;

  @override
  bool get wantKeepAlive => true;

  bool get _hasActiveCrossFilter =>
      _selectedFilterTag != null || _selectedFilterEmotion != null;

  void _invalidateRangeCaches() {
    _sliceCache = null;
    _overviewCache = null;
    _timelineCache = null;
    _weekdaysCache = null;
    _heatmapCache = null;
    _timeOfDayCache = null;
    _recoveryCache = null;
    _recapCache = null;
    _driversCache = null;
    _coOccurrenceCache = null;
    _habitsCache = null;
    _habitMatrixCache = null;
    _biometricsCache = null;
    _healthCorrsCache = null;
  }

  @override
  void initState() {
    super.initState();
    _loadDailyHr();
  }

  @override
  void didUpdateWidget(covariant StatsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.entries, widget.entries)) {
      _cachedEntriesRef = null;
      _cachedFilterKey = null;
      _invalidateRangeCaches();
    }
    if (!identical(oldWidget.categories, widget.categories)) {
      _cachedCategoriesRef = null;
      _habitsCache = null;
      _habitMatrixCache = null;
      _recapCache = null;
    }
  }

  Future<void> _loadDailyHr() async {
    if (!mounted) return;
    setState(() => _loadingHr = true);
    final days = _timeRange.trailingDays ?? 0;
    final list = await TelemetryService.instance.fetchDailyHistory(days: days);
    if (mounted) {
      setState(() {
        _dailyHr = list;
        _loadingHr = false;
      });
    }
  }

  String _formatDelta(double? delta) {
    if (delta == null || !delta.isFinite) return '—';
    final sign = delta >= 0 ? '+' : '';
    return '$sign${delta.toStringAsFixed(2)}';
  }

  String _formatR(double? r) {
    if (r == null || !r.isFinite) return '—';
    final sign = r >= 0 ? '+' : '';
    return '$sign${r.toStringAsFixed(2)}';
  }

  String _moodLabel(AppLocalizations l10n, MoodScore mood) => switch (mood) {
        MoodScore.veryBad => l10n.statMoodVeryBad,
        MoodScore.bad => l10n.statMoodBad,
        MoodScore.neutral => l10n.statMoodNeutral,
        MoodScore.good => l10n.statMoodGood,
        MoodScore.veryGood => l10n.statMoodVeryGood,
      };

  String _weekdayShort(AppLocalizations l10n, int weekday) => switch (weekday) {
        1 => l10n.statWeekdayShortMon,
        2 => l10n.statWeekdayShortTue,
        3 => l10n.statWeekdayShortWed,
        4 => l10n.statWeekdayShortThu,
        5 => l10n.statWeekdayShortFri,
        6 => l10n.statWeekdayShortSat,
        _ => l10n.statWeekdayShortSun,
      };

  List<String> _weekdayInitials(AppLocalizations l10n) => [
        l10n.statWeekdayInitialMon,
        l10n.statWeekdayInitialTue,
        l10n.statWeekdayInitialWed,
        l10n.statWeekdayInitialThu,
        l10n.statWeekdayInitialFri,
        l10n.statWeekdayInitialSat,
        l10n.statWeekdayInitialSun,
      ];

  String _periodLabel(AppLocalizations l10n, String key) => switch (key) {
        'morning' => l10n.statPeriodMorning,
        'midday' => l10n.statPeriodMidday,
        'afternoon' => l10n.statPeriodAfternoon,
        'evening' => l10n.statPeriodEvening,
        _ => l10n.statPeriodNight,
      };

  String _healthMetricLabel(
    AppLocalizations l10n,
    String key,
    String fallback,
  ) =>
      switch (key) {
        'sleep_minutes' => l10n.statMetricSleepDuration,
        'steps' => l10n.statMetricDailySteps,
        'hrv_rmssd_ms' => l10n.statMetricHrvRmssd,
        _ => fallback,
      };

  void _toggleCrossFilter({String? tag, String? emotion}) {
    setState(() {
      if (tag != null) {
        _selectedFilterTag = _selectedFilterTag == tag ? null : tag;
      }
      if (emotion != null) {
        _selectedFilterEmotion =
            _selectedFilterEmotion == emotion ? null : emotion;
      }
      _cachedFilterKey = null;
      _invalidateRangeCaches();
    });
  }

  void _clearCrossFilters() {
    setState(() {
      _selectedFilterTag = null;
      _selectedFilterEmotion = null;
      _cachedFilterKey = null;
      _invalidateRangeCaches();
    });
  }

  Future<void> _exportAnalytics(String format) async {
    if (_exporting) return;
    setState(() => _exporting = true);

    try {
      final slice = _sliceCache ??
          StatsAnalytics.filterByRange(_filteredSorted, _timeRange);
      final overview = _overviewCache ??
          StatsAnalytics.computeOverview(
            slice.current,
            slice.previous,
            _filteredSorted,
            slice.spanDays,
          );
      final drivers = _driversCache ??
          StatsAnalytics.computeDriverImpacts(
            slice.current,
            minSamples: _minSamples,
          );
      final habits = _habitsCache ??
          StatsAnalytics.computeHabits(
            slice.current,
            widget.categories,
            slice.spanDays,
          );
      final biometrics = _biometricsCache ??
          StatsAnalytics.computeBiometrics(
            slice.current,
            _dailyHr,
            slice.startDate,
            slice.endDate,
          );
      final healthCorrs = _healthCorrsCache ??
          StatsAnalytics.computeHealthMetricCorrelations(
            slice.current,
            dailyHr: _dailyHr,
          );
      final recovery =
          _recoveryCache ?? StatsAnalytics.computeMoodRecovery(slice.current);
      final coOccurrences = _coOccurrenceCache ??
          StatsAnalytics.computeTagCoOccurrences(slice.current);
      final recap = _recapCache ??
          StatsAnalytics.computeRecapDigest(
            _filteredSorted,
            period: _recapPeriod,
            categories: widget.categories,
            dailyHr: _dailyHr,
            l10n: context.l10n,
          );

      final isCsv = format == 'csv';
      final content = isCsv
          ? StatsAnalytics.buildAnalyticsCsv(
              entries: slice.current,
              overview: overview,
              drivers: drivers,
              habits: habits,
              biometrics: biometrics,
              healthCorrelations: healthCorrs,
            )
          : StatsAnalytics.buildAnalyticsJson(
              entries: slice.current,
              range: _timeRange,
              overview: overview,
              drivers: drivers,
              habits: habits,
              biometrics: biometrics,
              healthCorrelations: healthCorrs,
              recovery: recovery,
              coOccurrences: coOccurrences,
              recap: recap,
            );

      final timestamp =
          DateFormat('yyyy-MM-dd_HH-mm-ss').format(DateTime.now().toUtc());
      final ext = isCsv ? 'csv' : 'json';
      final mimeType = isCsv ? 'text/csv' : 'application/json';
      final fileName = 'PAWSITIVE-STATS-${_timeRange.label}-$timestamp.$ext';

      bool savedViaSaf = false;
      try {
        final result = await BiometricService.instance.runWithLockSuppressed(
          () => _filesChannel.invokeMethod<bool>('saveFileSaf', {
            'fileName': fileName,
            'content': content,
            'mimeType': mimeType,
          }),
        );
        savedViaSaf = result ?? false;
      } on MissingPluginException {
        savedViaSaf = false;
      } on PlatformException {
        savedViaSaf = false;
      }

      if (savedViaSaf) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(context.l10n.statExportSaved(fileName))),
          );
        }
        return;
      }

      // Fallback: write to <appDocs>/exports/ and invoke native share sheet
      final appDocs = await getApplicationDocumentsDirectory();
      final exportsDir = Directory(p.join(appDocs.path, 'exports'));
      if (!await exportsDir.exists()) {
        await exportsDir.create(recursive: true);
      }
      final file = File(p.join(exportsDir.path, fileName));
      await file.writeAsString(content);

      bool shared = false;
      final shareTitle = mounted
          ? context.l10n.statExportShareTitle
          : 'Export Pawsitive Analytics';
      try {
        final res = await BiometricService.instance.runWithLockSuppressed(
          () => _filesChannel.invokeMethod<bool>('shareFile', {
            'path': file.path,
            'mimeType': mimeType,
            'title': shareTitle,
          }),
        );
        shared = res ?? false;
      } on MissingPluginException {
        shared = false;
      } on PlatformException {
        shared = false;
      }

      if (mounted) {
        final l10n = context.l10n;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              shared
                  ? l10n.statExported(fileName)
                  : l10n.statExportSavedLocal(fileName),
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.statExportFailed('$e'))),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _exporting = false);
      }
    }
  }

  void _rebuildFilterOptions() {
    final counts = <String, ({String label, bool isEmotion, int count})>{};
    for (final e in _allSorted) {
      for (final em in e.emotions
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .toSet()) {
        final key = 'emo::${em.toLowerCase()}';
        final prev = counts[key];
        counts[key] = (
          label: prev?.label ?? em,
          isEmotion: true,
          count: (prev?.count ?? 0) + 1,
        );
      }
      for (final t
          in e.tags.map((s) => s.trim()).where((s) => s.isNotEmpty).toSet()) {
        final key = 'tag::${t.toLowerCase()}';
        final prev = counts[key];
        counts[key] = (
          label: prev?.label ?? t,
          isEmotion: false,
          count: (prev?.count ?? 0) + 1,
        );
      }
    }
    final list = counts.values.toList()
      ..sort((a, b) => b.count.compareTo(a.count));
    _filterOptions = list.take(20).toList();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = context.l10n;
    final localeTag = Localizations.localeOf(context).toLanguageTag();

    if (!identical(_cachedEntriesRef, widget.entries)) {
      _allSorted = StatsAnalytics.activeSortedEntries(widget.entries);
      _cachedEntriesRef = widget.entries;
      _rebuildFilterOptions();
      _cachedFilterKey = null;
      _invalidateRangeCaches();
    }

    final filterKey =
        '${_selectedFilterTag ?? ''}||${_selectedFilterEmotion ?? ''}';
    if (_cachedFilterKey != filterKey) {
      _filteredSorted = StatsAnalytics.filterEntries(
        _allSorted,
        tag: _selectedFilterTag,
        emotion: _selectedFilterEmotion,
      );
      _cachedFilterKey = filterKey;
      _invalidateRangeCaches();
    }

    if (_sliceCache == null || _cachedSliceRange != _timeRange) {
      _sliceCache = StatsAnalytics.filterByRange(_filteredSorted, _timeRange);
      _cachedSliceRange = _timeRange;
      _overviewCache = null;
      _timelineCache = null;
      _weekdaysCache = null;
      _timeOfDayCache = null;
      _recoveryCache = null;
      _driversCache = null;
      _coOccurrenceCache = null;
      _habitsCache = null;
      _habitMatrixCache = null;
      _biometricsCache = null;
      _healthCorrsCache = null;
    }

    final allSorted = _allSorted;
    final filteredSorted = _filteredSorted;
    final slice = _sliceCache!;

    final overview = _overviewCache ??= StatsAnalytics.computeOverview(
      slice.current,
      slice.previous,
      filteredSorted,
      slice.spanDays,
    );
    final timeline =
        _timelineCache ??= StatsAnalytics.computeTimeline(slice.current);
    final weekdays =
        _weekdaysCache ??= StatsAnalytics.computeWeekdays(slice.current);

    if (!identical(_cachedCategoriesRef, widget.categories)) {
      _habitsCache = null;
      _habitMatrixCache = null;
      _recapCache = null;
      _cachedCategoriesRef = widget.categories;
    }
    if (!identical(_cachedDailyHrRef, _dailyHr)) {
      _biometricsCache = null;
      _healthCorrsCache = null;
      _recapCache = null;
      _cachedDailyHrRef = _dailyHr;
    }
    if (_cachedRecapPeriod != _recapPeriod || _cachedLocaleTag != localeTag) {
      _recapCache = null;
      _cachedRecapPeriod = _recapPeriod;
      _cachedLocaleTag = localeTag;
    }

    final heatmap = (_activeTab == _StatsSubTab.overview)
        ? (_heatmapCache ??=
            StatsAnalytics.computeAnnualHeatmap(filteredSorted))
        : (_heatmapCache ?? const <HeatmapDayCell>[]);
    final timeOfDay = (_activeTab == _StatsSubTab.overview)
        ? (_timeOfDayCache ??=
            StatsAnalytics.computeTimeOfDayMood(slice.current))
        : (_timeOfDayCache ??
            const TimeOfDayMoodResult(
              periods: [],
              hourly: [],
              totalTimestampedCheckIns: 0,
            ));
    final recovery = (_activeTab == _StatsSubTab.overview)
        ? (_recoveryCache ??= StatsAnalytics.computeMoodRecovery(slice.current))
        : (_recoveryCache ??
            const MoodRecoveryModel(
              lowDayCount: 0,
              evaluableLowDays: 0,
              reboundedCount: 0,
              reboundProbabilityPct: 0,
              avgRecoveryDays: null,
              topRecoveryTags: [],
            ));
    final recap = (_activeTab == _StatsSubTab.overview)
        ? (_recapCache ??= StatsAnalytics.computeRecapDigest(
            filteredSorted,
            period: _recapPeriod,
            categories: widget.categories,
            dailyHr: _dailyHr,
            l10n: l10n,
          ))
        : _recapCache;

    if (_cachedMinSamples != _minSamples) {
      _driversCache = null;
      _cachedMinSamples = _minSamples;
    }
    final drivers = (_activeTab == _StatsSubTab.drivers)
        ? (_driversCache ??= StatsAnalytics.computeDriverImpacts(
            slice.current,
            minSamples: _minSamples,
          ))
        : (_driversCache ?? const <DriverImpactMetric>[]);
    final coOccurrences = (_activeTab == _StatsSubTab.drivers)
        ? (_coOccurrenceCache ??=
            StatsAnalytics.computeTagCoOccurrences(slice.current))
        : (_coOccurrenceCache ?? const <TagCoOccurrencePair>[]);

    final habits = (_activeTab == _StatsSubTab.habitsHr)
        ? (_habitsCache ??= StatsAnalytics.computeHabits(
            slice.current,
            widget.categories,
            slice.spanDays,
          ))
        : (_habitsCache ?? const <HabitInsightMetric>[]);
    final habitMatrix = (_activeTab == _StatsSubTab.habitsHr)
        ? (_habitMatrixCache ??= StatsAnalytics.computeHabitCorrelationMatrix(
            slice.current,
            widget.categories,
          ))
        : (_habitMatrixCache ?? const <HabitCorrelationCell>[]);

    final biometrics = (_activeTab == _StatsSubTab.habitsHr)
        ? (_biometricsCache ??= StatsAnalytics.computeBiometrics(
            slice.current,
            _dailyHr,
            slice.startDate,
            slice.endDate,
          ))
        : (_biometricsCache ??
            StatsAnalytics.computeBiometrics(
              const [],
              const [],
              slice.startDate,
              slice.endDate,
            ));
    final healthCorrs = (_activeTab == _StatsSubTab.habitsHr)
        ? (_healthCorrsCache ??= StatsAnalytics.computeHealthMetricCorrelations(
            slice.current,
            dailyHr: _dailyHr,
          ))
        : (_healthCorrsCache ?? const <BiometricMetricCorrelation>[]);

    final activeHabit = habits.isEmpty
        ? null
        : habits.where((h) => h.id == _selectedHabitId).firstOrNull ??
            habits.first;

    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.statScreenTitle),
        actions: [
          if (allSorted.isNotEmpty)
            PopupMenuButton<String>(
              icon: _exporting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.file_download_outlined),
              tooltip: l10n.statExportAnalyticsTooltip,
              enabled: !_exporting,
              onSelected: _exportAnalytics,
              itemBuilder: (context) => [
                PopupMenuItem(
                  value: 'csv',
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.table_chart_outlined, size: 20),
                    title: Text(l10n.statExportCsv),
                  ),
                ),
                PopupMenuItem(
                  value: 'json',
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.data_object_rounded, size: 20),
                    title: Text(l10n.statExportJson),
                  ),
                ),
              ],
            ),
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: l10n.statRefreshBiometricsTooltip,
            onPressed: _loadDailyHr,
          ),
        ],
      ),
      body: allSorted.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.insights_rounded,
                        size: 48, color: scheme.outline),
                    const SizedBox(height: 12),
                    Text(
                      l10n.statEmptyTitle,
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l10n.statEmptySubtitle,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            )
          : ListView(
              padding: EdgeInsets.fromLTRB(16, 6, 16, 20 + bottomInset),
              children: [
                // Global Date Range Filter
                SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<StatsTimeRange>(
                    segments: StatsTimeRange.values
                        .map((r) => ButtonSegment(
                              value: r,
                              label: Text(r.localizedLabel(l10n)),
                            ))
                        .toList(),
                    selected: {_timeRange},
                    showSelectedIcon: false,
                    onSelectionChanged: (sel) {
                      setState(() => _timeRange = sel.first);
                      _loadDailyHr();
                    },
                  ),
                ),
                const SizedBox(height: 10),

                // 3 Sub-Tabs Selector
                SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<_StatsSubTab>(
                    segments: [
                      ButtonSegment(
                        value: _StatsSubTab.overview,
                        label: Text(l10n.statTabOverview),
                        icon: const Icon(Icons.dashboard_outlined, size: 16),
                      ),
                      ButtonSegment(
                        value: _StatsSubTab.drivers,
                        label: Text(l10n.statTabDrivers),
                        icon: const Icon(Icons.hub_outlined, size: 16),
                      ),
                      ButtonSegment(
                        value: _StatsSubTab.habitsHr,
                        label: Text(l10n.statTabHabitsHr),
                        icon:
                            const Icon(Icons.monitor_heart_outlined, size: 16),
                      ),
                    ],
                    selected: {_activeTab},
                    showSelectedIcon: false,
                    onSelectionChanged: (sel) =>
                        setState(() => _activeTab = sel.first),
                  ),
                ),

                // Global Tag / Emotion Cross-Filter Bar
                if (_filterOptions.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  _buildCrossFilterBar(theme, slice.current.length),
                ],
                const SizedBox(height: 14),

                if (_hasActiveCrossFilter && slice.current.isEmpty)
                  _buildEmptyFilterNotice(theme),

                if (_activeTab == _StatsSubTab.overview)
                  ..._buildOverviewTab(
                    theme,
                    overview,
                    timeline,
                    weekdays,
                    slice.spanDays,
                    recap,
                    heatmap,
                    timeOfDay,
                    recovery,
                  ),
                if (_activeTab == _StatsSubTab.drivers)
                  ..._buildDriversTab(
                    theme,
                    overview,
                    drivers,
                    coOccurrences,
                    slice.current,
                  ),
                if (_activeTab == _StatsSubTab.habitsHr)
                  ..._buildHabitsHrTab(
                    theme,
                    habits,
                    activeHabit,
                    habitMatrix,
                    biometrics,
                    healthCorrs,
                  ),
              ],
            ),
    );
  }

  Widget _buildCrossFilterBar(ThemeData theme, int matchingDays) {
    final scheme = theme.colorScheme;
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.filter_alt_outlined,
                size: 15, color: scheme.onSurfaceVariant),
            const SizedBox(width: 4),
            Text(
              _hasActiveCrossFilter
                  ? l10n.statCrossFilterActive(matchingDays)
                  : l10n.statCrossFilterPrompt,
              style: theme.textTheme.labelSmall?.copyWith(
                color: _hasActiveCrossFilter
                    ? scheme.primary
                    : scheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
            const Spacer(),
            if (_hasActiveCrossFilter)
              TextButton(
                onPressed: _clearCrossFilters,
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: const Size(0, 26),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child:
                    Text(l10n.statClear, style: const TextStyle(fontSize: 12)),
              ),
          ],
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: 34,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _filterOptions.length,
            separatorBuilder: (_, __) => const SizedBox(width: 6),
            itemBuilder: (_, idx) {
              final opt = _filterOptions[idx];
              final selected = opt.isEmotion
                  ? _selectedFilterEmotion == opt.label
                  : _selectedFilterTag == opt.label;
              return FilterChip(
                label: Text(
                  opt.label,
                  style: const TextStyle(fontSize: 11.5),
                ),
                avatar: Icon(
                  opt.isEmotion
                      ? Icons.mood_outlined
                      : Icons.local_offer_outlined,
                  size: 14,
                ),
                selected: selected,
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                onSelected: (_) => _toggleCrossFilter(
                  tag: opt.isEmotion ? null : opt.label,
                  emotion: opt.isEmotion ? opt.label : null,
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyFilterNotice(ThemeData theme) {
    final scheme = theme.colorScheme;
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.6),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Icon(Icons.filter_alt_off_outlined,
                  color: scheme.onSurfaceVariant),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  l10n.statEmptyFilterNotice(_timeRange.localizedLabel(l10n)),
                  style: theme.textTheme.bodySmall,
                ),
              ),
              TextButton(
                onPressed: _clearCrossFilters,
                child: Text(l10n.statReset),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ================= TAB 1: OVERVIEW =================
  List<Widget> _buildOverviewTab(
    ThemeData theme,
    StatsOverviewMetrics overview,
    List<MoodTimelinePoint> timeline,
    List<WeekdayMetric> weekdays,
    int spanDays,
    RecapDigest? recap,
    List<HeatmapDayCell> heatmap,
    TimeOfDayMoodResult timeOfDay,
    MoodRecoveryModel recovery,
  ) {
    final scheme = theme.colorScheme;
    final l10n = context.l10n;
    return [
      // Local Zero-Knowledge Weekly / Monthly Recap Digest Card
      if (recap != null) ...[
        _buildRecapDigestCard(theme, recap),
        const SizedBox(height: 12),
      ],

      // 2x2 KPI Grid
      GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
        childAspectRatio: 1.72,
        children: [
          _buildKpiCard(
            theme,
            icon: Icons.analytics_rounded,
            accent: scheme.primary,
            title: l10n.statAverageMood,
            value: overview.totalLogs > 0
                ? overview.avgMood.toStringAsFixed(2)
                : '—',
            unit: '/ 5',
            subtitle: overview.moodDelta != null
                ? l10n.statVsPriorRange(
                    _formatDelta(overview.moodDelta),
                    _timeRange.localizedLabel(l10n),
                  )
                : l10n.statLoggedDaysCount(overview.totalLogs),
            subtitleColor: overview.moodDelta == null
                ? null
                : (overview.moodDelta! >= 0
                    ? const Color(0xFF2DD4BF)
                    : scheme.error),
          ),
          _buildKpiCard(
            theme,
            icon: Icons.local_fire_department_rounded,
            accent: const Color(0xFFFFA726),
            title: l10n.statCurrentStreak,
            value: '${overview.currentStreak}',
            unit: l10n.statDayUnit,
            subtitle: l10n.statBestStreak(overview.bestStreak),
          ),
          _buildKpiCard(
            theme,
            icon: Icons.event_available_rounded,
            accent: const Color(0xFF66BB6A),
            title: l10n.statConsistency,
            value: '${overview.consistencyPct.round()}%',
            unit: '',
            subtitle: l10n.statOfSpanDays(overview.totalLogs, spanDays),
          ),
          _buildKpiCard(
            theme,
            icon: Icons.show_chart_rounded,
            accent: scheme.tertiary,
            title: l10n.statVolatility,
            value: overview.totalLogs > 1
                ? overview.moodStdDev.toStringAsFixed(2)
                : '—',
            unit: 'σ',
            subtitle: overview.avgIntraDaySwing != null
                ? l10n.statIntraDaySpread(
                    overview.avgIntraDaySwing!.toStringAsFixed(1),
                  )
                : l10n.statLowerSteadier,
          ),
        ],
      ),
      const SizedBox(height: 12),

      // Annual 52-Week Mood Heatmap
      _buildAnnualHeatmapCard(theme, heatmap),
      const SizedBox(height: 12),

      // Interactive Mood Trajectory + 7d MA
      Card(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.statTrajectoryTitle,
                          style: theme.textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        Text(
                          l10n.statTrajectorySubtitle,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  _buildLegendDot(const Color(0xFF2DD4BF), l10n.statLegend7dMa),
                ],
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 195,
                child: timeline.length < 2
                    ? Center(
                        child: Text(
                          l10n.statTrajectoryEmpty,
                          style: TextStyle(
                              color: scheme.onSurfaceVariant, fontSize: 13),
                        ),
                      )
                    : _buildTrajectoryChart(theme, timeline),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 12),

      // Time-of-Day Mood Curve Card
      _buildTimeOfDayCard(theme, timeOfDay),
      const SizedBox(height: 12),

      // Mood Recovery & Rebound Card
      _buildMoodRecoveryCard(theme, recovery),
      const SizedBox(height: 12),

      // Weekday Rhythm Bar Chart
      Card(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.statWeekdayRhythmTitle,
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
              Text(
                l10n.statWeekdayRhythmSubtitle,
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 175,
                child: _buildWeekdayChart(theme, weekdays),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 12),

      // Mood Distribution Card
      Card(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.statMoodDistributionTitle,
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              ...MoodScore.values.reversed.map((mood) {
                final count = overview.distribution[mood.value] ?? 0;
                final pct =
                    overview.totalLogs > 0 ? count / overview.totalLogs : 0.0;
                final color = widget.palette.getColorForScore(mood.value);
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 68,
                        child: Text(
                          _moodLabel(l10n, mood),
                          style: const TextStyle(
                              fontWeight: FontWeight.w600, fontSize: 13),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: pct,
                            backgroundColor: scheme.surfaceContainerHighest,
                            color: color,
                            minHeight: 11,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      SizedBox(
                        width: 64,
                        child: Text(
                          '$count (${(pct * 100).round()}%)',
                          textAlign: TextAlign.end,
                          style: TextStyle(
                            color: scheme.onSurfaceVariant,
                            fontSize: 12,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],
          ),
        ),
      ),
    ];
  }

  Widget _buildRecapDigestCard(ThemeData theme, RecapDigest recap) {
    final scheme = theme.colorScheme;
    final l10n = context.l10n;
    final deltaColor = recap.moodDelta == null
        ? scheme.onSurfaceVariant
        : (recap.moodDelta! >= 0 ? const Color(0xFF2DD4BF) : scheme.error);
    final periodLabel = recap.period.localizedLabel(l10n);

    return Card(
      color: scheme.primaryContainer.withValues(alpha: 0.28),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: scheme.primary.withValues(alpha: 0.22)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.auto_awesome_rounded,
                    size: 18, color: scheme.primary),
                const SizedBox(width: 6),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.statRecapDigestTitle(periodLabel),
                        style: theme.textTheme.titleSmall
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      Text(
                        l10n.statRecapLocalRange(
                            recap.startDate, recap.endDate),
                        style: theme.textTheme.labelSmall
                            ?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                SegmentedButton<RecapPeriod>(
                  segments: [
                    ButtonSegment(
                      value: RecapPeriod.weekly,
                      label: Text(l10n.statRecap7d,
                          style: const TextStyle(fontSize: 11)),
                    ),
                    ButtonSegment(
                      value: RecapPeriod.monthly,
                      label: Text(l10n.statRecap30d,
                          style: const TextStyle(fontSize: 11)),
                    ),
                  ],
                  selected: {_recapPeriod},
                  showSelectedIcon: false,
                  style: const ButtonStyle(
                    visualDensity: VisualDensity.compact,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onSelectionChanged: (sel) =>
                      setState(() => _recapPeriod = sel.first),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (recap.loggedDays == 0)
              Text(
                l10n.statRecapEmpty(periodLabel.toLowerCase()),
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: scheme.onSurfaceVariant),
              )
            else ...[
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _buildDigestPill(
                    theme,
                    l10n.statRecapAvg(recap.avgMood.toStringAsFixed(2)),
                    recap.moodDelta != null
                        ? l10n.statRecapVsPrev(_formatDelta(recap.moodDelta))
                        : '${recap.loggedDays}${l10n.statDayUnit}',
                    accent: deltaColor,
                  ),
                  _buildDigestPill(
                    theme,
                    l10n.statRecapCheckIns(recap.totalCheckIns),
                    l10n.statRecapStreak(recap.currentStreak),
                  ),
                  if (recap.goalHitRatePct != null)
                    _buildDigestPill(
                      theme,
                      l10n.statRecapGoals(recap.goalHitRatePct!.round()),
                      l10n.statRecapHabitTargetHit,
                      accent: const Color(0xFF66BB6A),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              if (recap.bestDay != null || recap.toughestDay != null)
                Row(
                  children: [
                    if (recap.bestDay != null)
                      Expanded(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: widget.onSelectDate != null
                              ? () => widget.onSelectDate!(recap.bestDay!.date)
                              : null,
                          child: Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: scheme.surface.withValues(alpha: 0.72),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  l10n.statRecapPeakDay,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: const Color(0xFF2DD4BF),
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  '${recap.bestDay!.date} (${recap.bestDay!.score}/5)',
                                  style: theme.textTheme.labelMedium
                                      ?.copyWith(fontWeight: FontWeight.w700),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    if (recap.bestDay != null && recap.toughestDay != null)
                      const SizedBox(width: 8),
                    if (recap.toughestDay != null)
                      Expanded(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: widget.onSelectDate != null
                              ? () =>
                                  widget.onSelectDate!(recap.toughestDay!.date)
                              : null,
                          child: Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: scheme.surface.withValues(alpha: 0.72),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  l10n.statRecapToughestDay,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: scheme.error,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  '${recap.toughestDay!.date} (${recap.toughestDay!.score}/5)',
                                  style: theme.textTheme.labelMedium
                                      ?.copyWith(fontWeight: FontWeight.w700),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              if (recap.topPositiveTags.isNotEmpty ||
                  recap.topNegativeTags.isNotEmpty) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    ...recap.topPositiveTags.map(
                      (t) => _buildMiniTagBadge(
                        theme,
                        '+ ${t.name}',
                        const Color(0xFF2DD4BF),
                      ),
                    ),
                    ...recap.topNegativeTags.map(
                      (t) => _buildMiniTagBadge(
                        theme,
                        '− ${t.name}',
                        scheme.error,
                      ),
                    ),
                  ],
                ),
              ],
              if (recap.biometricNote != null) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    Icon(Icons.bedtime_outlined,
                        size: 15, color: scheme.primary),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        recap.biometricNote!,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildDigestPill(
    ThemeData theme,
    String title,
    String subtitle, {
    Color? accent,
  }) {
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: scheme.surface.withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            title,
            style: theme.textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w800,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          Text(
            subtitle,
            style: theme.textTheme.labelSmall?.copyWith(
              fontSize: 10.5,
              color: accent ?? scheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMiniTagBadge(ThemeData theme, String label, Color accent) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: accent.withValues(alpha: 0.4)),
      ),
      child: Text(
        label,
        style: theme.textTheme.labelSmall?.copyWith(
          color: accent,
          fontWeight: FontWeight.w700,
          fontSize: 11,
        ),
      ),
    );
  }

  Widget _buildAnnualHeatmapCard(ThemeData theme, List<HeatmapDayCell> cells) {
    final scheme = theme.colorScheme;
    final l10n = context.l10n;
    const totalWeeks = 52;
    const cellSize = 11.0;
    const cellGap = 2.5;
    final loggedInYear = cells.where((c) => c.score != null).length;

    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.statHeatmapTitle,
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    Text(
                      l10n.statHeatmapSubtitle(loggedInYear),
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: List.generate(5, (idx) {
                    return Container(
                      width: 9,
                      height: 9,
                      margin: const EdgeInsets.only(left: 2.5),
                      decoration: BoxDecoration(
                        color: widget.palette.getColorForScore(idx + 1),
                        borderRadius: BorderRadius.circular(2.5),
                      ),
                    );
                  }),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: List.generate(7, (d) {
                      final show = d == 0 || d == 2 || d == 4;
                      final names = _weekdayInitials(l10n);
                      return SizedBox(
                        height: cellSize + cellGap,
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            show ? names[d] : '',
                            style: TextStyle(
                              fontSize: 9,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    reverse: true,
                    child: Row(
                      children: List.generate(totalWeeks, (w) {
                        final baseIdx = w * 7;
                        return Padding(
                          padding: const EdgeInsets.only(right: cellGap),
                          child: Column(
                            children: List.generate(7, (d) {
                              final idx = baseIdx + d;
                              if (idx >= cells.length) {
                                return const SizedBox(
                                    width: cellSize, height: cellSize);
                              }
                              final cell = cells[idx];
                              final color = cell.isInFuture
                                  ? Colors.transparent
                                  : (cell.score != null
                                      ? widget.palette
                                          .getColorForScore(cell.score!)
                                      : scheme.surfaceContainerHighest
                                          .withValues(alpha: 0.55));
                              return Padding(
                                padding: const EdgeInsets.only(bottom: cellGap),
                                child: Tooltip(
                                  message: cell.score != null
                                      ? '${cell.date}: ${_moodLabel(l10n, MoodScore.fromValue(cell.score!))} (${cell.score}/5)'
                                      : cell.date,
                                  child: GestureDetector(
                                    onTap: (cell.score != null &&
                                            widget.onSelectDate != null)
                                        ? () => widget.onSelectDate!(cell.date)
                                        : null,
                                    child: Container(
                                      width: cellSize,
                                      height: cellSize,
                                      decoration: BoxDecoration(
                                        color: color,
                                        borderRadius:
                                            BorderRadius.circular(2.5),
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }),
                          ),
                        );
                      }),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTimeOfDayCard(ThemeData theme, TimeOfDayMoodResult result) {
    final scheme = theme.colorScheme;
    final l10n = context.l10n;
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.statTimeOfDayTitle,
                        style: theme.textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      Text(
                        result.hasData
                            ? l10n.statTimeOfDaySubtitleData(
                                result.totalTimestampedCheckIns,
                              )
                            : l10n.statTimeOfDaySubtitleEmpty,
                        style: theme.textTheme.bodySmall
                            ?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                if (result.hasData &&
                    StatsAnalytics.isLowSampleSize(
                        result.totalTimestampedCheckIns))
                  _buildLowSampleBadge(theme, result.totalTimestampedCheckIns),
              ],
            ),
            const SizedBox(height: 14),
            if (!result.hasData)
              Text(
                l10n.statTimeOfDayEmpty,
                style:
                    TextStyle(color: scheme.onSurfaceVariant, fontSize: 12.5),
              )
            else
              SizedBox(
                height: 175,
                child: BarChart(
                  BarChartData(
                    minY: 0,
                    maxY: 5.3,
                    gridData: FlGridData(
                      show: true,
                      drawVerticalLine: false,
                      horizontalInterval: 1,
                      getDrawingHorizontalLine: (_) => FlLine(
                        color: scheme.outlineVariant.withValues(alpha: 0.3),
                        strokeWidth: 1,
                        dashArray: const [4, 4],
                      ),
                    ),
                    borderData: FlBorderData(show: false),
                    titlesData: FlTitlesData(
                      topTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false)),
                      rightTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false)),
                      leftTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          interval: 1,
                          reservedSize: 22,
                          getTitlesWidget: (v, _) => v <= 5
                              ? Text(
                                  '${v.toInt()}',
                                  style: TextStyle(
                                      fontSize: 10.5,
                                      color: scheme.onSurfaceVariant),
                                )
                              : const SizedBox.shrink(),
                        ),
                      ),
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 30,
                          getTitlesWidget: (v, _) {
                            final i = v.toInt();
                            if (i < 0 || i >= result.periods.length) {
                              return const SizedBox.shrink();
                            }
                            final b = result.periods[i];
                            return Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    _periodLabel(l10n, b.key),
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                      color: b.count > 0
                                          ? scheme.onSurface
                                          : scheme.onSurfaceVariant,
                                    ),
                                  ),
                                  Text(
                                    'n=${b.count}',
                                    style: TextStyle(
                                      fontSize: 8.5,
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    barTouchData: BarTouchData(
                      touchTooltipData: BarTouchTooltipData(
                        getTooltipColor: (_) => scheme.surfaceContainerHigh,
                        getTooltipItem: (group, _, rod, __) {
                          final b = result.periods[group.x];
                          final avgText =
                              b.count > 0 ? b.avgMood.toStringAsFixed(2) : '—';
                          return BarTooltipItem(
                            '${_periodLabel(l10n, b.key)} (${b.hourRangeLabel})\n${l10n.statTooltipAvg(avgText)} (n=${b.count})',
                            TextStyle(
                              color: scheme.onSurface,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          );
                        },
                      ),
                    ),
                    barGroups: List.generate(result.periods.length, (i) {
                      final b = result.periods[i];
                      final color = b.count > 0
                          ? widget.palette
                              .getColorForScore(b.avgMood.round().clamp(1, 5))
                              .withValues(alpha: b.isLowSample ? 0.65 : 1.0)
                          : scheme.surfaceContainerHighest;
                      return BarChartGroupData(
                        x: i,
                        barRods: [
                          BarChartRodData(
                            toY: b.count > 0 ? b.avgMood : 0.15,
                            width: 26,
                            color: color,
                            borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(8)),
                          ),
                        ],
                      );
                    }),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildMoodRecoveryCard(ThemeData theme, MoodRecoveryModel recovery) {
    final scheme = theme.colorScheme;
    final l10n = context.l10n;
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.statMoodRecoveryTitle,
                        style: theme.textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      Text(
                        l10n.statMoodRecoverySubtitle,
                        style: theme.textTheme.bodySmall
                            ?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                if (recovery.evaluableLowDays > 0 && recovery.isLowSample)
                  _buildLowSampleBadge(theme, recovery.evaluableLowDays),
              ],
            ),
            const SizedBox(height: 12),
            if (recovery.evaluableLowDays == 0)
              Text(
                recovery.lowDayCount == 0
                    ? l10n.statMoodRecoveryNoLowDays
                    : l10n.statMoodRecoveryNeedFollowUp,
                style:
                    TextStyle(color: scheme.onSurfaceVariant, fontSize: 12.5),
              )
            else ...[
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: 8,
                mainAxisSpacing: 8,
                childAspectRatio: 2.2,
                children: [
                  _buildCompactTile(
                    theme,
                    l10n.statReboundRateTitle,
                    '${recovery.reboundProbabilityPct.round()}%',
                    l10n.statReboundOfLowDays(
                      recovery.reboundedCount,
                      recovery.evaluableLowDays,
                    ),
                  ),
                  _buildCompactTile(
                    theme,
                    l10n.statAvgRecoveryTimeTitle,
                    recovery.avgRecoveryDays != null
                        ? l10n.statDaysValue(
                            recovery.avgRecoveryDays!.toStringAsFixed(1),
                          )
                        : '—',
                    l10n.statTotalLowDays(recovery.lowDayCount),
                  ),
                ],
              ),
              if (recovery.topRecoveryTags.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  l10n.statTopReboundTags,
                  style: theme.textTheme.labelMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: recovery.topRecoveryTags.map((t) {
                    return Chip(
                      label: Text(
                        '${t.name} · ${t.reboundRatePct.round()}% (${t.reboundCount}/${t.totalLowWindowCount})',
                        style: const TextStyle(fontSize: 11.5),
                      ),
                      backgroundColor:
                          const Color(0xFF2DD4BF).withValues(alpha: 0.16),
                      side: BorderSide(
                        color: const Color(0xFF2DD4BF).withValues(alpha: 0.45),
                      ),
                      visualDensity: VisualDensity.compact,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    );
                  }).toList(),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildTrajectoryChart(
    ThemeData theme,
    List<MoodTimelinePoint> timeline,
  ) {
    final scheme = theme.colorScheme;
    final l10n = context.l10n;
    final dailySpots = <FlSpot>[];
    final maSpots = <FlSpot>[];
    for (int i = 0; i < timeline.length; i++) {
      dailySpots.add(FlSpot(i.toDouble(), timeline[i].score.toDouble()));
      if (timeline[i].ma7 != null) {
        maSpots.add(FlSpot(i.toDouble(), timeline[i].ma7!));
      }
    }

    final maxX = math.max(1.0, (timeline.length - 1).toDouble());
    final step = math.max(1, (timeline.length / 4).ceil());

    return LineChart(
      LineChartData(
        minY: 1,
        maxY: 5,
        minX: 0,
        maxX: maxX,
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: 1,
          getDrawingHorizontalLine: (_) => FlLine(
            color: scheme.outlineVariant.withValues(alpha: 0.35),
            strokeWidth: 1,
            dashArray: const [4, 4],
          ),
        ),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              interval: 1,
              reservedSize: 22,
              getTitlesWidget: (val, _) => Text(
                val.toInt().toString(),
                style:
                    TextStyle(fontSize: 10.5, color: scheme.onSurfaceVariant),
              ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              interval: step.toDouble(),
              reservedSize: 22,
              getTitlesWidget: (val, _) {
                final idx = val.round();
                if (idx < 0 || idx >= timeline.length) {
                  return const SizedBox.shrink();
                }
                final d = timeline[idx].date;
                final short = d.length >= 10
                    ? '${d.substring(5, 7)}/${d.substring(8, 10)}'
                    : d;
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    short,
                    style:
                        TextStyle(fontSize: 10, color: scheme.onSurfaceVariant),
                  ),
                );
              },
            ),
          ),
        ),
        lineTouchData: LineTouchData(
          handleBuiltInTouches: true,
          touchCallback: (event, resp) {
            if (event is FlTapUpEvent &&
                widget.onSelectDate != null &&
                resp?.lineBarSpots != null &&
                resp!.lineBarSpots!.isNotEmpty) {
              final idx = resp.lineBarSpots!.first.x.round();
              if (idx >= 0 && idx < timeline.length) {
                widget.onSelectDate!(timeline[idx].date);
              }
            }
          },
          touchTooltipData: LineTouchTooltipData(
            getTooltipColor: (_) => scheme.surfaceContainerHigh,
            getTooltipItems: (spots) {
              return spots.asMap().entries.map((entry) {
                final spot = entry.value;
                if (entry.key > 0) return null;
                final idx = spot.x.round().clamp(0, timeline.length - 1);
                final pt = timeline[idx];
                final maText = pt.ma7 != null
                    ? '\n${l10n.statLegend7dMa}: ${pt.ma7!.toStringAsFixed(2)}'
                    : '';
                return LineTooltipItem(
                  '${pt.date}\n${l10n.statTooltipMoodLine(pt.score, _moodLabel(l10n, MoodScore.fromValue(pt.score)))}$maText',
                  TextStyle(
                    color: scheme.onSurface,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                );
              }).toList();
            },
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: dailySpots,
            isCurved: true,
            curveSmoothness: 0.25,
            color: scheme.primary,
            barWidth: 2.2,
            dotData: FlDotData(
              show: timeline.length <= 35,
              getDotPainter: (spot, _, __, idx) {
                final score = timeline[idx.clamp(0, timeline.length - 1)].score;
                return FlDotCirclePainter(
                  radius: 3.5,
                  color: widget.palette.getColorForScore(score),
                  strokeWidth: 1.2,
                  strokeColor: scheme.surface,
                );
              },
            ),
            belowBarData: BarAreaData(
              show: true,
              gradient: LinearGradient(
                colors: [
                  scheme.primary.withValues(alpha: 0.28),
                  scheme.primary.withValues(alpha: 0.0),
                ],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
            ),
          ),
          if (maSpots.length >= 2)
            LineChartBarData(
              spots: maSpots,
              isCurved: true,
              curveSmoothness: 0.35,
              color: const Color(0xFF2DD4BF),
              barWidth: 2.4,
              dotData: const FlDotData(show: false),
            ),
        ],
      ),
    );
  }

  Widget _buildWeekdayChart(ThemeData theme, List<WeekdayMetric> weekdays) {
    final scheme = theme.colorScheme;
    final l10n = context.l10n;
    return BarChart(
      BarChartData(
        minY: 0,
        maxY: 5.3,
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: 1,
          getDrawingHorizontalLine: (_) => FlLine(
            color: scheme.outlineVariant.withValues(alpha: 0.3),
            strokeWidth: 1,
            dashArray: const [4, 4],
          ),
        ),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              interval: 1,
              reservedSize: 22,
              getTitlesWidget: (v, _) => v <= 5
                  ? Text(
                      '${v.toInt()}',
                      style: TextStyle(
                          fontSize: 10.5, color: scheme.onSurfaceVariant),
                    )
                  : const SizedBox.shrink(),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 22,
              getTitlesWidget: (v, _) {
                final i = v.toInt();
                if (i < 0 || i >= weekdays.length) {
                  return const SizedBox.shrink();
                }
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    _weekdayShort(l10n, weekdays[i].weekday),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        barTouchData: BarTouchData(
          touchTooltipData: BarTouchTooltipData(
            getTooltipColor: (_) => scheme.surfaceContainerHigh,
            getTooltipItem: (group, _, rod, __) {
              final w = weekdays[group.x];
              final avgText = w.count > 0 ? w.avg.toStringAsFixed(2) : '—';
              return BarTooltipItem(
                '${_weekdayShort(l10n, w.weekday)}\n${l10n.statTooltipAvg(avgText)} (${w.count}${l10n.statDayUnit})',
                TextStyle(
                  color: scheme.onSurface,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
              );
            },
          ),
        ),
        barGroups: List.generate(weekdays.length, (i) {
          final w = weekdays[i];
          final rounded = w.avg.round().clamp(1, 5);
          final color = w.count > 0
              ? widget.palette.getColorForScore(rounded)
              : scheme.surfaceContainerHighest;
          return BarChartGroupData(
            x: i,
            barRods: [
              BarChartRodData(
                toY: w.count > 0 ? w.avg : 0.15,
                width: 22,
                color: color,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(8)),
              ),
            ],
          );
        }),
      ),
    );
  }

  // ================= TAB 2: DRIVERS =================
  List<Widget> _buildDriversTab(
    ThemeData theme,
    StatsOverviewMetrics overview,
    List<DriverImpactMetric> drivers,
    List<TagCoOccurrencePair> coOccurrences,
    List<DayEntry> currentEntries,
  ) {
    final scheme = theme.colorScheme;
    final l10n = context.l10n;

    final filtered = _nextDayCarryover
        ? (drivers.where((d) => d.nextDayDelta != null).toList()
          ..sort(
              (a, b) => (b.nextDayDelta ?? 0).compareTo(a.nextDayDelta ?? 0)))
        : drivers;

    final boosters = filtered
        .where(
            (d) => (_nextDayCarryover ? (d.nextDayDelta ?? 0) : d.delta) >= 0)
        .take(6)
        .toList();
    final drainers = filtered
        .where((d) => (_nextDayCarryover ? (d.nextDayDelta ?? 0) : d.delta) < 0)
        .toList()
        .reversed
        .take(6)
        .toList();

    final maxAbsDelta = filtered.isEmpty
        ? 1.0
        : math.max(
            0.4,
            filtered
                .map((d) =>
                    (_nextDayCarryover ? (d.nextDayDelta ?? 0) : d.delta).abs())
                .reduce(math.max),
          );

    // Frequent tags count
    final tagCounts = <String, ({bool isEmotion, int count})>{};
    for (final e in currentEntries) {
      for (final t
          in e.tags.map((s) => s.trim()).where((s) => s.isNotEmpty).toSet()) {
        final prev = tagCounts[t];
        tagCounts[t] = (isEmotion: false, count: (prev?.count ?? 0) + 1);
      }
      for (final em in e.emotions
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .toSet()) {
        final prev = tagCounts[em];
        tagCounts[em] = (isEmotion: true, count: (prev?.count ?? 0) + 1);
      }
    }
    final sortedTags = tagCounts.entries.toList()
      ..sort((a, b) => b.value.count.compareTo(a.value.count));

    return [
      // Timing Mode + Min Samples Strip
      Card(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SegmentedButton<bool>(
                segments: [
                  ButtonSegment(
                      value: false, label: Text(l10n.statSameDayImpact)),
                  ButtonSegment(value: true, label: Text(l10n.statNextDayLag1)),
                ],
                selected: {_nextDayCarryover},
                showSelectedIcon: false,
                onSelectionChanged: (sel) =>
                    setState(() => _nextDayCarryover = sel.first),
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    l10n.statMinSampleSize,
                    style: theme.textTheme.labelMedium
                        ?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                  Wrap(
                    spacing: 6,
                    children: [1, 2, 3, 5, 7].map((n) {
                      return ChoiceChip(
                        label: Text('n≥$n',
                            style: const TextStyle(fontSize: 11.5)),
                        selected: _minSamples == n,
                        visualDensity: VisualDensity.compact,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        onSelected: (_) => setState(() => _minSamples = n),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 12),

      // Boosters & Drainers Diverging Impact Card
      Card(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _nextDayCarryover
                    ? l10n.statNextDayCarryoverTitle
                    : l10n.statMoodBoostersDrainersTitle,
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
              Text(
                l10n.statDriversSubtitle(overview.avgMood.toStringAsFixed(2)),
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 14),
              if (filtered.isEmpty)
                Text(
                  l10n.statDriversEmpty,
                  style:
                      TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
                )
              else ...[
                if (boosters.isNotEmpty) ...[
                  _buildDriverSectionTitle(theme, l10n.statTopBoosters,
                      const Color(0xFF2DD4BF), Icons.trending_up_rounded),
                  const SizedBox(height: 8),
                  ...boosters
                      .map((d) => _buildDriverRow(theme, d, maxAbsDelta, true)),
                ],
                if (boosters.isNotEmpty && drainers.isNotEmpty)
                  const SizedBox(height: 14),
                if (drainers.isNotEmpty) ...[
                  _buildDriverSectionTitle(theme, l10n.statMoodDrainers,
                      scheme.error, Icons.trending_down_rounded),
                  const SizedBox(height: 8),
                  ...drainers.map(
                      (d) => _buildDriverRow(theme, d, maxAbsDelta, false)),
                ],
              ],
            ],
          ),
        ),
      ),
      const SizedBox(height: 12),

      // Tag Co-Occurrence Pairs Card
      _buildTagCoOccurrenceCard(theme, coOccurrences),
      const SizedBox(height: 12),

      // Frequent Tags & Emotions
      Card(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.statFrequentTagsTitle,
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
              Text(
                l10n.statFrequentTagsSubtitle,
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 12),
              if (sortedTags.isEmpty)
                Text(
                  l10n.statNoTagsLogged,
                  style:
                      TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
                )
              else
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: sortedTags.take(24).map((e) {
                    final isSelected = e.value.isEmotion
                        ? _selectedFilterEmotion == e.key
                        : _selectedFilterTag == e.key;
                    return FilterChip(
                      label: Text('${e.key} (${e.value.count})',
                          style: const TextStyle(fontSize: 12)),
                      selected: isSelected,
                      visualDensity: VisualDensity.compact,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      onSelected: (_) => _toggleCrossFilter(
                        tag: e.value.isEmotion ? null : e.key,
                        emotion: e.value.isEmotion ? e.key : null,
                      ),
                    );
                  }).toList(),
                ),
            ],
          ),
        ),
      ),
    ];
  }

  Widget _buildDriverSectionTitle(
    ThemeData theme,
    String title,
    Color color,
    IconData icon,
  ) {
    return Row(
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 6),
        Text(
          title,
          style: theme.textTheme.labelLarge
              ?.copyWith(color: color, fontWeight: FontWeight.bold),
        ),
      ],
    );
  }

  Widget _buildDriverRow(
    ThemeData theme,
    DriverImpactMetric driver,
    double maxAbsDelta,
    bool positive,
  ) {
    final scheme = theme.colorScheme;
    final val = _nextDayCarryover ? (driver.nextDayDelta ?? 0) : driver.delta;
    final count = _nextDayCarryover ? driver.nextDayCount : driver.count;
    final avg =
        _nextDayCarryover ? (driver.nextDayAvg ?? driver.avg) : driver.avg;
    final pVal = _nextDayCarryover ? driver.nextDayPValue : driver.pValue;
    final isLow =
        _nextDayCarryover ? driver.isNextDayLowSample : driver.isLowSample;
    final isSignificant = pVal != null && pVal < 0.05 && !isLow;
    final ratio = (val.abs() / maxAbsDelta).clamp(0.06, 1.0);
    final accent = positive ? const Color(0xFF2DD4BF) : scheme.error;
    final rText = !_nextDayCarryover && driver.pearsonR != null
        ? ' · r=${_formatR(driver.pearsonR)}'
        : '';

    return Opacity(
      opacity: isLow ? 0.68 : 1.0,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(
                          driver.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 13.5),
                        ),
                      ),
                      const SizedBox(width: 6),
                      if (pVal != null)
                        _buildPValueBadge(theme, pVal, isSignificant),
                      if (isLow) ...[
                        const SizedBox(width: 4),
                        _buildLowSampleBadge(theme, count),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  context.l10n.statDriverAvgLabel(
                    _formatDelta(val),
                    avg.toStringAsFixed(1),
                    count,
                    rText,
                  ),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: accent,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 5),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: ratio,
                minHeight: 8,
                backgroundColor: scheme.surfaceContainerHighest,
                color: isLow ? accent.withValues(alpha: 0.55) : accent,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTagCoOccurrenceCard(
    ThemeData theme,
    List<TagCoOccurrencePair> pairs,
  ) {
    final scheme = theme.colorScheme;
    final l10n = context.l10n;
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.statCoOccurrenceTitle,
              style: theme.textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            Text(
              l10n.statCoOccurrenceSubtitle,
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 12),
            if (pairs.isEmpty)
              Text(
                l10n.statCoOccurrenceEmpty,
                style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
              )
            else
              ...pairs.take(8).map((pair) {
                final moodColor = widget.palette
                    .getColorForScore(pair.avgMood.round().clamp(1, 5));
                final deltaColor =
                    pair.delta >= 0 ? const Color(0xFF2DD4BF) : scheme.error;
                return Opacity(
                  opacity: pair.isLowSample ? 0.72 : 1.0,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerHighest
                            .withValues(alpha: 0.4),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: moodColor,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${pair.tagA}  +  ${pair.tagB}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 12.5,
                              ),
                            ),
                          ),
                          if (pair.isLowSample) ...[
                            _buildLowSampleBadge(theme, pair.count),
                            const SizedBox(width: 6),
                          ],
                          Text(
                            '${pair.count}× · ${pair.avgMood.toStringAsFixed(1)}',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: scheme.onSurfaceVariant,
                              fontFeatures: const [
                                FontFeature.tabularFigures()
                              ],
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            _formatDelta(pair.delta),
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: deltaColor,
                              fontFeatures: const [
                                FontFeature.tabularFigures()
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }

  // ================= TAB 3: HABITS & HR =================
  List<Widget> _buildHabitsHrTab(
    ThemeData theme,
    List<HabitInsightMetric> habits,
    HabitInsightMetric? activeHabit,
    List<HabitCorrelationCell> habitMatrix,
    BiometricSummaryMetrics biometrics,
    List<BiometricMetricCorrelation> healthCorrs,
  ) {
    final scheme = theme.colorScheme;
    final l10n = context.l10n;

    return [
      // Section A: Habits Card
      Card(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.checklist_rounded,
                      color: scheme.primary, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      l10n.statHabitVolumeTitle,
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                  ),
                  if (activeHabit != null && activeHabit.isLowSample)
                    _buildLowSampleBadge(theme, activeHabit.activeDays),
                ],
              ),
              const SizedBox(height: 10),
              if (activeHabit == null)
                Text(
                  l10n.statHabitEmpty,
                  style:
                      TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
                )
              else ...[
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: habits.map((h) {
                    return ChoiceChip(
                      label: Text(
                        CategoryDisplayHelper.localizedName(h.name, l10n),
                        style: const TextStyle(fontSize: 12),
                      ),
                      selected: h.id == activeHabit.id,
                      visualDensity: VisualDensity.compact,
                      onSelected: (_) =>
                          setState(() => _selectedHabitId = h.id),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 8,
                  childAspectRatio: 2.0,
                  children: [
                    _buildCompactTile(
                      theme,
                      l10n.statTotalVolume,
                      StatsAnalytics.formatHabitValue(
                        activeHabit.totalValue,
                        activeHabit.type,
                        activeHabit.unit,
                      ),
                      l10n.statActiveDaysCount(activeHabit.activeDays),
                    ),
                    _buildCompactTile(
                      theme,
                      activeHabit.hasGoal
                          ? l10n.statGoalHitRate
                          : l10n.statCompletion,
                      activeHabit.hasGoal && activeHabit.goalHitPct != null
                          ? '${activeHabit.goalHitPct!.round()}%'
                          : '${activeHabit.completionPct.round()}%',
                      activeHabit.hasGoal
                          ? l10n.statTargetPerPeriod(
                              StatsAnalytics.formatHabitValue(
                                activeHabit.goalValue!,
                                activeHabit.type,
                                activeHabit.unit,
                              ),
                              activeHabit.goalPeriod == 'weekly'
                                  ? l10n.statPeriodWk
                                  : l10n.statPeriodDay,
                            )
                          : l10n.statStreakAndBest(
                              activeHabit.currentStreak,
                              activeHabit.bestStreak,
                            ),
                    ),
                    _buildCompactTile(
                      theme,
                      l10n.statMoodDelta,
                      _formatDelta(activeHabit.moodDelta),
                      activeHabit.pearsonR != null
                          ? 'r=${_formatR(activeHabit.pearsonR)} · ${StatsAnalytics.formatPValue(activeHabit.pValue)}'
                          : l10n.statNeedMoreLogsForR,
                    ),
                    _buildCompactTile(
                      theme,
                      l10n.statAvgActiveDay,
                      StatsAnalytics.formatHabitValue(
                        activeHabit.avgWhenActive,
                        activeHabit.type,
                        activeHabit.unit,
                      ),
                      l10n.statStreakAndBest(
                        activeHabit.currentStreak,
                        activeHabit.bestStreak,
                      ),
                    ),
                  ],
                ),

                // Habit Daily Timeline + Goal Target Line
                if (activeHabit.dailyPoints.length >= 2) ...[
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        l10n.statDailyHabitTimeline,
                        style: theme.textTheme.labelLarge
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      if (activeHabit.hasGoal)
                        _buildLegendDot(
                          const Color(0xFF2DD4BF),
                          activeHabit.goalPeriod == 'weekly'
                              ? l10n.statDailyPaceTarget
                              : l10n.statGoalTarget,
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 165,
                    child: _buildHabitTimelineChart(theme, activeHabit),
                  ),
                ],

                if (activeHabit.dosageTiers.length >= 2) ...[
                  const SizedBox(height: 14),
                  Text(
                    l10n.statDosageTierTitle,
                    style: theme.textTheme.labelLarge
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 165,
                    child:
                        _buildHabitDosageChart(theme, activeHabit.dosageTiers),
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
      const SizedBox(height: 12),

      // Section A2: Habit × Habit Correlation Matrix
      if (habitMatrix.isNotEmpty) ...[
        _buildHabitCorrelationMatrixCard(theme, habitMatrix),
        const SizedBox(height: 12),
      ],

      // Section B: Daily Heart Rate × Mood Card
      Card(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.favorite_rounded,
                          color: Color(0xFFEF5350), size: 20),
                      const SizedBox(width: 8),
                      Text(
                        l10n.statHeartRateMoodTitle,
                        style: theme.textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  if (_loadingHr)
                    const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              if (biometrics.daysWithHr == 0)
                Text(
                  _loadingHr ? l10n.statLoadingHrHistory : l10n.statNoHrHistory,
                  style:
                      TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
                )
              else ...[
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 8,
                  childAspectRatio: 2.0,
                  children: [
                    _buildCompactTile(
                      theme,
                      l10n.statAvgRestingP10,
                      '${biometrics.avgRestingBpm.round()} bpm',
                      biometrics.restingVsMoodR != null
                          ? 'r=${_formatR(biometrics.restingVsMoodR)} · ${StatsAnalytics.formatPValue(biometrics.restingVsMoodPValue)}'
                          : l10n.statMatchedDays(biometrics.overlapDays),
                    ),
                    _buildCompactTile(
                      theme,
                      l10n.statAvgDailyBpm,
                      '${biometrics.avgDailyBpm.round()} bpm',
                      biometrics.avgVsMoodR != null
                          ? 'r=${_formatR(biometrics.avgVsMoodR)} · ${StatsAnalytics.formatPValue(biometrics.avgVsMoodPValue)}'
                          : l10n.statHrDaysCount(biometrics.daysWithHr),
                    ),
                    _buildCompactTile(
                      theme,
                      l10n.statPeakRecorded,
                      '${biometrics.peakBpm} bpm',
                      l10n.statMaxInRange(_timeRange.localizedLabel(l10n)),
                    ),
                    _buildCompactTile(
                      theme,
                      l10n.statCardioPlusPeak,
                      '${biometrics.cardioPlusPeakMin.round()} min',
                      l10n.statCardioThreshold,
                    ),
                  ],
                ),
                if (biometrics.dailyJoined.length >= 2) ...[
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        l10n.statDailyBpmChartTitle,
                        style: theme.textTheme.labelLarge
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      Row(
                        children: [
                          _buildLegendDot(
                              const Color(0xFF66BB6A), l10n.statLegendRest),
                          const SizedBox(width: 8),
                          _buildLegendDot(
                              const Color(0xFFFFA726), l10n.statLegendAvg),
                          const SizedBox(width: 8),
                          _buildLegendDot(
                              const Color(0xFFEF5350), l10n.statLegendMax),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 185,
                    child: _buildBiometricsChart(theme, biometrics.dailyJoined),
                  ),
                ],

                // HR Zones Stacked Bar Chart
                if (biometrics.dailyJoined.any((d) => d.totalZoneMin > 0)) ...[
                  const SizedBox(height: 18),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        l10n.statHrZonesTitle,
                        style: theme.textTheme.labelLarge
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 10,
                    runSpacing: 4,
                    children: [
                      _buildLegendDot(
                          const Color(0xFF2DD4BF), l10n.statZoneResting),
                      _buildLegendDot(
                          const Color(0xFF38BDF8), l10n.statZoneLight),
                      _buildLegendDot(
                          const Color(0xFFFFA726), l10n.statZoneCardio),
                      _buildLegendDot(
                          const Color(0xFFEF5350), l10n.statZonePeak),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 175,
                    child: _buildHrZonesStackedChart(
                      theme,
                      biometrics.dailyJoined,
                    ),
                  ),
                ],

                // BPM × Mood Scatter + Regression Line
                if (biometrics.overlapDays >= 2) ...[
                  const SizedBox(height: 18),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.statBpmMoodScatterTitle,
                              style: theme.textTheme.labelLarge
                                  ?.copyWith(fontWeight: FontWeight.bold),
                            ),
                            Text(
                              _scatterUseRestingBpm
                                  ? 'r=${_formatR(biometrics.restingVsMoodR)} · ${StatsAnalytics.formatPValue(biometrics.restingVsMoodPValue)} · n=${biometrics.overlapDays}'
                                  : 'r=${_formatR(biometrics.avgVsMoodR)} · ${StatsAnalytics.formatPValue(biometrics.avgVsMoodPValue)} · n=${biometrics.overlapDays}',
                              style: theme.textTheme.labelSmall
                                  ?.copyWith(color: scheme.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                      SegmentedButton<bool>(
                        segments: [
                          ButtonSegment(
                            value: false,
                            label: Text(l10n.statLegendAvg,
                                style: const TextStyle(fontSize: 10.5)),
                          ),
                          ButtonSegment(
                            value: true,
                            label: Text(l10n.statLegendRest,
                                style: const TextStyle(fontSize: 10.5)),
                          ),
                        ],
                        selected: {_scatterUseRestingBpm},
                        showSelectedIcon: false,
                        style: const ButtonStyle(
                          visualDensity: VisualDensity.compact,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onSelectionChanged: (sel) =>
                            setState(() => _scatterUseRestingBpm = sel.first),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 180,
                    child: _buildBpmMoodScatterChart(theme, biometrics),
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
      const SizedBox(height: 12),

      // Section C: Sleep / Steps / HRV (RMSSD) × Mood Correlation Cards
      _buildHealthCorrelationsCard(theme, healthCorrs),
    ];
  }

  Widget _buildHabitTimelineChart(ThemeData theme, HabitInsightMetric habit) {
    final scheme = theme.colorScheme;
    final l10n = context.l10n;
    final pts = habit.dailyPoints;
    final spots = <FlSpot>[];
    double maxVal = 1.0;
    for (int i = 0; i < pts.length; i++) {
      spots.add(FlSpot(i.toDouble(), pts[i].value));
      if (pts[i].value > maxVal) maxVal = pts[i].value;
    }

    double? targetLineY;
    String? targetLabel;
    if (habit.hasGoal && habit.goalValue != null) {
      if (habit.goalPeriod == 'daily') {
        targetLineY = habit.goalValue!;
        targetLabel = l10n.statGoalWithVal(
          StatsAnalytics.formatHabitValue(targetLineY, habit.type, habit.unit),
        );
      } else if (habit.goalPeriod == 'weekly') {
        targetLineY = habit.goalValue! / 7.0;
        targetLabel = l10n.statPaceWithVal(
          StatsAnalytics.formatHabitValue(targetLineY, habit.type, habit.unit),
        );
      }
      if (targetLineY != null && targetLineY > maxVal) {
        maxVal = targetLineY;
      }
    }

    final step = math.max(1, (pts.length / 4).ceil());

    return LineChart(
      LineChartData(
        minY: 0,
        maxY: maxVal * 1.18,
        minX: 0,
        maxX: math.max(1.0, (pts.length - 1).toDouble()),
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          getDrawingHorizontalLine: (_) => FlLine(
            color: scheme.outlineVariant.withValues(alpha: 0.3),
            strokeWidth: 1,
            dashArray: const [4, 4],
          ),
        ),
        borderData: FlBorderData(show: false),
        extraLinesData: ExtraLinesData(
          horizontalLines: [
            if (targetLineY != null)
              HorizontalLine(
                y: targetLineY,
                color: const Color(0xFF2DD4BF),
                strokeWidth: 1.8,
                dashArray: const [6, 4],
                label: HorizontalLineLabel(
                  show: true,
                  alignment: Alignment.topRight,
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF2DD4BF),
                  ),
                  labelResolver: (_) => targetLabel ?? l10n.statGoalLabel,
                ),
              ),
          ],
        ),
        titlesData: FlTitlesData(
          topTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 34,
              getTitlesWidget: (v, _) => Text(
                v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(1),
                style: TextStyle(fontSize: 9.5, color: scheme.onSurfaceVariant),
              ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              interval: step.toDouble(),
              reservedSize: 22,
              getTitlesWidget: (v, _) {
                final idx = v.round();
                if (idx < 0 || idx >= pts.length) {
                  return const SizedBox.shrink();
                }
                final d = pts[idx].date;
                final short = d.length >= 10
                    ? '${d.substring(5, 7)}/${d.substring(8, 10)}'
                    : d;
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    short,
                    style: TextStyle(
                        fontSize: 9.5, color: scheme.onSurfaceVariant),
                  ),
                );
              },
            ),
          ),
        ),
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipColor: (_) => scheme.surfaceContainerHigh,
            getTooltipItems: (touched) {
              return touched.map((s) {
                final idx = s.x.round().clamp(0, pts.length - 1);
                final pt = pts[idx];
                final valText = StatsAnalytics.formatHabitValue(
                  pt.value,
                  habit.type,
                  habit.unit,
                );
                return LineTooltipItem(
                  '${pt.date}\n$valText · ${l10n.statMoodScoreInline(pt.mood)}',
                  TextStyle(
                    color: scheme.onSurface,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                );
              }).toList();
            },
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isCurved: true,
            curveSmoothness: 0.2,
            color: scheme.primary,
            barWidth: 2.2,
            dotData: FlDotData(
              show: pts.length <= 35,
              getDotPainter: (spot, _, __, idx) {
                final pt = pts[idx.clamp(0, pts.length - 1)];
                return FlDotCirclePainter(
                  radius: pt.metGoal ? 3.8 : 2.8,
                  color: pt.metGoal ? const Color(0xFF2DD4BF) : scheme.primary,
                  strokeWidth: 1,
                  strokeColor: scheme.surface,
                );
              },
            ),
            belowBarData: BarAreaData(
              show: true,
              color: scheme.primary.withValues(alpha: 0.14),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHabitCorrelationMatrixCard(
    ThemeData theme,
    List<HabitCorrelationCell> matrix,
  ) {
    final scheme = theme.colorScheme;
    final l10n = context.l10n;
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.grid_on_rounded, color: scheme.tertiary, size: 19),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.statHabitMatrixTitle,
                        style: theme.textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      Text(
                        l10n.statHabitMatrixSubtitle,
                        style: theme.textTheme.bodySmall
                            ?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ...matrix.take(10).map((cell) {
              final r = cell.pearsonR;
              final accent = r == null
                  ? scheme.outline
                  : (r >= 0 ? const Color(0xFF2DD4BF) : scheme.error);
              final sig = cell.pValue != null &&
                  cell.pValue! < 0.05 &&
                  !cell.isLowSample;
              return Opacity(
                opacity: cell.isLowSample ? 0.7 : 1.0,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${CategoryDisplayHelper.localizedName(cell.habitAName, l10n)}  ×  ${CategoryDisplayHelper.localizedName(cell.habitBName, l10n)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 12.5,
                              ),
                            ),
                          ),
                          if (cell.pValue != null) ...[
                            _buildPValueBadge(theme, cell.pValue!, sig),
                            const SizedBox(width: 5),
                          ],
                          if (cell.isLowSample) ...[
                            _buildLowSampleBadge(theme, cell.sampleCount),
                            const SizedBox(width: 5),
                          ],
                          Text(
                            'r=${_formatR(r)} (n=${cell.sampleCount})',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: accent,
                              fontFeatures: const [
                                FontFeature.tabularFigures()
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(5),
                        child: LinearProgressIndicator(
                          value: (r?.abs() ?? 0.0).clamp(0.04, 1.0),
                          minHeight: 7,
                          backgroundColor: scheme.surfaceContainerHighest,
                          color: accent,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _buildHrZonesStackedChart(
    ThemeData theme,
    List<BiometricDayJoined> days,
  ) {
    final scheme = theme.colorScheme;
    final visible = days.length > 21 ? days.sublist(days.length - 21) : days;
    double maxY = 10.0;
    for (final d in visible) {
      if (d.totalZoneMin > maxY) maxY = d.totalZoneMin;
    }

    final step = math.max(1, (visible.length / 4).ceil());
    return BarChart(
      BarChartData(
        minY: 0,
        maxY: maxY * 1.15,
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          getDrawingHorizontalLine: (_) => FlLine(
            color: scheme.outlineVariant.withValues(alpha: 0.3),
            strokeWidth: 1,
            dashArray: const [4, 4],
          ),
        ),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 34,
              getTitlesWidget: (v, _) => Text(
                '${v.round()}m',
                style: TextStyle(fontSize: 9.5, color: scheme.onSurfaceVariant),
              ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 22,
              getTitlesWidget: (v, _) {
                final i = v.toInt();
                if (i < 0 || i >= visible.length || i % step != 0) {
                  return const SizedBox.shrink();
                }
                final d = visible[i].date;
                final short = d.length >= 10
                    ? '${d.substring(5, 7)}/${d.substring(8, 10)}'
                    : d;
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    short,
                    style: TextStyle(
                        fontSize: 9.5, color: scheme.onSurfaceVariant),
                  ),
                );
              },
            ),
          ),
        ),
        barTouchData: BarTouchData(
          touchTooltipData: BarTouchTooltipData(
            getTooltipColor: (_) => scheme.surfaceContainerHigh,
            getTooltipItem: (group, _, rod, __) {
              final d = visible[group.x];
              return BarTooltipItem(
                '${d.date}\n${context.l10n.statZoneTooltip(d.zoneRestingMin.round(), d.zoneLightMin.round(), d.zoneCardioMin.round(), d.zonePeakMin.round())}',
                TextStyle(
                  color: scheme.onSurface,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                ),
              );
            },
          ),
        ),
        barGroups: List.generate(visible.length, (i) {
          final d = visible[i];
          final z1 = d.zoneRestingMin;
          final z2 = z1 + d.zoneLightMin;
          final z3 = z2 + d.zoneCardioMin;
          final z4 = z3 + d.zonePeakMin;
          return BarChartGroupData(
            x: i,
            barRods: [
              BarChartRodData(
                toY: z4,
                width: visible.length > 14 ? 9 : 16,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(5)),
                rodStackItems: [
                  if (d.zoneRestingMin > 0)
                    BarChartRodStackItem(0, z1, const Color(0xFF2DD4BF)),
                  if (d.zoneLightMin > 0)
                    BarChartRodStackItem(z1, z2, const Color(0xFF38BDF8)),
                  if (d.zoneCardioMin > 0)
                    BarChartRodStackItem(z2, z3, const Color(0xFFFFA726)),
                  if (d.zonePeakMin > 0)
                    BarChartRodStackItem(z3, z4, const Color(0xFFEF5350)),
                ],
              ),
            ],
          );
        }),
      ),
    );
  }

  Widget _buildBpmMoodScatterChart(
    ThemeData theme,
    BiometricSummaryMetrics biometrics,
  ) {
    final scheme = theme.colorScheme;
    final matched =
        biometrics.dailyJoined.where((d) => d.mood != null).toList();
    if (matched.length < 2) {
      return Center(
        child: Text(
          context.l10n.statScatterNeedOverlap,
          style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12.5),
        ),
      );
    }

    final points = matched
        .map((d) => (
              date: d.date,
              x: _scatterUseRestingBpm ? d.restingBpm.toDouble() : d.avgBpm,
              mood: d.mood!,
            ))
        .toList()
      ..sort((a, b) => a.x.compareTo(b.x));

    final minX = points.first.x;
    final maxX = points.last.x;
    final padX = math.max(4.0, (maxX - minX) * 0.12);
    final regression = _scatterUseRestingBpm
        ? biometrics.restingBpmRegression
        : biometrics.avgBpmRegression;

    final scatterSpots =
        points.map((pt) => FlSpot(pt.x, pt.mood.toDouble())).toList();
    final regSpots = regression != null && maxX > minX
        ? [
            FlSpot(minX, regression.predict(minX).clamp(1.0, 5.0)),
            FlSpot(maxX, regression.predict(maxX).clamp(1.0, 5.0)),
          ]
        : <FlSpot>[];

    return LineChart(
      LineChartData(
        minX: minX - padX,
        maxX: maxX + padX,
        minY: 0.7,
        maxY: 5.3,
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: 1,
          getDrawingHorizontalLine: (_) => FlLine(
            color: scheme.outlineVariant.withValues(alpha: 0.3),
            strokeWidth: 1,
            dashArray: const [4, 4],
          ),
        ),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              interval: 1,
              reservedSize: 22,
              getTitlesWidget: (v, _) =>
                  v >= 1 && v <= 5 && v == v.roundToDouble()
                      ? Text('${v.toInt()}',
                          style: TextStyle(
                              fontSize: 10, color: scheme.onSurfaceVariant))
                      : const SizedBox.shrink(),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 22,
              getTitlesWidget: (v, _) => Padding(
                padding: const EdgeInsets.only(top: 5),
                child: Text(
                  '${v.round()}',
                  style:
                      TextStyle(fontSize: 9.5, color: scheme.onSurfaceVariant),
                ),
              ),
            ),
          ),
        ),
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipColor: (_) => scheme.surfaceContainerHigh,
            getTooltipItems: (touched) {
              return touched.map((s) {
                if (s.barIndex != 0) return null;
                final idx = s.spotIndex.clamp(0, points.length - 1);
                final pt = points[idx];
                return LineTooltipItem(
                  '${pt.date}\n${context.l10n.statBpmTooltip(pt.x.round(), pt.mood)}',
                  TextStyle(
                    color: scheme.onSurface,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                );
              }).toList();
            },
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: scatterSpots,
            barWidth: 0,
            color: Colors.transparent,
            dotData: FlDotData(
              show: true,
              getDotPainter: (spot, _, __, idx) {
                final pt = points[idx.clamp(0, points.length - 1)];
                return FlDotCirclePainter(
                  radius: 4.5,
                  color: widget.palette.getColorForScore(pt.mood),
                  strokeWidth: 1.2,
                  strokeColor: scheme.surface,
                );
              },
            ),
          ),
          if (regSpots.length == 2)
            LineChartBarData(
              spots: regSpots,
              isCurved: false,
              color: scheme.primary,
              barWidth: 2,
              dashArray: const [6, 4],
              dotData: const FlDotData(show: false),
            ),
        ],
      ),
    );
  }

  Widget _buildHealthCorrelationsCard(
    ThemeData theme,
    List<BiometricMetricCorrelation> corrs,
  ) {
    final scheme = theme.colorScheme;
    final l10n = context.l10n;
    final hasAny = corrs.any((c) => c.sampleCount > 0);

    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.health_and_safety_outlined,
                    color: scheme.primary, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.statHealthCorrTitle,
                        style: theme.textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      Text(
                        l10n.statHealthCorrSubtitle,
                        style: theme.textTheme.bodySmall
                            ?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (!hasAny)
              Text(
                l10n.statHealthCorrEmpty,
                style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
              )
            else
              ...corrs.map((corr) => _buildSingleHealthMetricRow(theme, corr)),
          ],
        ),
      ),
    );
  }

  Widget _buildSingleHealthMetricRow(
    ThemeData theme,
    BiometricMetricCorrelation corr,
  ) {
    final scheme = theme.colorScheme;
    final l10n = context.l10n;
    final localeTag = Localizations.localeOf(context).toLanguageTag();
    final icon = switch (corr.metricKey) {
      'sleep_minutes' => Icons.bedtime_rounded,
      'steps' => Icons.directions_walk_rounded,
      _ => Icons.monitor_heart_rounded,
    };
    final avgFormatted = switch (corr.metricKey) {
      'sleep_minutes' => corr.sampleCount > 0
          ? '${corr.avgValue.round() ~/ 60}h ${corr.avgValue.round() % 60}m'
          : '—',
      'steps' => corr.sampleCount > 0
          ? NumberFormat.decimalPattern(localeTag).format(corr.avgValue.round())
          : '—',
      _ => corr.sampleCount > 0 ? '${corr.avgValue.round()} ms' : '—',
    };

    final rColor = corr.pearsonR == null
        ? scheme.onSurfaceVariant
        : (corr.pearsonR! >= 0 ? const Color(0xFF2DD4BF) : scheme.error);
    final isSig =
        corr.pValue != null && corr.pValue! < 0.05 && !corr.isLowSample;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Opacity(
        opacity: corr.sampleCount > 0 && corr.isLowSample ? 0.72 : 1.0,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHighest.withValues(alpha: 0.42),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, size: 17, color: scheme.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _healthMetricLabel(l10n, corr.metricKey, corr.label),
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                        Text(
                          corr.sampleCount > 0
                              ? l10n.statAvgDaysLabel(
                                  avgFormatted,
                                  corr.sampleCount,
                                )
                              : l10n.statNoDataInRange,
                          style: theme.textTheme.labelSmall
                              ?.copyWith(color: scheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  if (corr.sampleCount > 0) ...[
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          corr.pearsonR != null
                              ? 'r = ${_formatR(corr.pearsonR)}'
                              : l10n.statNeed3Days,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: rColor,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        const SizedBox(height: 2),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (corr.pValue != null)
                              _buildPValueBadge(theme, corr.pValue!, isSig),
                            if (corr.isLowSample) ...[
                              const SizedBox(width: 4),
                              _buildLowSampleBadge(theme, corr.sampleCount),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ],
                ],
              ),
              if (corr.points.length >= 3) ...[
                const SizedBox(height: 10),
                SizedBox(
                  height: 110,
                  child: _buildMiniMetricScatterChart(theme, corr),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMiniMetricScatterChart(
    ThemeData theme,
    BiometricMetricCorrelation corr,
  ) {
    final scheme = theme.colorScheme;
    final pts = List<BiometricScatterPoint>.from(corr.points)
      ..sort((a, b) => a.x.compareTo(b.x));
    final minX = pts.first.x;
    final maxX = pts.last.x;
    final padX = math.max(1.0, (maxX - minX) * 0.12);

    final scatterSpots = pts.map((p) => FlSpot(p.x, p.y)).toList();
    final reg = corr.regression;
    final regSpots = reg != null && maxX > minX
        ? [
            FlSpot(minX, reg.predict(minX).clamp(1.0, 5.0)),
            FlSpot(maxX, reg.predict(maxX).clamp(1.0, 5.0)),
          ]
        : <FlSpot>[];

    return LineChart(
      LineChartData(
        minX: minX - padX,
        maxX: maxX + padX,
        minY: 0.7,
        maxY: 5.3,
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: 2,
          getDrawingHorizontalLine: (_) => FlLine(
            color: scheme.outlineVariant.withValues(alpha: 0.25),
            strokeWidth: 1,
            dashArray: const [3, 3],
          ),
        ),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              interval: 2,
              reservedSize: 20,
              getTitlesWidget: (v, _) => (v == 1 || v == 3 || v == 5)
                  ? Text('${v.toInt()}',
                      style: TextStyle(
                          fontSize: 9.5, color: scheme.onSurfaceVariant))
                  : const SizedBox.shrink(),
            ),
          ),
          bottomTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: scatterSpots,
            barWidth: 0,
            color: Colors.transparent,
            dotData: FlDotData(
              show: true,
              getDotPainter: (spot, _, __, idx) {
                final pt = pts[idx.clamp(0, pts.length - 1)];
                return FlDotCirclePainter(
                  radius: 3.6,
                  color: widget.palette.getColorForScore(pt.mood),
                  strokeWidth: 1,
                  strokeColor: scheme.surface,
                );
              },
            ),
          ),
          if (regSpots.length == 2)
            LineChartBarData(
              spots: regSpots,
              isCurved: false,
              color: scheme.primary,
              barWidth: 1.8,
              dashArray: const [5, 3],
              dotData: const FlDotData(show: false),
            ),
        ],
      ),
    );
  }

  Widget _buildHabitDosageChart(ThemeData theme, List<HabitDosageTier> tiers) {
    final scheme = theme.colorScheme;
    return BarChart(
      BarChartData(
        minY: 1,
        maxY: 5.2,
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: 1,
          getDrawingHorizontalLine: (_) => FlLine(
            color: scheme.outlineVariant.withValues(alpha: 0.3),
            strokeWidth: 1,
            dashArray: const [4, 4],
          ),
        ),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              interval: 1,
              reservedSize: 22,
              getTitlesWidget: (v, _) => v <= 5
                  ? Text('${v.toInt()}',
                      style: TextStyle(
                          fontSize: 10, color: scheme.onSurfaceVariant))
                  : const SizedBox.shrink(),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 24,
              getTitlesWidget: (v, _) {
                final i = v.toInt();
                if (i < 0 || i >= tiers.length) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    tiers[i].label,
                    style:
                        TextStyle(fontSize: 10, color: scheme.onSurfaceVariant),
                  ),
                );
              },
            ),
          ),
        ),
        barGroups: List.generate(tiers.length, (i) {
          final t = tiers[i];
          final color =
              widget.palette.getColorForScore(t.avgMood.round().clamp(1, 5));
          return BarChartGroupData(
            x: i,
            barRods: [
              BarChartRodData(
                toY: t.avgMood,
                width: 26,
                color: color,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(8)),
              ),
            ],
          );
        }),
      ),
    );
  }

  Widget _buildBiometricsChart(
    ThemeData theme,
    List<BiometricDayJoined> days,
  ) {
    final scheme = theme.colorScheme;
    final restSpots = <FlSpot>[];
    final avgSpots = <FlSpot>[];
    final maxSpots = <FlSpot>[];
    int minVal = 50;
    int maxVal = 150;

    for (int i = 0; i < days.length; i++) {
      final d = days[i];
      restSpots.add(FlSpot(i.toDouble(), d.restingBpm.toDouble()));
      avgSpots.add(FlSpot(i.toDouble(), d.avgBpm));
      maxSpots.add(FlSpot(i.toDouble(), d.maxBpm.toDouble()));
      if (d.restingBpm < minVal) minVal = d.restingBpm;
      if (d.maxBpm > maxVal) maxVal = d.maxBpm;
    }

    final step = math.max(1, (days.length / 4).ceil());
    return LineChart(
      LineChartData(
        minY: math.max(35, (minVal - 10)).toDouble(),
        maxY: (maxVal + 10).toDouble(),
        minX: 0,
        maxX: math.max(1.0, (days.length - 1).toDouble()),
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          getDrawingHorizontalLine: (_) => FlLine(
            color: scheme.outlineVariant.withValues(alpha: 0.3),
            strokeWidth: 1,
            dashArray: const [4, 4],
          ),
        ),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 32,
              getTitlesWidget: (v, _) => Text(
                '${v.round()}',
                style: TextStyle(fontSize: 10, color: scheme.onSurfaceVariant),
              ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              interval: step.toDouble(),
              reservedSize: 22,
              getTitlesWidget: (v, _) {
                final i = v.round();
                if (i < 0 || i >= days.length) return const SizedBox.shrink();
                final d = days[i].date;
                final short = d.length >= 10
                    ? '${d.substring(5, 7)}/${d.substring(8, 10)}'
                    : d;
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(short,
                      style: TextStyle(
                          fontSize: 10, color: scheme.onSurfaceVariant)),
                );
              },
            ),
          ),
        ),
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipColor: (_) => scheme.surfaceContainerHigh,
            getTooltipItems: (spots) {
              return spots.asMap().entries.map((entry) {
                if (entry.key > 0) return null;
                final idx = entry.value.x.round().clamp(0, days.length - 1);
                final d = days[idx];
                final moodLine = d.mood != null
                    ? '\n${context.l10n.statMoodScoreInline(d.mood!)}'
                    : '';
                return LineTooltipItem(
                  '${d.date}\n${context.l10n.statBiometricsTooltip(d.restingBpm, d.avgBpm.round(), d.maxBpm)}$moodLine',
                  TextStyle(
                      color: scheme.onSurface,
                      fontSize: 11,
                      fontWeight: FontWeight.w600),
                );
              }).toList();
            },
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: maxSpots,
            isCurved: true,
            color: const Color(0xFFEF5350),
            barWidth: 1.5,
            dashArray: const [4, 4],
            dotData: const FlDotData(show: false),
          ),
          LineChartBarData(
            spots: avgSpots,
            isCurved: true,
            color: const Color(0xFFFFA726),
            barWidth: 2.2,
            dotData: const FlDotData(show: false),
          ),
          LineChartBarData(
            spots: restSpots,
            isCurved: true,
            color: const Color(0xFF66BB6A),
            barWidth: 2.2,
            dotData: const FlDotData(show: false),
          ),
        ],
      ),
    );
  }

  Widget _buildPValueBadge(ThemeData theme, double pValue, bool significant) {
    final scheme = theme.colorScheme;
    final bg = significant
        ? const Color(0xFF2DD4BF).withValues(alpha: 0.16)
        : scheme.surfaceContainerHighest;
    final fg = significant ? const Color(0xFF2DD4BF) : scheme.onSurfaceVariant;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        StatsAnalytics.formatPValue(pValue),
        style: TextStyle(
          fontSize: 9.5,
          fontWeight: FontWeight.w700,
          color: fg,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }

  Widget _buildLowSampleBadge(ThemeData theme, int n) {
    final scheme = theme.colorScheme;
    final l10n = context.l10n;
    return Tooltip(
      message: l10n.statSmallSampleTooltip(
        n,
        StatsAnalytics.lowSampleThreshold,
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: scheme.outlineVariant.withValues(alpha: 0.6),
          ),
        ),
        child: Text(
          l10n.statLowSampleBadge(n),
          style: TextStyle(
            fontSize: 9.5,
            fontWeight: FontWeight.w600,
            color: scheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }

  Widget _buildKpiCard(
    ThemeData theme, {
    required IconData icon,
    required Color accent,
    required String title,
    required String value,
    required String unit,
    required String subtitle,
    Color? subtitleColor,
  }) {
    final scheme = theme.colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Icon(icon, size: 15, color: accent),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  value,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                if (unit.isNotEmpty) ...[
                  const SizedBox(width: 4),
                  Text(
                    unit,
                    style: theme.textTheme.labelSmall
                        ?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ],
              ],
            ),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                color: subtitleColor ?? scheme.onSurfaceVariant,
                fontWeight:
                    subtitleColor != null ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCompactTile(
    ThemeData theme,
    String label,
    String value,
    String sub,
  ) {
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.42),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall
                ?.copyWith(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          Text(
            sub,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              fontSize: 10.5,
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLegendDot(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(label,
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
      ],
    );
  }
}
