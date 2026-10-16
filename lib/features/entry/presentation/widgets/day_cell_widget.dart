import 'package:flutter/material.dart';
import '../../domain/models/day_entry.dart';
import '../../domain/models/mood_score.dart';
import '../extensions/mood_palette_ui.dart';

class DayCellWidget extends StatelessWidget {
  final DateTime date;
  final DayEntry? entry;
  final MoodPalette palette;
  final bool isToday;
  final double borderRadius;
  final double fontSize;
  final void Function(DateTime, DayEntry?) onDayTap;

  const DayCellWidget({
    super.key,
    required this.date,
    required this.entry,
    required this.palette,
    required this.isToday,
    required this.onDayTap,
    this.borderRadius = 12,
    this.fontSize = 15,
  });

  static const List<String> _monthNames = [
    'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December'
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasLogged = entry != null;
    final hasNotes = entry?.notes != null && entry!.notes!.trim().isNotEmpty;
    final scores = entry?.scores ?? (entry != null ? [entry!.score] : []);

    Decoration cellDecoration;
    if (scores.length > 1) {
      final gradientColors = scores.map((s) => palette.getColorForScore(s)).toList();
      cellDecoration = BoxDecoration(
        gradient: LinearGradient(
          colors: gradientColors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(borderRadius),
        border: isToday ? Border.all(color: Colors.white, width: 2.5) : null,
        boxShadow: [
          BoxShadow(
            color: gradientColors.first.withValues(alpha: 0.35),
            offset: const Offset(0, 2),
            blurRadius: 4,
          ),
        ],
      );
    } else if (scores.length == 1) {
      final color = palette.getColorForScore(scores.first);
      cellDecoration = BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(borderRadius),
        border: isToday ? Border.all(color: Colors.white, width: 2.5) : null,
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.3),
            offset: const Offset(0, 2),
            blurRadius: 3,
          ),
        ],
      );
    } else {
      // Empty unlogged day
      cellDecoration = BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(borderRadius),
        border: isToday ? Border.all(color: theme.colorScheme.primary, width: 2) : null,
      );
    }

    return Tooltip(
      message: '${date.day} ${_monthNames[date.month - 1]}: ${hasLogged ? "Scores: $scores" : "Not logged"}',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => onDayTap(date, entry),
          borderRadius: BorderRadius.circular(borderRadius),
          child: Container(
            decoration: cellDecoration,
            child: Stack(
              children: [
                Center(
                  child: Text(
                    '${date.day}',
                    style: TextStyle(
                      fontSize: fontSize,
                      fontWeight: isToday ? FontWeight.w900 : FontWeight.bold,
                      color: hasLogged ? Colors.white : theme.colorScheme.onSurface,
                    ),
                  ),
                ),
                // Note badge indicator
                if (hasNotes)
                  Positioned(
                    top: 3,
                    right: 3,
                    child: Icon(
                      Icons.sticky_note_2_rounded,
                      size: fontSize * 0.85,
                      color: Colors.white.withValues(alpha: 0.9),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
