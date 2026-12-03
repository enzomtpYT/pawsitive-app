import '../../../../core/database/local_database.dart';
import '../../domain/models/category_item.dart';

class TagRepository {
  final LocalDatabase _localDB;

  TagRepository({LocalDatabase? localDB})
      : _localDB = localDB ?? LocalDatabase.instance;

  Future<List<CategoryItem>> getAllCategories() => _localDB.getAllCategories();

  Future<void> saveCategory(CategoryItem category) => _localDB.upsertCategory(category);

  Future<void> renameCategory(
    String id,
    String newName, {
    String? unit,
    double? goalValue,
    String? goalPeriod,
    bool updateGoal = false,
  }) =>
      _localDB.renameCategory(
        id,
        newName,
        unit: unit,
        goalValue: goalValue,
        goalPeriod: goalPeriod,
        updateGoal: updateGoal,
      );

  Future<void> deleteCategory(String id) => _localDB.deleteCategory(id);

  Future<void> reorderCategories(List<String> orderedIds) =>
      _localDB.reorderCategories(orderedIds);

  Future<List<CustomTag>> getTagsForCategory(String categoryId) =>
      _localDB.getTagsForCategory(categoryId);

  Future<void> addCustomTag(CustomTag tag) => _localDB.addCustomTag(tag);

  Future<void> deleteTag(String tagId) => _localDB.deleteCustomTag(tagId);

  Future<void> renameTag(String tagId, String newName) =>
      _localDB.renameCustomTag(tagId, newName);
}
