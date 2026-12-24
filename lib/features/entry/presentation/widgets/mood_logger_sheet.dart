import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../core/localization/l10n_context.dart';
import '../../domain/models/day_entry.dart';
import '../../domain/models/mood_score.dart';
import '../extensions/mood_palette_ui.dart';
import 'day_cell_widget.dart';
import 'mood_icon.dart';

class MoodLoggerSheet extends StatefulWidget {
  final DateTime date;
  final DayEntry? existingEntry;
  final MoodPalette palette;
  final Future<void> Function(int score, String? quickNote) onQuickLog;
  final VoidCallback onOpenFullEditor;

  const MoodLoggerSheet({
    super.key,
    required this.date,
    this.existingEntry,
    required this.palette,
    required this.onQuickLog,
    required this.onOpenFullEditor,
  });

  static Future<void> show({
    required BuildContext context,
    required DateTime date,
    DayEntry? existingEntry,
    required MoodPalette palette,
    required Future<void> Function(int score, String? quickNote) onQuickLog,
    required VoidCallback onOpenFullEditor,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => MoodLoggerSheet(
        date: date,
        existingEntry: existingEntry,
        palette: palette,
        onQuickLog: onQuickLog,
        onOpenFullEditor: onOpenFullEditor,
      ),
    );
  }

  @override
  State<MoodLoggerSheet> createState() => _MoodLoggerSheetState();
}

class _MoodLoggerSheetState extends State<MoodLoggerSheet> {
  final TextEditingController _noteController = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _selectMood(int score) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final note = _noteController.text.trim();
      await widget.onQuickLog(score, note.isEmpty ? null : note);
      if (mounted) Navigator.of(context).pop();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = context.l10n;
    final localeTag = Localizations.localeOf(context).toLanguageTag();
    final hasExisting = widget.existingEntry != null;

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          4,
          20,
          20 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      hasExisting
                          ? l10n.entryAddMoodCheckIn
                          : l10n.entryHowAreYouFeeling,
                      style: theme.textTheme.titleLarge
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      DateFormat.yMMMEd(localeTag).format(widget.date),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
                TextButton.icon(
                  onPressed: _saving
                      ? null
                      : () {
                          Navigator.of(context).pop();
                          widget.onOpenFullEditor();
                        },
                  icon: const Icon(Icons.edit_note_rounded, size: 18),
                  label: Text(l10n.entryFullEditor),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // 1-Tap Mood Selector Row
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: MoodScore.values.map((mood) {
                final color = widget.palette.getColorForScore(mood.value);
                final onColor = DayCellWidget.contrastTextColorFor(color);
                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Semantics(
                      button: true,
                      label: l10n.entryLogMoodSemantics(
                        mood.localizedLabel(l10n),
                        mood.value,
                      ),
                      child: InkWell(
                        onTap: _saving ? null : () => _selectMood(mood.value),
                        borderRadius: BorderRadius.circular(18),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              vertical: 12, horizontal: 4),
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(18),
                            border:
                                Border.all(color: color.withValues(alpha: 0.5)),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  color: color,
                                  shape: BoxShape.circle,
                                ),
                                child: Center(
                                  child: MoodIcon(
                                    mood: mood,
                                    size: 26,
                                    color: onColor.withValues(alpha: 0.85),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                mood.localizedLabel(l10n),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 10.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 14),

            // Optional Quick Note
            TextField(
              controller: _noteController,
              maxLines: 2,
              minLines: 1,
              decoration: InputDecoration(
                hintText: l10n.entryQuickNoteHint,
                prefixIcon: const Icon(Icons.notes_rounded, size: 18),
                isDense: true,
                filled: true,
                fillColor:
                    scheme.surfaceContainerHighest.withValues(alpha: 0.4),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
