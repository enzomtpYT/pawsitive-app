import 'package:flutter/material.dart';
import '../../../../core/localization/category_display_helper.dart';
import '../../../../core/localization/l10n_context.dart';
import '../../domain/models/category_item.dart';
import '../../data/repositories/tag_repository.dart';

class TagPickerBottomSheet extends StatefulWidget {
  final CategoryItem category;
  final Set<String> initialSelectedTags;
  final Function(Set<String>) onSelectionChanged;

  const TagPickerBottomSheet({
    super.key,
    required this.category,
    required this.initialSelectedTags,
    required this.onSelectionChanged,
  });

  @override
  State<TagPickerBottomSheet> createState() => _TagPickerBottomSheetState();
}

class _TagPickerBottomSheetState extends State<TagPickerBottomSheet> {
  final TagRepository _tagRepo = TagRepository();
  late Set<String> _selectedTags;
  List<CustomTag> _availableTags = [];
  bool _isLoading = true;
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _selectedTags = Set.from(widget.initialSelectedTags);
    _loadTags();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadTags() async {
    final tags = await _tagRepo.getTagsForCategory(widget.category.id);
    // Explicit deduplication by lowercase trimmed name
    final uniqueMap = <String, CustomTag>{};
    for (final t in tags) {
      final key = t.name.trim().toLowerCase();
      if (key.isNotEmpty && !uniqueMap.containsKey(key)) {
        uniqueMap[key] = t;
      }
    }

    if (mounted) {
      setState(() {
        _availableTags = uniqueMap.values.toList()
          ..sort(
              (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
        _isLoading = false;
      });
    }
  }

  void _showAddTagDialog() {
    final l10n = context.l10n;
    final categoryName =
        CategoryDisplayHelper.localizedName(widget.category.name, l10n);
    final controller = TextEditingController(text: _searchQuery.trim());
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.entryNewCategoryTagTitle(categoryName)),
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
                final tag =
                    CustomTag(categoryId: widget.category.id, name: text);
                await _tagRepo.addCustomTag(tag);
                setState(() {
                  _selectedTags.add(text);
                });
                widget.onSelectionChanged(_selectedTags);
                await _loadTags();
              }
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: Text(l10n.entryAddButton),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final filteredTags = _searchQuery.isEmpty
        ? _availableTags
        : _availableTags
            .where((t) =>
                t.name.toLowerCase().contains(_searchQuery.toLowerCase()))
            .toList();

    return Container(
      height: MediaQuery.of(context).size.height * 0.75,
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 12,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: SafeArea(
        top: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Drag handle
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color:
                      theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 12),

            // Header with category name and + button
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  CategoryDisplayHelper.localizedName(
                      widget.category.name, l10n),
                  style: theme.textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton.filledTonal(
                      icon: const Icon(Icons.add_rounded),
                      onPressed: _showAddTagDialog,
                      tooltip: l10n.entryAddNewTagTooltip,
                      visualDensity: VisualDensity.compact,
                    ),
                    const SizedBox(width: 6),
                    FilledButton.tonal(
                      onPressed: () => Navigator.pop(context),
                      child: Text(l10n.entryDoneButton),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Search Field for filtering long tag lists
            TextField(
              controller: _searchController,
              onChanged: (val) => setState(() => _searchQuery = val),
              decoration: InputDecoration(
                hintText: l10n.entrySearchTagsHint(_availableTags.length),
                prefixIcon: const Icon(Icons.search_rounded, size: 20),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear_rounded, size: 18),
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _searchQuery = '');
                        },
                      )
                    : null,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide:
                      BorderSide(color: theme.colorScheme.outlineVariant),
                ),
                filled: true,
                fillColor: theme.colorScheme.surfaceContainerHighest
                    .withValues(alpha: 0.3),
              ),
            ),
            const SizedBox(height: 12),

            // Scrollable Tags Section (Never overflows!)
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : filteredTags.isEmpty
                      ? Center(
                          child: Text(
                            _searchQuery.isNotEmpty
                                ? l10n.entryNoTagsMatching(_searchQuery)
                                : l10n.entryNoTagsCreatedYet,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                color: theme.colorScheme.onSurfaceVariant),
                          ),
                        )
                      : SingleChildScrollView(
                          physics: const BouncingScrollPhysics(),
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: filteredTags.map((tag) {
                              final isSelected =
                                  _selectedTags.contains(tag.name);
                              return FilterChip(
                                selected: isSelected,
                                label: Text(tag.name),
                                visualDensity: VisualDensity.compact,
                                materialTapTargetSize:
                                    MaterialTapTargetSize.shrinkWrap,
                                onSelected: (selected) {
                                  setState(() {
                                    if (selected) {
                                      _selectedTags.add(tag.name);
                                    } else {
                                      _selectedTags.remove(tag.name);
                                    }
                                  });
                                  widget.onSelectionChanged(_selectedTags);
                                },
                              );
                            }).toList(),
                          ),
                        ),
            ),
          ],
        ),
      ),
    );
  }
}
