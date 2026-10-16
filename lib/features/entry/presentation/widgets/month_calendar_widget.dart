import 'package:flutter/material.dart';
import '../../domain/models/mood_score.dart';
import '../../domain/models/day_entry.dart';
import 'day_cell_widget.dart';

class MonthCalendarWidget extends StatelessWidget {
  final DateTime currentMonth;
  final Map<String, DayEntry> entriesMap;
  final MoodPalette palette;
  final Function(DateTime, DayEntry?) onDayTap;
  final VoidCallback onPrevMonth;
  final VoidCallback onNextMonth;

  const MonthCalendarWidget({
    super.key,
    required this.currentMonth,
    required this.entriesMap,
    required this.palette,
    required this.onDayTap,
    required this.onPrevMonth,
    required this.onNextMonth,
  });

  static const List<String> _weekdays = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
  static const List<String> _monthNames = [
    'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December'
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final year = currentMonth.year;
    final month = currentMonth.month;

    final firstDayOfMonth = DateTime(year, month, 1);
    final daysInMonth = DateTime(year, month + 1, 0).day;
    final startWeekday = firstDayOfMonth.weekday; // 1 = Mon, 7 = Sun

    // Today marker
    final now = DateTime.now();

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onHorizontalDragEnd: (details) {
        final velocity = details.primaryVelocity ?? 0;
        if (velocity < -200) {
          onNextMonth();
        } else if (velocity > 200) {
          onPrevMonth();
        }
      },
      child: Column(
        children: [
        // Top Month Navigation Header
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton.filledTonal(
                icon: const Icon(Icons.chevron_left_rounded),
                onPressed: onPrevMonth,
              ),
              Column(
                children: [
                  Text(
                    _monthNames[month - 1],
                    style: theme.textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      letterSpacing: -0.5,
                    ),
                  ),
                  Text(
                    '$year',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              IconButton.filledTonal(
                icon: const Icon(Icons.chevron_right_rounded),
                onPressed: onNextMonth,
              ),
            ],
          ),
        ),

        // Weekday Legend Row (M, T, W, T, F, S, S)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: _weekdays.map((w) {
              return Expanded(
                child: Center(
                  child: Text(
                    w,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.7),
                      fontSize: 13,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),

        // 7-Column Month Grid View
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: GridView.builder(
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 7,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 1.0,
              ),
              itemCount: 42, // Max 6 weeks * 7 days
              itemBuilder: (context, index) {
                // Offset calculation (weekday is 1-indexed, starting on Monday)
                final dayOffset = index - (startWeekday - 1);
                final dayNumber = dayOffset + 1;

                if (dayNumber < 1 || dayNumber > daysInMonth) {
                  return const SizedBox.shrink(); // Empty space before or after month
                }

                final date = DateTime(year, month, dayNumber);
                final dateKey = '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
                final entry = entriesMap[dateKey];
                final isToday = now.year == year && now.month == month && now.day == dayNumber;

                return DayCellWidget(
                  date: date,
                  entry: entry,
                  palette: palette,
                  isToday: isToday,
                  onDayTap: onDayTap,
                  borderRadius: 12,
                  fontSize: 15,
                );
              },
            ),
          ),
        ),
      ],
    ),
    );
  }
}
