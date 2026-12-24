import 'package:flutter/material.dart';
import '../../../../core/localization/l10n_context.dart';
import '../../../stats/domain/stats_analytics.dart';
import '../../domain/models/day_entry.dart';
import '../../domain/models/mood_score.dart';
import '../extensions/mood_palette_ui.dart';
import 'photo_memories_card.dart';

/// Reusable Material 3 flashback card showing prior-year entries that fall on
/// the same calendar month and day as [referenceDate] (defaulting to today).
class OnThisDayCard extends StatelessWidget {
  final List<DayEntry> entries;
  final MoodPalette palette;
  final ValueChanged<DayEntry> onEntryTap;
  final DateTime? referenceDate;
  final EdgeInsetsGeometry margin;

  const OnThisDayCard({
    super.key,
    required this.entries,
    required this.palette,
    required this.onEntryTap,
    this.referenceDate,
    this.margin = const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
  });

  @override
  Widget build(BuildContext context) {
    final ref = referenceDate ?? DateTime.now();
    final matches = StatsAnalytics.findOnThisDayEntries(
      entries,
      referenceDate: ref,
    );
    if (matches.isEmpty) {
      return const SizedBox.shrink();
    }

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = context.l10n;

    return Card(
      margin: margin,
      elevation: 0,
      color: scheme.secondaryContainer.withValues(alpha: 0.45),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(
          color: scheme.outlineVariant.withValues(alpha: 0.5),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.history_edu_rounded,
                    size: 18,
                    color: scheme.onPrimaryContainer,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.entryOnThisDayTitle,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        l10n.entryMemoriesCount(matches.length),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ...matches.asMap().entries.map((item) {
              final isLast = item.key == matches.length - 1;
              return Padding(
                padding: EdgeInsets.only(bottom: isLast ? 0 : 10),
                child: _buildMemoryTile(context, theme, item.value, ref),
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _buildMemoryTile(
    BuildContext context,
    ThemeData theme,
    DayEntry entry,
    DateTime ref,
  ) {
    final l10n = context.l10n;
    final scheme = theme.colorScheme;
    final parsed = StatsAnalytics.parseIsoDate(entry.date);
    final yearsAgo =
        parsed != null ? (ref.year - parsed.year).clamp(1, 200) : 1;
    final yearsLabel = l10n.entryYearsAgo(yearsAgo);
    final mood = MoodScore.fromValue(entry.score);
    final moodColor = palette.getColorForScore(entry.score);
    final notesText = entry.notes?.trim() ?? '';
    final chips = <({String label, bool isEmotion})>[
      ...entry.emotions
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .map((e) => (label: e, isEmotion: true)),
      ...entry.tags
          .map((t) => t.trim())
          .where((t) => t.isNotEmpty)
          .map((t) => (label: t, isEmotion: false)),
    ];

    return Material(
      color: scheme.surface.withValues(alpha: 0.88),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => onEntryTap(entry),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.primaryContainer,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      yearsLabel,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onPrimaryContainer,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: moodColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '${mood.localizedLabel(l10n)} · ${entry.date}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: scheme.onSurfaceVariant,
                  ),
                ],
              ),
              if (notesText.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  notesText,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurface.withValues(alpha: 0.88),
                    height: 1.35,
                  ),
                ),
              ],
              if (chips.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: chips.take(6).map((c) {
                    return Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: c.isEmotion
                            ? scheme.tertiaryContainer.withValues(alpha: 0.7)
                            : scheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        c.label,
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: c.isEmotion
                              ? scheme.onTertiaryContainer
                              : scheme.onSurfaceVariant,
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
              if (entry.images.isNotEmpty) ...[
                const SizedBox(height: 10),
                SizedBox(
                  height: 68,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: entry.images.length.clamp(0, 4),
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (_, idx) {
                      return ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: SizedBox(
                          width: 68,
                          height: 68,
                          child: PhotoMemoryImage(
                            imgPath: entry.images[idx],
                            fit: BoxFit.cover,
                            cacheWidth: 200,
                            errorWidget: Container(
                              color: scheme.surfaceContainerHighest,
                              alignment: Alignment.center,
                              child: Icon(
                                Icons.photo_outlined,
                                size: 22,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ),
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
  }
}
