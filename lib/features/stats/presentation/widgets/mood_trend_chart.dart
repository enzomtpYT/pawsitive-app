import 'package:flutter/material.dart';
import '../../../entry/domain/models/mood_score.dart';
import '../../../entry/domain/models/day_entry.dart';
import '../../../entry/presentation/extensions/mood_palette_ui.dart';

enum TrendPeriod { days30, days90, thisYear, allTime }

class MoodTrendChart extends StatefulWidget {
  final List<DayEntry> entries;
  final MoodPalette palette;

  const MoodTrendChart({
    super.key,
    required this.entries,
    required this.palette,
  });

  @override
  State<MoodTrendChart> createState() => _MoodTrendChartState();
}

class _MoodTrendChartState extends State<MoodTrendChart> {
  TrendPeriod _selectedPeriod = TrendPeriod.days30;

  List<DayEntry> _filterEntries() {
    final now = DateTime.now();
    DateTime cutoff;

    switch (_selectedPeriod) {
      case TrendPeriod.days30:
        cutoff = now.subtract(const Duration(days: 30));
        break;
      case TrendPeriod.days90:
        cutoff = now.subtract(const Duration(days: 90));
        break;
      case TrendPeriod.thisYear:
        cutoff = DateTime(now.year, 1, 1);
        break;
      case TrendPeriod.allTime:
        cutoff = DateTime(2000, 1, 1);
        break;
    }

    final filtered = widget.entries.where((e) {
      try {
        final parts = e.date.split('-').map(int.parse).toList();
        final dt = DateTime(parts[0], parts[1], parts[2]);
        return dt.isAfter(cutoff) || dt.isAtSameMomentAs(cutoff);
      } catch (_) {
        return false;
      }
    }).toList();

    filtered.sort((a, b) => a.date.compareTo(b.date));
    return filtered;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final filtered = _filterEntries();

    double avgScore = 0.0;
    if (filtered.isNotEmpty) {
      avgScore = filtered.map((e) => e.score).reduce((a, b) => a + b) / filtered.length;
    }

    final trendColor = avgScore > 0
        ? widget.palette.getColorForScore(avgScore.round())
        : theme.colorScheme.primary;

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
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Mood Trajectory',
                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    Text(
                      '${filtered.length} entries · Avg ${avgScore.toStringAsFixed(1)}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: trendColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: trendColor.withValues(alpha: 0.4)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.trending_up_rounded, size: 16, color: trendColor),
                      const SizedBox(width: 4),
                      Text(
                        avgScore.toStringAsFixed(1),
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: trendColor,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Time Period Segmented Filter
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _buildPeriodChip(TrendPeriod.days30, '30 Days'),
                  const SizedBox(width: 6),
                  _buildPeriodChip(TrendPeriod.days90, '90 Days'),
                  const SizedBox(width: 6),
                  _buildPeriodChip(TrendPeriod.thisYear, 'This Year'),
                  const SizedBox(width: 6),
                  _buildPeriodChip(TrendPeriod.allTime, 'All Time'),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Spline Chart
            SizedBox(
              height: 150,
              width: double.infinity,
              child: filtered.length < 2
                  ? Center(
                      child: Text(
                        'Not enough data in this period',
                        style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
                      ),
                    )
                  : CustomPaint(
                      painter: _SplineChartPainter(
                        entries: filtered,
                        lineColor: trendColor,
                        surfaceColor: theme.colorScheme.surfaceContainerHighest,
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPeriodChip(TrendPeriod period, String label) {
    final isSelected = _selectedPeriod == period;
    final theme = Theme.of(context);

    return FilterChip(
      label: Text(label, style: const TextStyle(fontSize: 12)),
      selected: isSelected,
      onSelected: (_) => setState(() => _selectedPeriod = period),
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 0),
      selectedColor: theme.colorScheme.primaryContainer,
      labelStyle: TextStyle(
        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
        color: isSelected
            ? theme.colorScheme.onPrimaryContainer
            : theme.colorScheme.onSurfaceVariant,
      ),
    );
  }
}

class _SplineChartPainter extends CustomPainter {
  final List<DayEntry> entries;
  final Color lineColor;
  final Color surfaceColor;

  static final Paint _gridPaint = Paint()..strokeWidth = 1.0;
  static final Paint _fillPaint = Paint()..style = PaintingStyle.fill;
  static final Paint _linePaint = Paint()
    ..strokeWidth = 2.8
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  static final Paint _dotPaint = Paint();
  static final Paint _dotInner = Paint()..color = Colors.white;
  static final TextPainter _textPainter = TextPainter(textDirection: TextDirection.ltr);

  _SplineChartPainter({
    required this.entries,
    required this.lineColor,
    required this.surfaceColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const leftMargin = 24.0;
    const topMargin = 10.0;
    const bottomMargin = 14.0;
    final chartWidth = size.width - leftMargin;
    final chartHeight = size.height - topMargin - bottomMargin;

    _gridPaint.color = surfaceColor.withValues(alpha: 0.5);

    // Draw 5 baseline grid lines (Scores 1 to 5)
    for (int score = 1; score <= 5; score++) {
      final y = topMargin + chartHeight - ((score - 1) / 4.0) * chartHeight;
      canvas.drawLine(
        Offset(leftMargin, y),
        Offset(size.width, y),
        _gridPaint,
      );

      _textPainter.text = TextSpan(
        text: '$score',
        style: TextStyle(fontSize: 9, color: surfaceColor.withValues(alpha: 0.8)),
      );
      _textPainter.layout();
      _textPainter.paint(canvas, Offset(6, y - 5));
    }

    if (entries.isEmpty) return;

    // Build data points
    final points = <Offset>[];
    for (int i = 0; i < entries.length; i++) {
      final x = leftMargin + (i / (entries.length - 1)) * chartWidth;
      final y = topMargin + chartHeight - ((entries[i].score - 1) / 4.0) * chartHeight;
      points.add(Offset(x, y));
    }

    // Build smooth Bezier path
    final path = Path();
    path.moveTo(points.first.dx, points.first.dy);

    for (int i = 0; i < points.length - 1; i++) {
      final p0 = points[i];
      final p1 = points[i + 1];
      final controlX = (p0.dx + p1.dx) / 2;
      path.cubicTo(controlX, p0.dy, controlX, p1.dy, p1.dx, p1.dy);
    }

    // Gradient area below path
    final fillPath = Path.from(path);
    fillPath.lineTo(points.last.dx, topMargin + chartHeight);
    fillPath.lineTo(points.first.dx, topMargin + chartHeight);
    fillPath.close();

    _fillPaint.shader = LinearGradient(
      colors: [
        lineColor.withValues(alpha: 0.35),
        lineColor.withValues(alpha: 0.0),
      ],
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
    ).createShader(Rect.fromLTWH(leftMargin, topMargin, chartWidth, chartHeight));

    canvas.drawPath(fillPath, _fillPaint);

    // Stroke line
    _linePaint.color = lineColor;
    canvas.drawPath(path, _linePaint);

    // Highlight start and end dots
    _dotPaint.color = lineColor;

    for (final pt in [points.first, points.last]) {
      canvas.drawCircle(pt, 4.5, _dotPaint);
      canvas.drawCircle(pt, 2.0, _dotInner);
    }
  }

  @override
  bool shouldRepaint(covariant _SplineChartPainter oldDelegate) => true;
}
