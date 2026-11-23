import 'package:flutter_test/flutter_test.dart';
import 'package:pawsitive/core/network/telemetry_service.dart';
import 'package:pawsitive/features/entry/domain/models/category_item.dart';
import 'package:pawsitive/features/entry/domain/models/day_entry.dart';
import 'package:pawsitive/features/stats/domain/stats_analytics.dart';

DayEntry _entry(
  String date,
  int score, {
  List<int>? scores,
  List<String> tags = const [],
  List<String> emotions = const [],
  Map<String, double> habits = const {},
}) {
  return DayEntry(
    id: 'e_$date',
    date: date,
    score: score,
    scores: scores ?? [score],
    tags: tags,
    emotions: emotions,
    habits: habits,
  );
}

void main() {
  group('StatsAnalytics pure domain engine', () {
    test('computes period-over-period delta, streaks, consistency, and intra-day swing', () {
      final ref = DateTime(2026, 5, 10);
      final all = StatsAnalytics.activeSortedEntries([
        _entry('2026-04-05', 2),
        _entry('2026-04-06', 2),
        _entry('2026-05-08', 4, scores: [2, 5]),
        _entry('2026-05-09', 5, scores: [4, 5]),
        _entry('2026-05-10', 4, scores: [4]),
      ]);

      final slice = StatsAnalytics.filterByRange(all, StatsTimeRange.days30, referenceDate: ref);
      expect(slice.current, hasLength(3));
      expect(slice.previous, hasLength(2));

      final overview = StatsAnalytics.computeOverview(
        slice.current,
        slice.previous,
        all,
        slice.spanDays,
        referenceDate: ref,
      );
      expect(overview.currentStreak, 3);
      expect(overview.bestStreak, 3);
      expect(overview.avgMood, closeTo(13 / 3, 0.001));
      expect(overview.prevAvgMood, closeTo(2.0, 0.001));
      expect(overview.moodDelta, closeTo((13 / 3) - 2.0, 0.001));
      expect(overview.multiScoreDays, 2);
      expect(overview.avgIntraDaySwing, closeTo(2.0, 0.001));
    });

    test('computes 7d moving average and Lag-1 next-day tag impact', () {
      final entries = [
        _entry('2026-05-01', 5, tags: ['Run'], emotions: ['Joy']),
        _entry('2026-05-02', 4, tags: ['Work']),
        _entry('2026-05-03', 5, tags: ['Run']),
        _entry('2026-05-04', 4, tags: ['Late Night']),
        _entry('2026-05-05', 2, tags: ['Work']),
        _entry('2026-05-06', 3, tags: ['Late Night']),
        _entry('2026-05-07', 1, tags: ['Work']),
      ];

      final tl = StatsAnalytics.computeTimeline(entries);
      expect(tl.first.ma7, isNull);
      expect(tl[2].ma7, closeTo((5 + 4 + 5) / 3, 0.001));

      final drivers = StatsAnalytics.computeDriverImpacts(entries, minSamples: 2);
      final late = drivers.firstWhere((d) => d.name == 'Late Night');
      expect(late.nextDayCount, 2);
      expect(late.nextDayAvg, closeTo(1.5, 0.001));
      expect(late.nextDayDelta!, lessThan(0));
    });

    test('computes habit dosage tiers and biometric correlation', () {
      final cats = [
        CategoryItem(
          id: 'cat_walk',
          name: 'Walking',
          type: CategoryType.duration,
          unit: 'min',
        ),
      ];
      final entries = [
        _entry('2026-05-01', 2, habits: {'Walking': 0}),
        _entry('2026-05-02', 3, habits: {'Walking': 20}),
        _entry('2026-05-03', 4, habits: {'Walking': 45}),
        _entry('2026-05-04', 5, habits: {'Walking': 70}),
      ];

      final habits = StatsAnalytics.computeHabits(
        entries,
        cats,
        4,
        referenceDate: DateTime(2026, 5, 4),
      );
      expect(habits, hasLength(1));
      expect(habits.first.totalValue, 135);
      expect(habits.first.currentStreak, 3);
      expect(habits.first.pearsonR!, greaterThan(0.95));

      const hrDays = [
        DailyHeartRatePoint(
          date: '2026-05-01',
          minBpm: 72,
          avgBpm: 88,
          maxBpm: 130,
          restingBpm: 74,
          sampleCount: 100,
          zoneRestingMin: 30,
          zoneLightMin: 10,
          zoneCardioMin: 5,
          zonePeakMin: 0,
        ),
        DailyHeartRatePoint(
          date: '2026-05-02',
          minBpm: 66,
          avgBpm: 82,
          maxBpm: 120,
          restingBpm: 68,
          sampleCount: 100,
          zoneRestingMin: 35,
          zoneLightMin: 12,
          zoneCardioMin: 4,
          zonePeakMin: 0,
        ),
        DailyHeartRatePoint(
          date: '2026-05-03',
          minBpm: 60,
          avgBpm: 76,
          maxBpm: 148,
          restingBpm: 62,
          sampleCount: 100,
          zoneRestingMin: 40,
          zoneLightMin: 15,
          zoneCardioMin: 8,
          zonePeakMin: 3,
        ),
      ];

      final bio = StatsAnalytics.computeBiometrics(entries, hrDays, '2026-05-01', '2026-05-04');
      expect(bio.daysWithHr, 3);
      expect(bio.overlapDays, 3);
      expect(bio.peakBpm, 148);
      expect(bio.restingVsMoodR!, closeTo(-1.0, 0.001));
    });
  });
}
