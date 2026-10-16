import 'package:flutter/material.dart';
import '../../../entry/domain/models/day_entry.dart';

class StreaksCard extends StatelessWidget {
  final List<DayEntry> entries;

  const StreaksCard({super.key, required this.entries});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    // Calculate streaks
    final dateSet = <String>{};
    for (final e in entries) {
      dateSet.add(e.date);
    }

    final now = DateTime.now();
    int currentStreak = 0;
    DateTime checkDate = DateTime(now.year, now.month, now.day);

    // Check if today is logged, if not check if yesterday was logged to continue streak
    final todayKey = _formatDate(checkDate);
    final yesterdayKey = _formatDate(checkDate.subtract(const Duration(days: 1)));

    if (dateSet.contains(todayKey)) {
      while (dateSet.contains(_formatDate(checkDate))) {
        currentStreak++;
        checkDate = checkDate.subtract(const Duration(days: 1));
      }
    } else if (dateSet.contains(yesterdayKey)) {
      checkDate = checkDate.subtract(const Duration(days: 1));
      while (dateSet.contains(_formatDate(checkDate))) {
        currentStreak++;
        checkDate = checkDate.subtract(const Duration(days: 1));
      }
    }

    // Longest streak calculation
    final sortedDates = dateSet
        .map((d) => DateTime.tryParse(d))
        .whereType<DateTime>()
        .toList()
      ..sort();

    int longestStreak = 0;
    int tempStreak = 0;
    DateTime? prev;

    for (final d in sortedDates) {
      if (prev == null) {
        tempStreak = 1;
      } else {
        final diff = d.difference(prev).inDays;
        if (diff == 1) {
          tempStreak++;
        } else if (diff > 1) {
          tempStreak = 1;
        }
      }
      if (tempStreak > longestStreak) {
        longestStreak = tempStreak;
      }
      prev = d;
    }

    // Days logged this year & completion
    final currentYear = now.year;
    final yearEntries = dateSet.where((d) => d.startsWith('$currentYear-')).length;
    final dayOfYear = now.difference(DateTime(currentYear, 1, 1)).inDays + 1;
    final completionPct = dayOfYear > 0 ? ((yearEntries / dayOfYear) * 100).clamp(0, 100).toInt() : 0;

    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _buildMetric(
              context,
              icon: Icons.local_fire_department_rounded,
              color: Colors.deepOrangeAccent,
              title: 'Current Streak',
              value: '$currentStreak d',
            ),
            Container(width: 1, height: 44, color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5)),
            _buildMetric(
              context,
              icon: Icons.emoji_events_rounded,
              color: Colors.amber,
              title: 'Best Streak',
              value: '$longestStreak d',
            ),
            Container(width: 1, height: 44, color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5)),
            _buildMetric(
              context,
              icon: Icons.pie_chart_rounded,
              color: theme.colorScheme.primary,
              title: '$currentYear Rate',
              value: '$completionPct%',
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMetric(
    BuildContext context, {
    required IconData icon,
    required Color color,
    required String title,
    required String value,
  }) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: color, size: 24),
        const SizedBox(height: 6),
        Text(
          value,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(
          title,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  String _formatDate(DateTime d) {
    return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }
}
