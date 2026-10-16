import 'package:flutter/material.dart';
import '../../../entry/domain/models/mood_score.dart';
import '../../../entry/domain/models/day_entry.dart';
import '../../../entry/presentation/extensions/mood_palette_ui.dart';

class WeekdayAnalysisChart extends StatelessWidget {
  final List<DayEntry> entries;
  final MoodPalette palette;

  const WeekdayAnalysisChart({
    super.key,
    required this.entries,
    required this.palette,
  });

  static const List<String> _dayNames = [
    'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'
  ];
  static const List<String> _dayLetters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    // Group scores by weekday (1 = Mon .. 7 = Sun)
    final Map<int, List<int>> weekdayScores = {1: [], 2: [], 3: [], 4: [], 5: [], 6: [], 7: []};

    for (final e in entries) {
      try {
        final parts = e.date.split('-').map(int.parse).toList();
        final dt = DateTime(parts[0], parts[1], parts[2]);
        weekdayScores[dt.weekday]?.add(e.score);
      } catch (_) {}
    }

    final Map<int, double> weekdayAvgs = {};
    int bestDay = 1;
    double highestAvg = 0;

    for (int day = 1; day <= 7; day++) {
      final scores = weekdayScores[day] ?? [];
      if (scores.isEmpty) {
        weekdayAvgs[day] = 0.0;
      } else {
        final avg = scores.reduce((a, b) => a + b) / scores.length;
        weekdayAvgs[day] = avg;
        if (avg > highestAvg) {
          highestAvg = avg;
          bestDay = day;
        }
      }
    }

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
                Text(
                  'Day of the Week',
                  style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                ),
                if (highestAvg > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      'Best: ${_dayNames[bestDay - 1]}',
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: theme.colorScheme.onPrimaryContainer,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),

            // 7 Weekday Bars
            SizedBox(
              height: 154,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: List.generate(7, (idx) {
                  final day = idx + 1;
                  final avg = weekdayAvgs[day] ?? 0.0;
                  final count = weekdayScores[day]?.length ?? 0;
                  // Max height 72dp for score 5.0 to guarantee zero overflow with typography
                  final barHeight = avg > 0 ? (avg / 5.0) * 72 : 6.0;
                  final color = avg > 0
                      ? palette.getColorForScore(avg.round())
                      : theme.colorScheme.surfaceContainerHighest;

                  final isBest = day == bestDay && avg > 0;

                  return Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        avg > 0 ? avg.toStringAsFixed(1) : '-',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: isBest ? FontWeight.bold : FontWeight.normal,
                          color: isBest ? theme.colorScheme.primary : theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Container(
                        width: 26,
                        height: barHeight,
                        decoration: BoxDecoration(
                          color: color,
                          borderRadius: BorderRadius.circular(8),
                          border: isBest
                              ? Border.all(color: Colors.white, width: 2)
                              : null,
                          boxShadow: avg > 0
                              ? [
                                  BoxShadow(
                                    color: color.withValues(alpha: 0.35),
                                    blurRadius: 4,
                                    offset: const Offset(0, 2),
                                  ),
                                ]
                              : null,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _dayLetters[idx],
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: isBest ? FontWeight.w900 : FontWeight.bold,
                          color: isBest ? theme.colorScheme.primary : theme.colorScheme.onSurface,
                        ),
                      ),
                      Text(
                        '${count}d',
                        style: TextStyle(
                          fontSize: 10,
                          color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.7),
                        ),
                      ),
                    ],
                  );
                }),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
