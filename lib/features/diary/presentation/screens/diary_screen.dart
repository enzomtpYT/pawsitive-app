import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:intl/intl.dart';
import '../../../../core/localization/l10n_context.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../entry/domain/models/mood_score.dart';
import '../../../entry/domain/models/day_entry.dart';
import '../../../entry/presentation/extensions/mood_palette_ui.dart';
import '../../../entry/presentation/widgets/day_cell_widget.dart';
import '../../../entry/presentation/widgets/on_this_day_card.dart';
import '../../../entry/presentation/widgets/photo_memories_card.dart';
import '../../../stats/domain/stats_analytics.dart';

class DiaryScreen extends StatefulWidget {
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
  State<DiaryScreen> createState() => _DiaryScreenState();
}

class _DiaryScreenState extends State<DiaryScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  int? _selectedScoreFilter;
  String? _selectedTagFilter;
  String? _selectedEmotionFilter;
  bool _showFilters = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  bool get _hasActiveFilters =>
      _searchQuery.trim().isNotEmpty ||
      _selectedScoreFilter != null ||
      _selectedTagFilter != null ||
      _selectedEmotionFilter != null;

  void _clearFilters() {
    _searchController.clear();
    setState(() {
      _searchQuery = '';
      _selectedScoreFilter = null;
      _selectedTagFilter = null;
      _selectedEmotionFilter = null;
    });
  }

  List<DayEntry> _getSortedEntries() {
    final entries = widget.entries;
    bool isDescending = true;
    for (int i = 1; i < entries.length; i++) {
      if (entries[i - 1].date.compareTo(entries[i].date) < 0) {
        isDescending = false;
        break;
      }
    }
    return isDescending
        ? entries
        : (List<DayEntry>.from(entries)
          ..sort((a, b) => b.date.compareTo(a.date)));
  }

  List<DayEntry> _applyFilters(List<DayEntry> sorted, String localeTag) {
    final q = _searchQuery.trim().toLowerCase();
    return sorted.where((entry) {
      if (_selectedScoreFilter != null &&
          entry.score != _selectedScoreFilter &&
          !entry.scores.contains(_selectedScoreFilter)) {
        return false;
      }
      if (_selectedTagFilter != null &&
          !entry.tags.any(
              (t) => t.toLowerCase() == _selectedTagFilter!.toLowerCase())) {
        return false;
      }
      if (_selectedEmotionFilter != null &&
          !entry.emotions.any((e) =>
              e.toLowerCase() == _selectedEmotionFilter!.toLowerCase())) {
        return false;
      }
      if (q.isNotEmpty) {
        final dateObj = DateTime.tryParse(entry.date);
        final formattedDate = dateObj != null
            ? DateFormat.yMMMEd(localeTag).format(dateObj).toLowerCase()
            : '';
        final inNotes = (entry.notes ?? '').toLowerCase().contains(q);
        final inDate =
            entry.date.toLowerCase().contains(q) || formattedDate.contains(q);
        final inTags = entry.tags.any((t) => t.toLowerCase().contains(q));
        final inEmotions =
            entry.emotions.any((e) => e.toLowerCase().contains(q));
        final inHabits =
            entry.habits.keys.any((h) => h.toLowerCase().contains(q));
        if (!inNotes && !inDate && !inTags && !inEmotions && !inHabits) {
          return false;
        }
      }
      return true;
    }).toList();
  }

  String _formatHabitValue(double value) {
    if (value == value.roundToDouble()) {
      return value.toInt().toString();
    }
    return value.toStringAsFixed(1);
  }

  String _localizedMoodLabel(AppLocalizations l10n, MoodScore mood) =>
      switch (mood) {
        MoodScore.veryBad => l10n.setBMoodVeryBad,
        MoodScore.bad => l10n.setBMoodBad,
        MoodScore.neutral => l10n.setBMoodNeutral,
        MoodScore.good => l10n.setBMoodGood,
        MoodScore.veryGood => l10n.setBMoodVeryGood,
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final localeTag = Localizations.localeOf(context).toLanguageTag();
    final sortedEntries = _getSortedEntries();
    final filteredEntries = _applyFilters(sortedEntries, localeTag);

    // Collect distinct tags and emotions for quick filter chips
    final allTags = <String>{};
    final allEmotions = <String>{};
    for (final e in sortedEntries) {
      allTags.addAll(e.tags);
      allEmotions.addAll(e.emotions);
    }
    final sortedTags = allTags.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    final sortedEmotions = allEmotions.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));

    final markdownStyleSheet = MarkdownStyleSheet.fromTheme(theme).copyWith(
      p: theme.textTheme.bodyMedium?.copyWith(height: 1.4),
      listBullet: theme.textTheme.bodyMedium,
    );
    final thumbCachePx = (64 * MediaQuery.devicePixelRatioOf(context)).round();

    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.setBDiaryTitle),
        actions: [
          IconButton(
            icon: Icon(
              _showFilters || _hasActiveFilters
                  ? Icons.filter_list_off_rounded
                  : Icons.filter_list_rounded,
            ),
            tooltip: _showFilters
                ? context.l10n.setBHideFilters
                : context.l10n.setBFilterEntries,
            onPressed: () => setState(() => _showFilters = !_showFilters),
          ),
        ],
      ),
      body: Column(
        children: [
          // Search Bar
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
            child: TextField(
              controller: _searchController,
              onChanged: (val) => setState(() => _searchQuery = val),
              decoration: InputDecoration(
                hintText: context.l10n.setBSearchDiaryHint,
                prefixIcon: const Icon(Icons.search_rounded, size: 20),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear_rounded, size: 18),
                        tooltip: context.l10n.setBClearSearch,
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _searchQuery = '');
                        },
                      )
                    : null,
                isDense: true,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
                filled: true,
                fillColor:
                    scheme.surfaceContainerHighest.withValues(alpha: 0.45),
              ),
            ),
          ),

          // Mood Score Quick Filter Row
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                for (final mood in MoodScore.values) ...[
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: FilterChip(
                      selected: _selectedScoreFilter == mood.value,
                      label: Text(
                        '${mood.value} · ${_localizedMoodLabel(context.l10n, mood)}',
                        style: const TextStyle(fontSize: 12),
                      ),
                      visualDensity: VisualDensity.compact,
                      selectedColor: widget.palette
                          .getColorForScore(mood.value)
                          .withValues(alpha: 0.25),
                      onSelected: (selected) {
                        setState(() {
                          _selectedScoreFilter = selected ? mood.value : null;
                        });
                      },
                    ),
                  ),
                ],
                if (_hasActiveFilters)
                  ActionChip(
                    avatar: const Icon(Icons.close_rounded, size: 15),
                    label: Text(context.l10n.setBClear,
                        style: const TextStyle(fontSize: 12)),
                    visualDensity: VisualDensity.compact,
                    onPressed: _clearFilters,
                  ),
              ],
            ),
          ),

          // Expandable Tag & Emotion Filter Bar
          if (_showFilters &&
              (sortedEmotions.isNotEmpty || sortedTags.isNotEmpty))
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (sortedEmotions.isNotEmpty) ...[
                    Text(
                      context.l10n.defaultCategoryEmotions,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    SizedBox(
                      height: 36,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: sortedEmotions.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 6),
                        itemBuilder: (_, idx) {
                          final em = sortedEmotions[idx];
                          return FilterChip(
                            selected: _selectedEmotionFilter == em,
                            label: Text(em,
                                style: const TextStyle(fontSize: 11.5)),
                            visualDensity: VisualDensity.compact,
                            onSelected: (sel) => setState(
                                () => _selectedEmotionFilter = sel ? em : null),
                          );
                        },
                      ),
                    ),
                  ],
                  if (sortedTags.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      context.l10n.setBTags,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    SizedBox(
                      height: 36,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: sortedTags.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 6),
                        itemBuilder: (_, idx) {
                          final tag = sortedTags[idx];
                          return FilterChip(
                            selected: _selectedTagFilter == tag,
                            label: Text(tag,
                                style: const TextStyle(fontSize: 11.5)),
                            visualDensity: VisualDensity.compact,
                            onSelected: (sel) => setState(
                                () => _selectedTagFilter = sel ? tag : null),
                          );
                        },
                      ),
                    ),
                  ],
                ],
              ),
            ),

          if (_hasActiveFilters)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 2),
              child: Row(
                children: [
                  Text(
                    context.l10n.setBShowingEntries(
                      filteredEntries.length,
                      sortedEntries.length,
                    ),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),

          // Entries List (with On This Day as the first scrollable item, never pinned)
          Expanded(
            child: filteredEntries.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _hasActiveFilters
                                ? Icons.search_off_rounded
                                : Icons.auto_stories_outlined,
                            size: 42,
                            color: scheme.outline,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            _hasActiveFilters
                                ? context.l10n.setBNoDiaryMatchFilters
                                : context.l10n.setBNoDiaryEntries,
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodyLarge?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          if (_hasActiveFilters) ...[
                            const SizedBox(height: 12),
                            OutlinedButton.icon(
                              onPressed: _clearFilters,
                              icon:
                                  const Icon(Icons.clear_all_rounded, size: 18),
                              label: Text(context.l10n.setBClearFilters),
                            ),
                          ],
                        ],
                      ),
                    ),
                  )
                : Builder(
                    builder: (context) {
                      final showOnThisDay = !_hasActiveFilters &&
                          StatsAnalytics.findOnThisDayEntries(widget.entries)
                              .isNotEmpty;
                      final headerOffset = showOnThisDay ? 1 : 0;
                      return ListView.builder(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 8),
                        itemCount: filteredEntries.length + headerOffset,
                        itemBuilder: (context, idx) {
                          if (showOnThisDay && idx == 0) {
                            return OnThisDayCard(
                              entries: widget.entries,
                              palette: widget.palette,
                              margin: const EdgeInsets.only(bottom: 12),
                              onEntryTap: (entry) {
                                final parts = entry.date.split('-');
                                if (parts.length == 3) {
                                  final dt = DateTime(
                                    int.parse(parts[0]),
                                    int.parse(parts[1]),
                                    int.parse(parts[2]),
                                  );
                                  widget.onEntryTap(dt, entry);
                                }
                              },
                            );
                          }
                          final entry = filteredEntries[idx - headerOffset];
                          final dateObj =
                              DateTime.tryParse(entry.date) ?? DateTime.now();
                          final mood = MoodScore.fromValue(entry.score);
                          final scores = entry.scores.isNotEmpty
                              ? entry.scores
                              : <int>[entry.score];
                          final color =
                              widget.palette.getColorForScore(entry.score);
                          final gradientColors = scores
                              .map((s) => widget.palette.getColorForScore(s))
                              .toList();
                          final primaryBgColor = gradientColors.length > 1
                              ? gradientColors[gradientColors.length ~/ 2]
                              : color;
                          final onMoodColor =
                              DayCellWidget.contrastTextColorFor(
                                  primaryBgColor);
                          final activeHabits = entry.habits.entries
                              .where((h) => h.value > 0)
                              .toList();

                          return Card(
                            margin: const EdgeInsets.only(bottom: 12),
                            child: InkWell(
                              onTap: () => widget.onEntryTap(dateObj, entry),
                              borderRadius: BorderRadius.circular(16),
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Container(
                                          width: 28,
                                          height: 28,
                                          alignment: Alignment.center,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: gradientColors.length == 1
                                                ? color
                                                : null,
                                            gradient: gradientColors.length > 1
                                                ? LinearGradient(
                                                    colors: gradientColors,
                                                    begin: Alignment.topLeft,
                                                    end: Alignment.bottomRight,
                                                  )
                                                : null,
                                          ),
                                          child: Text(
                                            '${entry.score}',
                                            style: TextStyle(
                                              color: onMoodColor,
                                              fontSize: 12,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Text(
                                            DateFormat.yMMMEd(localeTag)
                                                .format(dateObj),
                                            style: theme.textTheme.titleMedium
                                                ?.copyWith(
                                              fontWeight: FontWeight.bold,
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 8, vertical: 2),
                                          decoration: BoxDecoration(
                                            color:
                                                color.withValues(alpha: 0.15),
                                            borderRadius:
                                                BorderRadius.circular(8),
                                          ),
                                          child: Text(
                                            _localizedMoodLabel(
                                                context.l10n, mood),
                                            style: TextStyle(
                                              color: color,
                                              fontWeight: FontWeight.bold,
                                              fontSize: 12,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (entry.notes != null &&
                                        entry.notes!.isNotEmpty) ...[
                                      const SizedBox(height: 10),
                                      MarkdownBody(
                                        data: entry.notes!,
                                        styleSheet: markdownStyleSheet,
                                      ),
                                    ],
                                    if (entry.emotions.isNotEmpty) ...[
                                      const SizedBox(height: 10),
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 4,
                                        children: entry.emotions.map((emotion) {
                                          return Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 3,
                                            ),
                                            decoration: BoxDecoration(
                                              color: scheme.tertiaryContainer
                                                  .withValues(alpha: 0.7),
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                            ),
                                            child: Text(
                                              emotion,
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w600,
                                                color:
                                                    scheme.onTertiaryContainer,
                                              ),
                                            ),
                                          );
                                        }).toList(),
                                      ),
                                    ],
                                    if (entry.tags.isNotEmpty) ...[
                                      const SizedBox(height: 8),
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 4,
                                        children: entry.tags.map((tag) {
                                          return Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 3,
                                            ),
                                            decoration: BoxDecoration(
                                              color: scheme
                                                  .surfaceContainerHighest,
                                              borderRadius:
                                                  BorderRadius.circular(6),
                                            ),
                                            child: Text(
                                              tag,
                                              style: TextStyle(
                                                fontSize: 11,
                                                color: scheme.onSurfaceVariant,
                                              ),
                                            ),
                                          );
                                        }).toList(),
                                      ),
                                    ],
                                    if (activeHabits.isNotEmpty) ...[
                                      const SizedBox(height: 8),
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 4,
                                        children: activeHabits.map((h) {
                                          return Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 3,
                                            ),
                                            decoration: BoxDecoration(
                                              color: scheme.primaryContainer
                                                  .withValues(alpha: 0.55),
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                            ),
                                            child: Text(
                                              '${h.key}: ${_formatHabitValue(h.value)}',
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w600,
                                                color:
                                                    scheme.onPrimaryContainer,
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
                                          separatorBuilder: (_, __) =>
                                              const SizedBox(width: 8),
                                          itemBuilder: (ctx, imgIdx) {
                                            return ClipRRect(
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                              child: SizedBox(
                                                width: 64,
                                                height: 64,
                                                child: PhotoMemoryImage(
                                                  imgPath: entry.images[imgIdx],
                                                  fit: BoxFit.cover,
                                                  cacheWidth: thumbCachePx,
                                                  errorWidget: Container(
                                                    color: scheme
                                                        .surfaceContainerHighest,
                                                    child: Icon(
                                                      Icons
                                                          .broken_image_outlined,
                                                      size: 20,
                                                      color: scheme
                                                          .onSurfaceVariant,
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
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
