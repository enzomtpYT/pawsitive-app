import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import '../../features/entry/domain/models/day_entry.dart';
import '../../features/entry/domain/models/category_item.dart';
import '../crypto/e2ee_service.dart';

class LocalDatabase {
  static final LocalDatabase instance = LocalDatabase._init();
  static Database? _database;

  static Future<void> markTaxonomyDirty() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('taxonomy_is_dirty', true);
    } catch (_) {}
  }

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
      version: 4,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
        try {
          await db.rawQuery('PRAGMA journal_mode = WAL');
          await db.rawQuery('PRAGMA synchronous = NORMAL');
        } catch (_) {
          // In-memory SQLite in unit tests does not support WAL
        }
      },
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
        score_timestamps TEXT NOT NULL DEFAULT '[]',
        palette_id TEXT NOT NULL,
        notes TEXT,
        tags TEXT NOT NULL,
        emotions TEXT NOT NULL,
        images TEXT NOT NULL DEFAULT '[]',
        audio_notes TEXT NOT NULL DEFAULT '[]',
        habits TEXT NOT NULL DEFAULT '{}',
        health_metrics TEXT NOT NULL DEFAULT '{}',
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        is_synced INTEGER NOT NULL DEFAULT 0,
        is_deleted INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('CREATE INDEX idx_day_entries_active_date ON day_entries(is_deleted, date DESC)');
    await db.execute('CREATE INDEX idx_day_entries_sync ON day_entries(is_synced)');

    await db.execute('''
      CREATE TABLE categories (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        type TEXT NOT NULL,
        unit TEXT,
        goal_value REAL,
        goal_period TEXT,
        sort_order INTEGER NOT NULL DEFAULT 0,
        updated_at INTEGER NOT NULL DEFAULT 0,
        is_deleted INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE custom_tags (
        id TEXT PRIMARY KEY,
        category_id TEXT NOT NULL,
        name TEXT NOT NULL,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL DEFAULT 0,
        is_deleted INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('CREATE INDEX idx_custom_tags_cat ON custom_tags(category_id)');
    await db.execute(
      'CREATE UNIQUE INDEX idx_custom_tags_unique ON custom_tags(category_id, lower(trim(name))) WHERE is_deleted = 0',
    );
  }

  Future<void> _upgradeDB(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute('DROP INDEX IF EXISTS idx_day_entries_date');
      await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_day_entries_active_date ON day_entries(is_deleted, date DESC)',
      );
    }
    if (oldVersion < 3) {
      await _addColumnIfMissing(
        db,
        'categories',
        'updated_at',
        'INTEGER NOT NULL DEFAULT 0',
      );
      await _addColumnIfMissing(
        db,
        'categories',
        'is_deleted',
        'INTEGER NOT NULL DEFAULT 0',
      );
      await _addColumnIfMissing(
        db,
        'custom_tags',
        'updated_at',
        'INTEGER NOT NULL DEFAULT 0',
      );
      await _addColumnIfMissing(
        db,
        'custom_tags',
        'is_deleted',
        'INTEGER NOT NULL DEFAULT 0',
      );
      await db.execute('DROP INDEX IF EXISTS idx_custom_tags_unique');
      await db.execute(
        'CREATE UNIQUE INDEX IF NOT EXISTS idx_custom_tags_unique ON custom_tags(category_id, lower(trim(name))) WHERE is_deleted = 0',
      );
    }
    if (oldVersion < 4) {
      await _addColumnIfMissing(
        db,
        'day_entries',
        'score_timestamps',
        "TEXT NOT NULL DEFAULT '[]'",
      );
      await _addColumnIfMissing(
        db,
        'day_entries',
        'audio_notes',
        "TEXT NOT NULL DEFAULT '[]'",
      );
      await _addColumnIfMissing(
        db,
        'day_entries',
        'health_metrics',
        "TEXT NOT NULL DEFAULT '{}'",
      );
      await _addColumnIfMissing(
        db,
        'categories',
        'goal_value',
        'REAL',
      );
      await _addColumnIfMissing(
        db,
        'categories',
        'goal_period',
        'TEXT',
      );
    }
  }

  Future<void> _addColumnIfMissing(
    Database db,
    String table,
    String column,
    String definition,
  ) async {
    final cols = await db.rawQuery('PRAGMA table_info($table)');
    final exists = cols.any((c) => c['name'] == column);
    if (!exists) {
      await db.execute('ALTER TABLE $table ADD COLUMN $column $definition');
    }
  }

  // --- Category Operations ---

  static final _uuidRegex = RegExp(r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$');

  Future<List<CategoryItem>> _hydrateCategories(
    Database db,
    List<Map<String, Object?>> maps,
  ) async {
    final List<CategoryItem> result = [];
    for (final m in maps) {
      var cat = CategoryItem.fromMap(m);
      if (cat.name.startsWith(E2eeService.payloadPrefix)) {
        if (E2eeService.instance.isUnlocked) {
          try {
            final decrypted = await E2eeService.instance.decryptString(cat.name);
            if (!decrypted.startsWith(E2eeService.payloadPrefix)) {
              cat = CategoryItem(
                id: cat.id,
                name: decrypted,
                type: cat.type,
                unit: cat.unit,
                goalValue: cat.goalValue,
                goalPeriod: cat.goalPeriod,
                sortOrder: cat.sortOrder,
                updatedAt: cat.updatedAt,
                isDeleted: cat.isDeleted,
              );
              await db.update('categories', {'name': decrypted}, where: 'id = ?', whereArgs: [cat.id]);
            }
          } catch (_) {}
        }
        if (cat.name.startsWith(E2eeService.payloadPrefix)) {
          final fallbackName = cat.id == 'cat_activities'
              ? 'Activities'
              : (cat.id == 'cat_emotions' ? 'Emotions' : 'Category');
          cat = CategoryItem(
            id: cat.id,
            name: fallbackName,
            type: cat.type,
            unit: cat.unit,
            goalValue: cat.goalValue,
            goalPeriod: cat.goalPeriod,
            sortOrder: cat.sortOrder,
            updatedAt: cat.updatedAt,
            isDeleted: cat.isDeleted,
          );
        }
      }
      if (cat.type == CategoryType.duration && cat.unit != null) {
        cat = CategoryItem(
          id: cat.id,
          name: cat.name,
          type: cat.type,
          unit: null,
          goalValue: cat.goalValue,
          goalPeriod: cat.goalPeriod,
          sortOrder: cat.sortOrder,
          updatedAt: cat.updatedAt,
          isDeleted: cat.isDeleted,
        );
      }
      if (!_uuidRegex.hasMatch(cat.name.trim())) {
        result.add(cat);
      }
    }
    return result;
  }

  Future<List<CategoryItem>> getAllCategories() async {
    final db = await instance.database;
    final maps = await db.query(
      'categories',
      where: 'is_deleted = 0',
      orderBy: 'sort_order ASC, name ASC',
    );
    return _hydrateCategories(db, maps);
  }

  Future<List<CategoryItem>> getAllCategoriesIncludingDeleted() async {
    final db = await instance.database;
    final maps = await db.query(
      'categories',
      orderBy: 'sort_order ASC, name ASC',
    );
    return _hydrateCategories(db, maps);
  }

  Future<void> upsertCategory(CategoryItem category) async {
    final db = await instance.database;
    final nowUtc = DateTime.now().toUtc().millisecondsSinceEpoch;
    final hasGoal = category.type != CategoryType.tags &&
        category.goalValue != null &&
        category.goalValue! > 0;
    final sanitized = CategoryItem(
      id: category.id,
      name: category.name,
      type: category.type,
      unit: category.type == CategoryType.counter ? category.unit : null,
      goalValue: hasGoal ? category.goalValue : null,
      goalPeriod: hasGoal
          ? ((category.goalPeriod == 'weekly' || category.goalPeriod == 'daily')
              ? category.goalPeriod
              : 'daily')
          : null,
      sortOrder: category.sortOrder,
      updatedAt: nowUtc,
      isDeleted: false,
    );
    await db.insert('categories', sanitized.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
    await markTaxonomyDirty();
  }

  Future<void> renameCategory(
    String id,
    String newName, {
    String? unit,
    double? goalValue,
    String? goalPeriod,
    bool updateGoal = false,
  }) async {
    final trimmed = newName.trim();
    if (trimmed.isEmpty) return;

    final db = await instance.database;
    final nowUtc = DateTime.now().toUtc().millisecondsSinceEpoch;

    await db.transaction((txn) async {
      final rows = await txn.query(
        'categories',
        where: 'id = ? AND is_deleted = 0',
        whereArgs: [id],
        limit: 1,
      );
      if (rows.isEmpty) return;

      final existing = CategoryItem.fromMap(rows.first);
      final sanitizedUnit = existing.type == CategoryType.counter
          ? (unit != null && unit.trim().isNotEmpty ? unit.trim() : null)
          : null;

      final double? nextGoalVal = updateGoal
          ? (existing.type != CategoryType.tags && goalValue != null && goalValue > 0
              ? goalValue
              : null)
          : existing.goalValue;
      final String? nextGoalPeriod = updateGoal
          ? (nextGoalVal != null
              ? ((goalPeriod == 'weekly' || goalPeriod == 'daily') ? goalPeriod : 'daily')
              : null)
          : existing.goalPeriod;

      await txn.update(
        'categories',
        {
          'name': trimmed,
          'unit': sanitizedUnit,
          'goal_value': nextGoalVal,
          'goal_period': nextGoalPeriod,
          'updated_at': nowUtc,
        },
        where: 'id = ?',
        whereArgs: [id],
      );

      // Cascade habit key rename across historical entries for counter/duration categories
      if (existing.type != CategoryType.tags && existing.name != trimmed) {
        final entryMaps = await txn.query('day_entries', where: 'is_deleted = 0');
        final batch = txn.batch();
        for (final row in entryMaps) {
          final entry = DayEntry.fromMap(row);
          if (entry.habits.isEmpty) continue;
          bool changed = false;
          final updatedHabits = <String, double>{};
          for (final kv in entry.habits.entries) {
            if (kv.key.toLowerCase() == existing.name.toLowerCase() || kv.key == existing.id) {
              updatedHabits[trimmed] = kv.value;
              changed = true;
            } else {
              updatedHabits[kv.key] = kv.value;
            }
          }
          if (changed) {
            final updatedEntry = entry.copyWith(
              habits: updatedHabits,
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
      }
    });
    await markTaxonomyDirty();
  }

  Future<void> deleteCategory(String id) async {
    final db = await instance.database;
    final nowUtc = DateTime.now().toUtc().millisecondsSinceEpoch;
    await db.update(
      'categories',
      {'is_deleted': 1, 'updated_at': nowUtc},
      where: 'id = ?',
      whereArgs: [id],
    );
    await db.update(
      'custom_tags',
      {'is_deleted': 1, 'updated_at': nowUtc},
      where: 'category_id = ?',
      whereArgs: [id],
    );
    await markTaxonomyDirty();
  }

  Future<void> reorderCategories(List<String> orderedIds) async {
    final db = await instance.database;
    final nowUtc = DateTime.now().toUtc().millisecondsSinceEpoch;
    final batch = db.batch();
    for (int i = 0; i < orderedIds.length; i++) {
      batch.update(
        'categories',
        {'sort_order': i, 'updated_at': nowUtc},
        where: 'id = ?',
        whereArgs: [orderedIds[i]],
      );
    }
    await batch.commit(noResult: true);
    await markTaxonomyDirty();
  }

  // --- Custom Tag Operations ---

  Future<List<CustomTag>> getTagsForCategory(String categoryId) async {
    final db = await instance.database;
    final maps = await db.rawQuery('''
      SELECT id, category_id, name, created_at, updated_at, is_deleted
      FROM custom_tags
      WHERE category_id = ? AND is_deleted = 0
      GROUP BY lower(trim(name))
      ORDER BY name COLLATE NOCASE ASC
    ''', [categoryId]);
    return maps.map((m) => CustomTag.fromMap(m)).toList();
  }

  Future<List<CustomTag>> getAllCustomTags() async {
    final db = await instance.database;
    final maps = await db.rawQuery('''
      SELECT id, category_id, name, created_at, updated_at, is_deleted
      FROM custom_tags
      WHERE is_deleted = 0
      GROUP BY category_id, lower(trim(name))
      ORDER BY name COLLATE NOCASE ASC
    ''');
    return maps.map((m) => CustomTag.fromMap(m)).toList();
  }

  Future<List<CustomTag>> getAllCustomTagsIncludingDeleted() async {
    final db = await instance.database;
    final maps = await db.query(
      'custom_tags',
      orderBy: 'name COLLATE NOCASE ASC',
    );
    return maps.map((m) => CustomTag.fromMap(m)).toList();
  }

  Future<void> addCustomTag(CustomTag tag) async {
    final trimmedName = tag.name.trim();
    if (trimmedName.isEmpty) return;

    final db = await instance.database;
    final existing = await db.query(
      'custom_tags',
      where: 'category_id = ? AND lower(trim(name)) = lower(?) AND is_deleted = 0',
      whereArgs: [tag.categoryId, trimmedName],
      limit: 1,
    );
    if (existing.isNotEmpty) return;

    final nowUtc = DateTime.now().toUtc().millisecondsSinceEpoch;
    await db.insert(
      'custom_tags',
      {
        'id': tag.id,
        'category_id': tag.categoryId,
        'name': trimmedName,
        'created_at': tag.createdAt,
        'updated_at': nowUtc,
        'is_deleted': 0,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    await markTaxonomyDirty();
  }

  Future<void> batchAddCustomTags(List<CustomTag> tags) async {
    if (tags.isEmpty) return;
    final db = await instance.database;
    final nowUtc = DateTime.now().toUtc().millisecondsSinceEpoch;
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
          'updated_at': nowUtc,
          'is_deleted': 0,
        },
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
    await batch.commit(noResult: true);
    await markTaxonomyDirty();
  }

  Future<void> deleteCustomTag(String tagId) async {
    final db = await instance.database;
    final nowUtc = DateTime.now().toUtc().millisecondsSinceEpoch;
    await db.update(
      'custom_tags',
      {'is_deleted': 1, 'updated_at': nowUtc},
      where: 'id = ?',
      whereArgs: [tagId],
    );
    await markTaxonomyDirty();
  }

  Future<void> renameCustomTag(String tagId, String newName) async {
    final trimmed = newName.trim();
    if (trimmed.isEmpty) return;

    final db = await instance.database;
    await db.transaction((txn) async {
      final tagRows = await txn.query(
        'custom_tags',
        where: 'id = ? AND is_deleted = 0',
        whereArgs: [tagId],
        limit: 1,
      );
      if (tagRows.isEmpty) return;

      final oldName = tagRows.first['name'] as String;
      if (oldName == trimmed) return;

      final nowUtc = DateTime.now().toUtc().millisecondsSinceEpoch;
      await txn.update(
        'custom_tags',
        {'name': trimmed, 'updated_at': nowUtc},
        where: 'id = ?',
        whereArgs: [tagId],
      );

      // Propagate rename to historical entries
      final entryMaps = await txn.query('day_entries', where: 'is_deleted = 0');
      final entries = entryMaps.map((e) => DayEntry.fromMap(e)).toList();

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
    await markTaxonomyDirty();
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

  Future<List<DayEntry>> getAllEntriesIncludingDeleted() async {
    final db = await instance.database;
    final maps = await db.query(
      'day_entries',
      orderBy: 'date DESC',
    );
    return maps.map((e) => DayEntry.fromMap(e)).toList();
  }

  Future<void> resetAllEntriesSyncStatus() async {
    final db = await instance.database;
    await db.rawUpdate('UPDATE day_entries SET is_synced = 0');
  }

  Future<bool> hasUnsyncedChanges() async {
    final db = await instance.database;
    final count = Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM day_entries WHERE is_synced = 0'),
    );
    return (count ?? 0) > 0;
  }

  Future<List<DayEntry>> getUnsyncedEntries() async {
    final db = await instance.database;
    final maps = await db.query(
      'day_entries',
      where: 'is_synced = 0',
    );
    return maps.map((e) => DayEntry.fromMap(e)).toList();
  }

  /// Lightweight check for pending local image uploads without deserializing DayEntry rows.
  Future<bool> hasLocalImageReferences() async {
    final db = await instance.database;
    final rows = await db.query(
      'day_entries',
      columns: ['images'],
      where: 'is_deleted = 0 AND images != ? AND images != ? AND images != ?',
      whereArgs: ['', '[]', 'null'],
    );
    for (final row in rows) {
      final raw = row['images']?.toString() ?? '';
      if (raw.isEmpty || raw == '[]') continue;
      // Fast check: remote URLs contain `/api/`, `http://`, or `https://`; local files are paths
      if (!raw.contains('/api/') && !raw.contains('http://') && !raw.contains('https://')) {
        return true;
      }
      // Mixed list fallback: parse only when row contains remote URLs too
      final trimmed = raw.trim();
      if (trimmed.startsWith('[')) {
        final parts = trimmed.substring(1, trimmed.length - 1).split(',');
        for (final part in parts) {
          final clean = part.trim().replaceAll('"', '');
          if (clean.isNotEmpty &&
              !clean.startsWith('http://') &&
              !clean.startsWith('https://') &&
              !clean.startsWith('/api/')) {
            return true;
          }
        }
      }
    }
    return false;
  }

  Future<List<DayEntry>> getEntriesWithLocalImages() async {
    final db = await instance.database;
    final maps = await db.query(
      'day_entries',
      where: 'images != ? AND images != ? AND images != ?',
      whereArgs: ['', '[]', 'null'],
    );
    final entries = maps.map((e) => DayEntry.fromMap(e)).toList();
    return entries.where((e) {
      return e.images.any((img) =>
          !img.startsWith('http://') &&
          !img.startsWith('https://') &&
          !img.startsWith('/api/'));
    }).toList();
  }

  Future<List<DayEntry>> getEntriesWithLocalAudio() async {
    final db = await instance.database;
    final maps = await db.query(
      'day_entries',
      where: "is_deleted = 0 AND audio_notes != '' AND audio_notes != '[]'",
    );
    final entries = maps.map((e) => DayEntry.fromMap(e)).toList();
    return entries.where((e) {
      return e.audioNotes.any(
        (a) => (a.url == null || a.url!.isEmpty) && a.localPath != null && a.localPath!.isNotEmpty,
      );
    }).toList();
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
    if (remoteEntries.isEmpty) return;
    final db = await instance.database;
    await db.transaction((txn) async {
      // Pre-fetch lightweight (id, date, updated_at) map in 1 query instead of N queries
      final existingRows = await txn.query(
        'day_entries',
        columns: ['id', 'date', 'updated_at'],
      );
      final updatedById = <String, int>{};
      final updatedByDate = <String, int>{};
      for (final row in existingRows) {
        final id = row['id'] as String;
        final date = row['date'] as String;
        final updatedAt = (row['updated_at'] as num?)?.toInt() ?? 0;
        updatedById[id] = updatedAt;
        updatedByDate[date] = updatedAt;
      }

      final batch = txn.batch();
      for (final remote in remoteEntries) {
        final existingUpdated = updatedById[remote.id] ?? updatedByDate[remote.date];
        if (existingUpdated == null || remote.updatedAt >= existingUpdated) {
          if (existingUpdated != null) {
            batch.delete(
              'day_entries',
              where: 'id = ? OR date = ?',
              whereArgs: [remote.id, remote.date],
            );
          }
          batch.insert(
            'day_entries',
            remote.copyWith(isSynced: true, updatedAt: remote.updatedAt).toMap(),
          );
          updatedById[remote.id] = remote.updatedAt;
          updatedByDate[remote.date] = remote.updatedAt;
        }
      }
      await batch.commit(noResult: true);
    });
  }

  Future<void> applyRemoteCategories(List<Map<String, dynamic>> remoteCategories) async {
    if (remoteCategories.isEmpty) return;
    final db = await instance.database;
    await db.transaction((txn) async {
      final existingRows = await txn.query('categories', columns: ['id', 'updated_at']);
      final existingUpdated = <String, int>{
        for (final row in existingRows)
          row['id'] as String: (row['updated_at'] as num?)?.toInt() ?? 0,
      };

      for (final raw in remoteCategories) {
        final id = raw['id']?.toString() ?? '';
        if (id.isEmpty) continue;
        final rawName = raw['name']?.toString() ?? '';
        if (rawName.startsWith('pawenc1:')) {
          continue; // Refuse to write raw ciphertext envelope into local SQLite
        }
        final remoteUpdatedAt = (raw['updated_at'] as num?)?.toInt() ?? 0;
        final localUpdatedAt = existingUpdated[id];
        if (localUpdatedAt != null && remoteUpdatedAt < localUpdatedAt) {
          continue; // Preserve newer local mutation or tombstone (LWW)
        }

        final isDeleted = raw['is_deleted'] == true || raw['is_deleted'] == 1;
        final item = CategoryItem.fromMap({
          ...raw,
          'updated_at': remoteUpdatedAt,
          'is_deleted': isDeleted ? 1 : 0,
        });
        await txn.insert(
          'categories',
          item.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
        if (isDeleted) {
          await txn.update(
            'custom_tags',
            {'is_deleted': 1, 'updated_at': remoteUpdatedAt},
            where: 'category_id = ? AND updated_at <= ?',
            whereArgs: [id, remoteUpdatedAt],
          );
        }
        existingUpdated[id] = remoteUpdatedAt;
      }
    });
  }

  Future<void> applyRemoteTags(List<Map<String, dynamic>> remoteTags) async {
    if (remoteTags.isEmpty) return;
    final db = await instance.database;
    await db.transaction((txn) async {
      final existingRows = await txn.query('custom_tags', columns: ['id', 'updated_at']);
      final existingUpdated = <String, int>{
        for (final row in existingRows)
          row['id'] as String: (row['updated_at'] as num?)?.toInt() ?? 0,
      };

      final batch = txn.batch();
      for (final raw in remoteTags) {
        final id = raw['id']?.toString() ?? '';
        final catId = raw['category_id']?.toString() ?? '';
        final name = (raw['name']?.toString() ?? '').trim();
        if (id.isEmpty || name.isEmpty || catId.isEmpty) continue;

        if (name.startsWith('pawenc1:')) {
          continue; // Refuse to write raw ciphertext envelope into local SQLite
        }
        final createdAt = (raw['created_at'] as num?)?.toInt() ??
            DateTime.now().toUtc().millisecondsSinceEpoch;
        final remoteUpdatedAt = (raw['updated_at'] as num?)?.toInt() ?? createdAt;
        final localUpdatedAt = existingUpdated[id];
        if (localUpdatedAt != null && remoteUpdatedAt < localUpdatedAt) {
          continue; // Preserve newer local mutation or tombstone (LWW)
        }

        final isDeleted = raw['is_deleted'] == true || raw['is_deleted'] == 1;
        if (!isDeleted) {
          // Clear any conflicting active tag with the same name in this category
          batch.delete(
            'custom_tags',
            where: 'category_id = ? AND lower(trim(name)) = lower(?) AND is_deleted = 0 AND id != ?',
            whereArgs: [catId, name, id],
          );
        }
        batch.insert(
          'custom_tags',
          {
            'id': id,
            'category_id': catId,
            'name': name,
            'created_at': createdAt,
            'updated_at': remoteUpdatedAt,
            'is_deleted': isDeleted ? 1 : 0,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
        existingUpdated[id] = remoteUpdatedAt;
      }
      await batch.commit(noResult: true);
    });
  }
}
