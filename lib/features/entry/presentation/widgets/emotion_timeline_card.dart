import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../domain/models/mood_score.dart';
import '../extensions/mood_palette_ui.dart';
import 'mood_icon.dart';

class EmotionTimelineCard extends StatefulWidget {
  final List<int> scores;
  final MoodPalette palette;
  final Function(int index, int newScore) onScoreChanged;
  final Function(int index) onScoreDeleted;
  final Function(int score) onAddScore;
  final Function(int oldIndex, int newIndex)? onReorder;

  const EmotionTimelineCard({
    super.key,
    required this.scores,
    required this.palette,
    required this.onScoreChanged,
    required this.onScoreDeleted,
    required this.onAddScore,
    this.onReorder,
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
          List.generate(widget.scores.length - _keys.length, (_) => UniqueKey()),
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

  Widget _buildTimelineRow(BuildContext context, int index, int score, Key key) {
    final theme = Theme.of(context);
    final color = widget.palette.getColorForScore(score);
    final mood = MoodScore.fromValue(score);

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
                color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.5),
                size: 20,
              ),
            ),
          ),
          const Spacer(),

          // Decrement button '—'
          IconButton(
            icon: const Icon(Icons.remove_rounded, size: 20),
            color: score > 1 ? theme.colorScheme.onSurface : theme.colorScheme.onSurface.withValues(alpha: 0.25),
            onPressed: score > 1
                ? () {
                    HapticFeedback.selectionClick();
                    widget.onScoreChanged(index, score - 1);
                  }
                : null,
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            tooltip: 'Lower mood',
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
            color: score < 5 ? theme.colorScheme.onSurface : theme.colorScheme.onSurface.withValues(alpha: 0.25),
            onPressed: score < 5
                ? () {
                    HapticFeedback.selectionClick();
                    widget.onScoreChanged(index, score + 1);
                  }
                : null,
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            tooltip: 'Higher mood',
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
            tooltip: 'Remove check-in',
          ),
        ],
      ),
    );
  }
}
