import 'dart:math' as math;
import '../../../core/network/telemetry_service.dart';
import '../../entry/domain/models/category_item.dart';
import '../../entry/domain/models/day_entry.dart';

enum StatsTimeRange { days30, days90, year1, all }

extension StatsTimeRangeX on StatsTimeRange {
  String get label => switch (this) {
        StatsTimeRange.days30 => '30D',
        StatsTimeRange.days90 => '90D',
        StatsTimeRange.year1 => '1Y',
        StatsTimeRange.all => 'All',
      };

  int? get trailingDays => switch (this) {
        StatsTimeRange.days30 => 30,
        StatsTimeRange.days90 => 90,
        StatsTimeRange.year1 => 365,
        StatsTimeRange.all => null,
      };
}

class StatsRangeSlice {
  final List<DayEntry> current;
  final List<DayEntry> previous;
  final int spanDays;
  final String? startDate;
  final String endDate;

  const StatsRangeSlice({
    required this.current,
    required this.previous,
    required this.spanDays,
    required this.startDate,
    required this.endDate,
  });
}

class StatsOverviewMetrics {
  final int totalLogs;
  final double avgMood;
  final double? prevAvgMood;
  final double? moodDelta;
  final int currentStreak;
  final int bestStreak;
  final double consistencyPct;
  final double moodStdDev;
  final double? avgIntraDaySwing;
  final int multiScoreDays;
  final Map<int, int> distribution;

  const StatsOverviewMetrics({
    required this.totalLogs,
    required this.avgMood,
    required this.prevAvgMood,
    required this.moodDelta,
    required this.currentStreak,
    required this.bestStreak,
    required this.consistencyPct,
    required this.moodStdDev,
    required this.avgIntraDaySwing,
    required this.multiScoreDays,
    required this.distribution,
  });
}

class MoodTimelinePoint {
  final String date;
  final int score;
  final double? ma7;
  final int minIntra;
  final int maxIntra;
  final int intraCount;

  const MoodTimelinePoint({
    required this.date,
    required this.score,
    required this.ma7,
    required this.minIntra,
    required this.maxIntra,
    required this.intraCount,
  });
}

class WeekdayMetric {
  final String label;
  final int weekday;
  final double avg;
  final int count;

  const WeekdayMetric({
    required this.label,
    required this.weekday,
    required this.avg,
    required this.count,
  });
}

class DriverImpactMetric {
  final String name;
  final bool isEmotion;
  final int count;
  final double avg;
  final double delta;
  final double? pearsonR;
  final int nextDayCount;
  final double? nextDayAvg;
  final double? nextDayDelta;

  const DriverImpactMetric({
    required this.name,
    required this.isEmotion,
    required this.count,
    required this.avg,
    required this.delta,
    required this.pearsonR,
    required this.nextDayCount,
    required this.nextDayAvg,
    required this.nextDayDelta,
  });
}

class HabitDosageTier {
  final String label;
  final int count;
  final double avgMood;

  const HabitDosageTier({
    required this.label,
    required this.count,
    required this.avgMood,
  });
}

class HabitInsightMetric {
  final String id;
  final String name;
  final CategoryType type;
  final String unit;
  final double totalValue;
  final int activeDays;
  final double avgWhenActive;
  final double completionPct;
  final int currentStreak;
  final int bestStreak;
  final double? moodDelta;
  final double? pearsonR;
  final List<HabitDosageTier> dosageTiers;

  const HabitInsightMetric({
    required this.id,
    required this.name,
    required this.type,
    required this.unit,
    required this.totalValue,
    required this.activeDays,
    required this.avgWhenActive,
    required this.completionPct,
    required this.currentStreak,
    required this.bestStreak,
    required this.moodDelta,
    required this.pearsonR,
    required this.dosageTiers,
  });
}

class BiometricDayJoined {
  final String date;
  final int minBpm;
  final double avgBpm;
  final int restingBpm;
  final int maxBpm;
  final int? mood;
  final double zoneRestingMin;
  final double zoneLightMin;
  final double zoneCardioMin;
  final double zonePeakMin;

  const BiometricDayJoined({
    required this.date,
    required this.minBpm,
    required this.avgBpm,
    required this.restingBpm,
    required this.maxBpm,
    required this.mood,
    required this.zoneRestingMin,
    required this.zoneLightMin,
    required this.zoneCardioMin,
    required this.zonePeakMin,
  });
}

class BiometricSummaryMetrics {
  final int daysWithHr;
  final int overlapDays;
  final double avgRestingBpm;
  final double avgDailyBpm;
  final int peakBpm;
  final double cardioPlusPeakMin;
  final double? restingVsMoodR;
  final double? avgVsMoodR;
  final List<BiometricDayJoined> dailyJoined;

  const BiometricSummaryMetrics({
    required this.daysWithHr,
    required this.overlapDays,
    required this.avgRestingBpm,
    required this.avgDailyBpm,
    required this.peakBpm,
    required this.cardioPlusPeakMin,
    required this.restingVsMoodR,
    required this.avgVsMoodR,
    required this.dailyJoined,
  });
}

class StatsAnalytics {
  static String formatIsoDate(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static DateTime? parseIsoDate(String date) {
    final parts = date.split('-');
    if (parts.length != 3) return null;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return null;
    return DateTime(y, m, d);
  }

  static List<DayEntry> activeSortedEntries(List<DayEntry> entries) {
    final list = entries.where((e) => !e.isDeleted && e.score >= 1 && e.score <= 5).toList();
    list.sort((a, b) => a.date.compareTo(b.date));
    return list;
  }

  static StatsRangeSlice filterByRange(
    List<DayEntry> sortedEntries,
    StatsTimeRange range, {
    DateTime? referenceDate,
  }) {
    final ref = referenceDate ?? DateTime.now();
    final refDay = DateTime(ref.year, ref.month, ref.day);
    final endStr = formatIsoDate(refDay);
    final days = range.trailingDays;

    if (days == null) {
      if (sortedEntries.isEmpty) {
        return StatsRangeSlice(
          current: const [],
          previous: const [],
          spanDays: 1,
          startDate: null,
          endDate: endStr,
        );
      }
      final first = parseIsoDate(sortedEntries.first.date) ?? refDay;
      final span = math.max(1, refDay.difference(first).inDays + 1);
      return StatsRangeSlice(
        current: sortedEntries,
        previous: const [],
        spanDays: span,
        startDate: sortedEntries.first.date,
        endDate: endStr,
      );
    }

    final startDay = refDay.subtract(Duration(days: days - 1));
    final startStr = formatIsoDate(startDay);
    final prevEndDay = startDay.subtract(const Duration(days: 1));
    final prevStartDay = prevEndDay.subtract(Duration(days: days - 1));
    final prevStartStr = formatIsoDate(prevStartDay);
    final prevEndStr = formatIsoDate(prevEndDay);

    final current = sortedEntries
        .where((e) => e.date.compareTo(startStr) >= 0 && e.date.compareTo(endStr) <= 0)
        .toList();
    final previous = sortedEntries
        .where((e) => e.date.compareTo(prevStartStr) >= 0 && e.date.compareTo(prevEndStr) <= 0)
        .toList();

    return StatsRangeSlice(
      current: current,
      previous: previous,
      spanDays: days,
      startDate: startStr,
      endDate: endStr,
    );
  }

  static ({int current, int best}) computeStreaks(
    List<String> sortedDates, {
    DateTime? referenceDate,
  }) {
    if (sortedDates.isEmpty) return (current: 0, best: 0);
    final ref = referenceDate ?? DateTime.now();
    final refDay = DateTime(ref.year, ref.month, ref.day);

    int best = 1;
    int running = 1;
    for (int i = 1; i < sortedDates.length; i++) {
      final prev = parseIsoDate(sortedDates[i - 1]);
      final curr = parseIsoDate(sortedDates[i]);
      if (prev == null || curr == null) continue;
      final diff = curr.difference(prev).inDays;
      if (diff == 1) {
        running++;
        if (running > best) best = running;
      } else if (diff > 1) {
        running = 1;
      }
    }

    final last = parseIsoDate(sortedDates.last);
    final diffToday = last != null ? refDay.difference(last).inDays : 99;
    final current = diffToday <= 1 ? running : 0;
    return (current: current, best: best);
  }

  static double? computePearsonR(List<double> xs, List<double> ys) {
    final n = math.min(xs.length, ys.length);
    if (n < 3) return null;

    double sumX = 0;
    double sumY = 0;
    for (int i = 0; i < n; i++) {
      sumX += xs[i];
      sumY += ys[i];
    }
    final meanX = sumX / n;
    final meanY = sumY / n;

    double num = 0;
    double denX = 0;
    double denY = 0;
    for (int i = 0; i < n; i++) {
      final dx = xs[i] - meanX;
      final dy = ys[i] - meanY;
      num += dx * dy;
      denX += dx * dx;
      denY += dy * dy;
    }
    if (denX == 0 || denY == 0) return null;
    final r = num / math.sqrt(denX * denY);
    if (!r.isFinite) return null;
    return r.clamp(-1.0, 1.0);
  }

  static StatsOverviewMetrics computeOverview(
    List<DayEntry> current,
    List<DayEntry> previous,
    List<DayEntry> allSorted,
    int spanDays, {
    DateTime? referenceDate,
  }) {
    final dist = <int, int>{1: 0, 2: 0, 3: 0, 4: 0, 5: 0};
    final streaks = computeStreaks(
      allSorted.map((e) => e.date).toList(),
      referenceDate: referenceDate,
    );

    if (current.isEmpty) {
      return StatsOverviewMetrics(
        totalLogs: 0,
        avgMood: 0,
        prevAvgMood: null,
        moodDelta: null,
        currentStreak: streaks.current,
        bestStreak: streaks.best,
        consistencyPct: 0,
        moodStdDev: 0,
        avgIntraDaySwing: null,
        multiScoreDays: 0,
        distribution: dist,
      );
    }

    double sum = 0;
    double swingSum = 0;
    int multiCount = 0;
    for (final e in current) {
      dist[e.score] = (dist[e.score] ?? 0) + 1;
      sum += e.score;
      final validIntra = e.scores.where((s) => s >= 1 && s <= 5).toList();
      if (validIntra.length >= 2) {
        final mn = validIntra.reduce(math.min);
        final mx = validIntra.reduce(math.max);
        swingSum += (mx - mn);
        multiCount++;
      }
    }

    final avg = sum / current.length;
    double varianceSum = 0;
    for (final e in current) {
      final diff = e.score - avg;
      varianceSum += diff * diff;
    }
    final stdDev = math.sqrt(varianceSum / current.length);

    final prevAvg = previous.isNotEmpty
        ? previous.fold<double>(0, (acc, e) => acc + e.score) / previous.length
        : null;
    final delta = prevAvg != null ? avg - prevAvg : null;
    final consistency = math.min(100.0, (current.length / math.max(1, spanDays)) * 100.0);

    return StatsOverviewMetrics(
      totalLogs: current.length,
      avgMood: avg,
      prevAvgMood: prevAvg,
      moodDelta: delta,
      currentStreak: streaks.current,
      bestStreak: streaks.best,
      consistencyPct: consistency,
      moodStdDev: stdDev,
      avgIntraDaySwing: multiCount > 0 ? swingSum / multiCount : null,
      multiScoreDays: multiCount,
      distribution: dist,
    );
  }

  static List<MoodTimelinePoint> computeTimeline(List<DayEntry> entries) {
    final result = <MoodTimelinePoint>[];
    for (int i = 0; i < entries.length; i++) {
      final e = entries[i];
      final start = math.max(0, i - 6);
      final window = entries.sublist(start, i + 1);
      final ma7 = window.length >= 3
          ? window.fold<double>(0, (acc, item) => acc + item.score) / window.length
          : null;

      final validIntra = e.scores.where((s) => s >= 1 && s <= 5).toList();
      final minIntra = validIntra.isNotEmpty ? validIntra.reduce(math.min) : e.score;
      final maxIntra = validIntra.isNotEmpty ? validIntra.reduce(math.max) : e.score;

      result.add(MoodTimelinePoint(
        date: e.date,
        score: e.score,
        ma7: ma7,
        minIntra: minIntra,
        maxIntra: maxIntra,
        intraCount: validIntra.isNotEmpty ? validIntra.length : 1,
      ));
    }
    return result;
  }

  static List<WeekdayMetric> computeWeekdays(List<DayEntry> entries) {
    const labels = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final sums = List<double>.filled(7, 0);
    final counts = List<int>.filled(7, 0);

    for (final e in entries) {
      final dt = parseIsoDate(e.date);
      if (dt == null) continue;
      final idx = dt.weekday - 1;
      if (idx >= 0 && idx < 7) {
        sums[idx] += e.score;
        counts[idx] += 1;
      }
    }

    return List.generate(7, (idx) {
      final c = counts[idx];
      return WeekdayMetric(
        label: labels[idx],
        weekday: idx + 1,
        avg: c > 0 ? sums[idx] / c : 0,
        count: c,
      );
    });
  }

  static List<DriverImpactMetric> computeDriverImpacts(
    List<DayEntry> entries, {
    int minSamples = 2,
  }) {
    if (entries.isEmpty) return const [];
    final baseline = entries.fold<double>(0, (acc, e) => acc + e.score) / entries.length;
    final byDate = <String, DayEntry>{for (final e in entries) e.date: e};
    final allScores = entries.map((e) => e.score.toDouble()).toList();

    final catalog = <String, ({String name, bool isEmotion, List<int> indices})>{};

    for (int i = 0; i < entries.length; i++) {
      final e = entries[i];
      for (final t in e.tags.map((s) => s.trim()).where((s) => s.isNotEmpty).toSet()) {
        final key = 'tag::$t';
        catalog.putIfAbsent(key, () => (name: t, isEmotion: false, indices: <int>[])).indices.add(i);
      }
      for (final em in e.emotions.map((s) => s.trim()).where((s) => s.isNotEmpty).toSet()) {
        final key = 'emo::$em';
        catalog.putIfAbsent(key, () => (name: em, isEmotion: true, indices: <int>[])).indices.add(i);
      }
    }

    final results = <DriverImpactMetric>[];
    for (final item in catalog.values) {
      if (item.indices.length < minSamples) continue;

      final idxSet = item.indices.toSet();
      final presence = List<double>.generate(entries.length, (i) => idxSet.contains(i) ? 1.0 : 0.0);
      final avg = item.indices.fold<double>(0, (acc, i) => acc + entries[i].score) / item.indices.length;
      final r = computePearsonR(presence, allScores);

      double nextSum = 0;
      int nextCount = 0;
      for (final idx in item.indices) {
        final dt = parseIsoDate(entries[idx].date);
        if (dt == null) continue;
        final nextEntry = byDate[formatIsoDate(dt.add(const Duration(days: 1)))];
        if (nextEntry != null) {
          nextSum += nextEntry.score;
          nextCount++;
        }
      }

      final nextAvg = nextCount >= minSamples ? nextSum / nextCount : null;
      results.add(DriverImpactMetric(
        name: item.name,
        isEmotion: item.isEmotion,
        count: item.indices.length,
        avg: avg,
        delta: avg - baseline,
        pearsonR: r,
        nextDayCount: nextCount,
        nextDayAvg: nextAvg,
        nextDayDelta: nextAvg != null ? nextAvg - baseline : null,
      ));
    }

    results.sort((a, b) => b.delta.compareTo(a.delta));
    return results;
  }

  static String formatHabitValue(double value, CategoryType type, String unit) {
    if (type == CategoryType.duration) {
      final mins = value.round();
      if (mins >= 60) {
        final h = mins ~/ 60;
        final m = mins % 60;
        return m > 0 ? '${h}h ${m}m' : '${h}h';
      }
      return '${mins}m';
    }
    final text = value == value.roundToDouble() ? '${value.round()}' : value.toStringAsFixed(1);
    return unit.isNotEmpty && unit != 'count' ? '$text $unit' : text;
  }

  static List<HabitInsightMetric> computeHabits(
    List<DayEntry> entries,
    List<CategoryItem> categories,
    int spanDays, {
    DateTime? referenceDate,
  }) {
    final habitCats = categories
        .where((c) => c.type == CategoryType.counter || c.type == CategoryType.duration)
        .toList();

    final seenKeys = <String>{};
    final descriptors = <({String id, String name, CategoryType type, String unit})>[];
    for (final c in habitCats) {
      seenKeys.add(c.id);
      seenKeys.add(c.name.toLowerCase());
      descriptors.add((
        id: c.id,
        name: c.name,
        type: c.type,
        unit: c.unit?.trim() ?? (c.type == CategoryType.duration ? 'min' : 'count'),
      ));
    }

    for (final e in entries) {
      for (final k in e.habits.keys) {
        if ((e.habits[k] ?? 0) > 0 && !seenKeys.contains(k) && !seenKeys.contains(k.toLowerCase())) {
          seenKeys.add(k);
          seenKeys.add(k.toLowerCase());
          descriptors.add((id: k, name: k, type: CategoryType.counter, unit: 'count'));
        }
      }
    }

    final out = <HabitInsightMetric>[];
    for (final desc in descriptors) {
      final active = <({String date, double value, int mood})>[];
      final inactive = <int>[];
      final xs = <double>[];
      final ys = <double>[];

      for (final e in entries) {
        final raw = e.habits[desc.name] ??
            e.habits[desc.name.toLowerCase()] ??
            e.habits[desc.id] ??
            0.0;
        final val = raw > 0 ? raw : 0.0;
        xs.add(val);
        ys.add(e.score.toDouble());
        if (val > 0) {
          active.add((date: e.date, value: val, mood: e.score));
        } else {
          inactive.add(e.score);
        }
      }

      final total = active.fold<double>(0, (acc, d) => acc + d.value);
      final avgActive = active.isNotEmpty ? total / active.length : 0.0;
      final completion = math.min(100.0, (active.length / math.max(1, spanDays)) * 100.0);
      final streaks = computeStreaks(
        active.map((d) => d.date).toList(),
        referenceDate: referenceDate,
      );

      final moodWith = active.isNotEmpty
          ? active.fold<double>(0, (a, d) => a + d.mood) / active.length
          : null;
      final moodWithout = inactive.isNotEmpty
          ? inactive.fold<double>(0, (a, m) => a + m) / inactive.length
          : null;
      final moodDelta = (moodWith != null && moodWithout != null) ? moodWith - moodWithout : null;
      final r = computePearsonR(xs, ys);

      final tiers = <HabitDosageTier>[];
      if (inactive.isNotEmpty) {
        tiers.add(HabitDosageTier(
          label: '0',
          count: inactive.length,
          avgMood: moodWithout!,
        ));
      }
      if (active.isNotEmpty) {
        final sortedVals = active.map((d) => d.value).toList()..sort();
        final unique = sortedVals.toSet().toList()..sort();
        if (unique.length <= 3) {
          for (final v in unique) {
            final sub = active.where((d) => d.value == v).toList();
            tiers.add(HabitDosageTier(
              label: formatHabitValue(v, desc.type, desc.unit),
              count: sub.length,
              avgMood: sub.fold<double>(0, (a, d) => a + d.mood) / sub.length,
            ));
          }
        } else {
          final q1 = sortedVals[sortedVals.length ~/ 3];
          final q2 = sortedVals[(sortedVals.length * 2) ~/ 3];
          final low = active.where((d) => d.value <= q1).toList();
          final mid = active.where((d) => d.value > q1 && d.value <= q2).toList();
          final high = active.where((d) => d.value > q2).toList();
          if (low.isNotEmpty) {
            tiers.add(HabitDosageTier(
              label: '≤${formatHabitValue(q1, desc.type, desc.unit)}',
              count: low.length,
              avgMood: low.fold<double>(0, (a, d) => a + d.mood) / low.length,
            ));
          }
          if (mid.isNotEmpty) {
            tiers.add(HabitDosageTier(
              label: '${formatHabitValue(q1, desc.type, desc.unit)}–${formatHabitValue(q2, desc.type, desc.unit)}',
              count: mid.length,
              avgMood: mid.fold<double>(0, (a, d) => a + d.mood) / mid.length,
            ));
          }
          if (high.isNotEmpty) {
            tiers.add(HabitDosageTier(
              label: '>${formatHabitValue(q2, desc.type, desc.unit)}',
              count: high.length,
              avgMood: high.fold<double>(0, (a, d) => a + d.mood) / high.length,
            ));
          }
        }
      }

      out.add(HabitInsightMetric(
        id: desc.id,
        name: desc.name,
        type: desc.type,
        unit: desc.unit,
        totalValue: total,
        activeDays: active.length,
        avgWhenActive: avgActive,
        completionPct: completion,
        currentStreak: streaks.current,
        bestStreak: streaks.best,
        moodDelta: moodDelta,
        pearsonR: r,
        dosageTiers: tiers,
      ));
    }

    out.sort((a, b) => b.activeDays.compareTo(a.activeDays));
    return out;
  }

  static BiometricSummaryMetrics computeBiometrics(
    List<DayEntry> entries,
    List<DailyHeartRatePoint> dailyHr,
    String? startDate,
    String endDate,
  ) {
    final entryMap = <String, DayEntry>{for (final e in entries) e.date: e};
    final filtered = dailyHr
        .where((d) =>
            (startDate == null || d.date.compareTo(startDate) >= 0) &&
            d.date.compareTo(endDate) <= 0)
        .toList()
      ..sort((a, b) => a.date.compareTo(b.date));

    if (filtered.isEmpty) {
      return const BiometricSummaryMetrics(
        daysWithHr: 0,
        overlapDays: 0,
        avgRestingBpm: 0,
        avgDailyBpm: 0,
        peakBpm: 0,
        cardioPlusPeakMin: 0,
        restingVsMoodR: null,
        avgVsMoodR: null,
        dailyJoined: [],
      );
    }

    final joined = <BiometricDayJoined>[];
    final restXs = <double>[];
    final avgXs = <double>[];
    final moodYs = <double>[];
    double sumRest = 0;
    double sumAvg = 0;
    int peak = 0;
    double cardioPeak = 0;

    for (final hr in filtered) {
      final mood = entryMap[hr.date]?.score;
      joined.add(BiometricDayJoined(
        date: hr.date,
        minBpm: hr.minBpm,
        avgBpm: hr.avgBpm,
        restingBpm: hr.restingBpm,
        maxBpm: hr.maxBpm,
        mood: mood,
        zoneRestingMin: hr.zoneRestingMin,
        zoneLightMin: hr.zoneLightMin,
        zoneCardioMin: hr.zoneCardioMin,
        zonePeakMin: hr.zonePeakMin,
      ));
      sumRest += hr.restingBpm;
      sumAvg += hr.avgBpm;
      if (hr.maxBpm > peak) peak = hr.maxBpm;
      cardioPeak += hr.zoneCardioMin + hr.zonePeakMin;

      if (mood != null) {
        restXs.add(hr.restingBpm.toDouble());
        avgXs.add(hr.avgBpm);
        moodYs.add(mood.toDouble());
      }
    }

    return BiometricSummaryMetrics(
      daysWithHr: filtered.length,
      overlapDays: moodYs.length,
      avgRestingBpm: sumRest / filtered.length,
      avgDailyBpm: sumAvg / filtered.length,
      peakBpm: peak,
      cardioPlusPeakMin: cardioPeak,
      restingVsMoodR: computePearsonR(restXs, moodYs),
      avgVsMoodR: computePearsonR(avgXs, moodYs),
      dailyJoined: joined,
    );
  }
}
