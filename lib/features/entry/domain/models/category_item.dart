import 'package:uuid/uuid.dart';

enum CategoryType {
  tags('tags', 'Tags (Chips)'),
  counter('counter', 'Numeric Counter (+/-)'),
  duration('duration', 'Time / Duration (Hours & Minutes)');

  final String id;
  final String label;
  const CategoryType(this.id, this.label);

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
  final int sortOrder;

  CategoryItem({
    String? id,
    required this.name,
    required this.type,
    this.unit,
    this.sortOrder = 0,
  }) : id = id ?? const Uuid().v4();

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'type': type.id,
      'unit': unit,
      'sort_order': sortOrder,
    };
  }

  factory CategoryItem.fromMap(Map<String, dynamic> map) {
    return CategoryItem(
      id: map['id'] as String,
      name: map['name'] as String,
      type: CategoryType.fromId(map['type'] as String),
      unit: map['unit'] as String?,
      sortOrder: (map['sort_order'] as num?)?.toInt() ?? 0,
    );
  }
}

class CustomTag {
  final String id;
  final String categoryId;
  final String name;
  final int createdAt;

  CustomTag({
    String? id,
    required this.categoryId,
    required this.name,
    int? createdAt,
  })  : id = id ?? const Uuid().v4(),
        createdAt = createdAt ?? DateTime.now().toUtc().millisecondsSinceEpoch;

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'category_id': categoryId,
      'name': name,
      'created_at': createdAt,
    };
  }

  factory CustomTag.fromMap(Map<String, dynamic> map) {
    return CustomTag(
      id: map['id'] as String,
      categoryId: map['category_id'] as String,
      name: map['name'] as String,
      createdAt: (map['created_at'] as num).toInt(),
    );
  }
}
