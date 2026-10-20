import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import '../../domain/models/mood_score.dart';
import '../../domain/models/day_entry.dart';
import '../../domain/models/category_item.dart';
import '../../data/repositories/tag_repository.dart';
import '../../data/repositories/entry_repository.dart';
import '../widgets/tag_picker_bottom_sheet.dart';
import '../widgets/emotion_evolution_track.dart';
import '../widgets/emotion_timeline_card.dart';
import '../widgets/markdown_toolbar.dart';
import '../widgets/photo_memories_card.dart';

class DayDetailScreen extends StatefulWidget {
  final DateTime date;
  final DayEntry? initialEntry;
  final MoodPalette palette;
  final Function(DayEntry) onSave;
  final Function(String date)? onDeleteDate;

  const DayDetailScreen({
    super.key,
    required this.date,
    this.initialEntry,
    required this.palette,
    required this.onSave,
    this.onDeleteDate,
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
  late TextEditingController _notesController;
  final Set<String> _selectedEmotions = {};
  final Set<String> _selectedActivities = {};
  final Map<String, double> _habitValues = {};
  List<String> _images = [];
  List<CategoryItem> _categories = [];
  bool _isLoading = true;
  bool _isPreviewMode = false;
  bool _isDeleting = false;
  bool _isSaving = false;

  static const List<String> _monthNames = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
  ];
  static const List<String> _weekdayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  @override
  void initState() {
    super.initState();
    _currentDate = widget.date;
    _notesController = TextEditingController();
    _loadDayData(widget.initialEntry);
    _loadCategories();
  }

  void _loadDayData(DayEntry? entry) {
    _currentEntry = entry;
    _scores = entry?.scores.isNotEmpty == true
        ? List.from(entry!.scores)
        : (entry != null ? [entry.score] : []);
    _notesController.text = entry?.notes ?? '';
    _selectedEmotions.clear();
    _selectedActivities.clear();
    _habitValues.clear();
    _images = [];

    if (entry != null) {
      _isPreviewMode = true;
      _selectedEmotions.addAll(entry.emotions);
      _selectedActivities.addAll(entry.tags);
      _habitValues.addAll(entry.habits);
      _images = List.from(entry.images);
    } else {
      _isPreviewMode = false;
    }
  }

  Future<void> _loadCategories() async {
    final cats = await _tagRepo.getAllCategories();
    if (mounted) {
      setState(() {
        _categories = cats;
        _isLoading = false;
      });
    }
  }

  @override
  void dispose() {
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
          .where((c) => c.id == key || c.name.toLowerCase() == key.toLowerCase())
          .firstOrNull;
      final habitName = matchingCat?.name ?? key;
      normalizedHabits[habitName] = val;
    }

    return DayEntry(
      id: _currentEntry?.id,
      userId: _currentEntry?.userId,
      date: dateStr,
      score: _primaryScore,
      scores: _scores.isNotEmpty ? _scores : [3],
      paletteId: widget.palette.id,
      notes: _notesController.text.trim().isEmpty ? null : _notesController.text.trim(),
      tags: _selectedActivities.toList(),
      emotions: _selectedEmotions.toList(),
      images: _images.toList(),
      habits: normalizedHabits,
      createdAt: _currentEntry?.createdAt,
      isSynced: false,
    );
  }

  Future<void> _saveCurrentDaySilently() async {
    if (_isDeleting) return;
    final entry = _buildCurrentEntry();
    if (entry != null) {
      await _entryRepo.saveEntry(entry);
      widget.onSave(entry);
      _currentEntry = entry;
    }
  }

  Future<void> _navigateToDay(DateTime targetDate) async {
    await _saveCurrentDaySilently();
    final targetDateStr =
        '${targetDate.year}-${targetDate.month.toString().padLeft(2, '0')}-${targetDate.day.toString().padLeft(2, '0')}';
    final entry = await _entryRepo.getEntryByDate(targetDateStr);
    if (mounted) {
      setState(() {
        _currentDate = targetDate;
        _loadDayData(entry);
      });
    }
  }

  void _save() async {
    if (_scores.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select at least one mood for today before saving.')),
      );
      return;
    }

    _isSaving = true;
    final entry = _buildCurrentEntry();
    if (entry != null) {
      await _entryRepo.saveEntry(entry);
      widget.onSave(entry);
    }
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _deleteCurrentEntry() async {
    final dateStr =
        '${_currentDate.year}-${_currentDate.month.toString().padLeft(2, '0')}-${_currentDate.day.toString().padLeft(2, '0')}';
    final formattedDate =
        '${_monthNames[_currentDate.month - 1]} ${_currentDate.day}, ${_currentDate.year}';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Entry?'),
        content: Text(
          'Are you sure you want to delete the entry for $formattedDate? This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton.tonal(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.errorContainer,
              foregroundColor: Theme.of(context).colorScheme.onErrorContainer,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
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

  void _openTagPicker(CategoryItem category, Set<String> currentSelected, Function(Set<String>) onUpdate) {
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
    final hrsController = TextEditingController(text: (totalMins ~/ 60).toString());
    final minsController = TextEditingController(text: (totalMins % 60).toString());

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Custom Time: ${cat.name}'),
        content: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Expanded(
              child: TextField(
                controller: hrsController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Hours',
                  suffixText: 'h',
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: minsController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Minutes',
                  suffixText: 'm',
                  border: OutlineInputBorder(),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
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
            child: const Text('Set'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final date = _currentDate;
    final formattedDate =
        '${_monthNames[date.month - 1]} ${date.day}, ${date.year} ${_weekdayNames[date.weekday - 1]}';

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
            title: Text(formattedDate),
            actions: [
              IconButton(
                icon: const Icon(Icons.chevron_left_rounded),
                onPressed: () => _navigateToDay(_currentDate.subtract(const Duration(days: 1))),
                tooltip: 'Previous Day',
              ),
              IconButton(
                icon: const Icon(Icons.chevron_right_rounded),
                onPressed: () => _navigateToDay(_currentDate.add(const Duration(days: 1))),
                tooltip: 'Next Day',
              ),
              if (_currentEntry != null)
                IconButton(
                  icon: const Icon(Icons.delete_outline_rounded),
                  onPressed: _deleteCurrentEntry,
                  tooltip: 'Delete Entry',
                ),
            ],
          ),
          floatingActionButton: FloatingActionButton(
            onPressed: _save,
            child: const Icon(Icons.save_rounded),
          ),
          body: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onHorizontalDragEnd: (details) {
                    final velocity = details.primaryVelocity ?? 0;
                    if (velocity < -250) {
                      _navigateToDay(_currentDate.add(const Duration(days: 1)));
                    } else if (velocity > 250) {
                      _navigateToDay(_currentDate.subtract(const Duration(days: 1)));
                    }
                  },
                  child: SingleChildScrollView(
                    padding: EdgeInsets.only(
                      left: 16,
                      right: 16,
                      top: 8,
                      bottom: 88 + MediaQuery.paddingOf(context).bottom,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                  // Smooth Wavy Spline Curve Tracking Emotion Evolution Over the Day (Matching Screenshot)
                  EmotionEvolutionTrack(
                    scores: _scores,
                    palette: widget.palette,
                    height: 105,
                    onInitialScoreSelected: (score) {
                      setState(() {
                        _scores.add(score);
                      });
                    },
                  ),
                  const SizedBox(height: 6),

                  // Emotion Timeline Editor Card with Decrement, Increment, Delete & 5 Quick-Add Moods (Matching Screenshot)
                  EmotionTimelineCard(
                    scores: _scores,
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
                        }
                      });
                    },
                    onAddScore: (score) {
                      setState(() {
                        _scores.add(score);
                      });
                    },
                    onReorder: (oldIndex, newIndex) {
                      setState(() {
                        final item = _scores.removeAt(oldIndex);
                        _scores.insert(newIndex, item);
                      });
                    },
                  ),
                  const SizedBox(height: 8),

                  // Dynamic Categories from database (rendered in user's custom sort_order)
                  ..._categories.map((cat) {
                    if (cat.type == CategoryType.tags) {
                      final isEmotion = cat.id == 'cat_emotions' || cat.name.toLowerCase() == 'emotions';
                      final selectedList = isEmotion ? _selectedEmotions : _selectedActivities;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: _buildTagSectionCard(
                          title: cat.name,
                          tags: selectedList,
                          onAddTap: () => _openTagPicker(
                            cat,
                            selectedList,
                            (s) => setState(() => selectedList..clear()..addAll(s)),
                          ),
                          onDeleteTag: (t) => setState(() => selectedList.remove(t)),
                        ),
                      );
                    } else if (cat.type == CategoryType.counter) {
                      final currentVal = _habitValues[cat.name] ??
                          _habitValues[cat.name.toLowerCase()] ??
                          _habitValues[cat.id] ??
                          0.0;
                      return Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      cat.name,
                                      style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    if (cat.unit != null)
                                      Text(
                                        cat.unit!,
                                        style: TextStyle(color: theme.colorScheme.onSurfaceVariant, fontSize: 11),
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
                                    constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                                    onPressed: currentVal > 0
                                        ? () => setState(() {
                                              _habitValues[cat.name] = currentVal - 1;
                                              _habitValues.remove(cat.id);
                                            })
                                        : null,
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 10),
                                    child: Text(
                                      '${currentVal.toInt()}',
                                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                                    ),
                                  ),
                                  IconButton.filled(
                                    icon: const Icon(Icons.add_rounded, size: 18),
                                    visualDensity: VisualDensity.compact,
                                    constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                                    onPressed: () => setState(() {
                                      _habitValues[cat.name] = currentVal + 1;
                                      _habitValues.remove(cat.id);
                                    }),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    } else {
                      // Duration tracker
                      final currentVal = _habitValues[cat.name] ??
                          _habitValues[cat.name.toLowerCase()] ??
                          _habitValues[cat.id] ??
                          0.0;
                      return Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      cat.name,
                                      style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    () {
                                      final totalMinutes = currentVal.toInt();
                                      final hrs = totalMinutes ~/ 60;
                                      final remMins = totalMinutes % 60;
                                      return hrs > 0
                                          ? (remMins > 0 ? '${hrs}h ${remMins}m' : '${hrs}h')
                                          : '${totalMinutes}m';
                                    }(),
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
                                    label: const Text('- 1m', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                    visualDensity: VisualDensity.compact,
                                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                    onPressed: currentVal > 0
                                        ? () => setState(() {
                                              _habitValues[cat.name] = (currentVal - 1).clamp(0, 99999).toDouble();
                                              _habitValues.remove(cat.id);
                                            })
                                        : null,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(10),
                                      onTap: () => _showCustomDurationDialog(cat, currentVal.toInt()),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                                        decoration: BoxDecoration(
                                          border: Border.all(color: theme.colorScheme.outlineVariant),
                                          borderRadius: BorderRadius.circular(10),
                                          color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
                                        ),
                                        child: Row(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          children: [
                                            Icon(Icons.edit_outlined, size: 14, color: theme.colorScheme.primary),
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
                                    label: const Text('+ 1m', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                    visualDensity: VisualDensity.compact,
                                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                    onPressed: () => setState(() {
                                      _habitValues[cat.name] = (currentVal + 1).toDouble();
                                      _habitValues.remove(cat.id);
                                    }),
                                  ),
                                  if (currentVal > 0) ...[
                                    const SizedBox(width: 6),
                                    ActionChip(
                                      label: Text('Reset', style: TextStyle(fontSize: 11, color: theme.colorScheme.error)),
                                      visualDensity: VisualDensity.compact,
                                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                      onPressed: () => setState(() {
                                        _habitValues[cat.name] = 0;
                                        _habitValues.remove(cat.id);
                                      }),
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    }
                  }),

                  // Placeholder when no categories exist at all
                  if (_categories.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Card(
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            children: [
                              Icon(Icons.category_outlined, color: theme.colorScheme.onSurfaceVariant, size: 28),
                              const SizedBox(height: 8),
                              Text(
                                'No categories set up yet',
                                style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Go to Settings > Tags & Categories to import minimal templates or create your own custom categories.',
                                textAlign: TextAlign.center,
                                style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(height: 4),

                  // Photos & Memories Card (up to 4 pictures per day)
                  PhotoMemoriesCard(
                    images: _images,
                    onImagesChanged: (newImages) {
                      setState(() {
                        _images = newImages;
                      });
                    },
                  ),
                  const SizedBox(height: 12),

                  // Notes Card with Markdown Support
                  Card(
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Notes',
                                style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                              ),
                              TextButton.icon(
                                onPressed: () {
                                  setState(() {
                                    _isPreviewMode = !_isPreviewMode;
                                  });
                                },
                                icon: Icon(
                                  _isPreviewMode ? Icons.edit_outlined : Icons.visibility_outlined,
                                  size: 15,
                                ),
                                label: Text(
                                  _isPreviewMode ? 'Edit' : 'Preview',
                                  style: const TextStyle(fontSize: 12),
                                ),
                                style: TextButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 0),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          if (_isPreviewMode) ...[
                            if (_notesController.text.trim().isEmpty)
                              Padding(
                                padding: const EdgeInsets.symmetric(vertical: 8),
                                child: Text(
                                  'No notes entered yet. Tap Edit above to write with Markdown.',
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
                                  color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: MarkdownBody(
                                  data: _notesController.text,
                                  selectable: true,
                                  styleSheet: MarkdownStyleSheet.fromTheme(theme).copyWith(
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
                                hintText: 'Add reflections or details...\nUse the toolbar above for formatting!',
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  borderSide: BorderSide.none,
                                ),
                                filled: true,
                                fillColor: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
                                contentPadding: const EdgeInsets.all(12),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 60),
                ],
              ),
            ),
          ),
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
                  style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                ),
                IconButton.filledTonal(
                  icon: const Icon(Icons.add_rounded, size: 18),
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                  onPressed: onAddTap,
                ),
              ],
            ),
            if (tags.isEmpty) ...[
              const SizedBox(height: 2),
              Text(
                'No tags selected. Tap + to pick.',
                style: TextStyle(color: theme.colorScheme.onSurfaceVariant, fontSize: 12),
              ),
            ] else ...[
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: tags.map((t) {
                  return InputChip(
                    label: Text(t, style: const TextStyle(fontSize: 12)),
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    deleteIcon: const Icon(Icons.cancel_rounded, size: 14),
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0),
                    onDeleted: () => onDeleteTag(t),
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
