import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../core/localization/l10n_context.dart';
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

  /// Returns a WCAG-AA contrast-aware foreground color (`Colors.white` or `Colors.black87`)
  /// for a given mood background color using `ThemeData.estimateBrightnessForColor`.
  static Color contrastTextColorFor(Color background) {
    return ThemeData.estimateBrightnessForColor(background) == Brightness.dark
        ? Colors.white
        : Colors.black87;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasLogged = entry != null;
    final hasNotes = entry?.notes != null && entry!.notes!.trim().isNotEmpty;
    final scores = entry != null
        ? (entry!.scores.isNotEmpty ? entry!.scores : [entry!.score])
        : const <int>[];

    Color? primaryBgColor;
    Decoration cellDecoration;
    if (scores.length > 1) {
      final gradientColors =
          scores.map((s) => palette.getColorForScore(s)).toList();
      primaryBgColor = gradientColors[gradientColors.length ~/ 2];
      final borderColor = contrastTextColorFor(primaryBgColor);
      cellDecoration = BoxDecoration(
        gradient: LinearGradient(
          colors: gradientColors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(borderRadius),
        border: isToday ? Border.all(color: borderColor, width: 2.5) : null,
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
      primaryBgColor = color;
      final borderColor = contrastTextColorFor(color);
      cellDecoration = BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(borderRadius),
        border: isToday ? Border.all(color: borderColor, width: 2.5) : null,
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
        color:
            theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(borderRadius),
        border: isToday
            ? Border.all(color: theme.colorScheme.primary, width: 2)
            : null,
      );
    }

    final foregroundColor = hasLogged && primaryBgColor != null
        ? contrastTextColorFor(primaryBgColor)
        : theme.colorScheme.onSurface;
    final l10n = context.l10n;
    final localeTag = Localizations.localeOf(context).toLanguageTag();
    final formattedDate = DateFormat.yMMMMd(localeTag).format(date);
    final todayPart = isToday ? ', ${l10n.entryTodayLabel}' : '';
    final notesPart = hasNotes ? ', ${l10n.entryHasNotesLabel}' : '';
    final semanticLabel = hasLogged
        ? l10n.entryDayCellLoggedSemantics(
            formattedDate,
            todayPart,
            MoodScore.fromValue(scores.last).localizedLabel(l10n),
            scores.join(', '),
            notesPart,
          )
        : l10n.entryDayCellEmptySemantics(formattedDate, todayPart);

    return Semantics(
      button: true,
      label: semanticLabel,
      child: Tooltip(
        message: semanticLabel,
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
                    child: ExcludeSemantics(
                      child: Text(
                        '${date.day}',
                        style: TextStyle(
                          fontSize: fontSize,
                          fontWeight:
                              isToday ? FontWeight.w900 : FontWeight.bold,
                          color: foregroundColor,
                        ),
                      ),
                    ),
                  ),
                  // Note badge indicator
                  if (hasNotes)
                    Positioned(
                      top: 3,
                      right: 3,
                      child: ExcludeSemantics(
                        child: Icon(
                          Icons.sticky_note_2_rounded,
                          size: fontSize * 0.85,
                          color: foregroundColor.withValues(alpha: 0.9),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
