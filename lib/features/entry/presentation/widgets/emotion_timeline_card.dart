import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/localization/l10n_context.dart';
import '../../domain/models/mood_score.dart';
import '../extensions/mood_palette_ui.dart';
import 'mood_icon.dart';

class EmotionTimelineCard extends StatefulWidget {
  final List<int> scores;
  final List<int> scoreTimestamps;
  final MoodPalette palette;
  final Function(int index, int newScore) onScoreChanged;
  final Function(int index) onScoreDeleted;
  final Function(int score) onAddScore;
  final Function(int oldIndex, int newIndex)? onReorder;
  final Function(int index, int timestampMs)? onTimestampChanged;

  const EmotionTimelineCard({
    super.key,
    required this.scores,
    this.scoreTimestamps = const [],
    required this.palette,
    required this.onScoreChanged,
    required this.onScoreDeleted,
    required this.onAddScore,
    this.onReorder,
    this.onTimestampChanged,
  });

  @override
  State<EmotionTimelineCard> createState() => _EmotionTimelineCardState();
}

class _EmotionTimelineCardState extends State<EmotionTimelineCard> {
  late List<UniqueKey> _keys;

  @override
  void initState() {
    super.initState();
    _keys = List.generate(widget.scores.length, (_) => UniqueKey());
  }

  @override
  void didUpdateWidget(covariant EmotionTimelineCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.scores.length != _keys.length) {
      if (widget.scores.length > _keys.length) {
        _keys.addAll(
          List.generate(
              widget.scores.length - _keys.length, (_) => UniqueKey()),
        );
      } else {
        _keys.removeRange(widget.scores.length, _keys.length);
      }
    }
  }

  void _handleReorderItem(int oldIndex, int newIndex) {
    setState(() {
      final key = _keys.removeAt(oldIndex);
      _keys.insert(newIndex, key);
    });
    widget.onReorder?.call(oldIndex, newIndex);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Reorderable Vertical timeline of logged scores
            if (widget.scores.isNotEmpty) ...[
              ReorderableListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                buildDefaultDragHandles: false,
                itemCount: widget.scores.length,
                onReorderItem: _handleReorderItem,
                itemBuilder: (context, index) {
                  return _buildTimelineRow(
                    context,
                    index,
                    widget.scores[index],
                    _keys[index],
                  );
                },
              ),
              const SizedBox(height: 6),
              Divider(
                color: theme.colorScheme.outlineVariant.withValues(alpha: 0.4),
                height: 14,
                thickness: 1,
              ),
            ],

            // Row of 5 Quick-Add Mood Buttons at bottom
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: MoodScore.values.map((mood) {
                  final color = widget.palette.getColorForScore(mood.value);
                  return Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () {
                        HapticFeedback.lightImpact();
                        widget.onAddScore(mood.value);
                      },
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: color.withValues(alpha: 0.35),
                              blurRadius: 5,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Center(
                          child: MoodIcon(
                            mood: mood,
                            size: 22,
                            color: Colors.black.withValues(alpha: 0.38),
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatCheckInTime(BuildContext context, int timestampMs) {
    final dt = DateTime.fromMillisecondsSinceEpoch(timestampMs).toLocal();
    final tod = TimeOfDay(hour: dt.hour, minute: dt.minute);
    return MaterialLocalizations.of(context).formatTimeOfDay(
      tod,
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );
  }

  Future<void> _pickTimeForIndex(
      BuildContext context, int index, int? currentMs) async {
    final base = currentMs != null
        ? DateTime.fromMillisecondsSinceEpoch(currentMs).toLocal()
        : DateTime.now();
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: base.hour, minute: base.minute),
    );
    if (picked == null) return;
    final updated = DateTime(
      base.year,
      base.month,
      base.day,
      picked.hour,
      picked.minute,
    ).toUtc().millisecondsSinceEpoch;
    widget.onTimestampChanged?.call(index, updated);
  }

  Widget _buildTimelineRow(
      BuildContext context, int index, int score, Key key) {
    final theme = Theme.of(context);
    final color = widget.palette.getColorForScore(score);
    final mood = MoodScore.fromValue(score);
    final int? tsMs = index < widget.scoreTimestamps.length &&
            widget.scoreTimestamps[index] > 0
        ? widget.scoreTimestamps[index]
        : null;

    return Container(
      key: key,
      margin: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          // Drag handle with ReorderableDragStartListener
          ReorderableDragStartListener(
            index: index,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              child: Icon(
                Icons.drag_handle_rounded,
                color:
                    theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.5),
                size: 20,
              ),
            ),
          ),
          if (tsMs != null || widget.onTimestampChanged != null)
            InkWell(
              onTap: widget.onTimestampChanged != null
                  ? () => _pickTimeForIndex(context, index, tsMs)
                  : null,
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest
                      .withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.schedule_rounded,
                      size: 12,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 3),
                    Text(
                      tsMs != null
                          ? _formatCheckInTime(context, tsMs)
                          : context.l10n.entryTimeLabel,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          const Spacer(),

          // Decrement button '—'
          IconButton(
            icon: const Icon(Icons.remove_rounded, size: 20),
            color: score > 1
                ? theme.colorScheme.onSurface
                : theme.colorScheme.onSurface.withValues(alpha: 0.25),
            onPressed: score > 1
                ? () {
                    HapticFeedback.selectionClick();
                    widget.onScoreChanged(index, score - 1);
                  }
                : null,
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            tooltip: context.l10n.entryLowerMoodTooltip,
          ),
          const SizedBox(width: 4),

          // Mood avatar with continuous vertical connecting bar
          SizedBox(
            width: 32,
            height: 38,
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Connecting vertical bar passing through the avatar
                Positioned(
                  top: index == 0 ? 10 : 0,
                  bottom: index == widget.scores.length - 1 ? 10 : 0,
                  child: Container(
                    width: 3,
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                // Mood avatar circle
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: color.withValues(alpha: 0.35),
                        blurRadius: 5,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Center(
                    child: MoodIcon(
                      mood: mood,
                      size: 20,
                      color: Colors.black.withValues(alpha: 0.38),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 4),

          // Increment button '+'
          IconButton(
            icon: const Icon(Icons.add_rounded, size: 20),
            color: score < 5
                ? theme.colorScheme.onSurface
                : theme.colorScheme.onSurface.withValues(alpha: 0.25),
            onPressed: score < 5
                ? () {
                    HapticFeedback.selectionClick();
                    widget.onScoreChanged(index, score + 1);
                  }
                : null,
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            tooltip: context.l10n.entryHigherMoodTooltip,
          ),
          const Spacer(),

          // Delete button '✕'
          IconButton(
            icon: const Icon(Icons.close_rounded, size: 18),
            color: widget.scores.length > 1
                ? theme.colorScheme.error.withValues(alpha: 0.8)
                : theme.colorScheme.onSurface.withValues(alpha: 0.2),
            onPressed: widget.scores.length > 1
                ? () {
                    HapticFeedback.lightImpact();
                    widget.onScoreDeleted(index);
                  }
                : null,
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            tooltip: context.l10n.entryRemoveCheckInTooltip,
          ),
        ],
      ),
    );
  }
}
