import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/widgets.dart';
import '../../../core/network/telemetry_service.dart';
import '../../../l10n/app_localizations.dart';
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

  String localizedLabel(AppLocalizations l10n) => switch (this) {
        StatsTimeRange.days30 => l10n.statRange30d,
        StatsTimeRange.days90 => l10n.statRange90d,
        StatsTimeRange.year1 => l10n.statRange1y,
        StatsTimeRange.all => l10n.statRangeAll,
      };

  int? get trailingDays => switch (this) {
        StatsTimeRange.days30 => 30,
        StatsTimeRange.days90 => 90,
        StatsTimeRange.year1 => 365,
        StatsTimeRange.all => null,
      };
}

enum RecapPeriod { weekly, monthly }

extension RecapPeriodX on RecapPeriod {
  String get label => switch (this) {
        RecapPeriod.weekly => 'Weekly',
        RecapPeriod.monthly => 'Monthly',
      };

  String localizedLabel(AppLocalizations l10n) => switch (this) {
        RecapPeriod.weekly => l10n.statRecapWeekly,
        RecapPeriod.monthly => l10n.statRecapMonthly,
      };

  int get days => switch (this) {
        RecapPeriod.weekly => 7,
        RecapPeriod.monthly => 30,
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
  final double? pValue;
  final int nextDayCount;
  final double? nextDayAvg;
  final double? nextDayDelta;
  final double? nextDayPValue;

  const DriverImpactMetric({
    required this.name,
    required this.isEmotion,
    required this.count,
    required this.avg,
    required this.delta,
    required this.pearsonR,
    this.pValue,
    required this.nextDayCount,
    required this.nextDayAvg,
    required this.nextDayDelta,
    this.nextDayPValue,
  });

  bool get isLowSample => count < StatsAnalytics.lowSampleThreshold;
  bool get isNextDayLowSample =>
      nextDayCount < StatsAnalytics.lowSampleThreshold;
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

class HabitDailyPoint {
  final String date;
  final double value;
  final int mood;
  final bool metGoal;

  const HabitDailyPoint({
    required this.date,
    required this.value,
    required this.mood,
    this.metGoal = false,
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
  final double? pValue;
  final double? goalValue;
  final String? goalPeriod;
  final double? goalHitPct;
  final List<HabitDosageTier> dosageTiers;
  final List<HabitDailyPoint> dailyPoints;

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
    this.pValue,
    this.goalValue,
    this.goalPeriod,
    this.goalHitPct,
    required this.dosageTiers,
    this.dailyPoints = const [],
  });

  bool get isLowSample => activeDays < StatsAnalytics.lowSampleThreshold;
  bool get hasGoal =>
      goalValue != null &&
      goalValue! > 0 &&
      (goalPeriod == 'daily' || goalPeriod == 'weekly');
}

class HabitCorrelationCell {
  final String habitAId;
  final String habitAName;
  final String habitBId;
  final String habitBName;
  final double? pearsonR;
  final double? pValue;
  final int sampleCount;
  final int bothActiveDays;

  const HabitCorrelationCell({
    required this.habitAId,
    required this.habitAName,
    required this.habitBId,
    required this.habitBName,
    required this.pearsonR,
    required this.pValue,
    required this.sampleCount,
    this.bothActiveDays = 0,
  });

  bool get isLowSample => sampleCount < StatsAnalytics.lowSampleThreshold;
}

class RecoveryTagStat {
  final String name;
  final bool isEmotion;
  final int reboundCount;
  final int totalLowWindowCount;
  final double reboundRatePct;

  const RecoveryTagStat({
    required this.name,
    required this.isEmotion,
    required this.reboundCount,
    required this.totalLowWindowCount,
    required this.reboundRatePct,
  });
}

class MoodRecoveryModel {
  final int lowDayCount;
  final int evaluableLowDays;
  final int reboundedCount;
  final double reboundProbabilityPct;
  final double? avgRecoveryDays;
  final List<RecoveryTagStat> topRecoveryTags;

  const MoodRecoveryModel({
    required this.lowDayCount,
    required this.evaluableLowDays,
    required this.reboundedCount,
    required this.reboundProbabilityPct,
    required this.avgRecoveryDays,
    required this.topRecoveryTags,
  });

  bool get isLowSample => evaluableLowDays < StatsAnalytics.lowSampleThreshold;
}

class TimeOfDayMoodBucket {
  final String key;
  final String label;
  final String hourRangeLabel;
  final int count;
  final double avgMood;

  const TimeOfDayMoodBucket({
    required this.key,
    required this.label,
    required this.hourRangeLabel,
    required this.count,
    required this.avgMood,
  });

  bool get isLowSample => count < StatsAnalytics.lowSampleThreshold;
}

class HourlyMoodBucket {
  final int hour;
  final int count;
  final double avgMood;

  const HourlyMoodBucket({
    required this.hour,
    required this.count,
    required this.avgMood,
  });
}

class TimeOfDayMoodResult {
  final List<TimeOfDayMoodBucket> periods;
  final List<HourlyMoodBucket> hourly;
  final int totalTimestampedCheckIns;

  const TimeOfDayMoodResult({
    required this.periods,
    required this.hourly,
    required this.totalTimestampedCheckIns,
  });

  bool get hasData => totalTimestampedCheckIns > 0;
}

class TagCoOccurrencePair {
  final String tagA;
  final String tagB;
  final int count;
  final double avgMood;
  final double delta;

  const TagCoOccurrencePair({
    required this.tagA,
    required this.tagB,
    required this.count,
    required this.avgMood,
    required this.delta,
  });

  bool get isLowSample => count < StatsAnalytics.lowSampleThreshold;
}

class BiometricScatterPoint {
  final String date;
  final double x;
  final double y;
  final int mood;

  const BiometricScatterPoint({
    required this.date,
    required this.x,
    required this.y,
    required this.mood,
  });
}

class LinearRegressionLine {
  final double slope;
  final double intercept;
  final double minX;
  final double maxX;

  const LinearRegressionLine({
    required this.slope,
    required this.intercept,
    required this.minX,
    required this.maxX,
  });

  double predict(double x) => slope * x + intercept;
}

class BiometricMetricCorrelation {
  final String metricKey;
  final String label;
  final String unit;
  final int sampleCount;
  final double avgValue;
  final double? pearsonR;
  final double? pValue;
  final LinearRegressionLine? regression;
  final List<BiometricScatterPoint> points;

  const BiometricMetricCorrelation({
    required this.metricKey,
    required this.label,
    required this.unit,
    required this.sampleCount,
    required this.avgValue,
    required this.pearsonR,
    required this.pValue,
    required this.regression,
    required this.points,
  });

  bool get isLowSample => sampleCount < StatsAnalytics.lowSampleThreshold;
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
  final double? avgHrvRmssd;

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
    this.avgHrvRmssd,
  });

  double get totalZoneMin =>
      zoneRestingMin + zoneLightMin + zoneCardioMin + zonePeakMin;
}

class BiometricSummaryMetrics {
  final int daysWithHr;
  final int overlapDays;
  final double avgRestingBpm;
  final double avgDailyBpm;
  final int peakBpm;
  final double cardioPlusPeakMin;
  final double? restingVsMoodR;
  final double? restingVsMoodPValue;
  final double? avgVsMoodR;
  final double? avgVsMoodPValue;
  final double? avgHrvRmssd;
  final double? hrvVsMoodR;
  final double? hrvVsMoodPValue;
  final LinearRegressionLine? avgBpmRegression;
  final LinearRegressionLine? restingBpmRegression;
  final List<BiometricDayJoined> dailyJoined;

  const BiometricSummaryMetrics({
    required this.daysWithHr,
    required this.overlapDays,
    required this.avgRestingBpm,
    required this.avgDailyBpm,
    required this.peakBpm,
    required this.cardioPlusPeakMin,
    required this.restingVsMoodR,
    this.restingVsMoodPValue,
    required this.avgVsMoodR,
    this.avgVsMoodPValue,
    this.avgHrvRmssd,
    this.hrvVsMoodR,
    this.hrvVsMoodPValue,
    this.avgBpmRegression,
    this.restingBpmRegression,
    required this.dailyJoined,
  });

  bool get isLowSample => overlapDays < StatsAnalytics.lowSampleThreshold;
}

class RecapDigest {
  final RecapPeriod period;
  final String startDate;
  final String endDate;
  final int loggedDays;
  final int totalCheckIns;
  final double avgMood;
  final double? prevAvgMood;
  final double? moodDelta;
  final DayEntry? bestDay;
  final DayEntry? toughestDay;
  final List<DriverImpactMetric> topPositiveTags;
  final List<DriverImpactMetric> topNegativeTags;
  final int currentStreak;
  final int bestStreak;
  final double? goalHitRatePct;
  final double? avgSleepMinutes;
  final double? avgHrvRmssd;
  final String? biometricNote;

  const RecapDigest({
    required this.period,
    required this.startDate,
    required this.endDate,
    required this.loggedDays,
    required this.totalCheckIns,
    required this.avgMood,
    required this.prevAvgMood,
    required this.moodDelta,
    required this.bestDay,
    required this.toughestDay,
    required this.topPositiveTags,
    required this.topNegativeTags,
    required this.currentStreak,
    required this.bestStreak,
    required this.goalHitRatePct,
    required this.avgSleepMinutes,
    required this.avgHrvRmssd,
    required this.biometricNote,
  });
}

class HeatmapDayCell {
  final String date;
  final int? score;
  final int weekday; // 1 = Mon .. 7 = Sun
  final int weekIndex; // 0 .. weeks-1
  final bool isInFuture;

  const HeatmapDayCell({
    required this.date,
    required this.score,
    required this.weekday,
    required this.weekIndex,
    required this.isInFuture,
  });
}

class StatsAnalytics {
  static const int lowSampleThreshold = 7;

  static bool isLowSampleSize(int n) => n < lowSampleThreshold;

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
    final list = entries
        .where((e) => !e.isDeleted && e.score >= 1 && e.score <= 5)
        .toList();
    list.sort((a, b) => a.date.compareTo(b.date));
    return list;
  }

  /// Global cross-filter helper: filters entries by optional tag(s), emotion(s),
  /// or active numeric habit key.
  static List<DayEntry> filterEntries(
    List<DayEntry> entries, {
    String? tag,
    String? emotion,
    Set<String>? tags,
    Set<String>? emotions,
    String? habitKey,
  }) {
    final singleTag = tag?.trim().toLowerCase();
    final singleEmotion = emotion?.trim().toLowerCase();
    final tagSet = tags
        ?.map((t) => t.trim().toLowerCase())
        .where((t) => t.isNotEmpty)
        .toSet();
    final emotionSet = emotions
        ?.map((e) => e.trim().toLowerCase())
        .where((e) => e.isNotEmpty)
        .toSet();
    final habitClean = habitKey?.trim().toLowerCase();

    final hasTagFilter = (singleTag != null && singleTag.isNotEmpty) ||
        (tagSet != null && tagSet.isNotEmpty);
    final hasEmotionFilter =
        (singleEmotion != null && singleEmotion.isNotEmpty) ||
            (emotionSet != null && emotionSet.isNotEmpty);
    final hasHabitFilter = habitClean != null && habitClean.isNotEmpty;

    if (!hasTagFilter && !hasEmotionFilter && !hasHabitFilter) {
      return List<DayEntry>.from(entries);
    }

    return entries.where((entry) {
      if (hasTagFilter) {
        final entryTags = entry.tags.map((t) => t.trim().toLowerCase()).toSet();
        if (singleTag != null &&
            singleTag.isNotEmpty &&
            !entryTags.contains(singleTag)) {
          return false;
        }
        if (tagSet != null &&
            tagSet.isNotEmpty &&
            !tagSet.any(entryTags.contains)) {
          return false;
        }
      }
      if (hasEmotionFilter) {
        final entryEmotions =
            entry.emotions.map((em) => em.trim().toLowerCase()).toSet();
        if (singleEmotion != null &&
            singleEmotion.isNotEmpty &&
            !entryEmotions.contains(singleEmotion)) {
          return false;
        }
        if (emotionSet != null &&
            emotionSet.isNotEmpty &&
            !emotionSet.any(entryEmotions.contains)) {
          return false;
        }
      }
      if (hasHabitFilter) {
        final matched = entry.habits.entries.any(
          (kv) => kv.key.trim().toLowerCase() == habitClean && kv.value > 0,
        );
        if (!matched) return false;
      }
      return true;
    }).toList();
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
        .where((e) =>
            e.date.compareTo(startStr) >= 0 && e.date.compareTo(endStr) <= 0)
        .toList();
    final previous = sortedEntries
        .where((e) =>
            e.date.compareTo(prevStartStr) >= 0 &&
            e.date.compareTo(prevEndStr) <= 0)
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

  // ================= STATISTICAL RIGOR =================

  static double _lnGamma(double z) {
    const coeffs = <double>[
      76.18009172947146,
      -86.50532032941677,
      24.01409824083091,
      -1.231739572450155,
      0.1208650973866179e-2,
      -0.5395239384953e-5,
    ];
    var y = z;
    var tmp = z + 5.5;
    tmp -= (z + 0.5) * math.log(tmp);
    var ser = 1.000000000190015;
    for (int j = 0; j < coeffs.length; j++) {
      y += 1.0;
      ser += coeffs[j] / y;
    }
    return -tmp + math.log(2.5066282746310005 * ser / z);
  }

  static double _betaContinuedFraction(double a, double b, double x) {
    const maxIter = 200;
    const eps = 3.0e-12;
    const fpMin = 1.0e-30;

    final qab = a + b;
    final qap = a + 1.0;
    final qam = a - 1.0;

    var c = 1.0;
    var d = 1.0 - qab * x / qap;
    if (d.abs() < fpMin) d = fpMin;
    d = 1.0 / d;
    var h = d;

    for (int m = 1; m <= maxIter; m++) {
      final m2 = 2 * m;
      var aa = m * (b - m) * x / ((qam + m2) * (a + m2));
      d = 1.0 + aa * d;
      if (d.abs() < fpMin) d = fpMin;
      c = 1.0 + aa / c;
      if (c.abs() < fpMin) c = fpMin;
      d = 1.0 / d;
      h *= d * c;

      aa = -(a + m) * (qab + m) * x / ((a + m2) * (qap + m2));
      d = 1.0 + aa * d;
      if (d.abs() < fpMin) d = fpMin;
      c = 1.0 + aa / c;
      if (c.abs() < fpMin) c = fpMin;
      d = 1.0 / d;
      final del = d * c;
      h *= del;
      if ((del - 1.0).abs() < eps) break;
    }
    return h;
  }

  static double _regularizedIncompleteBeta(double x, double a, double b) {
    if (x <= 0.0) return 0.0;
    if (x >= 1.0) return 1.0;
    final bt = math.exp(
      _lnGamma(a + b) -
          _lnGamma(a) -
          _lnGamma(b) +
          a * math.log(x) +
          b * math.log(1.0 - x),
    );
    if (x < (a + 1.0) / (a + b + 2.0)) {
      return bt * _betaContinuedFraction(a, b, x) / a;
    }
    return 1.0 - bt * _betaContinuedFraction(b, a, 1.0 - x) / b;
  }

  /// Exact two-tailed p-value for a Student-t statistic [tStat] with [df]
  /// degrees of freedom, computed via the regularized incomplete beta function.
  static double? computeTwoTailedPValue(double tStat, double df) {
    if (!tStat.isFinite || !df.isFinite || df <= 0) return null;
    if (tStat == 0) return 1.0;
    final x = df / (df + tStat * tStat);
    final p = _regularizedIncompleteBeta(x, df / 2.0, 0.5);
    if (!p.isFinite) return null;
    return p.clamp(0.0, 1.0);
  }

  /// Two-tailed Welch's two-sample t-test p-value comparing [sampleA] vs [sampleB].
  static double? computeWelchTTestPValue(
    List<double> sampleA,
    List<double> sampleB,
  ) {
    final n1 = sampleA.length;
    final n2 = sampleB.length;
    if (n1 < 2 || n2 < 2) return null;

    final mean1 = sampleA.fold<double>(0, (a, b) => a + b) / n1;
    final mean2 = sampleB.fold<double>(0, (a, b) => a + b) / n2;

    double ss1 = 0;
    for (final v in sampleA) {
      final d = v - mean1;
      ss1 += d * d;
    }
    double ss2 = 0;
    for (final v in sampleB) {
      final d = v - mean2;
      ss2 += d * d;
    }
    final v1 = ss1 / (n1 - 1);
    final v2 = ss2 / (n2 - 1);
    final se1 = v1 / n1;
    final se2 = v2 / n2;
    final seSum = se1 + se2;
    if (seSum <= 0) {
      return (mean1 - mean2).abs() < 1e-12 ? 1.0 : 0.0;
    }

    final t = (mean1 - mean2) / math.sqrt(seSum);
    final dfDen = (se1 * se1) / (n1 - 1) + (se2 * se2) / (n2 - 1);
    if (dfDen <= 0) return null;
    final df = (seSum * seSum) / dfDen;
    return computeTwoTailedPValue(t, df);
  }

  /// Exact two-tailed p-value for a Pearson correlation [r] with sample size [n].
  static double? computePearsonPValue(double? r, int n) {
    if (r == null || !r.isFinite || n < 3) return null;
    final absR = r.abs();
    if (absR >= 1.0 - 1e-12) return 0.0;
    final df = (n - 2).toDouble();
    final t = r * math.sqrt(df / (1.0 - r * r));
    return computeTwoTailedPValue(t, df);
  }

  static String formatPValue(double? p) {
    if (p == null || !p.isFinite) return 'p=—';
    if (p < 0.001) return 'p<0.001';
    if (p < 0.01) return 'p=${p.toStringAsFixed(3)}';
    return 'p=${p.toStringAsFixed(2)}';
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

  static LinearRegressionLine? computeLinearRegression(
    List<double> xs,
    List<double> ys,
  ) {
    final n = math.min(xs.length, ys.length);
    if (n < 2) return null;

    double sumX = 0;
    double sumY = 0;
    double minX = xs[0];
    double maxX = xs[0];
    for (int i = 0; i < n; i++) {
      sumX += xs[i];
      sumY += ys[i];
      if (xs[i] < minX) minX = xs[i];
      if (xs[i] > maxX) maxX = xs[i];
    }
    final meanX = sumX / n;
    final meanY = sumY / n;

    double num = 0;
    double den = 0;
    for (int i = 0; i < n; i++) {
      final dx = xs[i] - meanX;
      num += dx * (ys[i] - meanY);
      den += dx * dx;
    }
    if (den == 0) return null;
    final slope = num / den;
    final intercept = meanY - slope * meanX;
    if (!slope.isFinite || !intercept.isFinite) return null;
    return LinearRegressionLine(
      slope: slope,
      intercept: intercept,
      minX: minX,
      maxX: maxX,
    );
  }

  // ================= CORE ANALYTICS =================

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
    final consistency =
        math.min(100.0, (current.length / math.max(1, spanDays)) * 100.0);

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
          ? window.fold<double>(0, (acc, item) => acc + item.score) /
              window.length
          : null;

      final validIntra = e.scores.where((s) => s >= 1 && s <= 5).toList();
      final minIntra =
          validIntra.isNotEmpty ? validIntra.reduce(math.min) : e.score;
      final maxIntra =
          validIntra.isNotEmpty ? validIntra.reduce(math.max) : e.score;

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
    final baseline =
        entries.fold<double>(0, (acc, e) => acc + e.score) / entries.length;
    final byDate = <String, DayEntry>{for (final e in entries) e.date: e};
    final allScores = entries.map((e) => e.score.toDouble()).toList();

    final catalog =
        <String, ({String name, bool isEmotion, List<int> indices})>{};

    for (int i = 0; i < entries.length; i++) {
      final e = entries[i];
      for (final t
          in e.tags.map((s) => s.trim()).where((s) => s.isNotEmpty).toSet()) {
        final key = 'tag::$t';
        catalog
            .putIfAbsent(
                key, () => (name: t, isEmotion: false, indices: <int>[]))
            .indices
            .add(i);
      }
      for (final em in e.emotions
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .toSet()) {
        final key = 'emo::$em';
        catalog
            .putIfAbsent(
                key, () => (name: em, isEmotion: true, indices: <int>[]))
            .indices
            .add(i);
      }
    }

    final results = <DriverImpactMetric>[];
    for (final item in catalog.values) {
      if (item.indices.length < minSamples) continue;

      final idxSet = item.indices.toSet();
      final presence = List<double>.generate(
        entries.length,
        (i) => idxSet.contains(i) ? 1.0 : 0.0,
      );
      final withScores = <double>[];
      final withoutScores = <double>[];
      for (int i = 0; i < entries.length; i++) {
        if (idxSet.contains(i)) {
          withScores.add(entries[i].score.toDouble());
        } else {
          withoutScores.add(entries[i].score.toDouble());
        }
      }

      final avg =
          withScores.fold<double>(0, (a, b) => a + b) / withScores.length;
      final r = computePearsonR(presence, allScores);
      final pVal = computeWelchTTestPValue(withScores, withoutScores) ??
          computePearsonPValue(r, entries.length);

      final nextWith = <double>[];
      final nextWithout = <double>[];
      for (int i = 0; i < entries.length; i++) {
        final dt = parseIsoDate(entries[i].date);
        if (dt == null) continue;
        final nextEntry =
            byDate[formatIsoDate(dt.add(const Duration(days: 1)))];
        if (nextEntry == null) continue;
        if (idxSet.contains(i)) {
          nextWith.add(nextEntry.score.toDouble());
        } else {
          nextWithout.add(nextEntry.score.toDouble());
        }
      }

      final nextCount = nextWith.length;
      final nextAvg = nextCount >= minSamples
          ? nextWith.fold<double>(0, (a, b) => a + b) / nextCount
          : null;
      final nextPVal = nextCount >= minSamples
          ? computeWelchTTestPValue(nextWith, nextWithout)
          : null;

      results.add(DriverImpactMetric(
        name: item.name,
        isEmotion: item.isEmotion,
        count: item.indices.length,
        avg: avg,
        delta: avg - baseline,
        pearsonR: r,
        pValue: pVal,
        nextDayCount: nextCount,
        nextDayAvg: nextAvg,
        nextDayDelta: nextAvg != null ? nextAvg - baseline : null,
        nextDayPValue: nextPVal,
      ));
    }

    results.sort((a, b) => b.delta.compareTo(a.delta));
    return results;
  }

  // ================= MOOD RECOVERY & REBOUND MODEL =================

  /// Analyzes recovery after low days (`score <= 2`): rebound probability to
  /// `>= 4` within 1–2 calendar days, average recovery days, and top recovery
  /// tags/emotions associated with rebounding.
  static MoodRecoveryModel computeMoodRecovery(List<DayEntry> sortedEntries) {
    final active = activeSortedEntries(sortedEntries);
    if (active.isEmpty) {
      return const MoodRecoveryModel(
        lowDayCount: 0,
        evaluableLowDays: 0,
        reboundedCount: 0,
        reboundProbabilityPct: 0,
        avgRecoveryDays: null,
        topRecoveryTags: [],
      );
    }

    final byDate = <String, DayEntry>{for (final e in active) e.date: e};
    int lowDayCount = 0;
    int evaluableLowDays = 0;
    int reboundedCount = 0;
    double recoveryDaysSum = 0;
    int recoveryDaysCount = 0;

    final tagStats =
        <String, ({String name, bool isEmotion, int rebounded, int total})>{};

    for (int i = 0; i < active.length; i++) {
      final e = active[i];
      if (e.score > 2) continue;
      lowDayCount++;

      final dt = parseIsoDate(e.date);
      if (dt == null) continue;

      final day1 = byDate[formatIsoDate(dt.add(const Duration(days: 1)))];
      final day2 = byDate[formatIsoDate(dt.add(const Duration(days: 2)))];

      // Average days to first score >= 4 (up to 14 days ahead)
      for (int j = i + 1; j < active.length; j++) {
        final nextDt = parseIsoDate(active[j].date);
        if (nextDt == null) continue;
        final diff = nextDt.difference(dt).inDays;
        if (diff > 14) break;
        if (diff >= 1 && active[j].score >= 4) {
          recoveryDaysSum += diff;
          recoveryDaysCount++;
          break;
        }
      }

      if (day1 == null && day2 == null) continue;
      evaluableLowDays++;

      final day1Rebound = day1 != null && day1.score >= 4;
      final day2Rebound = day2 != null && day2.score >= 4;
      final rebounded = day1Rebound || day2Rebound;
      if (rebounded) reboundedCount++;

      // Gather unique tags/emotions across the recovery window days
      final windowEntries = <DayEntry>[
        if (day1 != null) day1,
        if (!day1Rebound && day2 != null) day2,
      ];
      final windowKeys = <String, ({String name, bool isEmotion})>{};
      for (final we in windowEntries) {
        for (final t
            in we.tags.map((s) => s.trim()).where((s) => s.isNotEmpty)) {
          windowKeys['tag::$t'] = (name: t, isEmotion: false);
        }
        for (final em
            in we.emotions.map((s) => s.trim()).where((s) => s.isNotEmpty)) {
          windowKeys['emo::$em'] = (name: em, isEmotion: true);
        }
      }

      for (final kv in windowKeys.entries) {
        final prev = tagStats[kv.key];
        tagStats[kv.key] = (
          name: kv.value.name,
          isEmotion: kv.value.isEmotion,
          rebounded: (prev?.rebounded ?? 0) + (rebounded ? 1 : 0),
          total: (prev?.total ?? 0) + 1,
        );
      }
    }

    final topTags = tagStats.values
        .where((s) => s.rebounded > 0)
        .map(
          (s) => RecoveryTagStat(
            name: s.name,
            isEmotion: s.isEmotion,
            reboundCount: s.rebounded,
            totalLowWindowCount: s.total,
            reboundRatePct: (s.rebounded / s.total) * 100.0,
          ),
        )
        .toList()
      ..sort((a, b) {
        final cmpCount = b.reboundCount.compareTo(a.reboundCount);
        if (cmpCount != 0) return cmpCount;
        return b.reboundRatePct.compareTo(a.reboundRatePct);
      });

    return MoodRecoveryModel(
      lowDayCount: lowDayCount,
      evaluableLowDays: evaluableLowDays,
      reboundedCount: reboundedCount,
      reboundProbabilityPct: evaluableLowDays > 0
          ? (reboundedCount / evaluableLowDays) * 100.0
          : 0.0,
      avgRecoveryDays:
          recoveryDaysCount > 0 ? recoveryDaysSum / recoveryDaysCount : null,
      topRecoveryTags: topTags.take(8).toList(),
    );
  }

  // ================= TIME-OF-DAY MOOD CURVE =================

  static ({String key, String label, String range}) _periodForHour(int hour) {
    if (hour >= 5 && hour <= 10) {
      return (key: 'morning', label: 'Morning', range: '5–10h');
    }
    if (hour >= 11 && hour <= 13) {
      return (key: 'midday', label: 'Midday', range: '11–13h');
    }
    if (hour >= 14 && hour <= 17) {
      return (key: 'afternoon', label: 'Afternoon', range: '14–17h');
    }
    if (hour >= 18 && hour <= 21) {
      return (key: 'evening', label: 'Evening', range: '18–21h');
    }
    return (key: 'night', label: 'Night', range: '22–4h');
  }

  /// Buckets check-in scores by period of day and hour using
  /// [DayEntry.scoreTimestamps]. Entries without timestamps are gracefully skipped.
  static TimeOfDayMoodResult computeTimeOfDayMood(
    List<DayEntry> entries, {
    bool useUtc = false,
  }) {
    const periodOrder = [
      (key: 'morning', label: 'Morning', range: '5–10h'),
      (key: 'midday', label: 'Midday', range: '11–13h'),
      (key: 'afternoon', label: 'Afternoon', range: '14–17h'),
      (key: 'evening', label: 'Evening', range: '18–21h'),
      (key: 'night', label: 'Night', range: '22–4h'),
    ];

    final periodSums = <String, double>{
      for (final p in periodOrder) p.key: 0.0,
    };
    final periodCounts = <String, int>{
      for (final p in periodOrder) p.key: 0,
    };
    final hourSums = List<double>.filled(24, 0.0);
    final hourCounts = List<int>.filled(24, 0);
    int totalCheckIns = 0;

    for (final e in entries) {
      if (e.isDeleted || e.scoreTimestamps.isEmpty) continue;
      final pairCount = math.min(e.scores.length, e.scoreTimestamps.length);
      for (int i = 0; i < pairCount; i++) {
        final score = e.scores[i];
        final ts = e.scoreTimestamps[i];
        if (score < 1 || score > 5 || ts <= 0) continue;

        final dt = DateTime.fromMillisecondsSinceEpoch(ts, isUtc: useUtc);
        final h = dt.hour.clamp(0, 23);
        hourSums[h] += score;
        hourCounts[h] += 1;

        final p = _periodForHour(h);
        periodSums[p.key] = (periodSums[p.key] ?? 0.0) + score;
        periodCounts[p.key] = (periodCounts[p.key] ?? 0) + 1;
        totalCheckIns++;
      }
    }

    final periods = periodOrder.map((p) {
      final c = periodCounts[p.key] ?? 0;
      return TimeOfDayMoodBucket(
        key: p.key,
        label: p.label,
        hourRangeLabel: p.range,
        count: c,
        avgMood: c > 0 ? (periodSums[p.key] ?? 0.0) / c : 0.0,
      );
    }).toList();

    final hourly = List<HourlyMoodBucket>.generate(24, (h) {
      final c = hourCounts[h];
      return HourlyMoodBucket(
        hour: h,
        count: c,
        avgMood: c > 0 ? hourSums[h] / c : 0.0,
      );
    });

    return TimeOfDayMoodResult(
      periods: periods,
      hourly: hourly,
      totalTimestampedCheckIns: totalCheckIns,
    );
  }

  // ================= TAG CO-OCCURRENCE PAIRS =================

  static List<TagCoOccurrencePair> computeTagCoOccurrences(
    List<DayEntry> entries, {
    int minCoOccurrences = 2,
    int limit = 12,
  }) {
    if (entries.isEmpty) return const [];
    final baseline =
        entries.fold<double>(0, (acc, e) => acc + e.score) / entries.length;
    final pairMap = <String, ({String a, String b, int count, double sum})>{};

    for (final e in entries) {
      final unique = <String>{
        ...e.tags.map((s) => s.trim()).where((s) => s.isNotEmpty),
        ...e.emotions.map((s) => s.trim()).where((s) => s.isNotEmpty),
      }.toList()
        ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));

      if (unique.length < 2) continue;
      for (int i = 0; i < unique.length; i++) {
        for (int j = i + 1; j < unique.length; j++) {
          final a = unique[i];
          final b = unique[j];
          final key = '${a.toLowerCase()}||${b.toLowerCase()}';
          final prev = pairMap[key];
          pairMap[key] = (
            a: prev?.a ?? a,
            b: prev?.b ?? b,
            count: (prev?.count ?? 0) + 1,
            sum: (prev?.sum ?? 0.0) + e.score,
          );
        }
      }
    }

    final pairs =
        pairMap.values.where((p) => p.count >= minCoOccurrences).map((p) {
      final avg = p.sum / p.count;
      return TagCoOccurrencePair(
        tagA: p.a,
        tagB: p.b,
        count: p.count,
        avgMood: avg,
        delta: avg - baseline,
      );
    }).toList()
          ..sort((a, b) {
            final cmpCount = b.count.compareTo(a.count);
            if (cmpCount != 0) return cmpCount;
            return b.avgMood.compareTo(a.avgMood);
          });

    return pairs.take(limit).toList();
  }

  // ================= HABITS & HABIT × HABIT MATRIX =================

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
    final text = value == value.roundToDouble()
        ? '${value.round()}'
        : value.toStringAsFixed(1);
    return unit.isNotEmpty && unit != 'count' ? '$text $unit' : text;
  }

  static List<
      ({
        String id,
        String name,
        CategoryType type,
        String unit,
        double? goalValue,
        String? goalPeriod,
      })> _resolveHabitDescriptors(
    List<DayEntry> entries,
    List<CategoryItem> categories,
  ) {
    final habitCats = categories
        .where((c) =>
            !c.isDeleted &&
            (c.type == CategoryType.counter || c.type == CategoryType.duration))
        .toList();

    final seenKeys = <String>{};
    final descriptors = <({
      String id,
      String name,
      CategoryType type,
      String unit,
      double? goalValue,
      String? goalPeriod,
    })>[];

    for (final c in habitCats) {
      seenKeys.add(c.id);
      seenKeys.add(c.name.toLowerCase());
      descriptors.add((
        id: c.id,
        name: c.name,
        type: c.type,
        unit: c.unit?.trim() ??
            (c.type == CategoryType.duration ? 'min' : 'count'),
        goalValue: c.hasGoal ? c.goalValue : null,
        goalPeriod: c.hasGoal ? c.goalPeriod : null,
      ));
    }

    for (final e in entries) {
      for (final k in e.habits.keys) {
        if ((e.habits[k] ?? 0) > 0 &&
            !seenKeys.contains(k) &&
            !seenKeys.contains(k.toLowerCase())) {
          seenKeys.add(k);
          seenKeys.add(k.toLowerCase());
          descriptors.add((
            id: k,
            name: k,
            type: CategoryType.counter,
            unit: 'count',
            goalValue: null,
            goalPeriod: null,
          ));
        }
      }
    }
    return descriptors;
  }

  static double _extractHabitValue(
    DayEntry entry,
    String id,
    String name,
  ) {
    final raw = entry.habits[name] ??
        entry.habits[name.toLowerCase()] ??
        entry.habits[id] ??
        0.0;
    return raw > 0 ? raw : 0.0;
  }

  static String _isoWeekKey(DateTime dt) {
    final monday = dt.subtract(Duration(days: dt.weekday - 1));
    return formatIsoDate(monday);
  }

  static List<HabitInsightMetric> computeHabits(
    List<DayEntry> entries,
    List<CategoryItem> categories,
    int spanDays, {
    DateTime? referenceDate,
  }) {
    final descriptors = _resolveHabitDescriptors(entries, categories);

    final out = <HabitInsightMetric>[];
    for (final desc in descriptors) {
      final active = <({String date, double value, int mood})>[];
      final inactive = <int>[];
      final xs = <double>[];
      final ys = <double>[];
      final dailyPoints = <HabitDailyPoint>[];
      final weeklySums = <String, double>{};
      int dailyGoalHits = 0;

      for (final e in entries) {
        final val = _extractHabitValue(e, desc.id, desc.name);
        xs.add(val);
        ys.add(e.score.toDouble());
        final metDaily = desc.goalValue != null &&
            desc.goalPeriod == 'daily' &&
            val >= desc.goalValue!;
        if (metDaily) dailyGoalHits++;
        dailyPoints.add(HabitDailyPoint(
          date: e.date,
          value: val,
          mood: e.score,
          metGoal: metDaily,
        ));
        if (desc.goalPeriod == 'weekly') {
          final dt = parseIsoDate(e.date);
          if (dt != null) {
            final wk = _isoWeekKey(dt);
            weeklySums[wk] = (weeklySums[wk] ?? 0.0) + val;
          }
        }
        if (val > 0) {
          active.add((date: e.date, value: val, mood: e.score));
        } else {
          inactive.add(e.score);
        }
      }

      double? goalHitPct;
      if (desc.goalValue != null && desc.goalValue! > 0 && entries.isNotEmpty) {
        if (desc.goalPeriod == 'daily') {
          goalHitPct = (dailyGoalHits / entries.length) * 100.0;
        } else if (desc.goalPeriod == 'weekly' && weeklySums.isNotEmpty) {
          final hitWeeks =
              weeklySums.values.where((v) => v >= desc.goalValue!).length;
          goalHitPct = (hitWeeks / weeklySums.length) * 100.0;
        }
      }

      final total = active.fold<double>(0, (acc, d) => acc + d.value);
      final avgActive = active.isNotEmpty ? total / active.length : 0.0;
      final completion =
          math.min(100.0, (active.length / math.max(1, spanDays)) * 100.0);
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
      final moodDelta = (moodWith != null && moodWithout != null)
          ? moodWith - moodWithout
          : null;
      final r = computePearsonR(xs, ys);
      final pVal = computePearsonPValue(r, xs.length);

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
          final mid =
              active.where((d) => d.value > q1 && d.value <= q2).toList();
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
              label:
                  '${formatHabitValue(q1, desc.type, desc.unit)}–${formatHabitValue(q2, desc.type, desc.unit)}',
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
        pValue: pVal,
        goalValue: desc.goalValue,
        goalPeriod: desc.goalPeriod,
        goalHitPct: goalHitPct,
        dosageTiers: tiers,
        dailyPoints: dailyPoints,
      ));
    }

    out.sort((a, b) => b.activeDays.compareTo(a.activeDays));
    return out;
  }

  /// Pairwise Pearson correlation matrix across numeric habits.
  static List<HabitCorrelationCell> computeHabitCorrelationMatrix(
    List<DayEntry> entries,
    List<CategoryItem> categories,
  ) {
    final descriptors = _resolveHabitDescriptors(entries, categories);
    if (descriptors.length < 2 || entries.length < 3) return const [];

    final vectors = <List<double>>[
      for (final d in descriptors)
        entries.map((e) => _extractHabitValue(e, d.id, d.name)).toList(),
    ];

    final cells = <HabitCorrelationCell>[];
    for (int i = 0; i < descriptors.length; i++) {
      for (int j = i + 1; j < descriptors.length; j++) {
        final xs = vectors[i];
        final ys = vectors[j];
        int bothActive = 0;
        for (int k = 0; k < xs.length; k++) {
          if (xs[k] > 0 && ys[k] > 0) bothActive++;
        }
        final r = computePearsonR(xs, ys);
        final p = computePearsonPValue(r, xs.length);
        cells.add(HabitCorrelationCell(
          habitAId: descriptors[i].id,
          habitAName: descriptors[i].name,
          habitBId: descriptors[j].id,
          habitBName: descriptors[j].name,
          pearsonR: r,
          pValue: p,
          sampleCount: xs.length,
          bothActiveDays: bothActive,
        ));
      }
    }

    cells.sort((a, b) {
      final absA = a.pearsonR?.abs() ?? -1.0;
      final absB = b.pearsonR?.abs() ?? -1.0;
      return absB.compareTo(absA);
    });
    return cells;
  }

  // ================= BIOMETRICS & SLEEP / STEPS / HRV =================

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
    final hrvXs = <double>[];
    final hrvMoodYs = <double>[];
    double sumRest = 0;
    double sumAvg = 0;
    double sumHrv = 0;
    int hrvCount = 0;
    int peak = 0;
    double cardioPeak = 0;

    for (final hr in filtered) {
      final entry = entryMap[hr.date];
      final mood = entry?.score;
      final hrv = hr.avgHrvRmssd ?? entry?.healthMetrics['hrv_rmssd_ms'];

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
        avgHrvRmssd: hrv,
      ));
      sumRest += hr.restingBpm;
      sumAvg += hr.avgBpm;
      if (hr.maxBpm > peak) peak = hr.maxBpm;
      cardioPeak += hr.zoneCardioMin + hr.zonePeakMin;

      if (hrv != null && hrv > 0) {
        sumHrv += hrv;
        hrvCount++;
      }

      if (mood != null) {
        restXs.add(hr.restingBpm.toDouble());
        avgXs.add(hr.avgBpm);
        moodYs.add(mood.toDouble());
        if (hrv != null && hrv > 0) {
          hrvXs.add(hrv);
          hrvMoodYs.add(mood.toDouble());
        }
      }
    }

    final restR = computePearsonR(restXs, moodYs);
    final avgR = computePearsonR(avgXs, moodYs);
    final hrvR = computePearsonR(hrvXs, hrvMoodYs);

    return BiometricSummaryMetrics(
      daysWithHr: filtered.length,
      overlapDays: moodYs.length,
      avgRestingBpm: sumRest / filtered.length,
      avgDailyBpm: sumAvg / filtered.length,
      peakBpm: peak,
      cardioPlusPeakMin: cardioPeak,
      restingVsMoodR: restR,
      restingVsMoodPValue: computePearsonPValue(restR, moodYs.length),
      avgVsMoodR: avgR,
      avgVsMoodPValue: computePearsonPValue(avgR, moodYs.length),
      avgHrvRmssd: hrvCount > 0 ? sumHrv / hrvCount : null,
      hrvVsMoodR: hrvR,
      hrvVsMoodPValue: computePearsonPValue(hrvR, hrvMoodYs.length),
      avgBpmRegression: computeLinearRegression(avgXs, moodYs),
      restingBpmRegression: computeLinearRegression(restXs, moodYs),
      dailyJoined: joined,
    );
  }

  /// Correlates Sleep (`sleep_minutes`), Daily Steps (`steps`), and HRV RMSSD
  /// (`hrv_rmssd_ms` or `DailyHeartRatePoint.avgHrvRmssd`) against daily mood.
  static List<BiometricMetricCorrelation> computeHealthMetricCorrelations(
    List<DayEntry> entries, {
    List<DailyHeartRatePoint> dailyHr = const [],
  }) {
    final hrByDate = <String, DailyHeartRatePoint>{
      for (final d in dailyHr) d.date: d,
    };

    const defs = [
      (key: 'sleep_minutes', label: 'Sleep Duration', unit: 'min'),
      (key: 'steps', label: 'Daily Steps', unit: 'steps'),
      (key: 'hrv_rmssd_ms', label: 'HRV (RMSSD)', unit: 'ms'),
    ];

    final out = <BiometricMetricCorrelation>[];
    for (final def in defs) {
      final xs = <double>[];
      final ys = <double>[];
      final points = <BiometricScatterPoint>[];
      double sumX = 0;

      for (final e in entries) {
        if (e.isDeleted || e.score < 1 || e.score > 5) continue;
        double? val = e.healthMetrics[def.key];
        if ((val == null || val <= 0) && def.key == 'hrv_rmssd_ms') {
          val = hrByDate[e.date]?.avgHrvRmssd;
        }
        if (val == null || !val.isFinite || val <= 0) continue;

        xs.add(val);
        ys.add(e.score.toDouble());
        sumX += val;
        points.add(BiometricScatterPoint(
          date: e.date,
          x: val,
          y: e.score.toDouble(),
          mood: e.score,
        ));
      }

      final r = computePearsonR(xs, ys);
      final p = computePearsonPValue(r, xs.length);
      final reg = computeLinearRegression(xs, ys);

      out.add(BiometricMetricCorrelation(
        metricKey: def.key,
        label: def.label,
        unit: def.unit,
        sampleCount: xs.length,
        avgValue: xs.isNotEmpty ? sumX / xs.length : 0.0,
        pearsonR: r,
        pValue: p,
        regression: reg,
        points: points,
      ));
    }
    return out;
  }

  // ================= LOCAL ZERO-KNOWLEDGE RECAP DIGEST =================

  static RecapDigest computeRecapDigest(
    List<DayEntry> allSortedEntries, {
    RecapPeriod period = RecapPeriod.weekly,
    List<CategoryItem> categories = const [],
    List<DailyHeartRatePoint> dailyHr = const [],
    DateTime? referenceDate,
    AppLocalizations? l10n,
  }) {
    final active = activeSortedEntries(allSortedEntries);
    final ref = referenceDate ?? DateTime.now();
    final refDay = DateTime(ref.year, ref.month, ref.day);
    final days = period.days;

    final startDay = refDay.subtract(Duration(days: days - 1));
    final startStr = formatIsoDate(startDay);
    final endStr = formatIsoDate(refDay);
    final prevEndDay = startDay.subtract(const Duration(days: 1));
    final prevStartDay = prevEndDay.subtract(Duration(days: days - 1));
    final prevStartStr = formatIsoDate(prevStartDay);
    final prevEndStr = formatIsoDate(prevEndDay);

    final current = active
        .where((e) =>
            e.date.compareTo(startStr) >= 0 && e.date.compareTo(endStr) <= 0)
        .toList();
    final previous = active
        .where((e) =>
            e.date.compareTo(prevStartStr) >= 0 &&
            e.date.compareTo(prevEndStr) <= 0)
        .toList();

    final streaks = computeStreaks(
      active.map((e) => e.date).toList(),
      referenceDate: refDay,
    );

    if (current.isEmpty) {
      return RecapDigest(
        period: period,
        startDate: startStr,
        endDate: endStr,
        loggedDays: 0,
        totalCheckIns: 0,
        avgMood: 0,
        prevAvgMood: null,
        moodDelta: null,
        bestDay: null,
        toughestDay: null,
        topPositiveTags: const [],
        topNegativeTags: const [],
        currentStreak: streaks.current,
        bestStreak: streaks.best,
        goalHitRatePct: null,
        avgSleepMinutes: null,
        avgHrvRmssd: null,
        biometricNote: null,
      );
    }

    double sumMood = 0;
    int totalCheckIns = 0;
    DayEntry bestDay = current.first;
    DayEntry toughestDay = current.first;

    for (final e in current) {
      sumMood += e.score;
      final validIntra = e.scores.where((s) => s >= 1 && s <= 5).length;
      totalCheckIns += validIntra > 0 ? validIntra : 1;
      if (e.score > bestDay.score ||
          (e.score == bestDay.score && e.date.compareTo(bestDay.date) > 0)) {
        bestDay = e;
      }
      if (e.score < toughestDay.score ||
          (e.score == toughestDay.score &&
              e.date.compareTo(toughestDay.date) > 0)) {
        toughestDay = e;
      }
    }

    final avgMood = sumMood / current.length;
    final prevAvgMood = previous.isNotEmpty
        ? previous.fold<double>(0, (a, e) => a + e.score) / previous.length
        : null;
    final moodDelta = prevAvgMood != null ? avgMood - prevAvgMood : null;

    final drivers = computeDriverImpacts(
      current,
      minSamples: period == RecapPeriod.weekly ? 1 : 2,
    );
    final topPositive = drivers.where((d) => d.delta > 0.05).take(3).toList();
    final topNegative = drivers
        .where((d) => d.delta < -0.05)
        .toList()
        .reversed
        .take(3)
        .toList();

    final habits = computeHabits(
      current,
      categories,
      days,
      referenceDate: refDay,
    );
    final goalHabits = habits.where((h) => h.goalHitPct != null).toList();
    final goalHitRate = goalHabits.isNotEmpty
        ? goalHabits.fold<double>(0, (a, h) => a + h.goalHitPct!) /
            goalHabits.length
        : null;

    final healthCorrs =
        computeHealthMetricCorrelations(current, dailyHr: dailyHr);
    final sleepCorr =
        healthCorrs.where((c) => c.metricKey == 'sleep_minutes').firstOrNull;
    final hrvCorr =
        healthCorrs.where((c) => c.metricKey == 'hrv_rmssd_ms').firstOrNull;

    final avgSleep = (sleepCorr != null && sleepCorr.sampleCount > 0)
        ? sleepCorr.avgValue
        : null;
    final avgHrv =
        (hrvCorr != null && hrvCorr.sampleCount > 0) ? hrvCorr.avgValue : null;

    final loc = l10n ?? lookupAppLocalizations(const Locale('en'));
    final noteParts = <String>[];
    if (avgSleep != null) {
      final h = avgSleep.round() ~/ 60;
      final m = avgSleep.round() % 60;
      final sleepStr = m > 0 ? '${h}h ${m}m' : '${h}h';
      final rStr = sleepCorr?.pearsonR != null
          ? ' (r=${sleepCorr!.pearsonR! >= 0 ? '+' : ''}${sleepCorr.pearsonR!.toStringAsFixed(2)})'
          : '';
      noteParts.add(loc.statRecapAvgSleep(sleepStr, rStr));
    }
    if (avgHrv != null) {
      final rStr = hrvCorr?.pearsonR != null
          ? ' (r=${hrvCorr!.pearsonR! >= 0 ? '+' : ''}${hrvCorr.pearsonR!.toStringAsFixed(2)})'
          : '';
      noteParts.add(loc.statRecapHrvNote(avgHrv.round(), rStr));
    }

    return RecapDigest(
      period: period,
      startDate: startStr,
      endDate: endStr,
      loggedDays: current.length,
      totalCheckIns: totalCheckIns,
      avgMood: avgMood,
      prevAvgMood: prevAvgMood,
      moodDelta: moodDelta,
      bestDay: bestDay,
      toughestDay: toughestDay,
      topPositiveTags: topPositive,
      topNegativeTags: topNegative,
      currentStreak: streaks.current,
      bestStreak: streaks.best,
      goalHitRatePct: goalHitRate,
      avgSleepMinutes: avgSleep,
      avgHrvRmssd: avgHrv,
      biometricNote: noteParts.isNotEmpty ? noteParts.join(' · ') : null,
    );
  }

  // ================= "ON THIS DAY" FLASHBACK SELECTOR =================

  /// Returns active entries from prior years matching the same month and day as
  /// [referenceDate], sorted newest year first.
  static List<DayEntry> findOnThisDayEntries(
    List<DayEntry> entries, {
    DateTime? referenceDate,
  }) {
    final ref = referenceDate ?? DateTime.now();
    final matches = <DayEntry>[];
    for (final e in entries) {
      if (e.isDeleted) continue;
      final dt = parseIsoDate(e.date);
      if (dt == null) continue;
      if (dt.month == ref.month && dt.day == ref.day && dt.year < ref.year) {
        matches.add(e);
      }
    }
    matches.sort((a, b) => b.date.compareTo(a.date));
    return matches;
  }

  // ================= ANNUAL 52-WEEK HEATMAP =================

  static List<HeatmapDayCell> computeAnnualHeatmap(
    List<DayEntry> entries, {
    DateTime? referenceDate,
    int weeks = 52,
  }) {
    final ref = referenceDate ?? DateTime.now();
    final today = DateTime(ref.year, ref.month, ref.day);
    final byDate = <String, int>{};
    for (final e in entries) {
      if (!e.isDeleted && e.score >= 1 && e.score <= 5) {
        byDate[e.date] = e.score;
      }
    }

    // Align the end of the last column to Sunday of the current week
    final endSunday =
        today.add(Duration(days: DateTime.sunday - today.weekday));
    final startMonday = endSunday.subtract(Duration(days: weeks * 7 - 1));

    final cells = <HeatmapDayCell>[];
    for (int w = 0; w < weeks; w++) {
      for (int d = 0; d < 7; d++) {
        final dt = startMonday.add(Duration(days: w * 7 + d));
        final iso = formatIsoDate(dt);
        final isFuture = dt.isAfter(today);
        cells.add(HeatmapDayCell(
          date: iso,
          score: isFuture ? null : byDate[iso],
          weekday: dt.weekday,
          weekIndex: w,
          isInFuture: isFuture,
        ));
      }
    }
    return cells;
  }

  // ================= ANALYTICS CSV & JSON EXPORT =================

  static const Set<String> _csvFormulaTriggers = {
    '=',
    '+',
    '-',
    '@',
    '\t',
    '\r',
  };

  /// Neutralizes spreadsheet formula injection (`=`, `+`, `-`, `@`, `\t`, `\r`
  /// prefixed with `'`) before applying RFC-4180 CSV quoting.
  static String sanitizeCsvCell(String raw) {
    if (raw.isEmpty) return '';
    var value = raw;
    final trimmedLeft = value.trimLeft();
    final startsDangerous = _csvFormulaTriggers.contains(value[0]) ||
        (trimmedLeft.isNotEmpty &&
            _csvFormulaTriggers.contains(trimmedLeft[0]));
    if (startsDangerous) {
      value = "'$value";
    }
    final needsQuotes = value.contains(',') ||
        value.contains('"') ||
        value.contains('\n') ||
        value.contains('\r');
    if (needsQuotes) {
      return '"${value.replaceAll('"', '""')}"';
    }
    return value;
  }

  static String _csvRow(List<String> cells) =>
      cells.map(sanitizeCsvCell).join(',');

  static String buildAnalyticsCsv({
    required List<DayEntry> entries,
    StatsOverviewMetrics? overview,
    List<DriverImpactMetric> drivers = const [],
    List<HabitInsightMetric> habits = const [],
    BiometricSummaryMetrics? biometrics,
    List<BiometricMetricCorrelation> healthCorrelations = const [],
  }) {
    final buf = StringBuffer();
    buf.writeln(_csvRow(const [
      'date',
      'score',
      'intra_day_scores',
      'tags',
      'emotions',
      'habits',
      'sleep_minutes',
      'steps',
      'hrv_rmssd_ms',
      'notes',
    ]));

    for (final e in entries) {
      if (e.isDeleted) continue;
      final habitsStr =
          e.habits.entries.map((kv) => '${kv.key}:${kv.value}').join('; ');
      final sleep = e.healthMetrics['sleep_minutes'];
      final steps = e.healthMetrics['steps'];
      final hrv = e.healthMetrics['hrv_rmssd_ms'];
      buf.writeln(_csvRow([
        e.date,
        e.score.toString(),
        e.scores.join(';'),
        e.tags.join('; '),
        e.emotions.join('; '),
        habitsStr,
        sleep != null ? sleep.toStringAsFixed(1) : '',
        steps != null ? steps.toStringAsFixed(0) : '',
        hrv != null ? hrv.toStringAsFixed(1) : '',
        (e.notes ?? '').replaceAll('\r\n', ' ').replaceAll('\n', ' '),
      ]));
    }

    if (drivers.isNotEmpty) {
      buf.writeln();
      buf.writeln(_csvRow(const [
        'driver_name',
        'kind',
        'count',
        'avg_mood',
        'delta',
        'pearson_r',
        'p_value',
        'low_sample',
      ]));
      for (final d in drivers) {
        buf.writeln(_csvRow([
          d.name,
          d.isEmotion ? 'emotion' : 'tag',
          d.count.toString(),
          d.avg.toStringAsFixed(3),
          d.delta.toStringAsFixed(3),
          d.pearsonR != null ? d.pearsonR!.toStringAsFixed(4) : '',
          d.pValue != null ? d.pValue!.toStringAsFixed(5) : '',
          d.isLowSample ? 'true' : 'false',
        ]));
      }
    }

    if (habits.isNotEmpty) {
      buf.writeln();
      buf.writeln(_csvRow(const [
        'habit_name',
        'type',
        'unit',
        'total_value',
        'active_days',
        'completion_pct',
        'mood_delta',
        'pearson_r',
        'p_value',
        'goal_value',
        'goal_hit_pct',
      ]));
      for (final h in habits) {
        buf.writeln(_csvRow([
          h.name,
          h.type.id,
          h.unit,
          h.totalValue.toStringAsFixed(2),
          h.activeDays.toString(),
          h.completionPct.toStringAsFixed(1),
          h.moodDelta != null ? h.moodDelta!.toStringAsFixed(3) : '',
          h.pearsonR != null ? h.pearsonR!.toStringAsFixed(4) : '',
          h.pValue != null ? h.pValue!.toStringAsFixed(5) : '',
          h.goalValue != null ? h.goalValue!.toStringAsFixed(1) : '',
          h.goalHitPct != null ? h.goalHitPct!.toStringAsFixed(1) : '',
        ]));
      }
    }

    if (healthCorrelations.any((c) => c.sampleCount > 0)) {
      buf.writeln();
      buf.writeln(_csvRow(const [
        'metric',
        'unit',
        'sample_count',
        'avg_value',
        'pearson_r',
        'p_value',
        'low_sample',
      ]));
      for (final c in healthCorrelations) {
        if (c.sampleCount == 0) continue;
        buf.writeln(_csvRow([
          c.label,
          c.unit,
          c.sampleCount.toString(),
          c.avgValue.toStringAsFixed(2),
          c.pearsonR != null ? c.pearsonR!.toStringAsFixed(4) : '',
          c.pValue != null ? c.pValue!.toStringAsFixed(5) : '',
          c.isLowSample ? 'true' : 'false',
        ]));
      }
    }

    return buf.toString();
  }

  static String buildAnalyticsJson({
    required List<DayEntry> entries,
    required StatsTimeRange range,
    StatsOverviewMetrics? overview,
    List<DriverImpactMetric> drivers = const [],
    List<HabitInsightMetric> habits = const [],
    BiometricSummaryMetrics? biometrics,
    List<BiometricMetricCorrelation> healthCorrelations = const [],
    MoodRecoveryModel? recovery,
    List<TagCoOccurrencePair> coOccurrences = const [],
    RecapDigest? recap,
    DateTime? exportedAt,
  }) {
    final payload = <String, dynamic>{
      'schema': 'pawsitive-stats-export-v2',
      'exported_at': (exportedAt ?? DateTime.now().toUtc()).toIso8601String(),
      'range': range.label,
      if (overview != null)
        'overview': {
          'total_logs': overview.totalLogs,
          'avg_mood': overview.avgMood,
          'prev_avg_mood': overview.prevAvgMood,
          'mood_delta': overview.moodDelta,
          'current_streak': overview.currentStreak,
          'best_streak': overview.bestStreak,
          'consistency_pct': overview.consistencyPct,
          'mood_std_dev': overview.moodStdDev,
          'avg_intra_day_swing': overview.avgIntraDaySwing,
          'distribution':
              overview.distribution.map((k, v) => MapEntry('$k', v)),
        },
      if (recap != null)
        'recap': {
          'period': recap.period.label,
          'start_date': recap.startDate,
          'end_date': recap.endDate,
          'logged_days': recap.loggedDays,
          'total_check_ins': recap.totalCheckIns,
          'avg_mood': recap.avgMood,
          'mood_delta': recap.moodDelta,
          'goal_hit_rate_pct': recap.goalHitRatePct,
          'biometric_note': recap.biometricNote,
        },
      if (recovery != null)
        'mood_recovery': {
          'low_day_count': recovery.lowDayCount,
          'evaluable_low_days': recovery.evaluableLowDays,
          'rebounded_count': recovery.reboundedCount,
          'rebound_probability_pct': recovery.reboundProbabilityPct,
          'avg_recovery_days': recovery.avgRecoveryDays,
          'is_low_sample': recovery.isLowSample,
          'top_recovery_tags': recovery.topRecoveryTags
              .map((t) => {
                    'name': t.name,
                    'is_emotion': t.isEmotion,
                    'rebound_count': t.reboundCount,
                    'total_low_window_count': t.totalLowWindowCount,
                    'rebound_rate_pct': t.reboundRatePct,
                  })
              .toList(),
        },
      'drivers': drivers
          .map((d) => {
                'name': d.name,
                'is_emotion': d.isEmotion,
                'count': d.count,
                'avg': d.avg,
                'delta': d.delta,
                'pearson_r': d.pearsonR,
                'p_value': d.pValue,
                'is_low_sample': d.isLowSample,
                'next_day_count': d.nextDayCount,
                'next_day_delta': d.nextDayDelta,
                'next_day_p_value': d.nextDayPValue,
              })
          .toList(),
      'co_occurrences': coOccurrences
          .map((p) => {
                'tag_a': p.tagA,
                'tag_b': p.tagB,
                'count': p.count,
                'avg_mood': p.avgMood,
                'delta': p.delta,
                'is_low_sample': p.isLowSample,
              })
          .toList(),
      'habits': habits
          .map((h) => {
                'id': h.id,
                'name': h.name,
                'type': h.type.id,
                'unit': h.unit,
                'total_value': h.totalValue,
                'active_days': h.activeDays,
                'completion_pct': h.completionPct,
                'current_streak': h.currentStreak,
                'best_streak': h.bestStreak,
                'mood_delta': h.moodDelta,
                'pearson_r': h.pearsonR,
                'p_value': h.pValue,
                'goal_value': h.goalValue,
                'goal_period': h.goalPeriod,
                'goal_hit_pct': h.goalHitPct,
                'is_low_sample': h.isLowSample,
              })
          .toList(),
      if (biometrics != null)
        'biometrics': {
          'days_with_hr': biometrics.daysWithHr,
          'overlap_days': biometrics.overlapDays,
          'avg_resting_bpm': biometrics.avgRestingBpm,
          'avg_daily_bpm': biometrics.avgDailyBpm,
          'peak_bpm': biometrics.peakBpm,
          'cardio_plus_peak_min': biometrics.cardioPlusPeakMin,
          'resting_vs_mood_r': biometrics.restingVsMoodR,
          'resting_vs_mood_p_value': biometrics.restingVsMoodPValue,
          'avg_vs_mood_r': biometrics.avgVsMoodR,
          'avg_vs_mood_p_value': biometrics.avgVsMoodPValue,
          'avg_hrv_rmssd': biometrics.avgHrvRmssd,
          'hrv_vs_mood_r': biometrics.hrvVsMoodR,
          'hrv_vs_mood_p_value': biometrics.hrvVsMoodPValue,
        },
      'health_correlations': healthCorrelations
          .map((c) => {
                'metric_key': c.metricKey,
                'label': c.label,
                'unit': c.unit,
                'sample_count': c.sampleCount,
                'avg_value': c.avgValue,
                'pearson_r': c.pearsonR,
                'p_value': c.pValue,
                'is_low_sample': c.isLowSample,
              })
          .toList(),
      'entries': entries
          .where((e) => !e.isDeleted)
          .map((e) => {
                'date': e.date,
                'score': e.score,
                'scores': e.scores,
                'score_timestamps': e.scoreTimestamps,
                'tags': e.tags,
                'emotions': e.emotions,
                'habits': e.habits,
                'health_metrics': e.healthMetrics,
              })
          .toList(),
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }
}
