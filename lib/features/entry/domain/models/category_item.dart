import 'package:uuid/uuid.dart';
import '../../../../l10n/app_localizations.dart';

enum CategoryType {
  tags('tags', 'Tags (Chips)'),
  counter('counter', 'Numeric Counter (+/-)'),
  duration('duration', 'Time / Duration (Hours & Minutes)');

  final String id;
  final String label;
  const CategoryType(this.id, this.label);

  String localizedLabel(AppLocalizations l10n) {
    switch (this) {
      case CategoryType.tags:
        return l10n.categoryTypeTags;
      case CategoryType.counter:
        return l10n.categoryTypeCounter;
      case CategoryType.duration:
        return l10n.categoryTypeDuration;
    }
  }

  static CategoryType fromId(String id) {
    return CategoryType.values.firstWhere(
      (t) => t.id == id,
      orElse: () => CategoryType.tags,
    );
  }
}

class CategoryItem {
  final String id;
  final String name;
  final CategoryType type;
  final String? unit; // e.g. "glasses", "cigs", "min"
  final double?
      goalValue; // optional daily/weekly target for counter or duration habits
  final String? goalPeriod; // "daily" | "weekly" | null
  final int sortOrder;
  final int updatedAt;
  final bool isDeleted;

  CategoryItem({
    String? id,
    required this.name,
    required this.type,
    this.unit,
    this.goalValue,
    this.goalPeriod,
    this.sortOrder = 0,
    int? updatedAt,
    this.isDeleted = false,
  })  : id = id ?? const Uuid().v4(),
        updatedAt = updatedAt ?? DateTime.now().toUtc().millisecondsSinceEpoch;

  bool get hasGoal =>
      type != CategoryType.tags &&
      goalValue != null &&
      goalValue! > 0 &&
      (goalPeriod == 'daily' || goalPeriod == 'weekly');

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'type': type.id,
      'unit': unit,
      'goal_value': goalValue,
      'goal_period': goalPeriod,
      'sort_order': sortOrder,
      'updated_at': updatedAt,
      'is_deleted': isDeleted ? 1 : 0,
    };
  }

  factory CategoryItem.fromMap(Map<String, dynamic> map) {
    final rawGoalPeriod = map['goal_period']?.toString().trim().toLowerCase();
    final validPeriod = (rawGoalPeriod == 'daily' || rawGoalPeriod == 'weekly')
        ? rawGoalPeriod
        : null;
    final rawGoalVal = (map['goal_value'] as num?)?.toDouble();
    return CategoryItem(
      id: map['id'] as String,
      name: map['name'] as String,
      type: CategoryType.fromId(map['type'] as String),
      unit: map['unit'] as String?,
      goalValue: (rawGoalVal != null && rawGoalVal > 0) ? rawGoalVal : null,
      goalPeriod: (rawGoalVal != null && rawGoalVal > 0)
          ? (validPeriod ?? 'daily')
          : null,
      sortOrder: (map['sort_order'] as num?)?.toInt() ?? 0,
      updatedAt: (map['updated_at'] as num?)?.toInt() ?? 0,
      isDeleted: map['is_deleted'] == true || map['is_deleted'] == 1,
    );
  }
}

class CustomTag {
  final String id;
  final String categoryId;
  final String name;
  final int createdAt;
  final int updatedAt;
  final bool isDeleted;

  CustomTag({
    String? id,
    required this.categoryId,
    required this.name,
    int? createdAt,
    int? updatedAt,
    this.isDeleted = false,
  })  : id = id ?? const Uuid().v4(),
        createdAt = createdAt ?? DateTime.now().toUtc().millisecondsSinceEpoch,
        updatedAt = updatedAt ??
            createdAt ??
            DateTime.now().toUtc().millisecondsSinceEpoch;

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'category_id': categoryId,
      'name': name,
      'created_at': createdAt,
      'updated_at': updatedAt,
      'is_deleted': isDeleted ? 1 : 0,
    };
  }

  factory CustomTag.fromMap(Map<String, dynamic> map) {
    final created = (map['created_at'] as num?)?.toInt() ??
        DateTime.now().toUtc().millisecondsSinceEpoch;
    return CustomTag(
      id: map['id'] as String,
      categoryId: map['category_id'] as String,
      name: map['name'] as String,
      createdAt: created,
      updatedAt: (map['updated_at'] as num?)?.toInt() ?? created,
      isDeleted: map['is_deleted'] == true || map['is_deleted'] == 1,
    );
  }
}
