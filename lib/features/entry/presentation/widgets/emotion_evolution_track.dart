import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../../../core/localization/l10n_context.dart';
import '../../domain/models/mood_score.dart';
import '../extensions/mood_palette_ui.dart';
import 'mood_icon.dart';

class EmotionEvolutionTrack extends StatelessWidget {
  final List<int> scores;
  final MoodPalette palette;
  final double height;
  final Function(int score)? onInitialScoreSelected;

  const EmotionEvolutionTrack({
    super.key,
    required this.scores,
    required this.palette,
    this.height = 150,
    this.onInitialScoreSelected,
  });

  @override
  Widget build(BuildContext context) {
    if (scores.isEmpty) {
      return _InitialMoodDragTrack(
        palette: palette,
        height: height,
        onScoreSelected: onInitialScoreSelected,
      );
    }

    final l10n = context.l10n;
    final safeScores = scores;
    const horizontalPadding = 32.0;

    return Semantics(
      label: l10n.entryMoodEvolutionSemantics(
        safeScores
            .map(
              (s) => l10n.entryMoodEvolutionItem(
                MoodScore.fromValue(s).localizedLabel(l10n),
                s,
              ),
            )
            .join(', '),
      ),
      child: Container(
        height: height,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: RadialGradient(
            center: const Alignment(0.0, -0.2),
            radius: 1.2,
            colors: [
              palette
                  .getColorForScore(safeScores.first)
                  .withValues(alpha: 0.22),
              palette
                  .getColorForScore(safeScores[safeScores.length ~/ 2])
                  .withValues(alpha: 0.12),
              Colors.transparent,
            ],
            stops: const [0.0, 0.55, 1.0],
          ),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final points =
                _computePoints(width, height, horizontalPadding, safeScores);

            return Stack(
              children: [
                // Spline Curve connecting the scores
                CustomPaint(
                  size: Size(width, height),
                  painter: _SplineTrackPainter(
                    points: points,
                    scores: safeScores,
                    palette: palette,
                    width: width,
                    height: height,
                  ),
                ),

                // Mood Avatars placed precisely along the curve
                for (int i = 0; i < points.length; i++)
                  Positioned(
                    left: points[i].dx - 21,
                    top: points[i].dy - 21,
                    child: Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: palette.getColorForScore(safeScores[i]),
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: palette
                                .getColorForScore(safeScores[i])
                                .withValues(alpha: 0.45),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Center(
                        child: MoodIcon(
                          mood: MoodScore.fromValue(safeScores[i]),
                          size: 26,
                          color: Colors.black.withValues(alpha: 0.38),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  static List<Offset> _computePoints(
    double width,
    double height,
    double padding,
    List<int> scores,
  ) {
    if (scores.isEmpty) return [];
    if (scores.length == 1) {
      final y = _scoreToY(scores.first, height);
      return [Offset(width / 2, y)];
    }

    final usableWidth = width - 2 * padding;
    final step = usableWidth / (scores.length - 1);

    return List.generate(scores.length, (i) {
      final x = padding + i * step;
      final y = _scoreToY(scores[i], height);
      return Offset(x, y);
    });
  }

  static double _scoreToY(int score, double height) {
    const topMargin = 28.0;
    const bottomMargin = 28.0;
    final usableHeight = height - topMargin - bottomMargin;

    // Score 1 (Very Bad) -> bottom (height - bottomMargin)
    // Score 5 (Very Good) -> top (topMargin)
    final clamped = score.clamp(1, 5);
    final ratio = 1.0 - (clamped - 1) / 4.0;
    return topMargin + ratio * usableHeight;
  }
}

class _SplineTrackPainter extends CustomPainter {
  final List<Offset> points;
  final List<int> scores;
  final MoodPalette palette;
  final double width;
  final double height;

  static final Paint _reusablePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 8.0
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  _SplineTrackPainter({
    required this.points,
    required this.scores,
    required this.palette,
    required this.width,
    required this.height,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;

    final path = Path();

    if (points.length == 1) {
      // Single score: straight horizontal line across the screen
      final y = points.first.dy;
      path.moveTo(0, y);
      path.lineTo(size.width, y);

      _reusablePaint.shader = null;
      _reusablePaint.color =
          palette.getColorForScore(scores.first).withValues(alpha: 0.8);

      canvas.drawPath(path, _reusablePaint);
      return;
    }

    // Multiple scores: smooth cubic spline
    path.moveTo(0, points.first.dy);
    path.lineTo(points.first.dx, points.first.dy);

    for (int i = 0; i < points.length - 1; i++) {
      final p1 = points[i];
      final p2 = points[i + 1];
      final midX = p1.dx + (p2.dx - p1.dx) / 2;

      path.cubicTo(midX, p1.dy, midX, p2.dy, p2.dx, p2.dy);
    }

    path.lineTo(size.width, points.last.dy);

    final colors = [
      palette.getColorForScore(scores.first),
      ...scores.map((s) => palette.getColorForScore(s)),
      palette.getColorForScore(scores.last),
    ];
    final stops = [
      0.0,
      ...List.generate(
          points.length, (i) => (points[i].dx / size.width).clamp(0.01, 0.99)),
      1.0,
    ];

    final shader = ui.Gradient.linear(
      Offset.zero,
      Offset(size.width, 0),
      colors,
      stops,
    );

    _reusablePaint.shader = shader;
    canvas.drawPath(path, _reusablePaint);
  }

  @override
  bool shouldRepaint(covariant _SplineTrackPainter oldDelegate) {
    return oldDelegate.scores != scores || oldDelegate.palette != palette;
  }
}

class _InitialMoodDragTrack extends StatefulWidget {
  final MoodPalette palette;
  final double height;
  final ValueChanged<int>? onScoreSelected;

  const _InitialMoodDragTrack({
    required this.palette,
    required this.height,
    this.onScoreSelected,
  });

  @override
  State<_InitialMoodDragTrack> createState() => _InitialMoodDragTrackState();
}

class _InitialMoodDragTrackState extends State<_InitialMoodDragTrack> {
  int? _hoveredScore;

  void _updateScore(double dx, double width) {
    if (width <= 0) return;
    final seg = width / 5.0;
    final score = ((dx / seg).floor() + 1).clamp(1, 5);
    if (_hoveredScore != score) {
      setState(() {
        _hoveredScore = score;
      });
    }
  }

  void _commitScore() {
    final scoreToCommit = _hoveredScore ?? 3;
    widget.onScoreSelected?.call(scoreToCommit);
  }

  void _cancel() {
    setState(() {
      _hoveredScore = null;
    });
  }

  String _getMoodLabel(BuildContext context, int score) {
    return MoodScore.fromValue(score).localizedLabel(context.l10n);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final activeColor = _hoveredScore != null
        ? widget.palette.getColorForScore(_hoveredScore!)
        : theme.colorScheme.primary;

    return Container(
      height: widget.height,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        color: _hoveredScore != null
            ? activeColor.withValues(alpha: 0.12)
            : theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.25),
        border: _hoveredScore != null
            ? Border.all(color: activeColor.withValues(alpha: 0.35), width: 1.5)
            : null,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;

          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (details) =>
                _updateScore(details.localPosition.dx, width),
            onTapUp: (details) => _commitScore(),
            onHorizontalDragStart: (details) =>
                _updateScore(details.localPosition.dx, width),
            onHorizontalDragUpdate: (details) =>
                _updateScore(details.localPosition.dx, width),
            onHorizontalDragEnd: (details) => _commitScore(),
            onHorizontalDragCancel: _cancel,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: MoodScore.values.map((m) {
                    final isHovered = _hoveredScore == m.value;
                    final moodColor = widget.palette.getColorForScore(m.value);

                    return AnimatedScale(
                      scale: isHovered ? 1.35 : 1.0,
                      duration: const Duration(milliseconds: 150),
                      curve: Curves.easeOutBack,
                      child: AnimatedOpacity(
                        opacity: isHovered
                            ? 1.0
                            : (_hoveredScore == null ? 0.35 : 0.18),
                        duration: const Duration(milliseconds: 150),
                        child: Container(
                          decoration: isHovered
                              ? BoxDecoration(
                                  shape: BoxShape.circle,
                                  boxShadow: [
                                    BoxShadow(
                                      color: moodColor.withValues(alpha: 0.6),
                                      blurRadius: 14,
                                      spreadRadius: 2,
                                    ),
                                  ],
                                )
                              : null,
                          child: MoodIcon(
                            mood: m,
                            size: 32,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surface.withValues(alpha: 0.92),
                    borderRadius: BorderRadius.circular(20),
                    border: _hoveredScore != null
                        ? Border.all(
                            color: activeColor.withValues(alpha: 0.5),
                            width: 1.2)
                        : null,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.12),
                        blurRadius: 10,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _hoveredScore != null
                            ? Icons.swipe_rounded
                            : Icons.touch_app_rounded,
                        size: 16,
                        color: activeColor,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        _hoveredScore != null
                            ? context.l10n.entryReleaseToLog(
                                _getMoodLabel(context, _hoveredScore!),
                              )
                            : context.l10n.entryTapOrDragMood,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: activeColor,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
