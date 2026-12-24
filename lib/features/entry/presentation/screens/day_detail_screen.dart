import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:intl/intl.dart';
import '../../../../core/health/health_connect_service.dart';
import '../../../../core/media/audio_memo_service.dart';
import '../../domain/habit_goal_helper.dart';
import '../../../../core/localization/category_display_helper.dart';
import '../../../../core/localization/l10n_context.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/models/mood_score.dart';
import '../../domain/models/day_entry.dart';
import '../../domain/models/category_item.dart';
import '../../data/repositories/tag_repository.dart';
import '../../data/repositories/entry_repository.dart';
import '../extensions/mood_palette_ui.dart';
import '../widgets/tag_picker_bottom_sheet.dart';
import '../widgets/emotion_evolution_track.dart';
import '../widgets/emotion_timeline_card.dart';
import '../widgets/markdown_toolbar.dart';
import '../widgets/photo_memories_card.dart';
import '../widgets/voice_memos_card.dart';

class DayDetailScreen extends StatefulWidget {
  final DateTime date;
  final DayEntry? initialEntry;
  final MoodPalette palette;
  final Function(DayEntry) onSave;
  final Function(String date)? onDeleteDate;
  final bool startInEditMode;

  const DayDetailScreen({
    super.key,
    required this.date,
    this.initialEntry,
    required this.palette,
    required this.onSave,
    this.onDeleteDate,
    this.startInEditMode = false,
  });

  @override
  State<DayDetailScreen> createState() => _DayDetailScreenState();
}

class _DayDetailScreenState extends State<DayDetailScreen> {
  final TagRepository _tagRepo = TagRepository();
  final EntryRepository _entryRepo = EntryRepository();
  late DateTime _currentDate;
  DayEntry? _currentEntry;
  late List<int> _scores;
  List<int> _scoreTimestamps = [];
  late TextEditingController _notesController;
  final Set<String> _selectedEmotions = {};
  final Set<String> _selectedActivities = {};
  final Map<String, Set<String>> _categoryKnownTags = {};
  final Map<String, Set<String>> _selectedTagsByCategory = {};
  final Set<String> _unassignedTags = {};
  final Map<String, double> _habitValues = {};
  Map<String, double> _healthMetrics = {};
  List<String> _images = [];
  List<AudioAttachment> _audioNotes = [];
  List<DayEntry> _allEntriesForGoals = [];
  List<CategoryItem> _categories = [];
  bool _isLoading = true;
  bool _isEditing = false;
  bool _isNotesPreview = false;
  bool _isDictating = false;
  String _dictationBaseText = '';
  bool _isDeleting = false;
  bool _isSaving = false;
  int _slideDirection = 1;
  double _dragDeltaX = 0;

  bool _isEmotionCategory(CategoryItem cat) =>
      cat.id == 'cat_emotions' || cat.name.toLowerCase() == 'emotions';

  void _partitionEntryTags() {
    _selectedTagsByCategory.clear();
    _unassignedTags.clear();

    final nonEmotionTagCats = _categories
        .where((c) => c.type == CategoryType.tags && !_isEmotionCategory(c))
        .toList();
    for (final cat in _categories) {
      if (cat.type == CategoryType.tags) {
        _selectedTagsByCategory[cat.id] = _isEmotionCategory(cat)
            ? Set<String>.from(_selectedEmotions)
            : <String>{};
      }
    }

    if (nonEmotionTagCats.isEmpty) {
      _unassignedTags.addAll(_selectedActivities);
      return;
    }

    final primaryActivitiesCat = nonEmotionTagCats.firstWhere(
      (c) => c.id == 'cat_activities' || c.name.toLowerCase() == 'activities',
      orElse: () => nonEmotionTagCats.first,
    );

    for (final tag in _selectedActivities) {
      final lower = tag.trim().toLowerCase();
      bool matchedAny = false;
      for (final cat in nonEmotionTagCats) {
        final known = _categoryKnownTags[cat.id];
        if (known != null && known.contains(lower)) {
          _selectedTagsByCategory[cat.id]!.add(tag);
          matchedAny = true;
        }
      }
      if (!matchedAny) {
        _selectedTagsByCategory[primaryActivitiesCat.id]!.add(tag);
      }
    }
  }

  void _rebuildSelectedActivitiesUnion() {
    _selectedActivities.clear();
    for (final cat in _categories) {
      if (cat.type == CategoryType.tags && !_isEmotionCategory(cat)) {
        final bucket = _selectedTagsByCategory[cat.id];
        if (bucket != null) {
          _selectedActivities.addAll(bucket);
        }
      }
    }
    _selectedActivities.addAll(_unassignedTags);
  }

  void _updateCategoryTagSelection(CategoryItem cat, Set<String> updated) {
    if (_isEmotionCategory(cat)) {
      _selectedEmotions
        ..clear()
        ..addAll(updated);
      _selectedTagsByCategory[cat.id] = Set<String>.from(updated);
    } else {
      _selectedTagsByCategory[cat.id] = Set<String>.from(updated);
      final known = _categoryKnownTags.putIfAbsent(cat.id, () => <String>{});
      for (final tag in updated) {
        known.add(tag.trim().toLowerCase());
      }
      _rebuildSelectedActivitiesUnion();
    }
  }

  void _removeTagFromCategory(CategoryItem cat, String tag) {
    if (_isEmotionCategory(cat)) {
      _selectedEmotions.remove(tag);
      _selectedTagsByCategory[cat.id]?.remove(tag);
    } else {
      _selectedTagsByCategory[cat.id]?.remove(tag);
      _rebuildSelectedActivitiesUnion();
    }
  }

  @override
  void initState() {
    super.initState();
    _currentDate = widget.date;
    _notesController = TextEditingController();
    _loadDayData(widget.initialEntry, forceEdit: widget.startInEditMode);
    _loadCategories();
  }

  void _loadDayData(DayEntry? entry, {bool forceEdit = false}) {
    _currentEntry = entry;
    _scores = entry?.scores.isNotEmpty == true
        ? List.from(entry!.scores)
        : (entry != null ? [entry.score] : []);
    _scoreTimestamps =
        entry != null ? List<int>.from(entry.scoreTimestamps) : [];
    _notesController.text = entry?.notes ?? '';
    _selectedEmotions.clear();
    _selectedActivities.clear();
    _habitValues.clear();
    _healthMetrics =
        entry != null ? Map<String, double>.from(entry.healthMetrics) : {};
    _images = [];
    _audioNotes =
        entry != null ? List<AudioAttachment>.from(entry.audioNotes) : [];

    if (entry != null) {
      // Filled days open in compact Preview Mode unless explicitly launched for editing (e.g., from a reminder)
      _isEditing = forceEdit;
      _isNotesPreview = !forceEdit;
      _selectedEmotions.addAll(entry.emotions);
      _selectedActivities.addAll(entry.tags);
      _habitValues.addAll(entry.habits);
      _images = List.from(entry.images);
    } else {
      // Empty days open directly in Edit Mode for quick logging
      _isEditing = true;
      _isNotesPreview = false;
    }
    if (_categories.isNotEmpty) {
      _partitionEntryTags();
    }
    _hydrateCachedHealthMetrics();
  }

  Future<void> _hydrateCachedHealthMetrics() async {
    final dateStr = HabitGoalHelper.formatIsoDate(_currentDate);
    final cached =
        await HealthConnectService.instance.getCachedMetricsForDate(dateStr);
    if (!mounted || cached.isEmpty) return;
    final merged = <String, double>{...cached, ..._healthMetrics};
    if (merged.length != _healthMetrics.length) {
      setState(() => _healthMetrics = merged);
    }
  }

  Future<void> _loadCategories() async {
    try {
      final cats = await _tagRepo.getAllCategories();
      final knownTagsMap = <String, Set<String>>{};
      for (final cat in cats) {
        if (cat.type == CategoryType.tags) {
          final catTags = await _tagRepo.getTagsForCategory(cat.id);
          knownTagsMap[cat.id] =
              catTags.map((t) => t.name.trim().toLowerCase()).toSet();
        }
      }
      if (mounted) {
        setState(() {
          _categories = cats;
          _categoryKnownTags
            ..clear()
            ..addAll(knownTagsMap);
          _partitionEntryTags();
          _isLoading = false;
        });
      }
      if (cats.any((c) => c.hasGoal && c.goalPeriod == 'weekly')) {
        _loadWeeklyEntriesForGoals();
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _loadWeeklyEntriesForGoals() async {
    try {
      final entries = await _entryRepo.getAllEntries();
      if (mounted) {
        setState(() => _allEntriesForGoals = entries);
      }
    } catch (_) {
      // Weekly goal context is non-blocking
    }
  }

  void _ensureTimestampsAligned() {
    while (_scoreTimestamps.length < _scores.length) {
      _scoreTimestamps.add(0);
    }
    if (_scoreTimestamps.length > _scores.length) {
      _scoreTimestamps.removeRange(_scores.length, _scoreTimestamps.length);
    }
  }

  void _addScoreWithTimestamp(int score) {
    _ensureTimestampsAligned();
    _scores.add(score);
    _scoreTimestamps.add(DateTime.now().toUtc().millisecondsSinceEpoch);
  }

  Future<void> _toggleDictation() async {
    if (_isDictating) {
      await AudioMemoService.instance.stopDictation();
      if (mounted) setState(() => _isDictating = false);
      return;
    }
    _dictationBaseText = _notesController.text;
    final started = await AudioMemoService.instance.startDictation(
      onResult: (text, isFinal) {
        if (!mounted) return;
        final trimmed = text.trim();
        if (trimmed.isNotEmpty) {
          final prefix = _dictationBaseText.trimRight();
          final combined = prefix.isEmpty ? trimmed : '$prefix $trimmed';
          _notesController.text = combined;
          _notesController.selection =
              TextSelection.collapsed(offset: combined.length);
        }
        if (isFinal) {
          setState(() => _isDictating = false);
        }
      },
      onError: (_) {
        if (mounted) {
          setState(() => _isDictating = false);
        }
      },
    );
    if (!mounted) return;
    if (!started) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.l10n.entrySpeechUnavailable),
        ),
      );
      return;
    }
    setState(() => _isDictating = true);
  }

  @override
  void dispose() {
    if (_isDictating) {
      AudioMemoService.instance.stopDictation();
    }
    _notesController.dispose();
    super.dispose();
  }

  int get _primaryScore => _scores.isNotEmpty ? _scores.last : 3;

  DayEntry? _buildCurrentEntry() {
    if (_scores.isEmpty &&
        _notesController.text.trim().isEmpty &&
        _selectedEmotions.isEmpty &&
        _selectedActivities.isEmpty &&
        _images.isEmpty &&
        _audioNotes.isEmpty &&
        _habitValues.values.every((v) => v <= 0)) {
      return null;
    }

    final dateStr =
        '${_currentDate.year}-${_currentDate.month.toString().padLeft(2, '0')}-${_currentDate.day.toString().padLeft(2, '0')}';

    final normalizedHabits = <String, double>{};
    for (final entry in _habitValues.entries) {
      final key = entry.key;
      final val = entry.value;
      if (val <= 0) continue;

      final matchingCat = _categories
          .where(
              (c) => c.id == key || c.name.toLowerCase() == key.toLowerCase())
          .firstOrNull;
      final habitName = matchingCat?.name ?? key;
      normalizedHabits[habitName] = val;
    }

    final cleanTimestamps = _scoreTimestamps.any((t) => t > 0)
        ? List<int>.from(_scoreTimestamps.take(_scores.length))
        : const <int>[];

    return DayEntry(
      id: _currentEntry?.id,
      userId: _currentEntry?.userId,
      date: dateStr,
      score: _primaryScore,
      scores: _scores.isNotEmpty ? _scores : [3],
      scoreTimestamps: cleanTimestamps,
      paletteId: widget.palette.id,
      notes: _notesController.text.trim().isEmpty
          ? null
          : _notesController.text.trim(),
      tags: _selectedActivities.toList(),
      emotions: _selectedEmotions.toList(),
      images: _images.toList(),
      audioNotes: _audioNotes.toList(),
      habits: normalizedHabits,
      healthMetrics: Map<String, double>.from(_healthMetrics),
      createdAt: _currentEntry?.createdAt,
      isSynced: false,
    );
  }

  Future<void> _saveCurrentDaySilently() async {
    if (_isDeleting || !_isEditing) return;
    final entry = _buildCurrentEntry();
    if (entry != null) {
      await _entryRepo.saveEntry(entry);
      widget.onSave(entry);
      _currentEntry = entry;
    }
  }

  Future<void> _navigateToDay(DateTime targetDate) async {
    final direction = targetDate.isAfter(_currentDate) ? 1 : -1;
    await _saveCurrentDaySilently();
    final targetDateStr =
        '${targetDate.year}-${targetDate.month.toString().padLeft(2, '0')}-${targetDate.day.toString().padLeft(2, '0')}';
    final entry = await _entryRepo.getEntryByDate(targetDateStr);
    if (mounted) {
      setState(() {
        _slideDirection = direction;
        _currentDate = targetDate;
        _loadDayData(entry);
      });
    }
  }

  Future<void> _save({bool returnToPreview = false}) async {
    if (_scores.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.entrySelectMoodBeforeSaving)),
      );
      return;
    }

    _isSaving = true;
    final entry = _buildCurrentEntry();
    if (entry != null) {
      await _entryRepo.saveEntry(entry);
      widget.onSave(entry);
      _currentEntry = entry;
    }
    if (!mounted) return;
    if (returnToPreview && _currentEntry != null) {
      _isSaving = false;
      FocusManager.instance.primaryFocus?.unfocus();
      setState(() {
        _isEditing = false;
        _isNotesPreview = true;
      });
    } else {
      Navigator.of(context).pop();
    }
  }

  Future<void> _deleteCurrentEntry() async {
    final l10n = context.l10n;
    final localeTag = Localizations.localeOf(context).toLanguageTag();
    final dateStr =
        '${_currentDate.year}-${_currentDate.month.toString().padLeft(2, '0')}-${_currentDate.day.toString().padLeft(2, '0')}';
    final formattedDate = DateFormat.yMMMd(localeTag).format(_currentDate);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.entryDeleteEntryTitle),
        content: Text(
          l10n.entryDeleteEntryBody(formattedDate),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton.tonal(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.errorContainer,
              foregroundColor: Theme.of(context).colorScheme.onErrorContainer,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      _isDeleting = true;
      await _entryRepo.deleteEntry(dateStr);
      widget.onDeleteDate?.call(dateStr);
      if (mounted) {
        Navigator.of(context).pop();
      }
    }
  }

  void _openTagPicker(
    CategoryItem category,
    Set<String> currentSelected,
    Function(Set<String>) onUpdate,
  ) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => TagPickerBottomSheet(
        category: category,
        initialSelectedTags: currentSelected,
        onSelectionChanged: (updated) {
          setState(() {
            onUpdate(updated);
          });
        },
      ),
    );
  }

  void _showCustomDurationDialog(CategoryItem cat, int totalMins) {
    final l10n = context.l10n;
    final hrsController =
        TextEditingController(text: (totalMins ~/ 60).toString());
    final minsController =
        TextEditingController(text: (totalMins % 60).toString());

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          l10n.entryCustomTimeTitle(
            CategoryDisplayHelper.localizedName(cat.name, l10n),
          ),
        ),
        content: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Expanded(
              child: TextField(
                controller: hrsController,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: l10n.entryHoursLabel,
                  suffixText: l10n.entryHourShort,
                  border: const OutlineInputBorder(),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: minsController,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: l10n.entryMinutesLabel,
                  suffixText: l10n.entryMinuteShort,
                  border: const OutlineInputBorder(),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () {
              final h = int.tryParse(hrsController.text.trim()) ?? 0;
              final m = int.tryParse(minsController.text.trim()) ?? 0;
              final total = (h.clamp(0, 999) * 60 + m.clamp(0, 59)).toDouble();
              setState(() {
                _habitValues[cat.name] = total;
                _habitValues.remove(cat.id);
              });
              Navigator.pop(ctx);
            },
            child: Text(l10n.entrySetButton),
          ),
        ],
      ),
    );
  }

  String _formatDuration(int totalMinutes) {
    final hrs = totalMinutes ~/ 60;
    final remMins = totalMinutes % 60;
    return hrs > 0
        ? (remMins > 0 ? '${hrs}h ${remMins}m' : '${hrs}h')
        : '${totalMinutes}m';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final localeTag = Localizations.localeOf(context).toLanguageTag();
    final date = _currentDate;
    final formattedDate = DateFormat.yMMMEd(localeTag).format(date);

    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, _) {
        if (!_isDeleting && !_isSaving) {
          _saveCurrentDaySilently();
        }
      },
      child: SafeArea(
        top: false,
        bottom: false,
        child: Scaffold(
          appBar: AppBar(
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_rounded),
              onPressed: () {
                if (!_isDeleting) {
                  _saveCurrentDaySilently();
                }
                Navigator.of(context).pop();
              },
            ),
            title: AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              transitionBuilder: (child, anim) =>
                  FadeTransition(opacity: anim, child: child),
              child: Text(
                formattedDate,
                key: ValueKey(formattedDate),
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
            ),
            actions: [
              IconButton(
                icon: const Icon(Icons.chevron_left_rounded),
                onPressed: () => _navigateToDay(
                    _currentDate.subtract(const Duration(days: 1))),
                tooltip: l10n.entryPreviousDayTooltip,
                visualDensity: VisualDensity.compact,
              ),
              IconButton(
                icon: const Icon(Icons.chevron_right_rounded),
                onPressed: () =>
                    _navigateToDay(_currentDate.add(const Duration(days: 1))),
                tooltip: l10n.entryNextDayTooltip,
                visualDensity: VisualDensity.compact,
              ),
              if (!_isEditing)
                IconButton.filledTonal(
                  icon: const Icon(Icons.edit_rounded, size: 20),
                  onPressed: () {
                    setState(() {
                      _isEditing = true;
                      _isNotesPreview = false;
                    });
                  },
                  tooltip: l10n.entryEditEntryTooltip,
                  visualDensity: VisualDensity.compact,
                )
              else if (_currentEntry != null)
                IconButton.filledTonal(
                  icon: const Icon(Icons.check_rounded, size: 20),
                  onPressed: () => _save(returnToPreview: true),
                  tooltip: l10n.entryDoneEditingTooltip,
                  visualDensity: VisualDensity.compact,
                ),
              if (_currentEntry != null)
                IconButton(
                  icon: const Icon(Icons.delete_outline_rounded),
                  onPressed: _deleteCurrentEntry,
                  tooltip: l10n.entryDeleteEntryTooltip,
                  visualDensity: VisualDensity.compact,
                ),
            ],
          ),
          floatingActionButton: _isEditing
              ? FloatingActionButton(
                  onPressed: () =>
                      _save(returnToPreview: _currentEntry != null),
                  tooltip: l10n.entrySaveEntryTooltip,
                  child: const Icon(Icons.save_rounded),
                )
              : null,
          body: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onHorizontalDragStart: (_) => _dragDeltaX = 0,
                  onHorizontalDragUpdate: (details) {
                    _dragDeltaX += details.delta.dx;
                  },
                  onHorizontalDragEnd: (details) {
                    final velocity = details.primaryVelocity ?? 0;
                    final dx = _dragDeltaX;
                    _dragDeltaX = 0;
                    if (velocity < -200 || dx < -56) {
                      _navigateToDay(_currentDate.add(const Duration(days: 1)));
                    } else if (velocity > 200 || dx > 56) {
                      _navigateToDay(
                          _currentDate.subtract(const Duration(days: 1)));
                    }
                  },
                  child: SizedBox.expand(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 240),
                      switchInCurve: Curves.easeOutCubic,
                      switchOutCurve: Curves.easeInCubic,
                      layoutBuilder: (currentChild, previousChildren) {
                        return Stack(
                          alignment: Alignment.topCenter,
                          children: [
                            ...previousChildren,
                            if (currentChild != null) currentChild,
                          ],
                        );
                      },
                      transitionBuilder: (child, animation) {
                        final isIncoming = child.key == ValueKey(formattedDate);
                        final beginOffset = isIncoming
                            ? Offset(_slideDirection * 0.22, 0)
                            : Offset(-_slideDirection * 0.22, 0);
                        return FadeTransition(
                          opacity: animation,
                          child: SlideTransition(
                            position: Tween<Offset>(
                              begin: beginOffset,
                              end: Offset.zero,
                            ).animate(animation),
                            child: child,
                          ),
                        );
                      },
                      child: SingleChildScrollView(
                        key: ValueKey(formattedDate),
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: EdgeInsets.only(
                          left: 16,
                          right: 16,
                          top: 8,
                          bottom: (_isEditing ? 84 : 16) +
                              MediaQuery.paddingOf(context).bottom,
                        ),
                        child: _isEditing
                            ? _buildEditBody(theme)
                            : _buildPreviewBody(theme),
                      ),
                    ),
                  ),
                ),
        ),
      ),
    );
  }

  // ==================== COMPACT PREVIEW MODE ====================
  Widget _buildPreviewBody(ThemeData theme) {
    final scheme = theme.colorScheme;
    final l10n = context.l10n;
    final primaryMood = MoodScore.fromValue(_primaryScore);
    final moodColor = widget.palette.getColorForScore(_primaryScore);

    // Collect filled tag/emotion groups
    final filledTagSections = <({String title, Set<String> items})>[];
    bool showedActivities = false;
    bool showedEmotions = false;

    for (final cat in _categories) {
      if (cat.type != CategoryType.tags) continue;
      final isEmotion = _isEmotionCategory(cat);
      final set = isEmotion
          ? _selectedEmotions
          : (_selectedTagsByCategory[cat.id] ?? const <String>{});
      if (isEmotion) showedEmotions = true;
      if (!isEmotion) showedActivities = true;
      if (set.isNotEmpty) {
        filledTagSections.add((
          title: CategoryDisplayHelper.localizedName(cat.name, l10n),
          items: set,
        ));
      }
    }
    if (!showedActivities && _selectedActivities.isNotEmpty) {
      filledTagSections.add(
          (title: l10n.defaultCategoryActivities, items: _selectedActivities));
    }
    if (!showedEmotions && _selectedEmotions.isNotEmpty) {
      filledTagSections
          .add((title: l10n.defaultCategoryEmotions, items: _selectedEmotions));
    }

    // Collect logged habits (> 0)
    final loggedHabits = <({String name, String valueText, bool isDuration})>[];
    final seenHabitKeys = <String>{};
    for (final cat in _categories) {
      if (cat.type == CategoryType.tags) continue;
      final val = _habitValues[cat.name] ??
          _habitValues[cat.name.toLowerCase()] ??
          _habitValues[cat.id] ??
          0.0;
      seenHabitKeys.add(cat.name.toLowerCase());
      seenHabitKeys.add(cat.id.toLowerCase());
      if (val > 0) {
        final isDur = cat.type == CategoryType.duration;
        final text = isDur
            ? _formatDuration(val.toInt())
            : (cat.unit != null && cat.unit!.trim().isNotEmpty
                ? '${val.toInt()} ${cat.unit}'
                : '${val.toInt()}');
        loggedHabits.add((
          name: CategoryDisplayHelper.localizedName(cat.name, l10n),
          valueText: text,
          isDuration: isDur,
        ));
      }
    }
    for (final kv in _habitValues.entries) {
      if (kv.value > 0 && !seenHabitKeys.contains(kv.key.toLowerCase())) {
        loggedHabits.add((
          name: kv.key,
          valueText: '${kv.value.toInt()}',
          isDuration: false
        ));
      }
    }

    final hasNotes = _notesController.text.trim().isNotEmpty;
    final hasPhotos = _images.isNotEmpty;
    final hasAudio = _audioNotes.isNotEmpty;
    final hasHealth = _healthMetrics.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Compact Mood Summary + Spline Header
        Card(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
            child: Column(
              children: [
                EmotionEvolutionTrack(
                  scores: _scores,
                  palette: widget.palette,
                  height: 82,
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 4),
                      decoration: BoxDecoration(
                        color: moodColor.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(
                            color: moodColor.withValues(alpha: 0.45)),
                      ),
                      child: Text(
                        '${primaryMood.localizedLabel(l10n)} (${primaryMood.value}/5)',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: moodColor,
                        ),
                      ),
                    ),
                    if (_scores.length > 1) ...[
                      const SizedBox(width: 8),
                      Text(
                        l10n.entryCheckInsCount(_scores.length),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),

        // Compact Filled Tags & Emotions
        if (filledTagSections.isNotEmpty) ...[
          const SizedBox(height: 10),
          Card(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (int i = 0; i < filledTagSections.length; i++) ...[
                    if (i > 0) const SizedBox(height: 10),
                    Text(
                      filledTagSections[i].title,
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: filledTagSections[i].items.map((tag) {
                        return Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: scheme.secondaryContainer
                                .withValues(alpha: 0.7),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            tag,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: scheme.onSecondaryContainer,
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],

        // Compact Logged Habits
        if (loggedHabits.isNotEmpty) ...[
          const SizedBox(height: 10),
          Card(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.entryHabitsTitle,
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: loggedHabits.map((h) {
                      return Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainerHighest
                              .withValues(alpha: 0.55),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              h.isDuration
                                  ? Icons.timer_outlined
                                  : Icons.check_circle_outline_rounded,
                              size: 15,
                              color: scheme.primary,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '${h.name}: ',
                              style: const TextStyle(
                                  fontSize: 12.5, fontWeight: FontWeight.w600),
                            ),
                            Text(
                              h.valueText,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.bold,
                                color: scheme.primary,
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
          ),
        ],

        // Health Summary Card (Health Connect & HRV)
        if (hasHealth) ...[
          const SizedBox(height: 10),
          _buildHealthSummaryCard(theme),
        ],

        // Notes Card (ABOVE Voice Memos & Photos)
        if (hasNotes) ...[
          const SizedBox(height: 10),
          Card(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.entryNotesTitle,
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 8),
                  MarkdownBody(
                    data: _notesController.text,
                    selectable: true,
                    styleSheet: MarkdownStyleSheet.fromTheme(theme).copyWith(
                      p: theme.textTheme.bodyMedium?.copyWith(height: 1.45),
                      listBullet: theme.textTheme.bodyMedium,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],

        // Encrypted Voice Memos (Preview Mode)
        if (hasAudio) ...[
          const SizedBox(height: 10),
          VoiceMemosCard(
            audioNotes: _audioNotes,
            entryId: _currentEntry?.id,
            readOnly: true,
            onAudioNotesChanged: (_) {},
          ),
        ],

        // Photos Card (ALWAYS LAST)
        if (hasPhotos) ...[
          const SizedBox(height: 10),
          PhotoMemoriesCard(
            images: _images,
            readOnly: true,
            onImagesChanged: (_) {},
          ),
        ],
      ],
    );
  }

  // ==================== FULL EDIT MODE ====================
  Widget _buildEditBody(ThemeData theme) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        EmotionEvolutionTrack(
          scores: _scores,
          palette: widget.palette,
          height: 105,
          onInitialScoreSelected: (score) {
            setState(() {
              _addScoreWithTimestamp(score);
            });
          },
        ),
        const SizedBox(height: 6),

        EmotionTimelineCard(
          scores: _scores,
          scoreTimestamps: _scoreTimestamps,
          palette: widget.palette,
          onScoreChanged: (index, newScore) {
            setState(() {
              _scores[index] = newScore;
            });
          },
          onScoreDeleted: (index) {
            setState(() {
              if (_scores.length > 1) {
                _scores.removeAt(index);
                if (index < _scoreTimestamps.length) {
                  _scoreTimestamps.removeAt(index);
                }
              }
            });
          },
          onAddScore: (score) {
            setState(() {
              _addScoreWithTimestamp(score);
            });
          },
          onReorder: (oldIndex, newIndex) {
            setState(() {
              _ensureTimestampsAligned();
              final item = _scores.removeAt(oldIndex);
              _scores.insert(newIndex, item);
              final ts = _scoreTimestamps.removeAt(oldIndex);
              _scoreTimestamps.insert(newIndex, ts);
            });
          },
          onTimestampChanged: (index, timestampMs) {
            setState(() {
              _ensureTimestampsAligned();
              if (index >= 0 && index < _scoreTimestamps.length) {
                _scoreTimestamps[index] = timestampMs;
              }
            });
          },
        ),
        if (_healthMetrics.isNotEmpty) ...[
          const SizedBox(height: 8),
          _buildHealthSummaryCard(theme),
        ],
        const SizedBox(height: 8),

        // Dynamic Categories (Tags, Counters, Durations)
        ..._categories.map((cat) {
          if (cat.type == CategoryType.tags) {
            final isEmotion = _isEmotionCategory(cat);
            final selectedList = isEmotion
                ? _selectedEmotions
                : (_selectedTagsByCategory[cat.id] ??= <String>{});
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _buildTagSectionCard(
                title: CategoryDisplayHelper.localizedName(
                    cat.name, AppLocalizations.of(context)),
                tags: selectedList,
                onAddTap: () => _openTagPicker(
                  cat,
                  selectedList,
                  (s) => _updateCategoryTagSelection(cat, s),
                ),
                onDeleteTag: (t) =>
                    setState(() => _removeTagFromCategory(cat, t)),
              ),
            );
          } else if (cat.type == CategoryType.counter) {
            final currentVal = _habitValues[cat.name] ??
                _habitValues[cat.name.toLowerCase()] ??
                _habitValues[cat.id] ??
                0.0;
            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18)),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                CategoryDisplayHelper.localizedName(
                                    cat.name, AppLocalizations.of(context)),
                                style: theme.textTheme.titleSmall
                                    ?.copyWith(fontWeight: FontWeight.bold),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              if (cat.unit != null)
                                Text(
                                  cat.unit!,
                                  style: TextStyle(
                                      color: theme.colorScheme.onSurfaceVariant,
                                      fontSize: 11),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton.filledTonal(
                              icon: const Icon(Icons.remove_rounded, size: 18),
                              visualDensity: VisualDensity.compact,
                              constraints: const BoxConstraints(
                                  minWidth: 32, minHeight: 32),
                              onPressed: currentVal > 0
                                  ? () => setState(() {
                                        _habitValues[cat.name] = currentVal - 1;
                                        _habitValues.remove(cat.id);
                                      })
                                  : null,
                            ),
                            Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 10),
                              child: Text(
                                '${currentVal.toInt()}',
                                style: theme.textTheme.titleMedium
                                    ?.copyWith(fontWeight: FontWeight.bold),
                              ),
                            ),
                            IconButton.filled(
                              icon: const Icon(Icons.add_rounded, size: 18),
                              visualDensity: VisualDensity.compact,
                              constraints: const BoxConstraints(
                                  minWidth: 32, minHeight: 32),
                              onPressed: () => setState(() {
                                _habitValues[cat.name] = currentVal + 1;
                                _habitValues.remove(cat.id);
                              }),
                            ),
                          ],
                        ),
                      ],
                    ),
                    if (cat.hasGoal) ...[
                      const SizedBox(height: 6),
                      _buildGoalProgressRow(theme, cat, currentVal),
                    ],
                  ],
                ),
              ),
            );
          } else {
            final currentVal = _habitValues[cat.name] ??
                _habitValues[cat.name.toLowerCase()] ??
                _habitValues[cat.id] ??
                0.0;
            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18)),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            CategoryDisplayHelper.localizedName(cat.name, l10n),
                            style: theme.textTheme.titleSmall
                                ?.copyWith(fontWeight: FontWeight.bold),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          _formatDuration(currentVal.toInt()),
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        ActionChip(
                          label: const Text('- 1m',
                              style: TextStyle(
                                  fontSize: 12, fontWeight: FontWeight.bold)),
                          visualDensity: VisualDensity.compact,
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                          onPressed: currentVal > 0
                              ? () => setState(() {
                                    _habitValues[cat.name] = (currentVal - 1)
                                        .clamp(0, 99999)
                                        .toDouble();
                                    _habitValues.remove(cat.id);
                                  })
                              : null,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () => _showCustomDurationDialog(
                                cat, currentVal.toInt()),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 7),
                              decoration: BoxDecoration(
                                border: Border.all(
                                    color: theme.colorScheme.outlineVariant),
                                borderRadius: BorderRadius.circular(10),
                                color: theme.colorScheme.surfaceContainerHighest
                                    .withValues(alpha: 0.4),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.edit_outlined,
                                      size: 14,
                                      color: theme.colorScheme.primary),
                                  const SizedBox(width: 6),
                                  Text(
                                    '${currentVal ~/ 60}h ${currentVal.toInt() % 60}m',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                      color: theme.colorScheme.onSurface,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        ActionChip(
                          label: const Text('+ 1m',
                              style: TextStyle(
                                  fontSize: 12, fontWeight: FontWeight.bold)),
                          visualDensity: VisualDensity.compact,
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                          onPressed: () => setState(() {
                            _habitValues[cat.name] =
                                (currentVal + 1).toDouble();
                            _habitValues.remove(cat.id);
                          }),
                        ),
                        if (currentVal > 0) ...[
                          const SizedBox(width: 6),
                          ActionChip(
                            label: Text(l10n.entryResetButton,
                                style: TextStyle(
                                    fontSize: 11,
                                    color: theme.colorScheme.error)),
                            visualDensity: VisualDensity.compact,
                            materialTapTargetSize:
                                MaterialTapTargetSize.shrinkWrap,
                            onPressed: () => setState(() {
                              _habitValues[cat.name] = 0;
                              _habitValues.remove(cat.id);
                            }),
                          ),
                        ],
                      ],
                    ),
                    if (cat.hasGoal) ...[
                      const SizedBox(height: 8),
                      _buildGoalProgressRow(theme, cat, currentVal),
                    ],
                  ],
                ),
              ),
            );
          }
        }),

        if (_categories.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Card(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18)),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Icon(Icons.category_outlined,
                        color: theme.colorScheme.onSurfaceVariant, size: 28),
                    const SizedBox(height: 8),
                    Text(
                      l10n.entryNoCategoriesTitle,
                      style: theme.textTheme.titleSmall
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l10n.entryNoCategoriesSubtitle,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ),
          ),
        const SizedBox(height: 4),

        // Notes Card (ABOVE Photos)
        Card(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      l10n.entryNotesTitle,
                      style: theme.textTheme.titleSmall
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (!_isNotesPreview)
                          TextButton.icon(
                            onPressed: _toggleDictation,
                            icon: Icon(
                              _isDictating
                                  ? Icons.stop_circle_rounded
                                  : Icons.mic_none_rounded,
                              size: 15,
                              color:
                                  _isDictating ? theme.colorScheme.error : null,
                            ),
                            label: Text(
                              _isDictating
                                  ? l10n.entryListening
                                  : l10n.entryDictate,
                              style: TextStyle(
                                fontSize: 12,
                                color: _isDictating
                                    ? theme.colorScheme.error
                                    : null,
                              ),
                            ),
                            style: TextButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 0),
                            ),
                          ),
                        TextButton.icon(
                          onPressed: () {
                            setState(() {
                              _isNotesPreview = !_isNotesPreview;
                            });
                          },
                          icon: Icon(
                            _isNotesPreview
                                ? Icons.edit_outlined
                                : Icons.visibility_outlined,
                            size: 15,
                          ),
                          label: Text(
                            _isNotesPreview
                                ? l10n.entryWrite
                                : l10n.entryPreview,
                            style: const TextStyle(fontSize: 12),
                          ),
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 0),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                if (_isNotesPreview) ...[
                  if (_notesController.text.trim().isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        l10n.entryNoNotesPreview,
                        style: TextStyle(
                          color: theme.colorScheme.onSurfaceVariant,
                          fontSize: 13,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    )
                  else
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest
                            .withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: MarkdownBody(
                        data: _notesController.text,
                        selectable: true,
                        styleSheet:
                            MarkdownStyleSheet.fromTheme(theme).copyWith(
                          p: theme.textTheme.bodyMedium?.copyWith(height: 1.4),
                          listBullet: theme.textTheme.bodyMedium,
                        ),
                      ),
                    ),
                ] else ...[
                  MarkdownToolbar(controller: _notesController),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _notesController,
                    maxLines: 4,
                    decoration: InputDecoration(
                      hintText: l10n.entryNotesHint,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                      filled: true,
                      fillColor: theme.colorScheme.surfaceContainerHighest
                          .withValues(alpha: 0.4),
                      contentPadding: const EdgeInsets.all(12),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),

        // Encrypted Voice Memos Card
        VoiceMemosCard(
          audioNotes: _audioNotes,
          entryId: _currentEntry?.id,
          onAudioNotesChanged: (updated) {
            setState(() {
              _audioNotes = updated;
            });
          },
        ),
        const SizedBox(height: 10),

        // Photos & Memories Card (ALWAYS LAST INPUT)
        PhotoMemoriesCard(
          images: _images,
          onImagesChanged: (newImages) {
            setState(() {
              _images = newImages;
            });
          },
        ),
      ],
    );
  }

  Widget _buildGoalProgressRow(
    ThemeData theme,
    CategoryItem cat,
    double currentDayVal,
  ) {
    final l10n = context.l10n;
    final progress = HabitGoalHelper.computeProgress(
      category: cat,
      currentDayValue: currentDayVal,
      currentDate: _currentDate,
      weekEntries: _allEntriesForGoals,
    );
    if (progress == null) return const SizedBox.shrink();

    final scheme = theme.colorScheme;
    const achievedColor = Color(0xFF4CAF50);
    final barColor = progress.isAchieved ? achievedColor : scheme.primary;

    String fmt(double v) {
      if (cat.type == CategoryType.duration) return _formatDuration(v.round());
      final numStr =
          v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);
      if (cat.unit != null && cat.unit!.trim().isNotEmpty) {
        return '$numStr ${cat.unit}';
      }
      return numStr;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (progress.isAchieved)
                  const Padding(
                    padding: EdgeInsets.only(right: 4),
                    child: Icon(Icons.check_circle_rounded,
                        size: 14, color: achievedColor),
                  ),
                Text(
                  progress.period == 'weekly'
                      ? l10n.entryWeeklyGoal
                      : l10n.entryDailyGoal,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: progress.isAchieved
                        ? achievedColor
                        : scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            Text(
              '${fmt(progress.currentValue)} / ${fmt(progress.targetValue)} (${progress.percent}%)',
              style: theme.textTheme.labelSmall?.copyWith(
                color: barColor,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: progress.ratio,
            minHeight: 6,
            backgroundColor: scheme.surfaceContainerHighest,
            valueColor: AlwaysStoppedAnimation<Color>(barColor),
          ),
        ),
      ],
    );
  }

  Widget _buildHealthSummaryCard(ThemeData theme) {
    final scheme = theme.colorScheme;
    final l10n = context.l10n;
    final localeTag = Localizations.localeOf(context).toLanguageTag();
    final items = <({IconData icon, String label, String value})>[];

    final sleepMin = _healthMetrics['sleep_minutes'];
    if (sleepMin != null && sleepMin > 0) {
      final deep = _healthMetrics['deep_sleep_min'];
      final rem = _healthMetrics['rem_sleep_min'];
      final extra = (deep != null || rem != null)
          ? ' (${deep != null ? '${l10n.entryHealthDeepPrefix} ${_formatDuration(deep.round())}' : ''}${deep != null && rem != null ? ' · ' : ''}${rem != null ? '${l10n.entryHealthRemPrefix} ${_formatDuration(rem.round())}' : ''})'
          : '';
      items.add((
        icon: Icons.bedtime_rounded,
        label: l10n.entryHealthSleep,
        value: '${_formatDuration(sleepMin.round())}$extra',
      ));
    }
    final steps = _healthMetrics['steps'];
    if (steps != null && steps > 0) {
      items.add((
        icon: Icons.directions_walk_rounded,
        label: l10n.entryHealthSteps,
        value: NumberFormat.decimalPattern(localeTag).format(steps.round()),
      ));
    }
    final kcal = _healthMetrics['active_kcal'];
    if (kcal != null && kcal > 0) {
      items.add((
        icon: Icons.local_fire_department_rounded,
        label: l10n.entryHealthActive,
        value: '${kcal.round()} ${l10n.entryKcalUnit}',
      ));
    }
    final rhr = _healthMetrics['resting_hr'];
    if (rhr != null && rhr > 0) {
      items.add((
        icon: Icons.favorite_outline_rounded,
        label: l10n.entryHealthRestingHr,
        value: '${rhr.round()} ${l10n.entryBpmUnit}',
      ));
    }
    final hrv = _healthMetrics['hrv_rmssd_ms'];
    if (hrv != null && hrv > 0) {
      items.add((
        icon: Icons.monitor_heart_rounded,
        label: l10n.entryHealthHrvRmssd,
        value: '${hrv.toStringAsFixed(1)} ${l10n.entryMsUnit}',
      ));
    }

    if (items.isEmpty) return const SizedBox.shrink();

    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.health_and_safety_rounded,
                    size: 16, color: scheme.primary),
                const SizedBox(width: 6),
                Text(
                  l10n.entryHealthSummaryTitle,
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: items.map((item) {
                return Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color:
                        scheme.surfaceContainerHighest.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(item.icon, size: 15, color: scheme.primary),
                      const SizedBox(width: 6),
                      Text(
                        '${item.label}: ',
                        style: const TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                      Text(
                        item.value,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: scheme.primary,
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

  Widget _buildTagSectionCard({
    required String title,
    required Set<String> tags,
    required VoidCallback onAddTap,
    required Function(String) onDeleteTag,
  }) {
    final theme = Theme.of(context);

    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  title,
                  style: theme.textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                IconButton.filledTonal(
                  icon: const Icon(Icons.add_rounded, size: 18),
                  visualDensity: VisualDensity.compact,
                  constraints:
                      const BoxConstraints(minWidth: 32, minHeight: 32),
                  onPressed: onAddTap,
                ),
              ],
            ),
            if (tags.isEmpty) ...[
              const SizedBox(height: 2),
              Text(
                context.l10n.entryNoTagsSelected,
                style: TextStyle(
                    color: theme.colorScheme.onSurfaceVariant, fontSize: 12),
              ),
            ] else ...[
              const SizedBox(height: 4),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: tags.map((t) {
                  return InputChip(
                    label: Text(t, style: const TextStyle(fontSize: 12)),
                    onDeleted: () => onDeleteTag(t),
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 4, vertical: 0),
                    labelPadding:
                        const EdgeInsets.symmetric(horizontal: 4, vertical: -3),
                  );
                }).toList(),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
