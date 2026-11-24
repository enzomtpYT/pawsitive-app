import 'dart:math' as math;
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import '../../../../core/network/telemetry_service.dart';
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

class _StatsScreenState extends State<StatsScreen> with AutomaticKeepAliveClientMixin {
  StatsTimeRange _timeRange = StatsTimeRange.days90;
  _StatsSubTab _activeTab = _StatsSubTab.overview;

  // Drivers tab controls
  bool _nextDayCarryover = false;
  int _minSamples = 2;

  // Habits & HR controls
  String? _selectedHabitId;
  List<DailyHeartRatePoint> _dailyHr = const [];
  bool _loadingHr = false;

  // Memoized analytics caches (recomputed only when underlying inputs change)
  List<DayEntry>? _cachedEntriesRef;
  List<DayEntry> _allSorted = const [];
  StatsTimeRange? _cachedSliceRange;
  StatsRangeSlice? _sliceCache;
  StatsOverviewMetrics? _overviewCache;
  List<MoodTimelinePoint>? _timelineCache;
  List<WeekdayMetric>? _weekdaysCache;
  int? _cachedMinSamples;
  List<DriverImpactMetric>? _driversCache;
  List<CategoryItem>? _cachedCategoriesRef;
  List<HabitInsightMetric>? _habitsCache;
  List<DailyHeartRatePoint>? _cachedDailyHrRef;
  BiometricSummaryMetrics? _biometricsCache;

  @override
  bool get wantKeepAlive => true;

  void _invalidateRangeCaches() {
    _sliceCache = null;
    _overviewCache = null;
    _timelineCache = null;
    _weekdaysCache = null;
    _driversCache = null;
    _habitsCache = null;
    _biometricsCache = null;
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
      _invalidateRangeCaches();
    }
    if (!identical(oldWidget.categories, widget.categories)) {
      _cachedCategoriesRef = null;
      _habitsCache = null;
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

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    if (!identical(_cachedEntriesRef, widget.entries)) {
      _allSorted = StatsAnalytics.activeSortedEntries(widget.entries);
      _cachedEntriesRef = widget.entries;
      _invalidateRangeCaches();
    }
    if (_sliceCache == null || _cachedSliceRange != _timeRange) {
      _sliceCache = StatsAnalytics.filterByRange(_allSorted, _timeRange);
      _cachedSliceRange = _timeRange;
      _overviewCache = null;
      _timelineCache = null;
      _weekdaysCache = null;
      _driversCache = null;
      _habitsCache = null;
      _biometricsCache = null;
    }
    final allSorted = _allSorted;
    final slice = _sliceCache!;

    final overview = _overviewCache ??= StatsAnalytics.computeOverview(
      slice.current,
      slice.previous,
      allSorted,
      slice.spanDays,
    );
    final timeline = _timelineCache ??= StatsAnalytics.computeTimeline(slice.current);
    final weekdays = _weekdaysCache ??= StatsAnalytics.computeWeekdays(slice.current);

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

    if (!identical(_cachedCategoriesRef, widget.categories)) {
      _habitsCache = null;
      _cachedCategoriesRef = widget.categories;
    }
    final habits = (_activeTab == _StatsSubTab.habitsHr)
        ? (_habitsCache ??= StatsAnalytics.computeHabits(
            slice.current,
            widget.categories,
            slice.spanDays,
          ))
        : (_habitsCache ?? const <HabitInsightMetric>[]);

    if (!identical(_cachedDailyHrRef, _dailyHr)) {
      _biometricsCache = null;
      _cachedDailyHrRef = _dailyHr;
    }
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

    final activeHabit = habits.isEmpty
        ? null
        : habits.where((h) => h.id == _selectedHabitId).firstOrNull ?? habits.first;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Statistics'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh biometrics',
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
                    Icon(Icons.insights_rounded, size: 48, color: scheme.outline),
                    const SizedBox(height: 12),
                    Text(
                      'Log some days to unlock insights!',
                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Your mood trajectory, tag drivers, habit correlations, and heart rate stats will appear here.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
              children: [
                // Global Date Range Filter
                SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<StatsTimeRange>(
                    segments: StatsTimeRange.values
                        .map((r) => ButtonSegment(value: r, label: Text(r.label)))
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
                    segments: const [
                      ButtonSegment(
                        value: _StatsSubTab.overview,
                        label: Text('Overview'),
                        icon: Icon(Icons.dashboard_outlined, size: 16),
                      ),
                      ButtonSegment(
                        value: _StatsSubTab.drivers,
                        label: Text('Drivers'),
                        icon: Icon(Icons.hub_outlined, size: 16),
                      ),
                      ButtonSegment(
                        value: _StatsSubTab.habitsHr,
                        label: Text('Habits & HR'),
                        icon: Icon(Icons.monitor_heart_outlined, size: 16),
                      ),
                    ],
                    selected: {_activeTab},
                    showSelectedIcon: false,
                    onSelectionChanged: (sel) => setState(() => _activeTab = sel.first),
                  ),
                ),
                const SizedBox(height: 14),

                if (_activeTab == _StatsSubTab.overview)
                  ..._buildOverviewTab(theme, overview, timeline, weekdays, slice.spanDays),
                if (_activeTab == _StatsSubTab.drivers)
                  ..._buildDriversTab(theme, overview, drivers, slice.current),
                if (_activeTab == _StatsSubTab.habitsHr)
                  ..._buildHabitsHrTab(theme, habits, activeHabit, biometrics),
              ],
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
  ) {
    final scheme = theme.colorScheme;
    return [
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
            title: 'Average Mood',
            value: overview.totalLogs > 0 ? overview.avgMood.toStringAsFixed(2) : '—',
            unit: '/ 5',
            subtitle: overview.moodDelta != null
                ? '${_formatDelta(overview.moodDelta)} vs prior ${_timeRange.label}'
                : '${overview.totalLogs} logged days',
            subtitleColor: overview.moodDelta == null
                ? null
                : (overview.moodDelta! >= 0 ? const Color(0xFF2DD4BF) : scheme.error),
          ),
          _buildKpiCard(
            theme,
            icon: Icons.local_fire_department_rounded,
            accent: const Color(0xFFFFA726),
            title: 'Current Streak',
            value: '${overview.currentStreak}',
            unit: 'd',
            subtitle: 'Best streak: ${overview.bestStreak}d',
          ),
          _buildKpiCard(
            theme,
            icon: Icons.event_available_rounded,
            accent: const Color(0xFF66BB6A),
            title: 'Consistency',
            value: '${overview.consistencyPct.round()}%',
            unit: '',
            subtitle: '${overview.totalLogs} of $spanDays days',
          ),
          _buildKpiCard(
            theme,
            icon: Icons.show_chart_rounded,
            accent: scheme.tertiary,
            title: 'Volatility',
            value: overview.totalLogs > 1 ? overview.moodStdDev.toStringAsFixed(2) : '—',
            unit: 'σ',
            subtitle: overview.avgIntraDaySwing != null
                ? 'Intra-day spread ${overview.avgIntraDaySwing!.toStringAsFixed(1)}'
                : 'Lower = steadier',
          ),
        ],
      ),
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
                          'Mood Trajectory & 7d MA',
                          style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        Text(
                          'Touch or drag to inspect exact days',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  _buildLegendDot(const Color(0xFF2DD4BF), '7d MA'),
                ],
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 195,
                child: timeline.length < 2
                    ? Center(
                        child: Text(
                          'Log at least 2 days in this window to view trajectory.',
                          style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
                        ),
                      )
                    : _buildTrajectoryChart(theme, timeline),
              ),
            ],
          ),
        ),
      ),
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
                'Weekday Rhythm',
                style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
              Text(
                'Average mood score from Monday to Sunday',
                style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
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
                'Mood Distribution',
                style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              ...MoodScore.values.reversed.map((mood) {
                final count = overview.distribution[mood.value] ?? 0;
                final pct = overview.totalLogs > 0 ? count / overview.totalLogs : 0.0;
                final color = widget.palette.getColorForScore(mood.value);
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 58,
                        child: Text(
                          mood.label,
                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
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

  Widget _buildTrajectoryChart(ThemeData theme, List<MoodTimelinePoint> timeline) {
    final scheme = theme.colorScheme;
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
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              interval: 1,
              reservedSize: 22,
              getTitlesWidget: (val, _) => Text(
                val.toInt().toString(),
                style: TextStyle(fontSize: 10.5, color: scheme.onSurfaceVariant),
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
                if (idx < 0 || idx >= timeline.length) return const SizedBox.shrink();
                final d = timeline[idx].date;
                final short = d.length >= 10 ? '${d.substring(5, 7)}/${d.substring(8, 10)}' : d;
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    short,
                    style: TextStyle(fontSize: 10, color: scheme.onSurfaceVariant),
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
                final maText = pt.ma7 != null ? '\n7d MA: ${pt.ma7!.toStringAsFixed(2)}' : '';
                return LineTooltipItem(
                  '${pt.date}\nMood: ${pt.score}/5 (${MoodScore.fromValue(pt.score).label})$maText',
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
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              interval: 1,
              reservedSize: 22,
              getTitlesWidget: (v, _) => v <= 5
                  ? Text(
                      '${v.toInt()}',
                      style: TextStyle(fontSize: 10.5, color: scheme.onSurfaceVariant),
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
                if (i < 0 || i >= weekdays.length) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    weekdays[i].label,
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
              return BarTooltipItem(
                '${w.label}\nAvg: ${w.count > 0 ? w.avg.toStringAsFixed(2) : "—"} (${w.count}d)',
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
                borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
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
    List<DayEntry> currentEntries,
  ) {
    final scheme = theme.colorScheme;

    final filtered = _nextDayCarryover
        ? (drivers.where((d) => d.nextDayDelta != null).toList()
          ..sort((a, b) => (b.nextDayDelta ?? 0).compareTo(a.nextDayDelta ?? 0)))
        : drivers;

    final boosters = filtered
        .where((d) => (_nextDayCarryover ? (d.nextDayDelta ?? 0) : d.delta) >= 0)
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
                .map((d) => (_nextDayCarryover ? (d.nextDayDelta ?? 0) : d.delta).abs())
                .reduce(math.max),
          );

    // Frequent tags count
    final tagCounts = <String, int>{};
    for (final e in currentEntries) {
      for (final t in {...e.tags, ...e.emotions}) {
        final clean = t.trim();
        if (clean.isNotEmpty) {
          tagCounts[clean] = (tagCounts[clean] ?? 0) + 1;
        }
      }
    }
    final sortedTags = tagCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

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
                segments: const [
                  ButtonSegment(value: false, label: Text('Same-Day Impact')),
                  ButtonSegment(value: true, label: Text('Next-Day (Lag-1)')),
                ],
                selected: {_nextDayCarryover},
                showSelectedIcon: false,
                onSelectionChanged: (sel) => setState(() => _nextDayCarryover = sel.first),
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Min sample size',
                    style: theme.textTheme.labelMedium?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                  Wrap(
                    spacing: 6,
                    children: [1, 2, 3, 5].map((n) {
                      return ChoiceChip(
                        label: Text('n≥$n', style: const TextStyle(fontSize: 11.5)),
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
                    ? 'Next-Day Carryover Impact'
                    : 'Mood Boosters & Drainers',
                style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
              Text(
                'Delta from baseline (${overview.avgMood.toStringAsFixed(2)}) for tags with n ≥ $_minSamples',
                style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 14),
              if (filtered.isEmpty)
                Text(
                  'Not enough repeated tags in this range yet. Lower min samples or log more days.',
                  style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
                )
              else ...[
                if (boosters.isNotEmpty) ...[
                  _buildDriverSectionTitle(theme, 'Top Boosters', const Color(0xFF2DD4BF), Icons.trending_up_rounded),
                  const SizedBox(height: 8),
                  ...boosters.map((d) => _buildDriverRow(theme, d, maxAbsDelta, true)),
                ],
                if (boosters.isNotEmpty && drainers.isNotEmpty) const SizedBox(height: 14),
                if (drainers.isNotEmpty) ...[
                  _buildDriverSectionTitle(theme, 'Mood Drainers', scheme.error, Icons.trending_down_rounded),
                  const SizedBox(height: 8),
                  ...drainers.map((d) => _buildDriverRow(theme, d, maxAbsDelta, false)),
                ],
              ],
            ],
          ),
        ),
      ),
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
                'Frequent Tags & Emotions',
                style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              if (sortedTags.isEmpty)
                Text(
                  'No tags logged in this period.',
                  style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
                )
              else
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: sortedTags.take(24).map((e) {
                    return Chip(
                      label: Text('${e.key} (${e.value})', style: const TextStyle(fontSize: 12)),
                      backgroundColor: scheme.secondaryContainer,
                      visualDensity: VisualDensity.compact,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      labelPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: -3),
                    );
                  }).toList(),
                ),
            ],
          ),
        ),
      ),
    ];
  }

  Widget _buildDriverSectionTitle(ThemeData theme, String title, Color color, IconData icon) {
    return Row(
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 6),
        Text(
          title,
          style: theme.textTheme.labelLarge?.copyWith(color: color, fontWeight: FontWeight.bold),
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
    final avg = _nextDayCarryover ? (driver.nextDayAvg ?? driver.avg) : driver.avg;
    final ratio = (val.abs() / maxAbsDelta).clamp(0.06, 1.0);
    final accent = positive ? const Color(0xFF2DD4BF) : scheme.error;
    final rText = !_nextDayCarryover && driver.pearsonR != null
        ? ' · r=${driver.pearsonR! >= 0 ? '+' : ''}${driver.pearsonR!.toStringAsFixed(2)}'
        : '';

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  driver.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                ),
              ),
              Text(
                '${_formatDelta(val)}  (avg ${avg.toStringAsFixed(1)}, n=$count$rText)',
                style: TextStyle(
                  fontSize: 11.5,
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
              color: accent,
            ),
          ),
        ],
      ),
    );
  }

  // ================= TAB 3: HABITS & HR =================
  List<Widget> _buildHabitsHrTab(
    ThemeData theme,
    List<HabitInsightMetric> habits,
    HabitInsightMetric? activeHabit,
    BiometricSummaryMetrics biometrics,
  ) {
    final scheme = theme.colorScheme;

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
                  Icon(Icons.checklist_rounded, color: scheme.primary, size: 20),
                  const SizedBox(width: 8),
                  Text(
                    'Habit Volume & Mood Impact',
                    style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (activeHabit == null)
                Text(
                  'Create Counter or Duration habits in Settings → Tags & Categories and log days to view habit insights.',
                  style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
                )
              else ...[
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: habits.map((h) {
                    return ChoiceChip(
                      label: Text(h.name, style: const TextStyle(fontSize: 12)),
                      selected: h.id == activeHabit.id,
                      visualDensity: VisualDensity.compact,
                      onSelected: (_) => setState(() => _selectedHabitId = h.id),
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
                      'Total Volume',
                      StatsAnalytics.formatHabitValue(
                        activeHabit.totalValue,
                        activeHabit.type,
                        activeHabit.unit,
                      ),
                      '${activeHabit.activeDays} active days',
                    ),
                    _buildCompactTile(
                      theme,
                      'Completion',
                      '${activeHabit.completionPct.round()}%',
                      'Streak ${activeHabit.currentStreak}d (Best ${activeHabit.bestStreak}d)',
                    ),
                    _buildCompactTile(
                      theme,
                      'Mood Delta',
                      _formatDelta(activeHabit.moodDelta),
                      activeHabit.pearsonR != null
                          ? 'Dosage r = ${activeHabit.pearsonR! >= 0 ? '+' : ''}${activeHabit.pearsonR!.toStringAsFixed(2)}'
                          : 'Need more logs for r',
                    ),
                    _buildCompactTile(
                      theme,
                      'Avg / Active Day',
                      StatsAnalytics.formatHabitValue(
                        activeHabit.avgWhenActive,
                        activeHabit.type,
                        activeHabit.unit,
                      ),
                      activeHabit.type == CategoryType.duration ? 'Duration habit' : 'Counter habit',
                    ),
                  ],
                ),
                if (activeHabit.dosageTiers.length >= 2) ...[
                  const SizedBox(height: 14),
                  Text(
                    'Dosage Tier vs. Average Mood',
                    style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 165,
                    child: _buildHabitDosageChart(theme, activeHabit.dosageTiers),
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
      const SizedBox(height: 12),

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
                      const Icon(Icons.favorite_rounded, color: Color(0xFFEF5350), size: 20),
                      const SizedBox(width: 8),
                      Text(
                        'Heart Rate & Mood',
                        style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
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
                  _loadingHr
                      ? 'Loading daily heart rate history...'
                      : 'No daily heart rate history in this range yet. Pair your Wear OS watch or BLE monitor in the Heart Rate tab.',
                  style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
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
                      'Avg Resting (p10)',
                      '${biometrics.avgRestingBpm.round()} bpm',
                      biometrics.restingVsMoodR != null
                          ? 'vs Mood r = ${biometrics.restingVsMoodR! >= 0 ? '+' : ''}${biometrics.restingVsMoodR!.toStringAsFixed(2)}'
                          : '${biometrics.overlapDays} matched days',
                    ),
                    _buildCompactTile(
                      theme,
                      'Avg Daily BPM',
                      '${biometrics.avgDailyBpm.round()} bpm',
                      biometrics.avgVsMoodR != null
                          ? 'vs Mood r = ${biometrics.avgVsMoodR! >= 0 ? '+' : ''}${biometrics.avgVsMoodR!.toStringAsFixed(2)}'
                          : '${biometrics.daysWithHr} HR days',
                    ),
                    _buildCompactTile(
                      theme,
                      'Peak Recorded',
                      '${biometrics.peakBpm} bpm',
                      'Max in ${_timeRange.label}',
                    ),
                    _buildCompactTile(
                      theme,
                      'Cardio + Peak',
                      '${biometrics.cardioPlusPeakMin.round()} min',
                      '≥120 BPM time',
                    ),
                  ],
                ),
                if (biometrics.dailyJoined.length >= 2) ...[
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Daily Resting / Avg / Max BPM',
                        style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      Row(
                        children: [
                          _buildLegendDot(const Color(0xFF66BB6A), 'Rest'),
                          const SizedBox(width: 8),
                          _buildLegendDot(const Color(0xFFFFA726), 'Avg'),
                          const SizedBox(width: 8),
                          _buildLegendDot(const Color(0xFFEF5350), 'Max'),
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
              ],
            ],
          ),
        ),
      ),
    ];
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
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              interval: 1,
              reservedSize: 22,
              getTitlesWidget: (v, _) => v <= 5
                  ? Text('${v.toInt()}', style: TextStyle(fontSize: 10, color: scheme.onSurfaceVariant))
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
                    style: TextStyle(fontSize: 10, color: scheme.onSurfaceVariant),
                  ),
                );
              },
            ),
          ),
        ),
        barGroups: List.generate(tiers.length, (i) {
          final t = tiers[i];
          final color = widget.palette.getColorForScore(t.avgMood.round().clamp(1, 5));
          return BarChartGroupData(
            x: i,
            barRods: [
              BarChartRodData(
                toY: t.avgMood,
                width: 26,
                color: color,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
              ),
            ],
          );
        }),
      ),
    );
  }

  Widget _buildBiometricsChart(ThemeData theme, List<BiometricDayJoined> days) {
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
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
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
                final short = d.length >= 10 ? '${d.substring(5, 7)}/${d.substring(8, 10)}' : d;
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(short, style: TextStyle(fontSize: 10, color: scheme.onSurfaceVariant)),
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
                final moodLine = d.mood != null ? '\nMood: ${d.mood}/5' : '';
                return LineTooltipItem(
                  '${d.date}\nRest: ${d.restingBpm} · Avg: ${d.avgBpm.round()} · Max: ${d.maxBpm}$moodLine',
                  TextStyle(color: scheme.onSurface, fontSize: 11, fontWeight: FontWeight.w600),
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
                    style: theme.textTheme.labelSmall?.copyWith(color: scheme.onSurfaceVariant),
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
                fontWeight: subtitleColor != null ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCompactTile(ThemeData theme, String label, String value, String sub) {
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
            style: theme.textTheme.labelSmall?.copyWith(color: scheme.onSurfaceVariant),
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
        Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
      ],
    );
  }
}
