import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart' as p;
import '../../features/entry/domain/models/day_entry.dart';
import '../../features/entry/domain/models/category_item.dart';

class LocalDatabase {
  static final LocalDatabase instance = LocalDatabase._init();
  static Database? _database;

  LocalDatabase._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('pawsitive.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = p.join(dbPath, filePath);

    return await openDatabase(
      path,
      version: 1,
      onCreate: _createDB,
      onUpgrade: _upgradeDB,
    );
  }

  Future<void> _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE day_entries (
        id TEXT PRIMARY KEY,
        user_id TEXT,
        date TEXT NOT NULL UNIQUE,
        score INTEGER NOT NULL,
        scores TEXT NOT NULL,
        palette_id TEXT NOT NULL,
        notes TEXT,
        tags TEXT NOT NULL,
        emotions TEXT NOT NULL,
        images TEXT NOT NULL DEFAULT '[]',
        habits TEXT NOT NULL DEFAULT '{}',
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        is_synced INTEGER NOT NULL DEFAULT 0,
        is_deleted INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('CREATE INDEX idx_day_entries_date ON day_entries(date)');
    await db.execute('CREATE INDEX idx_day_entries_sync ON day_entries(is_synced)');

    await db.execute('''
      CREATE TABLE categories (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        type TEXT NOT NULL,
        unit TEXT,
        sort_order INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE custom_tags (
        id TEXT PRIMARY KEY,
        category_id TEXT NOT NULL,
        name TEXT NOT NULL,
        created_at INTEGER NOT NULL
      )
    ''');

    await db.execute('CREATE INDEX idx_custom_tags_cat ON custom_tags(category_id)');
    await db.execute('CREATE UNIQUE INDEX idx_custom_tags_unique ON custom_tags(category_id, lower(trim(name)))');
  }

  Future<void> _upgradeDB(Database db, int oldVersion, int newVersion) async {
    // Initial release (v1.0.0). No pre-existing migrations required.
  }

  // --- Category Operations ---

  static final _uuidRegex = RegExp(r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$');

  Future<List<CategoryItem>> getAllCategories() async {
    final db = await instance.database;
    final maps = await db.query('categories', orderBy: 'sort_order ASC, name ASC');
    return maps
        .map((m) => CategoryItem.fromMap(m))
        .where((c) => !_uuidRegex.hasMatch(c.name.trim()))
        .toList();
  }

  Future<void> upsertCategory(CategoryItem category) async {
    final db = await instance.database;
    await db.insert('categories', category.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> deleteCategory(String id) async {
    final db = await instance.database;
    await db.delete('categories', where: 'id = ?', whereArgs: [id]);
    await db.delete('custom_tags', where: 'category_id = ?', whereArgs: [id]);
  }

  Future<void> reorderCategories(List<String> orderedIds) async {
    final db = await instance.database;
    final batch = db.batch();
    for (int i = 0; i < orderedIds.length; i++) {
      batch.update(
        'categories',
        {'sort_order': i},
        where: 'id = ?',
        whereArgs: [orderedIds[i]],
      );
    }
    await batch.commit(noResult: true);
  }

  // --- Custom Tag Operations ---

  Future<List<CustomTag>> getTagsForCategory(String categoryId) async {
    final db = await instance.database;
    final maps = await db.rawQuery('''
      SELECT id, category_id, name, created_at
      FROM custom_tags
      WHERE category_id = ?
      GROUP BY lower(trim(name))
      ORDER BY name COLLATE NOCASE ASC
    ''', [categoryId]);
    return maps.map((m) => CustomTag.fromMap(m)).toList();
  }

  Future<List<CustomTag>> getAllCustomTags() async {
    final db = await instance.database;
    final maps = await db.rawQuery('''
      SELECT id, category_id, name, created_at
      FROM custom_tags
      GROUP BY category_id, lower(trim(name))
      ORDER BY name COLLATE NOCASE ASC
    ''');
    return maps.map((m) => CustomTag.fromMap(m)).toList();
  }

  Future<void> addCustomTag(CustomTag tag) async {
    final trimmedName = tag.name.trim();
    if (trimmedName.isEmpty) return;

    final db = await instance.database;
    final existing = await db.query(
      'custom_tags',
      where: 'category_id = ? AND lower(trim(name)) = lower(?)',
      whereArgs: [tag.categoryId, trimmedName],
      limit: 1,
    );
    if (existing.isNotEmpty) return;

    await db.insert(
      'custom_tags',
      {
        'id': tag.id,
        'category_id': tag.categoryId,
        'name': trimmedName,
        'created_at': tag.createdAt,
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  Future<void> batchAddCustomTags(List<CustomTag> tags) async {
    if (tags.isEmpty) return;
    final db = await instance.database;
    final batch = db.batch();
    for (final tag in tags) {
      final trimmedName = tag.name.trim();
      if (trimmedName.isEmpty) continue;
      batch.insert(
        'custom_tags',
        {
          'id': tag.id,
          'category_id': tag.categoryId,
          'name': trimmedName,
          'created_at': tag.createdAt,
        },
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
    await batch.commit(noResult: true);
  }

  Future<void> deleteCustomTag(String tagId) async {
    final db = await instance.database;
    await db.delete('custom_tags', where: 'id = ?', whereArgs: [tagId]);
  }

  Future<void> renameCustomTag(String tagId, String newName) async {
    final trimmed = newName.trim();
    if (trimmed.isEmpty) return;

    final db = await instance.database;
    await db.transaction((txn) async {
      final tagRows = await txn.query('custom_tags', where: 'id = ?', whereArgs: [tagId], limit: 1);
      if (tagRows.isEmpty) return;

      final oldName = tagRows.first['name'] as String;
      if (oldName == trimmed) return;

      await txn.update(
        'custom_tags',
        {'name': trimmed},
        where: 'id = ?',
        whereArgs: [tagId],
      );

      // Propagate rename to historical entries
      final entryMaps = await txn.query('day_entries', where: 'is_deleted = 0');
      final entries = entryMaps.map((e) => DayEntry.fromMap(e)).toList();
      final nowUtc = DateTime.now().toUtc().millisecondsSinceEpoch;

      final batch = txn.batch();
      for (final entry in entries) {
        bool changed = false;
        final newTags = entry.tags.map((t) {
          if (t.toLowerCase() == oldName.toLowerCase()) {
            changed = true;
            return trimmed;
          }
          return t;
        }).toList();

        final newEmotions = entry.emotions.map((e) {
          if (e.toLowerCase() == oldName.toLowerCase()) {
            changed = true;
            return trimmed;
          }
          return e;
        }).toList();

        if (changed) {
          final updatedEntry = entry.copyWith(
            tags: newTags,
            emotions: newEmotions,
            isSynced: false,
            updatedAt: nowUtc,
          );
          batch.insert(
            'day_entries',
            updatedEntry.toMap(),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      }
      await batch.commit(noResult: true);
    });
  }


  // --- Day Entries CRUD ---

  Future<void> upsertEntry(DayEntry entry) async {
    final db = await instance.database;
    await db.insert(
      'day_entries',
      entry.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> batchUpsertEntries(List<DayEntry> entries) async {
    if (entries.isEmpty) return;
    final db = await instance.database;
    final batch = db.batch();
    for (final entry in entries) {
      batch.insert(
        'day_entries',
        entry.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  Future<void> deleteEntry(String date) async {
    final db = await instance.database;
    await db.update(
      'day_entries',
      {
        'is_deleted': 1,
        'is_synced': 0,
        'updated_at': DateTime.now().toUtc().millisecondsSinceEpoch,
      },
      where: 'date = ?',
      whereArgs: [date],
    );
  }

  Future<DayEntry?> getEntryByDate(String date) async {
    final db = await instance.database;
    final maps = await db.query(
      'day_entries',
      where: 'date = ? AND is_deleted = 0',
      whereArgs: [date],
    );

    if (maps.isNotEmpty) {
      return DayEntry.fromMap(maps.first);
    }
    return null;
  }

  Future<List<DayEntry>> getAllEntries() async {
    final db = await instance.database;
    final maps = await db.query(
      'day_entries',
      where: 'is_deleted = 0',
      orderBy: 'date DESC',
    );
    return maps.map((e) => DayEntry.fromMap(e)).toList();
  }

  Future<List<DayEntry>> getUnsyncedEntries() async {
    final db = await instance.database;
    final maps = await db.query(
      'day_entries',
      where: 'is_synced = 0',
    );
    return maps.map((e) => DayEntry.fromMap(e)).toList();
  }

  Future<void> markEntriesSynced(List<String> ids) async {
    if (ids.isEmpty) return;
    final db = await instance.database;
    final placeholders = List.filled(ids.length, '?').join(',');
    await db.rawUpdate(
      'UPDATE day_entries SET is_synced = 1 WHERE id IN ($placeholders)',
      ids,
    );
  }

  Future<void> applyRemoteEntries(List<DayEntry> remoteEntries) async {
    final db = await instance.database;
    await db.transaction((txn) async {
      for (final remote in remoteEntries) {
        final existingMaps = await txn.query(
          'day_entries',
          where: 'id = ? OR date = ?',
          whereArgs: [remote.id, remote.date],
        );

        if (existingMaps.isEmpty) {
          await txn.insert('day_entries', remote.copyWith(isSynced: true).toMap());
        } else {
          final existing = DayEntry.fromMap(existingMaps.first);
          if (remote.updatedAt >= existing.updatedAt) {
            await txn.update(
              'day_entries',
              remote.copyWith(isSynced: true).toMap(),
              where: 'id = ?',
              whereArgs: [existing.id],
            );
          }
        }
      }
    });
  }
}
