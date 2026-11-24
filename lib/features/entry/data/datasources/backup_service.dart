import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';
import '../../domain/models/day_entry.dart';
import '../../domain/models/category_item.dart';
import '../../../../core/database/local_database.dart';
import '../../../../core/security/biometric_service.dart';

class BackupService {
  final LocalDatabase _localDB = LocalDatabase.instance;

  static final _uuidPattern = RegExp(r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$');
  static bool _isUuid(String str) => _uuidPattern.hasMatch(str.trim());

  static String formatExportDate(String isoDate) {
    final parts = isoDate.split('-');
    if (parts.length != 3) return isoDate;
    final year = parts[0];
    final month = int.tryParse(parts[1])?.toString() ?? parts[1];
    final day = int.tryParse(parts[2])?.toString() ?? parts[2];
    return '$year-$month-$day';
  }

  static String normalizeToIsoDate(String rawDate) {
    final parts = rawDate.split('-');
    if (parts.length != 3) return rawDate;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y != null && m != null && d != null) {
      return '$y-${m.toString().padLeft(2, '0')}-${d.toString().padLeft(2, '0')}';
    }
    return rawDate;
  }

  /// Pick a backup JSON file from the filesystem
  Future<File?> pickBackupFile() async {
    final result = await BiometricService.instance.runWithLockSuppressed(
      () => FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json'],
      ),
    );
    if (result != null && result.files.single.path != null) {
      return File(result.files.single.path!);
    }
    return null;
  }

  /// Browse and select a backup JSON file using native file picker
  Future<int?> pickAndImportBackup({void Function(int current, int total)? onProgress}) async {
    final file = await pickBackupFile();
    if (file != null) {
      final length = await file.length();
      if (length > 25 * 1024 * 1024) {
        throw const FormatException('Selected backup file is too large (maximum allowed size is 25 MB).');
      }
      final content = await file.readAsString();
      return await importFromJson(content, onProgress: onProgress);
    }
    return null;
  }

  Future<String> exportToJson() async {
    final entries = await _localDB.getAllEntries();
    final categories = await _localDB.getAllCategories();
    final catIdToName = <String, String>{};
    for (final c in categories) {
      catIdToName[c.id] = c.name;
    }

    entries.sort((a, b) => a.date.compareTo(b.date));

    final exportList = <Map<String, dynamic>>[];

    for (final entry in entries) {
      final tagsList = <Map<String, dynamic>>[];
      if (entry.tags.isNotEmpty) {
        tagsList.add({
          'type': 'Activities',
          'entries': entry.tags,
        });
      }
      if (entry.emotions.isNotEmpty) {
        tagsList.add({
          'type': 'Emotions',
          'entries': entry.emotions,
        });
      }

      final exportHabits = <String, dynamic>{};
      for (final h in entry.habits.entries) {
        final habitKey = h.key.trim();
        final resolvedName = catIdToName[habitKey] ?? habitKey;
        // Never export raw UUIDs
        if (_isUuid(resolvedName)) continue;
        exportHabits[resolvedName] = h.value;
      }

      exportList.add({
        'date': formatExportDate(entry.date),
        'type': 'MOOD',
        'scores': entry.scores,
        'notes': entry.notes ?? '',
        'tags': tagsList,
        if (exportHabits.isNotEmpty) 'habits': exportHabits,
        if (entry.images.isNotEmpty) 'images': entry.images,
      });
    }

    return Isolate.run(() => const JsonEncoder.withIndent('  ').convert(exportList));
  }

  /// Exports backup to an actual JSON file saved on disk (Downloads or App Documents)
  Future<File> exportToFile() async {
    final jsonContent = await exportToJson();
    final now = DateTime.now().toUtc();
    final timestamp = DateFormat('yyyy-MM-dd_HH-mm-ss').format(now);
    final fileName = 'PAWSITIVE-BACKUP-$timestamp.json';

    Directory? targetDir;
    try {
      final downloadDir = Directory('/storage/emulated/0/Download');
      if (await downloadDir.exists()) {
        targetDir = downloadDir;
      }
    } catch (_) {}

    if (targetDir == null) {
      try {
        targetDir = await getDownloadsDirectory();
      } catch (_) {}
    }

    targetDir ??= await getApplicationDocumentsDirectory();

    File file = File('${targetDir.path}/$fileName');
    try {
      await file.writeAsString(jsonContent);
    } catch (_) {
      final appDocs = await getApplicationDocumentsDirectory();
      file = File('${appDocs.path}/$fileName');
      await file.writeAsString(jsonContent);
    }
    return file;
  }

  Future<int> importFromJson(
    String jsonContent, {
    void Function(int current, int total)? onProgress,
  }) async {
    final decoded = await Isolate.run(() => jsonDecode(jsonContent));
    if (decoded is! List) {
      throw const FormatException('Invalid backup format: expected JSON array of day entries');
    }
    final rawList = decoded;
    final total = rawList.length;
    onProgress?.call(0, total);

    // Load existing categories to match or create
    final existingCategories = await _localDB.getAllCategories();
    final Map<String, CategoryItem> categoryMap = {};
    final Map<String, CategoryItem> categoryByIdMap = {};
    for (final c in existingCategories) {
      categoryMap[c.name.trim().toLowerCase()] = c;
      categoryByIdMap[c.id] = c;
    }

    // Collected tags per category id: Map<categoryId, Set<tagName>>
    final Map<String, Set<String>> categoryTagsMap = {};

    // Pre-load all existing entries for O(1) in-memory resolution instead of 1,700 disk queries
    final existingEntries = await _localDB.getAllEntries();
    final Map<String, DayEntry> existingMap = {
      for (final e in existingEntries) e.date: e,
    };

    final entriesToUpsert = <DayEntry>[];
    int processed = 0;

    for (final item in rawList) {
      processed++;
      if (processed % 20 == 0 || processed == total) {
        onProgress?.call(processed, total);
        await Future<void>.delayed(Duration.zero);
      }
      if (item is! Map<String, dynamic>) continue;

      final rawDate = item['date']?.toString();
      if (rawDate == null || rawDate.isEmpty) continue;
      final isoDate = normalizeToIsoDate(rawDate);

      final rawScores = item['scores'];
      List<int> scores = [];
      if (rawScores is List) {
        scores = rawScores
            .map((s) => s is num ? s.toInt() : int.tryParse(s.toString()))
            .whereType<int>()
            .where((s) => s >= 1 && s <= 5)
            .toList();
      }
      if (scores.isEmpty) {
        scores = [3];
      }

      final notes = item['notes']?.toString();
      final tags = <String>[];
      final emotions = <String>[];

      // Parse tags list
      final rawTags = item['tags'];
      if (rawTags is List) {
        for (final tagObj in rawTags) {
          if (tagObj is Map<String, dynamic>) {
            final type = (tagObj['type']?.toString().trim() ?? '').isNotEmpty
                ? tagObj['type'].toString().trim()
                : 'Activities';
            final typeLower = type.toLowerCase();
            final entries = (tagObj['entries'] as List<dynamic>?)
                    ?.map((e) => e.toString().trim())
                    .where((e) => e.isNotEmpty)
                    .toList() ??
                [];

            // Resolve or auto-create category
            CategoryItem? cat = categoryMap[typeLower];
            if (cat == null) {
              final catId = (typeLower == 'emotions')
                  ? 'cat_emotions'
                  : (typeLower == 'activities' ? 'cat_activities' : const Uuid().v4());
              cat = CategoryItem(
                id: catId,
                name: type,
                type: CategoryType.tags,
                sortOrder: categoryMap.length,
              );
              await _localDB.upsertCategory(cat);
              categoryMap[typeLower] = cat;
              categoryByIdMap[cat.id] = cat;
            }

            categoryTagsMap.putIfAbsent(cat.id, () => <String>{}).addAll(entries);

            if (typeLower == 'emotions') {
              emotions.addAll(entries);
            } else {
              tags.addAll(entries);
            }
          }
        }
      }

      // Parse habits map
      final habitsMap = <String, double>{};
      final rawHabits = item['habits'];
      if (rawHabits is Map) {
        for (final entry in rawHabits.entries) {
          final rawHabitKey = entry.key.toString().trim();
          final val = (entry.value as num?)?.toDouble() ?? 0.0;
          if (rawHabitKey.isEmpty) continue;

          String resolvedHabitName = rawHabitKey;
          if (categoryByIdMap.containsKey(rawHabitKey)) {
            resolvedHabitName = categoryByIdMap[rawHabitKey]!.name;
          } else if (_isUuid(rawHabitKey)) {
            // Unrecognized raw UUID from legacy data - skip creating a category with UUID name
            continue;
          }

          habitsMap[resolvedHabitName] = val;

          // Auto-detect and create habit category if missing
          final habitKeyLower = resolvedHabitName.toLowerCase();
          if (!categoryMap.containsKey(habitKeyLower)) {
            final formattedName = resolvedHabitName.length > 1
                ? '${resolvedHabitName[0].toUpperCase()}${resolvedHabitName.substring(1)}'
                : resolvedHabitName.toUpperCase();
            final habitCat = CategoryItem(
              name: formattedName,
              type: CategoryType.counter,
              unit: habitKeyLower.contains('min') || habitKeyLower.contains('time') ? 'min' : 'count',
              sortOrder: categoryMap.length,
            );
            await _localDB.upsertCategory(habitCat);
            categoryMap[habitKeyLower] = habitCat;
            categoryByIdMap[habitCat.id] = habitCat;
          }
        }
      }

      final rawImages = item['images'];
      List<String> images = [];
      if (rawImages is List) {
        images = rawImages.map((e) => e.toString()).toList();
      }

      final existing = existingMap[isoDate];
      final dayEntry = DayEntry(
        id: existing?.id ?? const Uuid().v4(),
        userId: existing?.userId,
        date: isoDate,
        score: scores.last,
        scores: scores,
        paletteId: existing?.paletteId ?? 'classic',
        notes: (notes != null && notes.isNotEmpty) ? notes : existing?.notes,
        tags: tags.isNotEmpty ? tags : (existing?.tags ?? []),
        emotions: emotions.isNotEmpty ? emotions : (existing?.emotions ?? []),
        images: images.isNotEmpty ? images : (existing?.images ?? []),
        habits: habitsMap.isNotEmpty ? habitsMap : (existing?.habits ?? {}),
        createdAt: existing?.createdAt,
        updatedAt: DateTime.now().toUtc().millisecondsSinceEpoch,
        isSynced: false,
      );

      entriesToUpsert.add(dayEntry);
      existingMap[isoDate] = dayEntry;
    }

    // High performance batch insert for all entries
    await _localDB.batchUpsertEntries(entriesToUpsert);

    // High performance batch insert for all discovered custom tags
    final tagsToInsert = <CustomTag>[];
    for (final entry in categoryTagsMap.entries) {
      final catId = entry.key;
      for (final tagName in entry.value) {
        tagsToInsert.add(CustomTag(categoryId: catId, name: tagName));
      }
    }
    await _localDB.batchAddCustomTags(tagsToInsert);

    return entriesToUpsert.length;
  }
}
