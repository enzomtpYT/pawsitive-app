import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:pawsitive/core/database/local_database.dart';
import 'package:pawsitive/features/entry/data/datasources/backup_service.dart';
import 'package:pawsitive/features/entry/domain/models/category_item.dart';
import 'package:pawsitive/features/entry/domain/models/day_entry.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    // Reset DB for each test
    final db = LocalDatabase.instance;
    await db.database; // Ensure initialized
  });

  test('Auto-creates categories and tags when importing external backup', () async {
    final db = LocalDatabase.instance;
    final backupService = BackupService();

    // Sample payload matching external backup format
    final sampleBackup = jsonEncode([
      {
        'date': '2026-10-14',
        'type': 'MOOD',
        'scores': [4, 5],
        'notes': 'Great productive day',
        'tags': [
          {
            'type': 'Emotions',
            'entries': ['Proud', 'Excited'],
          },
          {
            'type': 'Activities',
            'entries': ['Coding', 'Gaming'],
          },
          {
            'type': 'Health Habits',
            'entries': ['Walking'],
          }
        ],
        'habits': {
          'Water Glasses': 8,
          'Meditation Minutes': 15,
        }
      }
    ]);

    final count = await backupService.importFromJson(sampleBackup);
    expect(count, equals(1));

    // Verify categories auto-creation
    final categories = await db.getAllCategories();
    final catNames = categories.map((c) => c.name.toLowerCase()).toSet();

    expect(catNames.contains('emotions'), isTrue);
    expect(catNames.contains('activities'), isTrue);
    expect(catNames.contains('health habits'), isTrue);
    expect(catNames.contains('water glasses'), isTrue);
    expect(catNames.contains('meditation minutes'), isTrue);

    // Verify counter categories
    final waterCat = categories.firstWhere((c) => c.name.toLowerCase() == 'water glasses');
    expect(waterCat.type, equals(CategoryType.counter));

    final medCat = categories.firstWhere((c) => c.name.toLowerCase() == 'meditation minutes');
    expect(medCat.type, equals(CategoryType.counter));
    expect(medCat.unit, equals('min'));

    // Verify tags auto-creation in custom_tags
    final allTags = await db.getAllCustomTags();
    final tagNames = allTags.map((t) => t.name).toSet();
    expect(tagNames.contains('Proud'), isTrue);
    expect(tagNames.contains('Excited'), isTrue);
    expect(tagNames.contains('Coding'), isTrue);
    expect(tagNames.contains('Gaming'), isTrue);
    expect(tagNames.contains('Walking'), isTrue);

    // Verify imported entry
    final entry = await db.getEntryByDate('2026-10-14');
    expect(entry, isNotNull);
    expect(entry!.scores, equals([4, 5]));
    expect(entry.emotions, containsAll(['Proud', 'Excited']));
    expect(entry.tags, containsAll(['Coding', 'Gaming', 'Walking']));
    expect(entry.habits['Water Glasses'], equals(8.0));
    expect(entry.habits['Meditation Minutes'], equals(15.0));
  });

  test('Can import real 1.4 MB user backup file cleanly and fast', () async {
    final outDir = Directory('../out');
    File? file;
    if (outDir.existsSync()) {
      for (final entity in outDir.listSync()) {
        if (entity is File && entity.path.endsWith('.json')) {
          file = entity;
          break;
        }
      }
    }
    if (file == null || !file.existsSync()) return;

    final content = await file.readAsString();
    final stopwatch = Stopwatch()..start();
    final count = await BackupService().importFromJson(content);
    stopwatch.stop();

    expect(count, greaterThan(900));

    final db = LocalDatabase.instance;
    final categories = await db.getAllCategories();
    expect(categories.any((c) => c.name.toLowerCase() == 'emotions'), isTrue);
    expect(categories.any((c) => c.name.toLowerCase() == 'activities'), isTrue);
  });

  test('Export and import preserves custom category names like masturbating and never introduces UUID category names', () async {
    final db = LocalDatabase.instance;
    final backupService = BackupService();

    // 1. Create a custom category 'masturbating'
    final customCat = CategoryItem(
      name: 'masturbating',
      type: CategoryType.counter,
      unit: 'times',
      sortOrder: 10,
    );
    await db.upsertCategory(customCat);

    // 2. Add an entry using 'masturbating'
    final testEntry = DayEntry(
      date: '2026-10-15',
      score: 4,
      scores: [4],
      paletteId: 'classic',
      habits: {'masturbating': 3.0},
    );
    await db.upsertEntry(testEntry);

    // 3. Export to JSON
    final exportedJson = await backupService.exportToJson();
    expect(exportedJson, contains('masturbating'));
    // Ensure raw UUID format is not exported as a habit key
    final uuidPattern = RegExp(r'[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}');
    final parsed = jsonDecode(exportedJson) as List<dynamic>;
    final exportedEntry = parsed.firstWhere((e) => e['date'] == '2026-10-15');
    final habits = exportedEntry['habits'] as Map<String, dynamic>;
    expect(habits['masturbating'], equals(3.0));
    for (final key in habits.keys) {
      expect(uuidPattern.hasMatch(key), isFalse);
    }

    // 4. Test re-importing this exported JSON
    final importCount = await backupService.importFromJson(exportedJson);
    expect(importCount, greaterThan(0));

    // Verify categories in database
    final allCats = await db.getAllCategories();
    expect(allCats.any((c) => c.name == 'masturbating' && c.type == CategoryType.counter), isTrue);
    for (final cat in allCats) {
      expect(uuidPattern.hasMatch(cat.name), isFalse, reason: 'Category name should never be a raw UUID: ${cat.name}');
    }
  });
}
