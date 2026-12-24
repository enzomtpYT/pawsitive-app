import 'package:flutter/material.dart';
import '../../../../core/localization/category_display_helper.dart';
import '../../../../core/localization/l10n_context.dart';
import '../../domain/models/category_item.dart';
import '../../data/datasources/template_loader_service.dart';
import '../../data/repositories/tag_repository.dart';
import '../../../../core/network/sync_service.dart';

class CategoriesManagementScreen extends StatefulWidget {
  final VoidCallback? onModified;

  const CategoriesManagementScreen({super.key, this.onModified});

  @override
  State<CategoriesManagementScreen> createState() =>
      _CategoriesManagementScreenState();
}

class _CategoriesManagementScreenState
    extends State<CategoriesManagementScreen> {
  final TagRepository _tagRepo = TagRepository();
  final TemplateLoaderService _templateService = TemplateLoaderService();
  final SyncService _syncService = SyncService();

  List<CategoryItem> _categories = [];
  Map<String, List<CustomTag>> _categoryTags = {};
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final cats = await _tagRepo.getAllCategories();
    final Map<String, List<CustomTag>> tagsMap = {};
    for (final c in cats) {
      if (c.type == CategoryType.tags) {
        tagsMap[c.id] = await _tagRepo.getTagsForCategory(c.id);
      }
    }
    if (mounted) {
      setState(() {
        _categories = cats;
        _categoryTags = tagsMap;
        _isLoading = false;
      });
    }
  }

  Future<void> _moveCategory(int index, int delta) async {
    final newIndex = index + delta;
    if (newIndex < 0 || newIndex >= _categories.length) return;
    setState(() {
      final item = _categories.removeAt(index);
      _categories.insert(newIndex, item);
    });
    final orderedIds = _categories.map((c) => c.id).toList();
    await _tagRepo.reorderCategories(orderedIds);
    widget.onModified?.call();
    _syncService.syncNow();
  }

  void _showCreateCategoryDialog() {
    final l10n = context.l10n;
    final nameController = TextEditingController();
    final unitController = TextEditingController();
    final goalController = TextEditingController();
    CategoryType selectedType = CategoryType.tags;
    String goalPeriod = 'daily';

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          scrollable: true,
          title: Text(l10n.entryNewCategory),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: nameController,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: l10n.entryCategoryNameLabel,
                  hintText: l10n.entryCategoryNameHint,
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                l10n.entryCategoryTypeLabel,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              RadioGroup<CategoryType>(
                groupValue: selectedType,
                onChanged: (val) {
                  if (val != null) setDialogState(() => selectedType = val);
                },
                child: Column(
                  children: CategoryType.values.map((t) {
                    return RadioListTile<CategoryType>(
                      title: Text(t.localizedLabel(l10n)),
                      value: t,
                    );
                  }).toList(),
                ),
              ),
              if (selectedType == CategoryType.counter) ...[
                const SizedBox(height: 8),
                TextField(
                  controller: unitController,
                  decoration: InputDecoration(
                    labelText: l10n.entryUnitLabel,
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                ),
              ],
              if (selectedType == CategoryType.counter ||
                  selectedType == CategoryType.duration) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: goalController,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: selectedType == CategoryType.duration
                        ? l10n.entryGoalTargetMinutesLabel
                        : l10n.entryGoalTargetLabel,
                    hintText: selectedType == CategoryType.duration
                        ? l10n.entryGoalTargetDurationHint
                        : l10n.entryGoalTargetCounterHint,
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                ),
                const SizedBox(height: 10),
                SegmentedButton<String>(
                  segments: [
                    ButtonSegment(
                        value: 'daily', label: Text(l10n.entryPeriodDaily)),
                    ButtonSegment(
                        value: 'weekly', label: Text(l10n.entryPeriodWeekly)),
                  ],
                  selected: {goalPeriod},
                  onSelectionChanged: (next) {
                    if (next.isNotEmpty) {
                      setDialogState(() => goalPeriod = next.first);
                    }
                  },
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx), child: Text(l10n.cancel)),
            FilledButton(
              onPressed: () async {
                final name = nameController.text.trim();
                if (name.isNotEmpty) {
                  final parsedGoal =
                      double.tryParse(goalController.text.trim());
                  final hasGoal = (selectedType == CategoryType.counter ||
                          selectedType == CategoryType.duration) &&
                      parsedGoal != null &&
                      parsedGoal > 0;
                  final cat = CategoryItem(
                    name: name,
                    type: selectedType,
                    unit: selectedType == CategoryType.counter &&
                            unitController.text.trim().isNotEmpty
                        ? unitController.text.trim()
                        : null,
                    goalValue: hasGoal ? parsedGoal : null,
                    goalPeriod: hasGoal ? goalPeriod : null,
                    sortOrder: _categories.length,
                  );
                  await _tagRepo.saveCategory(cat);
                  await _loadData();
                  widget.onModified?.call();
                }
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: Text(l10n.entryCreate),
            ),
          ],
        ),
      ),
    ).whenComplete(() {
      nameController.dispose();
      unitController.dispose();
      goalController.dispose();
    });
  }

  void _showEditCategoryDialog(CategoryItem category) {
    final l10n = context.l10n;
    final nameController = TextEditingController(text: category.name);
    final unitController = TextEditingController(text: category.unit ?? '');
    final goalController = TextEditingController(
      text: category.goalValue != null
          ? (category.goalValue == category.goalValue!.roundToDouble()
              ? category.goalValue!.toInt().toString()
              : category.goalValue!.toString())
          : '',
    );
    String goalPeriod = category.goalPeriod == 'weekly' ? 'weekly' : 'daily';
    final supportsGoal = category.type == CategoryType.counter ||
        category.type == CategoryType.duration;

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          scrollable: true,
          title: Text(l10n.entryEditCategoryTitle),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: nameController,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: l10n.entryCategoryNameLabel,
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
              ),
              if (category.type == CategoryType.counter) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: unitController,
                  decoration: InputDecoration(
                    labelText: l10n.entryUnitLabel,
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                ),
              ],
              if (supportsGoal) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: goalController,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: category.type == CategoryType.duration
                        ? l10n.entryGoalTargetMinutesEditLabel
                        : l10n.entryGoalTargetEditLabel,
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                ),
                const SizedBox(height: 10),
                SegmentedButton<String>(
                  segments: [
                    ButtonSegment(
                        value: 'daily', label: Text(l10n.entryPeriodDaily)),
                    ButtonSegment(
                        value: 'weekly', label: Text(l10n.entryPeriodWeekly)),
                  ],
                  selected: {goalPeriod},
                  onSelectionChanged: (next) {
                    if (next.isNotEmpty) {
                      setDialogState(() => goalPeriod = next.first);
                    }
                  },
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx), child: Text(l10n.cancel)),
            FilledButton(
              onPressed: () async {
                final newName = nameController.text.trim();
                if (newName.isNotEmpty) {
                  final parsedGoal =
                      double.tryParse(goalController.text.trim());
                  final hasGoal =
                      supportsGoal && parsedGoal != null && parsedGoal > 0;
                  await _tagRepo.renameCategory(
                    category.id,
                    newName,
                    unit: category.type == CategoryType.counter
                        ? unitController.text.trim()
                        : null,
                    goalValue: hasGoal ? parsedGoal : null,
                    goalPeriod: hasGoal ? goalPeriod : null,
                    updateGoal: supportsGoal,
                  );
                  await _loadData();
                  widget.onModified?.call();
                }
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: Text(l10n.save),
            ),
          ],
        ),
      ),
    ).whenComplete(() {
      nameController.dispose();
      unitController.dispose();
      goalController.dispose();
    });
  }

  Future<void> _confirmDeleteCategory(CategoryItem category) async {
    final l10n = context.l10n;
    final displayName =
        CategoryDisplayHelper.localizedName(category.name, l10n);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.entryDeleteCategoryTitle(displayName)),
        content: Text(l10n.entryDeleteCategoryBody),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(l10n.cancel)),
          FilledButton.tonal(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.errorContainer,
              foregroundColor: Theme.of(ctx).colorScheme.onErrorContainer,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await _tagRepo.deleteCategory(category.id);
      await _loadData();
      widget.onModified?.call();
    }
  }

  void _showAddTagDialog(CategoryItem category) {
    final l10n = context.l10n;
    final displayName =
        CategoryDisplayHelper.localizedName(category.name, l10n);
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: Text(l10n.entryNewCategoryTagTitle(displayName)),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(
            hintText: l10n.entryTagHint,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: Text(l10n.cancel)),
          FilledButton(
            onPressed: () async {
              final text = controller.text.trim();
              if (text.isNotEmpty) {
                final tag = CustomTag(categoryId: category.id, name: text);
                await _tagRepo.addCustomTag(tag);
                await _loadData();
                widget.onModified?.call();
              }
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: Text(l10n.entryAddTag),
          ),
        ],
      ),
    );
  }

  void _showRenameTagDialog(CustomTag tag) {
    final l10n = context.l10n;
    final controller = TextEditingController(text: tag.name);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: Text(l10n.entryRenameTagTitle),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(
            labelText: l10n.entryTagNameLabel,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: Text(l10n.cancel)),
          FilledButton(
            onPressed: () async {
              final text = controller.text.trim();
              if (text.isNotEmpty && text != tag.name) {
                await _tagRepo.renameTag(tag.id, text);
                await _loadData();
                widget.onModified?.call();
              }
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: Text(l10n.save),
          ),
        ],
      ),
    );
  }

  void _showImportTemplatesSheet() async {
    final l10n = context.l10n;
    final langCode = Localizations.localeOf(context).languageCode;
    final templates =
        await _templateService.loadTemplates(languageCode: langCode);
    if (!mounted) return;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.75,
        maxChildSize: 0.9,
        minChildSize: 0.5,
        expand: false,
        builder: (ctx, scrollController) => Column(
          children: [
            const SizedBox(height: 12),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    l10n.entryTemplateCategoriesTitle,
                    style: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: Text(l10n.close)),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView.separated(
                controller: scrollController,
                padding: const EdgeInsets.all(16),
                itemCount: templates.length,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (ctx, idx) {
                  final t = templates[idx];
                  return Card(
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16)),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      t.categoryName,
                                      style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 16),
                                    ),
                                    Text(
                                      t.groupName,
                                      style: TextStyle(
                                          fontSize: 12,
                                          color: Theme.of(context)
                                              .colorScheme
                                              .primary),
                                    ),
                                  ],
                                ),
                              ),
                              FilledButton.tonal(
                                onPressed: () async {
                                  // Find or create category
                                  final existingCat = _categories.firstWhere(
                                    (c) =>
                                        c.name.toLowerCase() ==
                                        t.categoryName.toLowerCase(),
                                    orElse: () => CategoryItem(
                                      name: t.categoryName,
                                      type: CategoryType.tags,
                                      sortOrder: _categories.length,
                                    ),
                                  );

                                  await _tagRepo.saveCategory(existingCat);
                                  for (final tagName in t.tags) {
                                    await _tagRepo.addCustomTag(
                                      CustomTag(
                                          categoryId: existingCat.id,
                                          name: tagName),
                                    );
                                  }

                                  await _loadData();
                                  widget.onModified?.call();
                                  if (mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          l10n.entryImportedCategorySnack(
                                              t.categoryName),
                                        ),
                                      ),
                                    );
                                  }
                                },
                                child: Text(l10n.entryImportButton),
                              ),
                            ],
                          ),
                          if (t.description.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              t.description,
                              style: TextStyle(
                                  fontSize: 12,
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant),
                            ),
                          ],
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: t.tags.take(8).map((tagName) {
                              return Chip(
                                label: Text(tagName,
                                    style: const TextStyle(fontSize: 11)),
                                visualDensity: VisualDensity.compact,
                                materialTapTargetSize:
                                    MaterialTapTargetSize.shrinkWrap,
                                padding: EdgeInsets.zero,
                              );
                            }).toList(),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return SafeArea(
      top: false,
      bottom: false,
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.entryTagsCategoriesTitle),
          actions: [
            IconButton(
              icon: const Icon(Icons.playlist_add_rounded),
              tooltip: l10n.entryImportTemplatesTooltip,
              onPressed: _showImportTemplatesSheet,
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _showCreateCategoryDialog,
          icon: const Icon(Icons.add_rounded),
          label: Text(l10n.entryNewCategory),
        ),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : ReorderableListView.builder(
                buildDefaultDragHandles: false,
                padding: EdgeInsets.only(
                  left: 16,
                  right: 16,
                  top: 12,
                  bottom: 90 + bottomInset,
                ),
                itemCount: _categories.length,
                onReorderItem: (oldIndex, newIndex) async {
                  setState(() {
                    final item = _categories.removeAt(oldIndex);
                    _categories.insert(newIndex, item);
                  });
                  final orderedIds = _categories.map((c) => c.id).toList();
                  await _tagRepo.reorderCategories(orderedIds);
                  widget.onModified?.call();
                  _syncService.syncNow();
                },
                itemBuilder: (context, idx) {
                  final category = _categories[idx];
                  final tags = _categoryTags[category.id] ?? [];

                  return Card(
                    key: ValueKey(category.id),
                    margin: const EdgeInsets.only(bottom: 8),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18)),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Flexible(
                                      child: Text(
                                        CategoryDisplayHelper.localizedName(
                                            category.name, l10n),
                                        style: theme.textTheme.titleSmall
                                            ?.copyWith(
                                                fontWeight: FontWeight.bold),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: theme
                                            .colorScheme.secondaryContainer,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        switch (category.type) {
                                          CategoryType.tags =>
                                            l10n.entryCategoryBadgeTags,
                                          CategoryType.counter =>
                                            l10n.entryCategoryBadgeCounter,
                                          CategoryType.duration =>
                                            l10n.entryCategoryBadgeDuration,
                                        },
                                        style: TextStyle(
                                          fontSize: 9,
                                          fontWeight: FontWeight.bold,
                                          color: theme
                                              .colorScheme.onSecondaryContainer,
                                        ),
                                      ),
                                    ),
                                    if (category.type == CategoryType.counter &&
                                        category.unit != null &&
                                        category.unit!.trim().isNotEmpty) ...[
                                      const SizedBox(width: 6),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: theme.colorScheme
                                              .surfaceContainerHighest,
                                          borderRadius:
                                              BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          l10n.entryUnitBadge(category.unit!),
                                          style: TextStyle(
                                            fontSize: 9,
                                            fontWeight: FontWeight.bold,
                                            color: theme
                                                .colorScheme.onSurfaceVariant,
                                          ),
                                        ),
                                      ),
                                    ],
                                    if (category.hasGoal) ...[
                                      const SizedBox(width: 6),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: theme
                                              .colorScheme.tertiaryContainer,
                                          borderRadius:
                                              BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          l10n.entryGoalBadge(
                                            '${category.goalValue == category.goalValue!.roundToDouble() ? category.goalValue!.toInt() : category.goalValue}',
                                            category.type ==
                                                    CategoryType.duration
                                                ? l10n.entryMinuteShort
                                                : '',
                                            category.goalPeriod == 'weekly'
                                                ? l10n.entryGoalPeriodWeekShort
                                                : l10n.entryGoalPeriodDayShort,
                                          ),
                                          style: TextStyle(
                                            fontSize: 9,
                                            fontWeight: FontWeight.bold,
                                            color: theme.colorScheme
                                                .onTertiaryContainer,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    icon: const Icon(Icons.arrow_upward_rounded,
                                        size: 18),
                                    visualDensity: VisualDensity.compact,
                                    constraints: const BoxConstraints(
                                        minWidth: 32, minHeight: 32),
                                    tooltip: l10n.entryMoveUpTooltip,
                                    onPressed: idx > 0
                                        ? () => _moveCategory(idx, -1)
                                        : null,
                                  ),
                                  IconButton(
                                    icon: const Icon(
                                        Icons.arrow_downward_rounded,
                                        size: 18),
                                    visualDensity: VisualDensity.compact,
                                    constraints: const BoxConstraints(
                                        minWidth: 32, minHeight: 32),
                                    tooltip: l10n.entryMoveDownTooltip,
                                    onPressed: idx < _categories.length - 1
                                        ? () => _moveCategory(idx, 1)
                                        : null,
                                  ),
                                  ReorderableDragStartListener(
                                    index: idx,
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 4),
                                      child: Icon(
                                        Icons.drag_indicator_rounded,
                                        size: 20,
                                        color: theme
                                            .colorScheme.onSurfaceVariant
                                            .withValues(alpha: 0.6),
                                      ),
                                    ),
                                  ),
                                  if (category.type == CategoryType.tags)
                                    IconButton.filledTonal(
                                      icon: const Icon(Icons.add_rounded,
                                          size: 18),
                                      visualDensity: VisualDensity.compact,
                                      constraints: const BoxConstraints(
                                          minWidth: 32, minHeight: 32),
                                      tooltip: l10n.entryAddTagTooltip,
                                      onPressed: () =>
                                          _showAddTagDialog(category),
                                    ),
                                  PopupMenuButton<String>(
                                    icon: const Icon(Icons.more_vert_rounded,
                                        size: 18),
                                    tooltip: l10n.entryCategoryOptionsTooltip,
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(
                                        minWidth: 32, minHeight: 32),
                                    onSelected: (action) async {
                                      if (action == 'edit') {
                                        _showEditCategoryDialog(category);
                                      } else if (action == 'delete') {
                                        await _confirmDeleteCategory(category);
                                      }
                                    },
                                    itemBuilder: (context) => [
                                      PopupMenuItem(
                                        value: 'edit',
                                        child: Row(
                                          children: [
                                            const Icon(Icons.edit_outlined,
                                                size: 18),
                                            const SizedBox(width: 8),
                                            Text(l10n.entryEditCategoryMenu),
                                          ],
                                        ),
                                      ),
                                      PopupMenuItem(
                                        value: 'delete',
                                        child: Row(
                                          children: [
                                            const Icon(
                                                Icons.delete_outline_rounded,
                                                color: Colors.red,
                                                size: 18),
                                            const SizedBox(width: 8),
                                            Text(
                                              l10n.entryDeleteCategoryMenu,
                                              style: const TextStyle(
                                                  color: Colors.red),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ],
                          ),
                          if (category.type == CategoryType.tags) ...[
                            if (tags.isEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                l10n.entryNoTagsYet,
                                style: TextStyle(
                                    color: theme.colorScheme.onSurfaceVariant,
                                    fontSize: 12),
                              ),
                            ] else ...[
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                children: tags.map((t) {
                                  return InputChip(
                                    label: Text(t.name,
                                        style: const TextStyle(fontSize: 12)),
                                    avatar: const Icon(Icons.edit_outlined,
                                        size: 13),
                                    visualDensity: VisualDensity.compact,
                                    materialTapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                    deleteIcon: const Icon(Icons.cancel_rounded,
                                        size: 14),
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 4, vertical: 0),
                                    onPressed: () => _showRenameTagDialog(t),
                                    onDeleted: () async {
                                      await _tagRepo.deleteTag(t.id);
                                      await _loadData();
                                      widget.onModified?.call();
                                    },
                                  );
                                }).toList(),
                              ),
                            ],
                          ] else if (category.type == CategoryType.counter) ...[
                            const SizedBox(height: 4),
                            Text(
                              l10n.entryCounterDescription(
                                category.unit ?? l10n.entryDefaultUnitCount,
                              ),
                              style: TextStyle(
                                  color: theme.colorScheme.onSurfaceVariant,
                                  fontSize: 12),
                            ),
                          ] else if (category.type ==
                              CategoryType.duration) ...[
                            const SizedBox(height: 4),
                            Text(
                              l10n.entryDurationDescription(
                                category.unit ?? l10n.entryDefaultUnitMin,
                              ),
                              style: TextStyle(
                                  color: theme.colorScheme.onSurfaceVariant,
                                  fontSize: 12),
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }
}
