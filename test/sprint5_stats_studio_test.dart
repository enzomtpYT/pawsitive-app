import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pawsitive/core/network/telemetry_service.dart';
import 'package:pawsitive/features/entry/domain/models/category_item.dart';
import 'package:pawsitive/features/entry/domain/models/day_entry.dart';
import 'package:pawsitive/features/entry/domain/models/mood_score.dart';
import 'package:pawsitive/features/entry/presentation/widgets/on_this_day_card.dart';
import 'package:pawsitive/features/stats/domain/stats_analytics.dart';
import 'package:pawsitive/features/stats/presentation/screens/stats_screen.dart';

DayEntry _makeEntry(
  String date,
  int score, {
  List<int>? scores,
  List<int> scoreTimestamps = const [],
  String? notes,
  List<String> tags = const [],
  List<String> emotions = const [],
  List<String> images = const [],
  Map<String, double> habits = const {},
  Map<String, double> healthMetrics = const {},
  bool isDeleted = false,
}) {
  return DayEntry(
    id: 'entry_$date',
    date: date,
    score: score,
    scores: scores ?? [score],
    scoreTimestamps: scoreTimestamps,
    notes: notes,
    tags: tags,
    emotions: emotions,
    images: images,
    habits: habits,
    healthMetrics: healthMetrics,
    isDeleted: isDeleted,
  );
}

void main() {
  group('Statistical rigor: p-values & low-sample reliability', () {
    test('computeTwoTailedPValue matches reference Student-t quantiles', () {
      // df = 1 (Cauchy): t = 1.0 -> exact two-tailed p = 0.5
      expect(StatsAnalytics.computeTwoTailedPValue(1.0, 1.0), closeTo(0.5, 1e-6));
      // df = 10: t = 2.228139 -> p = 0.05
      expect(
        StatsAnalytics.computeTwoTailedPValue(2.228139, 10.0),
        closeTo(0.05, 1e-4),
      );
      // df = 30: t = 2.042272 -> p = 0.05
      expect(
        StatsAnalytics.computeTwoTailedPValue(2.042272, 30.0),
        closeTo(0.05, 1e-4),
      );
      // t = 0 -> p = 1.0
      expect(StatsAnalytics.computeTwoTailedPValue(0.0, 20.0), 1.0);
      // Invalid df -> null
      expect(StatsAnalytics.computeTwoTailedPValue(2.0, 0.0), isNull);
    });

    test('computePearsonPValue & DriverImpactMetric flag n < 7 as low sample', () {
      // Strong correlation across n=12 is highly significant (p < 0.001)
      final pStrong = StatsAnalytics.computePearsonPValue(0.85, 12);
      expect(pStrong, isNotNull);
      expect(pStrong!, lessThan(0.001));

      // Weak correlation across n=5 is non-significant
      final pWeak = StatsAnalytics.computePearsonPValue(0.2, 5);
      expect(pWeak, isNotNull);
      expect(pWeak!, greaterThan(0.5));

      // Too small n < 3 -> null
      expect(StatsAnalytics.computePearsonPValue(0.9, 2), isNull);

      final entries = <DayEntry>[
        for (int i = 1; i <= 8; i++)
          _makeEntry(
            '2026-05-${i.toString().padLeft(2, '0')}',
            5,
            tags: ['Workout'],
          ),
        for (int i = 9; i <= 16; i++)
          _makeEntry(
            '2026-05-${i.toString().padLeft(2, '0')}',
            2,
            tags: i <= 11 ? ['Overtime'] : ['Rest'],
          ),
      ];

      final drivers = StatsAnalytics.computeDriverImpacts(entries, minSamples: 2);
      final workout = drivers.firstWhere((d) => d.name == 'Workout');
      final overtime = drivers.firstWhere((d) => d.name == 'Overtime');

      expect(workout.count, 8);
      expect(workout.isLowSample, isFalse);
      expect(workout.pValue, isNotNull);
      expect(workout.pValue!, lessThan(0.01));

      expect(overtime.count, 3);
      expect(overtime.isLowSample, isTrue);
    });
  });

  group('Mood Recovery & Rebound Model', () {
    test('computes rebound rate, average recovery days, and top rebound tags', () {
      final entries = [
        // Low day 1 -> rebounds in 1 day with 'Walk' + 'Sunlight'
        _makeEntry('2026-05-01', 1, tags: ['Stress']),
        _makeEntry('2026-05-02', 4, tags: ['Walk', 'Sunlight']),
        // Low day 2 -> rebounds in 2 days with 'Walk'
        _makeEntry('2026-05-05', 2, tags: ['Insomnia']),
        _makeEntry('2026-05-06', 3, tags: ['Tea']),
        _makeEntry('2026-05-07', 5, tags: ['Walk']),
        // Low day 3 -> does NOT rebound within 2 days (stays <= 3)
        _makeEntry('2026-05-10', 2, tags: ['Stress']),
        _makeEntry('2026-05-11', 2, tags: ['Work']),
        _makeEntry('2026-05-12', 3, tags: ['Work']),
        _makeEntry('2026-05-14', 4, tags: ['Sleep']),
      ];

      final model = StatsAnalytics.computeMoodRecovery(entries);
      // Low days: May 1, May 5, May 10, May 11 -> 4 low days, all 4 evaluable
      expect(model.lowDayCount, 4);
      expect(model.evaluableLowDays, 4);
      // Rebounds within 1-2d: May 1 (1d), May 5 (2d). May 10->11(2),12(3) no; May 11->12(3) no.
      expect(model.reboundedCount, 2);
      expect(model.reboundProbabilityPct, closeTo(50.0, 0.01));
      // Recovery days: May 1->2 (1d), May 5->7 (2d), May 10->14 (4d), May 11->14 (3d) => avg 2.5d
      expect(model.avgRecoveryDays, closeTo(2.5, 0.01));
      expect(model.isLowSample, isTrue);
      expect(model.topRecoveryTags, isNotEmpty);
      expect(model.topRecoveryTags.first.name, 'Walk');
      expect(model.topRecoveryTags.first.reboundCount, 2);
    });
  });

  group('Habit x Habit Correlation Matrix', () {
    test('computes pairwise Pearson r, p-values, and sample count', () {
      final cats = [
        CategoryItem(id: 'h_run', name: 'Running', type: CategoryType.duration, unit: 'min', goalValue: 30, goalPeriod: 'daily'),
        CategoryItem(id: 'h_water', name: 'Water', type: CategoryType.counter, unit: 'glasses'),
        CategoryItem(id: 'h_screen', name: 'Late Screen', type: CategoryType.duration, unit: 'min'),
      ];

      final entries = List.generate(10, (i) {
        final d = '2026-05-${(i + 1).toString().padLeft(2, '0')}';
        final v = (i + 1) * 10.0;
        return _makeEntry(
          d,
          (i % 5) + 1,
          habits: {
            'Running': v,
            'Water': (i + 1).toDouble(),
            'Late Screen': (110 - v),
          },
        );
      });

      final matrix = StatsAnalytics.computeHabitCorrelationMatrix(entries, cats);
      expect(matrix, hasLength(3));

      final runWater = matrix.firstWhere(
        (c) =>
            (c.habitAName == 'Running' && c.habitBName == 'Water') ||
            (c.habitAName == 'Water' && c.habitBName == 'Running'),
      );
      expect(runWater.pearsonR, closeTo(1.0, 1e-6));
      expect(runWater.pValue, closeTo(0.0, 1e-6));
      expect(runWater.sampleCount, 10);
      expect(runWater.isLowSample, isFalse);

      final runScreen = matrix.firstWhere(
        (c) =>
            (c.habitAName == 'Running' && c.habitBName == 'Late Screen') ||
            (c.habitAName == 'Late Screen' && c.habitBName == 'Running'),
      );
      expect(runScreen.pearsonR, closeTo(-1.0, 1e-6));

      // Also verify daily habit timeline + goal hit pct on computeHabits
      final habits = StatsAnalytics.computeHabits(entries, cats, 10);
      final runHabit = habits.firstWhere((h) => h.name == 'Running');
      expect(runHabit.hasGoal, isTrue);
      expect(runHabit.goalValue, 30);
      expect(runHabit.dailyPoints, hasLength(10));
      // Days 3..10 (8 of 10 days) have Running >= 30
      expect(runHabit.goalHitPct, closeTo(80.0, 0.01));
    });
  });

  group('Time-of-Day Mood Curve', () {
    test('buckets timestamped scores by period and hour while ignoring untimestamped entries', () {
      int utcMs(int hour) =>
          DateTime.utc(2026, 5, 10, hour, 15).millisecondsSinceEpoch;

      final entries = [
        // Untimestamped entry should be gracefully skipped
        _makeEntry('2026-05-09', 1, scores: [1, 2]),
        // Timestamped check-ins across morning, midday, evening, night
        _makeEntry(
          '2026-05-10',
          4,
          scores: [5, 4, 2, 3],
          scoreTimestamps: [utcMs(8), utcMs(12), utcMs(20), utcMs(23)],
        ),
        _makeEntry(
          '2026-05-11',
          4,
          scores: [3, 4],
          scoreTimestamps: [utcMs(8), utcMs(15)],
        ),
      ];

      final curve = StatsAnalytics.computeTimeOfDayMood(entries, useUtc: true);
      expect(curve.hasData, isTrue);
      expect(curve.totalTimestampedCheckIns, 6);

      final morning = curve.periods.firstWhere((p) => p.key == 'morning');
      final midday = curve.periods.firstWhere((p) => p.key == 'midday');
      final afternoon = curve.periods.firstWhere((p) => p.key == 'afternoon');
      final evening = curve.periods.firstWhere((p) => p.key == 'evening');
      final night = curve.periods.firstWhere((p) => p.key == 'night');

      expect(morning.count, 2);
      expect(morning.avgMood, closeTo(4.0, 0.001));
      expect(midday.count, 1);
      expect(midday.avgMood, closeTo(4.0, 0.001));
      expect(afternoon.count, 1);
      expect(afternoon.avgMood, closeTo(4.0, 0.001));
      expect(evening.count, 1);
      expect(evening.avgMood, closeTo(2.0, 0.001));
      expect(night.count, 1);
      expect(night.avgMood, closeTo(3.0, 0.001));

      expect(curve.hourly[8].count, 2);
      expect(curve.hourly[8].avgMood, closeTo(4.0, 0.001));
    });
  });

  group('Tag Co-Occurrence & Cross-Filter', () {
    test('computes co-occurring tag/emotion pairs and global cross-filtering', () {
      final entries = [
        _makeEntry('2026-05-01', 5, tags: ['Coffee', 'Coding'], emotions: ['Focused']),
        _makeEntry('2026-05-02', 4, tags: ['Coffee', 'Coding'], emotions: ['Calm']),
        _makeEntry('2026-05-03', 5, tags: ['Coffee', 'Coding'], emotions: ['Focused']),
        _makeEntry('2026-05-04', 2, tags: ['Commute'], emotions: ['Tired']),
      ];

      final pairs = StatsAnalytics.computeTagCoOccurrences(entries, minCoOccurrences: 2);
      expect(pairs, isNotEmpty);
      expect(pairs.first.count, 3);
      expect({pairs.first.tagA, pairs.first.tagB}, {'Coding', 'Coffee'});
      expect(pairs.first.avgMood, closeTo(14 / 3, 0.001));

      final filteredTag = StatsAnalytics.filterEntries(entries, tag: 'Coffee');
      expect(filteredTag, hasLength(3));

      final filteredBoth = StatsAnalytics.filterEntries(
        entries,
        tag: 'Coffee',
        emotion: 'Focused',
      );
      expect(filteredBoth, hasLength(2));
    });
  });

  group('Sleep / Steps / HRV (RMSSD) x Mood Correlations', () {
    test('correlates healthMetrics and DailyHeartRatePoint.avgHrvRmssd against mood', () {
      final entries = [
        _makeEntry('2026-05-01', 1, healthMetrics: {'sleep_minutes': 300, 'steps': 2000}),
        _makeEntry('2026-05-02', 2, healthMetrics: {'sleep_minutes': 360, 'steps': 4000}),
        _makeEntry('2026-05-03', 3, healthMetrics: {'sleep_minutes': 420, 'steps': 6500}),
        _makeEntry('2026-05-04', 4, healthMetrics: {'sleep_minutes': 460, 'steps': 9000, 'hrv_rmssd_ms': 62}),
        _makeEntry('2026-05-05', 5, healthMetrics: {'sleep_minutes': 510, 'steps': 12000, 'hrv_rmssd_ms': 74}),
      ];

      const dailyHr = [
        DailyHeartRatePoint(
          date: '2026-05-01',
          minBpm: 62,
          avgBpm: 80,
          maxBpm: 130,
          restingBpm: 65,
          sampleCount: 50,
          zoneRestingMin: 40,
          zoneLightMin: 20,
          zoneCardioMin: 10,
          zonePeakMin: 2,
          avgHrvRmssd: 32,
        ),
        DailyHeartRatePoint(
          date: '2026-05-02',
          minBpm: 60,
          avgBpm: 76,
          maxBpm: 125,
          restingBpm: 62,
          sampleCount: 50,
          zoneRestingMin: 45,
          zoneLightMin: 18,
          zoneCardioMin: 8,
          zonePeakMin: 0,
          avgHrvRmssd: 42,
        ),
        DailyHeartRatePoint(
          date: '2026-05-03',
          minBpm: 58,
          avgBpm: 72,
          maxBpm: 120,
          restingBpm: 60,
          sampleCount: 50,
          zoneRestingMin: 50,
          zoneLightMin: 15,
          zoneCardioMin: 5,
          zonePeakMin: 0,
          avgHrvRmssd: 51,
        ),
      ];

      final corrs = StatsAnalytics.computeHealthMetricCorrelations(
        entries,
        dailyHr: dailyHr,
      );

      final sleep = corrs.firstWhere((c) => c.metricKey == 'sleep_minutes');
      final steps = corrs.firstWhere((c) => c.metricKey == 'steps');
      final hrv = corrs.firstWhere((c) => c.metricKey == 'hrv_rmssd_ms');

      expect(sleep.sampleCount, 5);
      expect(sleep.pearsonR!, greaterThan(0.98));
      expect(sleep.pValue!, lessThan(0.01));
      expect(sleep.regression, isNotNull);

      expect(steps.sampleCount, 5);
      expect(steps.pearsonR!, greaterThan(0.98));

      // HRV blends 3 days from DailyHeartRatePoint.avgHrvRmssd + 2 from healthMetrics
      expect(hrv.sampleCount, 5);
      expect(hrv.pearsonR!, greaterThan(0.99));
      expect(hrv.pValue!, lessThan(0.01));
    });
  });

  group('Local Zero-Knowledge Weekly / Monthly Recap Digest', () {
    test('computes weekly and monthly digests 100% locally', () {
      final ref = DateTime(2026, 5, 14);
      final cats = [
        CategoryItem(
          id: 'c_med',
          name: 'Meditation',
          type: CategoryType.duration,
          unit: 'min',
          goalValue: 15,
          goalPeriod: 'daily',
        ),
      ];
      final entries = [
        // Prior week (May 1..7)
        _makeEntry('2026-05-04', 2, tags: ['Stress']),
        _makeEntry('2026-05-05', 2, tags: ['Stress']),
        // Current week (May 8..14)
        _makeEntry(
          '2026-05-12',
          4,
          scores: [3, 4],
          tags: ['Walk'],
          habits: {'Meditation': 20},
          healthMetrics: {'sleep_minutes': 450, 'hrv_rmssd_ms': 58},
        ),
        _makeEntry(
          '2026-05-13',
          5,
          scores: [4, 5],
          tags: ['Walk'],
          habits: {'Meditation': 15},
          healthMetrics: {'sleep_minutes': 480, 'hrv_rmssd_ms': 64},
        ),
        _makeEntry(
          '2026-05-14',
          3,
          scores: [3],
          tags: ['Late Night'],
          habits: {'Meditation': 5},
          healthMetrics: {'sleep_minutes': 390, 'hrv_rmssd_ms': 46},
        ),
      ];

      final weekly = StatsAnalytics.computeRecapDigest(
        entries,
        period: RecapPeriod.weekly,
        categories: cats,
        referenceDate: ref,
      );

      expect(weekly.loggedDays, 3);
      expect(weekly.totalCheckIns, 5);
      expect(weekly.avgMood, closeTo(4.0, 0.001));
      expect(weekly.prevAvgMood, closeTo(2.0, 0.001));
      expect(weekly.moodDelta, closeTo(2.0, 0.001));
      expect(weekly.bestDay?.date, '2026-05-13');
      expect(weekly.toughestDay?.date, '2026-05-14');
      expect(weekly.currentStreak, 3);
      expect(weekly.goalHitRatePct, closeTo((2 / 3) * 100, 0.1));
      expect(weekly.biometricNote, isNotNull);
      expect(weekly.biometricNote!, contains('Avg sleep'));
      expect(weekly.biometricNote!, contains('HRV'));

      final monthly = StatsAnalytics.computeRecapDigest(
        entries,
        period: RecapPeriod.monthly,
        categories: cats,
        referenceDate: ref,
      );
      expect(monthly.loggedDays, 5);
    });
  });

  group('On This Day selector & OnThisDayCard widget', () {
    test('findOnThisDayEntries matches prior years sorted newest first', () {
      final ref = DateTime(2026, 5, 14);
      final entries = [
        _makeEntry('2026-05-14', 4, notes: 'Today'),
        _makeEntry('2024-05-14', 5, notes: 'Two years ago!'),
        _makeEntry('2025-05-14', 3, notes: 'One year ago!'),
        _makeEntry('2023-05-14', 2, notes: 'Deleted', isDeleted: true),
        _makeEntry('2025-05-15', 5, notes: 'Wrong day'),
      ];

      final matches = StatsAnalytics.findOnThisDayEntries(
        entries,
        referenceDate: ref,
      );
      expect(matches.map((e) => e.date).toList(), ['2025-05-14', '2024-05-14']);
    });

    testWidgets('OnThisDayCard hides when empty and renders memories with tap callback',
        (tester) async {
      final ref = DateTime(2026, 5, 14);
      DayEntry? tapped;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: OnThisDayCard(
              entries: [_makeEntry('2026-05-14', 4)],
              palette: MoodPalette.classic,
              referenceDate: ref,
              onEntryTap: (e) => tapped = e,
            ),
          ),
        ),
      );
      expect(find.text('On This Day'), findsNothing);

      final memories = [
        _makeEntry(
          '2025-05-14',
          5,
          notes: 'Sunny walk by the river',
          tags: ['Nature'],
          emotions: ['Grateful'],
        ),
        _makeEntry(
          '2024-05-14',
          4,
          notes: 'Birthday cake with friends',
          tags: ['Friends'],
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: OnThisDayCard(
                entries: memories,
                palette: MoodPalette.classic,
                referenceDate: ref,
                onEntryTap: (e) => tapped = e,
              ),
            ),
          ),
        ),
      );

      expect(find.text('On This Day'), findsOneWidget);
      expect(find.text('1 year ago'), findsOneWidget);
      expect(find.text('2 years ago'), findsOneWidget);
      expect(find.text('Sunny walk by the river'), findsOneWidget);
      expect(find.text('Grateful'), findsOneWidget);

      await tester.tap(find.text('Sunny walk by the river'));
      await tester.pump();
      expect(tapped?.date, '2025-05-14');
    });
  });

  group('Analytics CSV & JSON export with formula injection neutralization', () {
    test('neutralizes =, +, -, @, tab, and CR prefixes before CSV quoting', () {
      expect(
        StatsAnalytics.sanitizeCsvCell("=CMD|' /C calc'!A0"),
        "'=CMD|' /C calc'!A0",
      );
      expect(StatsAnalytics.sanitizeCsvCell('+1+1'), "'+1+1");
      expect(StatsAnalytics.sanitizeCsvCell('-2'), "'-2");
      expect(StatsAnalytics.sanitizeCsvCell('@SUM(A1:A5)'), "'@SUM(A1:A5)");
      expect(StatsAnalytics.sanitizeCsvCell('\t=1+1'), "'\t=1+1");
      expect(
        StatsAnalytics.sanitizeCsvCell('=HYPERLINK("http://x","click"),extra'),
        '"\'=HYPERLINK(""http://x"",""click""),extra"',
      );

      final malicious = [
        _makeEntry(
          '2026-05-10',
          4,
          tags: ['=CMD|calc', '+1+1', '-2', '@SUM(A1:A2)'],
          notes: '=1+1, dangerous',
        ),
      ];

      final csv = StatsAnalytics.buildAnalyticsCsv(entries: malicious);
      expect(csv, contains("'=CMD|calc"));
      expect(csv, contains('"\'=1+1, dangerous"'));

      final jsonStr = StatsAnalytics.buildAnalyticsJson(
        entries: malicious,
        range: StatsTimeRange.days30,
      );
      final decoded = jsonDecode(jsonStr) as Map<String, dynamic>;
      expect(decoded['schema'], 'pawsitive-stats-export-v2');
      expect(decoded['range'], '30D');
      expect((decoded['entries'] as List), hasLength(1));
    });
  });

  group('StatsScreen 2.0 widget smoke tests', () {
    testWidgets('renders Recap Digest, Heatmap, Cross-Filter, Drivers, and Habits & HR tabs',
        (tester) async {
      final now = DateTime.now();
      final d1 = StatsAnalytics.formatIsoDate(now.subtract(const Duration(days: 2)));
      final d2 = StatsAnalytics.formatIsoDate(now.subtract(const Duration(days: 1)));
      final d3 = StatsAnalytics.formatIsoDate(now);

      final entries = [
        _makeEntry(
          d1,
          2,
          scores: [2],
          scoreTimestamps: [now.subtract(const Duration(days: 2)).millisecondsSinceEpoch],
          tags: ['Work', 'Coffee'],
          emotions: ['Tired'],
          habits: {'Reading': 15},
          healthMetrics: {'sleep_minutes': 360, 'steps': 4000, 'hrv_rmssd_ms': 42},
        ),
        _makeEntry(
          d2,
          4,
          scores: [4],
          scoreTimestamps: [now.subtract(const Duration(days: 1)).millisecondsSinceEpoch],
          tags: ['Walk', 'Coffee'],
          emotions: ['Calm'],
          habits: {'Reading': 35},
          healthMetrics: {'sleep_minutes': 450, 'steps': 8500, 'hrv_rmssd_ms': 56},
        ),
        _makeEntry(
          d3,
          5,
          scores: [5],
          scoreTimestamps: [now.millisecondsSinceEpoch],
          tags: ['Walk', 'Coffee'],
          emotions: ['Calm'],
          habits: {'Reading': 45},
          healthMetrics: {'sleep_minutes': 490, 'steps': 11000, 'hrv_rmssd_ms': 66},
        ),
      ];
      final categories = [
        CategoryItem(
          id: 'cat_read',
          name: 'Reading',
          type: CategoryType.duration,
          unit: 'min',
          goalValue: 30,
          goalPeriod: 'daily',
        ),
        CategoryItem(
          id: 'cat_water',
          name: 'Water',
          type: CategoryType.counter,
          unit: 'glasses',
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: StatsScreen(
            entries: entries,
            categories: categories,
            palette: MoodPalette.classic,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Overview tab elements (scroll lazily-built ListView items into view)
      expect(find.text('Weekly Recap Digest'), findsOneWidget);

      final listFinder = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.text('52-Week Mood Heatmap'),
        300,
        scrollable: listFinder,
      );
      expect(find.text('52-Week Mood Heatmap'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Time-of-Day Mood Curve'),
        300,
        scrollable: listFinder,
      );
      expect(find.text('Time-of-Day Mood Curve'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Mood Recovery & Rebound'),
        300,
        scrollable: listFinder,
      );
      expect(find.text('Mood Recovery & Rebound'), findsOneWidget);

      // Scroll back to top to switch tabs
      await tester.scrollUntilVisible(
        find.text('Drivers'),
        -400,
        scrollable: listFinder,
      );

      // Switch to Drivers tab
      await tester.tap(find.text('Drivers'));
      await tester.pumpAndSettle();
      expect(find.text('Mood Boosters & Drainers'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Tag Co-Occurrence Pairs'),
        300,
        scrollable: listFinder,
      );
      expect(find.text('Tag Co-Occurrence Pairs'), findsOneWidget);

      // Scroll back to top and switch to Habits & HR tab
      await tester.scrollUntilVisible(
        find.text('Habits & HR'),
        -400,
        scrollable: listFinder,
      );
      await tester.tap(find.text('Habits & HR'));
      await tester.pumpAndSettle();
      expect(find.text('Habit Volume & Mood Impact'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Daily Habit Timeline'),
        300,
        scrollable: listFinder,
      );
      expect(find.text('Daily Habit Timeline'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Sleep, Steps & HRV (RMSSD) × Mood'),
        300,
        scrollable: listFinder,
      );
      expect(find.text('Sleep, Steps & HRV (RMSSD) × Mood'), findsOneWidget);
    });
  });
}
