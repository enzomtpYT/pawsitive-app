import 'package:flutter/material.dart';
import '../../../entry/domain/models/mood_score.dart';
import '../../../entry/domain/models/day_entry.dart';
import '../../../entry/presentation/extensions/mood_palette_ui.dart';

class TagMoodImpactCard extends StatelessWidget {
  final List<DayEntry> entries;
  final MoodPalette palette;

  const TagMoodImpactCard({
    super.key,
    required this.entries,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    // Calculate average score per tag & emotion
    final Map<String, List<int>> tagScores = {};

    for (final e in entries) {
      for (final t in [...e.tags, ...e.emotions]) {
        final clean = t.trim();
        if (clean.isNotEmpty) {
          tagScores.putIfAbsent(clean, () => []).add(e.score);
        }
      }
    }

    // Filter tags with at least 2 occurrences
    final List<MapEntry<String, double>> validTags = [];
    for (final entry in tagScores.entries) {
      if (entry.value.length >= 2) {
        final avg = entry.value.reduce((a, b) => a + b) / entry.value.length;
        validTags.add(MapEntry(entry.key, avg));
      }
    }

    validTags.sort((a, b) => b.value.compareTo(a.value));

    final topBoosters = validTags.take(4).toList();
    final challenging = validTags.reversed.take(4).toList();

    if (validTags.isEmpty) {
      return const SizedBox.shrink();
    }

    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Tag & Mood Correlations',
              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Text(
              'Activities and emotions linked to your highest and lowest moods',
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 14),

            // Top Boosters
            Row(
              children: [
                const Icon(Icons.arrow_upward_rounded, size: 16, color: Colors.green),
                const SizedBox(width: 4),
                Text(
                  'Top Boosters',
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: Colors.green,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: topBoosters.map((item) {
                final count = tagScores[item.key]?.length ?? 0;
                final color = palette.getColorForScore(item.value.round());
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: color.withValues(alpha: 0.4)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        item.key,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '${item.value.toStringAsFixed(1)} ★ (${count}x)',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: color,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),

            // Challenging
            Row(
              children: [
                const Icon(Icons.arrow_downward_rounded, size: 16, color: Colors.deepPurpleAccent),
                const SizedBox(width: 4),
                Text(
                  'Challenging Triggers',
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: Colors.deepPurpleAccent,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: challenging.map((item) {
                final count = tagScores[item.key]?.length ?? 0;
                final color = palette.getColorForScore(item.value.round());
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: color.withValues(alpha: 0.4)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        item.key,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '${item.value.toStringAsFixed(1)} ★ (${count}x)',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: color,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }
}
