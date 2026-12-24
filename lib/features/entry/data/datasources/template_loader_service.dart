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
  static final Map<String, List<TemplateCategory>> _cachedTemplatesByLang = {};

  Future<int> importAllStarterTemplates({String? languageCode}) async {
    final templates = await loadTemplates(languageCode: languageCode);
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

  Future<List<TemplateCategory>> loadTemplates({String? languageCode}) async {
    final lang =
        (languageCode ?? 'en').toLowerCase().startsWith('fr') ? 'fr' : 'en';
    final cached = _cachedTemplatesByLang[lang];
    if (cached != null) return cached;

    try {
      final assetPath = lang == 'fr'
          ? 'assets/tags/templates_fr.json'
          : 'assets/tags/templates_en.json';
      final raw = await rootBundle.loadString(assetPath);
      final List<dynamic> jsonList = jsonDecode(raw);

      final List<TemplateCategory> result = [];
      for (final group in jsonList) {
        final groupName =
            group['name'] as String? ?? (lang == 'fr' ? 'Général' : 'General');
        final tagCategories = (group['tagCategories'] as List<dynamic>?) ?? [];

        for (final cat in tagCategories) {
          final cName = cat['cName'] as String? ?? '';
          final cDesc = cat['cDescription'] as String? ?? '';
          final rawTags = (cat['tags'] as List<dynamic>?) ?? [];
          final tags = rawTags
              .map((t) => t.toString().trim())
              .where((t) => t.isNotEmpty)
              .toList();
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

      _cachedTemplatesByLang[lang] = result;
      return result;
    } catch (_) {
      return _fallbackTemplates(lang);
    }
  }

  static List<TemplateCategory> _fallbackTemplates(String lang) {
    if (lang == 'fr') {
      return [
        TemplateCategory(
          groupName: 'Bien-être émotionnel et mental',
          categoryName: 'Émotions',
          description: 'Suivez vos états émotionnels quotidiens',
          tags: [
            'Heureux',
            'Triste',
            'En colère',
            'Anxieux',
            'Enthousiaste',
            'Calme',
            'Irrité',
            'Frustré',
            'Reconnaissant',
            'Content',
            'Seul',
            'Débordé',
            'Stressé',
            'Plein d\'espoir',
            'Motivé'
          ],
          isDefault: true,
        ),
        TemplateCategory(
          groupName: 'Vie quotidienne et habitudes',
          categoryName: 'Activités',
          description: 'Suivez vos activités quotidiennes',
          tags: [
            'Travail',
            'Études',
            'Ménage',
            'Courses',
            'Achats',
            'Lessive',
            'Cuisine',
            'Réunion',
            'Factures',
            'Vaisselle'
          ],
          isDefault: true,
        ),
      ];
    }
    return [
      TemplateCategory(
        groupName: 'Emotional & Mental Well-being',
        categoryName: 'Emotions',
        description: 'Track daily emotional states',
        tags: [
          'Happy',
          'Sad',
          'Angry',
          'Anxious',
          'Excited',
          'Calm',
          'Irritated',
          'Frustrated',
          'Grateful',
          'Content',
          'Lonely',
          'Overwhelmed',
          'Stressed',
          'Hopeful',
          'Motivated'
        ],
        isDefault: true,
      ),
      TemplateCategory(
        groupName: 'Daily Life & Habits',
        categoryName: 'Activities',
        description: 'Monitor daily activities',
        tags: [
          'Work',
          'Studying',
          'Cleaning',
          'Errands',
          'Grocery Shopping',
          'Laundry',
          'Cooking',
          'Work Meeting',
          'Paid Bills',
          'Did Dishes'
        ],
        isDefault: true,
      ),
    ];
  }
}
