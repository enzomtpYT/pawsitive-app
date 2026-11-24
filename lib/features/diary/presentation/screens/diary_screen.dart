import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import '../../../entry/domain/models/mood_score.dart';
import '../../../entry/domain/models/day_entry.dart';
import '../../../entry/presentation/extensions/mood_palette_ui.dart';

class DiaryScreen extends StatelessWidget {
  final List<DayEntry> entries;
  final MoodPalette palette;
  final Function(DateTime, DayEntry?) onEntryTap;

  const DiaryScreen({
    super.key,
    required this.entries,
    required this.palette,
    required this.onEntryTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Avoid O(N log N) copy & sort when entries are already ordered descending by date
    bool isDescending = true;
    for (int i = 1; i < entries.length; i++) {
      if (entries[i - 1].date.compareTo(entries[i].date) < 0) {
        isDescending = false;
        break;
      }
    }
    final sortedEntries = isDescending
        ? entries
        : (List<DayEntry>.from(entries)..sort((a, b) => b.date.compareTo(a.date)));

    final markdownStyleSheet = MarkdownStyleSheet.fromTheme(theme).copyWith(
      p: theme.textTheme.bodyMedium?.copyWith(height: 1.4),
      listBullet: theme.textTheme.bodyMedium,
    );
    final thumbCachePx = (64 * MediaQuery.devicePixelRatioOf(context)).round();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Diary & History'),
      ),
      body: sortedEntries.isEmpty
          ? Center(
              child: Text(
                'No diary entries logged yet.',
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              itemCount: sortedEntries.length,
              itemBuilder: (context, idx) {
                final entry = sortedEntries[idx];
                final dateObj = DateTime.tryParse(entry.date) ?? DateTime.now();
                final mood = MoodScore.fromValue(entry.score);
                final color = palette.getColorForScore(entry.score);

                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: InkWell(
                    onTap: () => onEntryTap(dateObj, entry),
                    borderRadius: BorderRadius.circular(16),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              CircleAvatar(
                                backgroundColor: color,
                                radius: 14,
                                child: Text(
                                  '${entry.score}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Text(
                                '${dateObj.day}/${dateObj.month}/${dateObj.year}',
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const Spacer(),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: color.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  mood.label,
                                  style: TextStyle(
                                    color: color,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (entry.notes != null && entry.notes!.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            MarkdownBody(
                              data: entry.notes!,
                              styleSheet: markdownStyleSheet,
                            ),
                          ],
                          if (entry.tags.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              children: entry.tags.map((tag) {
                                return Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: theme.colorScheme.surfaceContainerHighest,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    tag,
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                          ],
                          if (entry.images.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            SizedBox(
                              height: 64,
                              child: ListView.separated(
                                scrollDirection: Axis.horizontal,
                                itemCount: entry.images.length,
                                separatorBuilder: (_, __) => const SizedBox(width: 8),
                                itemBuilder: (ctx, imgIdx) {
                                  return ClipRRect(
                                    borderRadius: BorderRadius.circular(8),
                                    child: Image.file(
                                      File(entry.images[imgIdx]),
                                      width: 64,
                                      height: 64,
                                      cacheWidth: thumbCachePx,
                                      cacheHeight: thumbCachePx,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }
}
