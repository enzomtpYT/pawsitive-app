import 'package:flutter/material.dart';
import '../../../entry/domain/models/mood_score.dart';
import '../../../entry/domain/models/day_entry.dart';
import '../../../entry/presentation/extensions/mood_palette_ui.dart';
import '../widgets/mood_trend_chart.dart';
import '../widgets/streaks_card.dart';
import '../widgets/tag_mood_impact_card.dart';
import '../widgets/weekday_analysis_chart.dart';

class StatsScreen extends StatelessWidget {
  final List<DayEntry> entries;
  final MoodPalette palette;

  const StatsScreen({
    super.key,
    required this.entries,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    // Distribution calculation
    final Map<int, int> scoreCounts = {1: 0, 2: 0, 3: 0, 4: 0, 5: 0};
    final Map<String, int> tagCounts = {};
    double totalScore = 0;

    for (var entry in entries) {
      scoreCounts[entry.score] = (scoreCounts[entry.score] ?? 0) + 1;
      totalScore += entry.score;
      for (var tag in [...entry.tags, ...entry.emotions]) {
        final clean = tag.trim();
        if (clean.isNotEmpty) {
          tagCounts[clean] = (tagCounts[clean] ?? 0) + 1;
        }
      }
    }

    final double avgMood = entries.isEmpty ? 0 : totalScore / entries.length;
    final sortedTags = tagCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Statistics & Insights'),
      ),
      body: entries.isEmpty
          ? Center(
              child: Text(
                'Log some days to view your mood trends!',
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              children: [
                // Top Summary Card
                Card(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _buildStatMetric(
                          context,
                          'Total Days',
                          '${entries.length}',
                          Icons.grid_view_rounded,
                        ),
                        Container(
                          width: 1,
                          height: 40,
                          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
                        ),
                        _buildStatMetric(
                          context,
                          'Average Mood',
                          avgMood.toStringAsFixed(1),
                          Icons.insights_rounded,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // Streaks & Consistency
                StreaksCard(entries: entries),
                const SizedBox(height: 12),

                // Mood Trajectory (Spline Chart)
                MoodTrendChart(entries: entries, palette: palette),
                const SizedBox(height: 12),

                // Day of Week Analysis
                WeekdayAnalysisChart(entries: entries, palette: palette),
                const SizedBox(height: 12),

                // Tag & Mood Impact
                TagMoodImpactCard(entries: entries, palette: palette),
                const SizedBox(height: 12),

                // Mood Distribution
                Card(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Mood Distribution',
                          style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 12),
                        ...MoodScore.values.reversed.map((mood) {
                          final count = scoreCounts[mood.value] ?? 0;
                          final percentage = entries.isEmpty ? 0.0 : count / entries.length;
                          final color = palette.getColorForScore(mood.value);

                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 60,
                                  child: Text(
                                    mood.label,
                                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(6),
                                    child: LinearProgressIndicator(
                                      value: percentage,
                                      backgroundColor: theme.colorScheme.surfaceContainerHighest,
                                      color: color,
                                      minHeight: 12,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                SizedBox(
                                  width: 50,
                                  child: Text(
                                    '$count d (${(percentage * 100).toInt()}%)',
                                    textAlign: TextAlign.end,
                                    style: TextStyle(
                                      color: theme.colorScheme.onSurfaceVariant,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // Frequent Tags Card
                Card(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Frequent Tags & Emotions',
                          style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 12),
                        sortedTags.isEmpty
                            ? Text(
                                'No tags logged yet.',
                                style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
                              )
                            : Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: sortedTags.take(24).map((e) {
                                  return Chip(
                                    label: Text(
                                      '${e.key} (${e.value})',
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                    backgroundColor: theme.colorScheme.secondaryContainer,
                                    visualDensity: VisualDensity.compact,
                                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 0),
                                    labelPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: -3),
                                  );
                                }).toList(),
                              ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 32),
              ],
            ),
    );
  }

  Widget _buildStatMetric(BuildContext context, String title, String value, IconData icon) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Icon(icon, color: theme.colorScheme.primary, size: 28),
        const SizedBox(height: 4),
        Text(
          value,
          style: theme.textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.bold,
            color: theme.colorScheme.primary,
          ),
        ),
        Text(
          title,
          style: theme.textTheme.labelMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
