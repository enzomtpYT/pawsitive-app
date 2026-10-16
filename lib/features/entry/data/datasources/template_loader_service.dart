import 'dart:convert';
import 'package:flutter/services.dart';
import '../../../../core/database/local_database.dart';
import '../../domain/models/category_item.dart';

class TemplateCategory {
  final String groupName;
  final String categoryName;
  final String description;
  final List<String> tags;
  final bool isDefault;

  TemplateCategory({
    required this.groupName,
    required this.categoryName,
    required this.description,
    required this.tags,
    this.isDefault = false,
  });
}

class TemplateLoaderService {
  static List<TemplateCategory>? _cachedTemplates;

  Future<int> importAllStarterTemplates() async {
    final templates = await loadTemplates();
    final localDB = LocalDatabase.instance;
    final existingCategories = await localDB.getAllCategories();
    int importedTagsCount = 0;

    for (final t in templates) {
      CategoryItem targetCat;
      try {
        targetCat = existingCategories.firstWhere(
          (c) => c.name.toLowerCase() == t.categoryName.toLowerCase(),
        );
      } catch (_) {
        targetCat = CategoryItem(
          name: t.categoryName,
          type: CategoryType.tags,
          sortOrder: existingCategories.length,
        );
        await localDB.upsertCategory(targetCat);
        existingCategories.add(targetCat);
      }

      for (final tagName in t.tags) {
        await localDB.addCustomTag(
          CustomTag(categoryId: targetCat.id, name: tagName),
        );
        importedTagsCount++;
      }
    }
    return importedTagsCount;
  }

  Future<List<TemplateCategory>> loadTemplates() async {
    if (_cachedTemplates != null) return _cachedTemplates!;

    try {
      final raw = await rootBundle.loadString('assets/tags/templates_en.json');
      final List<dynamic> jsonList = jsonDecode(raw);

      final List<TemplateCategory> result = [];
      for (final group in jsonList) {
        final groupName = group['name'] as String? ?? 'General';
        final tagCategories = (group['tagCategories'] as List<dynamic>?) ?? [];

        for (final cat in tagCategories) {
          final cName = cat['cName'] as String? ?? '';
          final cDesc = cat['cDescription'] as String? ?? '';
          final rawTags = (cat['tags'] as List<dynamic>?) ?? [];
          final tags = rawTags.map((t) => t.toString().trim()).where((t) => t.isNotEmpty).toList();
          final isDefault = (cat['isDefault'] as bool?) ?? false;

          result.add(TemplateCategory(
            groupName: groupName,
            categoryName: cName,
            description: cDesc,
            tags: tags,
            isDefault: isDefault,
          ));
        }
      }

      _cachedTemplates = result;
      return result;
    } catch (_) {
      return _fallbackTemplates();
    }
  }

  static List<TemplateCategory> _fallbackTemplates() {
    return [
      TemplateCategory(
        groupName: 'Emotional & Mental Well-being',
        categoryName: 'Emotions',
        description: 'Track daily emotional states',
        tags: [
          'Happy', 'Sad', 'Angry', 'Anxious', 'Excited',
          'Calm', 'Irritated', 'Frustrated', 'Grateful',
          'Content', 'Lonely', 'Overwhelmed', 'Stressed',
          'Hopeful', 'Motivated'
        ],
        isDefault: true,
      ),
      TemplateCategory(
        groupName: 'Daily Life & Habits',
        categoryName: 'Activities',
        description: 'Monitor daily activities',
        tags: [
          'Work', 'Studying', 'Cleaning', 'Errands',
          'Grocery Shopping', 'Laundry', 'Cooking',
          'Work Meeting', 'Paid Bills', 'Did Dishes'
        ],
        isDefault: true,
      ),
    ];
  }
}
