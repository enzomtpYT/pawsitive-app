import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:pawsitive/core/database/local_database.dart';
import 'package:pawsitive/features/entry/domain/models/mood_score.dart';
import 'package:pawsitive/features/entry/domain/models/day_entry.dart';
import 'package:pawsitive/features/entry/domain/models/category_item.dart';
import 'package:pawsitive/features/entry/data/repositories/entry_repository.dart';
import 'package:pawsitive/features/entry/data/repositories/tag_repository.dart';
import 'package:pawsitive/features/entry/presentation/extensions/mood_palette_ui.dart';
import 'package:pawsitive/features/entry/data/datasources/backup_service.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    final db = await LocalDatabase.instance.database;
    await db.delete('day_entries');
    await db.delete('custom_tags');
    await db.delete('categories');
  });

  group('Domain Layer Pure Dart & UI Extension Tests', () {
    test('MoodScore has pure Dart ARGB integer colors and correct UI extension mapping', () {
      expect(MoodScore.veryGood.colorValue, 0xFF4CAF50);
      expect(MoodScore.veryBad.colorValue, 0xFF7E57C2);

      // UI extension gives proper Color
      final color = MoodScore.veryGood.defaultColor;
      expect(color.toARGB32(), 0xFF4CAF50);
    });

    test('MoodPalette has pure Dart colorValues and getColorForScore UI extension', () {
      const palette = MoodPalette.classic;
      expect(palette.colorValues.length, 5);
      expect(palette.getColorValueForScore(5), 0xFF4CAF50);

      // UI extension getColorForScore
      final color = palette.getColorForScore(5);
      expect(color.toARGB32(), 0xFF4CAF50);

      final outOfBoundsColor = palette.getColorForScore(99);
      expect(outOfBoundsColor.toARGB32(), 0xFFE0E0E0);
    });

    test('DayEntry correctly serializes, deserializes, and copies images', () {
      final entry = DayEntry(
        date: '2026-10-15',
        score: 5,
        images: ['/data/app/img1.jpg', '/data/app/img2.jpg'],
      );

      expect(entry.images.length, 2);
      expect(entry.images.first, '/data/app/img1.jpg');

      final map = entry.toMap();
      final fromMap = DayEntry.fromMap(map);
      expect(fromMap.images.length, 2);
      expect(fromMap.images[1], '/data/app/img2.jpg');

      final updated = entry.copyWith(images: ['/data/app/img3.jpg']);
      expect(updated.images.length, 1);
      expect(updated.images.first, '/data/app/img3.jpg');
    });
  });

  group('EntryRepository & Soft Deletion Tests', () {
    test('Saving an entry sets isSynced=false and UTC updatedAt', () async {
      final repo = EntryRepository();
      final entry = DayEntry(
        date: '2026-10-15',
        score: 4,
        scores: [4],
        paletteId: 'classic',
        notes: 'Test entry',
      );

      await repo.saveEntry(entry);
      final retrieved = await repo.getEntryByDate('2026-10-15');
      expect(retrieved, isNotNull);
      expect(retrieved!.score, 4);
      expect(retrieved.isSynced, isFalse);
      expect(retrieved.isDeleted, isFalse);
      expect(retrieved.updatedAt, greaterThan(0));
    });

    test('Deleting an entry performs soft deletion (is_deleted=1, is_synced=0)', () async {
      final repo = EntryRepository();
      final entry = DayEntry(
        date: '2026-10-15',
        score: 5,
        scores: [5],
        notes: 'To be soft-deleted',
      );
      await repo.saveEntry(entry);

      // Soft delete
      await repo.deleteEntry('2026-10-15');

      // Standard queries must exclude soft-deleted entries
      final retrieved = await repo.getEntryByDate('2026-10-15');
      expect(retrieved, isNull);

      final allEntries = await repo.getAllEntries();
      expect(allEntries.any((e) => e.date == '2026-10-15'), isFalse);

      // Raw DB inspection confirms record exists with is_deleted=1 and is_synced=0
      final db = await LocalDatabase.instance.database;
      final rawRows = await db.query(
        'day_entries',
        where: 'date = ?',
        whereArgs: ['2026-10-15'],
      );
      expect(rawRows.length, 1);
      expect(rawRows.first['is_deleted'], 1);
      expect(rawRows.first['is_synced'], 0);
    });

    test('Saving and retrieving an entry with photos persists images list', () async {
      final repo = EntryRepository();
      final entry = DayEntry(
        date: '2026-10-16',
        score: 5,
        scores: [5],
        images: ['/storage/img1.jpg', '/storage/img2.jpg'],
      );
      await repo.saveEntry(entry);

      final retrieved = await repo.getEntryByDate('2026-10-16');
      expect(retrieved, isNotNull);
      expect(retrieved!.images.length, 2);
      expect(retrieved.images, contains('/storage/img1.jpg'));
      expect(retrieved.images, contains('/storage/img2.jpg'));
    });
  });

  group('TagRepository & Transactional Rename Cascade Tests', () {
    test('Renaming a tag propagates to historical entries in a single transaction', () async {
      final entryRepo = EntryRepository();
      final tagRepo = TagRepository();

      // Create category & tag
      final category = CategoryItem(name: 'Activities', type: CategoryType.tags);
      await tagRepo.saveCategory(category);

      final tag = CustomTag(categoryId: category.id, name: 'Jogging');
      await tagRepo.addCustomTag(tag);

      // Create entry with this tag
      final entry = DayEntry(
        date: '2026-10-15',
        score: 4,
        tags: ['Jogging', 'Reading'],
        emotions: ['Energized'],
      );
      await entryRepo.saveEntry(entry);

      // Rename tag 'Jogging' -> 'Morning Run'
      await tagRepo.renameTag(tag.id, 'Morning Run');

      // Verify tag updated
      final updatedTags = await tagRepo.getTagsForCategory(category.id);
      expect(updatedTags.any((t) => t.name == 'Morning Run'), isTrue);
      expect(updatedTags.any((t) => t.name == 'Jogging'), isFalse);

      // Verify entry updated with dirty bit set
      final retrievedEntry = await entryRepo.getEntryByDate('2026-10-15');
      expect(retrievedEntry, isNotNull);
      expect(retrievedEntry!.tags, contains('Morning Run'));
      expect(retrievedEntry.tags, isNot(contains('Jogging')));
      expect(retrievedEntry.isSynced, isFalse);
    });
  });

  group('BackupService Safety Tests', () {
    test('Throws FormatException on invalid non-array JSON', () async {
      final backupService = BackupService();
      expect(
        () => backupService.importFromJson(jsonEncode({'not': 'a list'})),
        throwsA(isA<FormatException>()),
      );
    });
  });
}
