import 'models/category_item.dart';
import 'models/day_entry.dart';

class HabitGoalProgress {
  final double currentValue;
  final double targetValue;
  final String period;

  const HabitGoalProgress({
    required this.currentValue,
    required this.targetValue,
    required this.period,
  });

  double get ratio => targetValue > 0 ? (currentValue / targetValue).clamp(0.0, 1.0) : 0.0;
  bool get isAchieved => targetValue > 0 && currentValue >= targetValue;
  int get percent => (ratio * 100).round();
}

class HabitGoalHelper {
  static String formatIsoDate(DateTime dt) =>
      '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';

  /// Extracts a category's habit value from an entry's `habits` map (matching name, lowercase name, or id).
  static double extractHabitValue(CategoryItem category, Map<String, double> habits) {
    return habits[category.name] ??
        habits[category.name.toLowerCase()] ??
        habits[category.id] ??
        0.0;
  }

  /// Computes daily or ISO-week (Mon..Sun) goal progress for a counter or duration category.
  static HabitGoalProgress? computeProgress({
    required CategoryItem category,
    required double currentDayValue,
    required DateTime currentDate,
    List<DayEntry> weekEntries = const [],
  }) {
    if (!category.hasGoal) return null;
    final target = category.goalValue!;
    final period = category.goalPeriod == 'weekly' ? 'weekly' : 'daily';

    if (period == 'daily') {
      return HabitGoalProgress(
        currentValue: currentDayValue,
        targetValue: target,
        period: period,
      );
    }

    // ISO week Monday..Sunday containing currentDate
    final dayOnly = DateTime(currentDate.year, currentDate.month, currentDate.day);
    final monday = dayOnly.subtract(Duration(days: dayOnly.weekday - 1));
    final sunday = monday.add(const Duration(days: 6));
    final currentIso = formatIsoDate(dayOnly);
    final mondayIso = formatIsoDate(monday);
    final sundayIso = formatIsoDate(sunday);

    double total = currentDayValue;
    for (final entry in weekEntries) {
      if (entry.isDeleted) continue;
      if (entry.date == currentIso) continue;
      if (entry.date.compareTo(mondayIso) >= 0 && entry.date.compareTo(sundayIso) <= 0) {
        total += extractHabitValue(category, entry.habits);
      }
    }

    return HabitGoalProgress(
      currentValue: total,
      targetValue: target,
      period: period,
    );
  }
}
