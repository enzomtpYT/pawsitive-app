import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import '../../domain/models/day_entry.dart';
import '../../domain/models/category_item.dart';
import '../../domain/models/mood_score.dart';
import '../../../reminders/domain/models/reminder.dart';
import '../../../../core/database/local_database.dart';
import '../../../../core/network/sync_service.dart';
import '../../../../core/notifications/reminder_service.dart';
import '../../../../core/security/biometric_service.dart';
import '../../../../core/security/media_path_guard.dart';
import 'custom_palette_service.dart';

class BackupService {
  static const int maxImportFileBytes = 25 * 1024 * 1024;
  static const MethodChannel _filesChannel =
      MethodChannel('com.enzomtp.pawsitive/files');

  final LocalDatabase _localDB = LocalDatabase.instance;
  final CustomPaletteService _paletteService = CustomPaletteService();
  final ReminderService _reminderService = ReminderService.instance;

  static final _uuidPattern = RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
  );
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
  Future<int?> pickAndImportBackup({
    void Function(int current, int total)? onProgress,
  }) async {
    final file = await pickBackupFile();
    if (file != null) {
      final length = await file.length();
      if (length > maxImportFileBytes) {
        throw const FormatException(
          'Selected backup file is too large (maximum allowed size is 25 MB).',
        );
      }
      final content = await file.readAsString();
      return await importFromJson(content, onProgress: onProgress);
    }
    return null;
  }

  /// Exports legacy V1 standard JSON array (100% compatible with portable mood backup format).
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

  /// Exports complete V2 Pawsitive backup envelope including entries, categories,
  /// custom tags, custom palettes, reminders, and non-sensitive appearance settings.
  Future<String> exportToV2Json() async {
    final entries = await _localDB.getAllEntries();
    entries.sort((a, b) => a.date.compareTo(b.date));
    final categories = await _localDB.getAllCategories();
    final customTags = await _localDB.getAllCustomTags();
    final customPalettes = await _paletteService.loadCustomPalettes();
    final reminders = await _reminderService.getReminders();

    String themeMode = 'system';
    bool isAmoled = false;
    String activePaletteId = 'classic';
    try {
      final prefs = await SharedPreferences.getInstance();
      final rawMode = prefs.getString('app_theme_mode') ?? 'system';
      isAmoled = rawMode == 'amoled';
      themeMode = isAmoled ? 'dark' : rawMode;
      activePaletteId = prefs.getString('active_palette_id') ?? 'classic';
    } catch (_) {}

    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    final envelope = <String, dynamic>{
      'version': 2,
      'exported_at': nowMs,
      'settings': {
        'theme_mode': themeMode,
        'is_amoled': isAmoled,
        'active_palette_id': activePaletteId,
      },
      'categories': categories
          .map((c) => {
                'id': c.id,
                'name': c.name,
                'type': c.type.id,
                'unit': c.unit,
                'goal_value': c.goalValue,
                'goal_period': c.goalPeriod,
                'sort_order': c.sortOrder,
                'updated_at': c.updatedAt,
                'is_deleted': false,
              })
          .toList(),
      'custom_tags': customTags
          .map((t) => {
                'id': t.id,
                'category_id': t.categoryId,
                'name': t.name,
                'created_at': t.createdAt,
                'updated_at': t.updatedAt,
                'is_deleted': false,
              })
          .toList(),
      'custom_palettes': customPalettes
          .map((pal) => {
                'id': pal.id,
                'name': pal.name,
                'colors': pal.colorValues,
                'is_custom': pal.isCustom,
                'updated_at': pal.updatedAt,
                'is_deleted': false,
              })
          .toList(),
      'reminders': reminders
          .map((r) => {
                'id': r.id,
                'hour': r.hour,
                'minute': r.minute,
                'message': r.effectiveMessage,
                'is_enabled': r.isEnabled,
                'days': r.days,
                'skip_if_logged': r.skipIfLogged,
                'updated_at': r.updatedAt,
                'is_deleted': false,
              })
          .toList(),
      'entries': entries
          .map((e) => {
                'id': e.id,
                'date': e.date,
                'score': e.score,
                'scores': e.scores,
                'score_timestamps': e.scoreTimestamps,
                'palette_id': e.paletteId,
                'notes': e.notes,
                'tags': e.tags,
                'emotions': e.emotions,
                'images': e.images,
                'audio_notes': e.audioNotes.map((a) => a.toMap()).toList(),
                'habits': e.habits,
                'health_metrics': e.healthMetrics,
                'created_at': e.createdAt,
                'updated_at': e.updatedAt,
                'is_deleted': false,
              })
          .toList(),
    };

    return Isolate.run(() => const JsonEncoder.withIndent('  ').convert(envelope));
  }

  /// Exports backup into a Scoped-Storage-safe `<appDocs>/exports/` file
  /// (ready for Android `FileProvider` Share Sheet or local backup inspection).
  Future<File> exportToFile({bool v2 = true}) async {
    final jsonContent = v2 ? await exportToV2Json() : await exportToJson();
    final now = DateTime.now().toUtc();
    final timestamp = DateFormat('yyyy-MM-dd_HH-mm-ss').format(now);
    final suffix = v2 ? 'V2' : 'V1';
    final fileName = 'PAWSITIVE-BACKUP-$suffix-$timestamp.json';

    final appDocs = await getApplicationDocumentsDirectory();
    final exportsDir = Directory(p.join(appDocs.path, 'exports'));
    if (!await exportsDir.exists()) {
      await exportsDir.create(recursive: true);
    }

    final file = File(p.join(exportsDir.path, fileName));
    await file.writeAsString(jsonContent);
    return file;
  }

  /// Launches the native Android Share Sheet using `FileProvider` for a previously exported file.
  Future<bool> shareBackupFile(File file) async {
    try {
      final result = await BiometricService.instance.runWithLockSuppressed(
        () => _filesChannel.invokeMethod<bool>('shareFile', {
          'path': file.path,
          'mimeType': 'application/json',
          'title': 'Share Pawsitive Backup',
        }),
      );
      return result ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// Saves a backup using Android Storage Access Framework (`ACTION_CREATE_DOCUMENT`).
  /// Returns `true` if saved via SAF, `false` if cancelled or unsupported.
  Future<bool> saveBackupViaSaf({bool v2 = true}) async {
    final jsonContent = v2 ? await exportToV2Json() : await exportToJson();
    final now = DateTime.now().toUtc();
    final timestamp = DateFormat('yyyy-MM-dd_HH-mm-ss').format(now);
    final suffix = v2 ? 'V2' : 'V1';
    final fileName = 'PAWSITIVE-BACKUP-$suffix-$timestamp.json';

    try {
      final saved = await BiometricService.instance.runWithLockSuppressed(
        () => _filesChannel.invokeMethod<bool>('saveFileSaf', {
          'fileName': fileName,
          'content': jsonContent,
          'mimeType': 'application/json',
        }),
      );
      return saved ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// Auto-detects and imports either a V2 full backup envelope (`Map` with `version: 2`)
  /// or a legacy V1 standard JSON array (`List`).
  Future<int> importFromJson(
    String jsonContent, {
    void Function(int current, int total)? onProgress,
    String? entryImagesDirOverride,
    String? configuredBaseUrlOverride,
  }) async {
    final decoded = await Isolate.run(() => jsonDecode(jsonContent));

    String configuredBaseUrl = configuredBaseUrlOverride ?? '';
    if (configuredBaseUrlOverride == null) {
      try {
        configuredBaseUrl = await SyncService.instance.getBaseUrl();
      } catch (_) {
        configuredBaseUrl = '';
      }
    }

    if (decoded is Map<String, dynamic>) {
      return _importV2Envelope(
        decoded,
        onProgress: onProgress,
        entryImagesDirOverride: entryImagesDirOverride,
        configuredBaseUrl: configuredBaseUrl,
      );
    }

    if (decoded is! List) {
      throw const FormatException(
        'Invalid backup format: expected V2 backup object or JSON array of day entries',
      );
    }

    return _importV1Array(
      decoded,
      onProgress: onProgress,
      entryImagesDirOverride: entryImagesDirOverride,
      configuredBaseUrl: configuredBaseUrl,
    );
  }

  Future<int> _importV2Envelope(
    Map<String, dynamic> envelope, {
    void Function(int current, int total)? onProgress,
    String? entryImagesDirOverride,
    required String configuredBaseUrl,
  }) async {
    final rawEntries = envelope['entries'];
    if (rawEntries is! List) {
      throw const FormatException('Invalid V2 backup format: missing "entries" list');
    }

    // 1. Categories
    final rawCategories = envelope['categories'];
    if (rawCategories is List) {
      for (final item in rawCategories) {
        if (item is! Map<String, dynamic>) continue;
        final isDeleted = item['is_deleted'] == true || item['is_deleted'] == 1;
        if (isDeleted) continue;
        final name = (item['name']?.toString() ?? '').trim();
        if (name.isEmpty || _isUuid(name) || name.startsWith('pawenc1:')) continue;
        await _localDB.upsertCategory(CategoryItem.fromMap(item));
      }
    }

    // 2. Custom Tags
    final rawTags = envelope['custom_tags'];
    if (rawTags is List) {
      final tagsToInsert = <CustomTag>[];
      for (final item in rawTags) {
        if (item is! Map<String, dynamic>) continue;
        final isDeleted = item['is_deleted'] == true || item['is_deleted'] == 1;
        if (isDeleted) continue;
        final name = (item['name']?.toString() ?? '').trim();
        final catId = (item['category_id']?.toString() ?? '').trim();
        if (name.isEmpty || catId.isEmpty || name.startsWith('pawenc1:')) continue;
        tagsToInsert.add(CustomTag.fromMap(item));
      }
      if (tagsToInsert.isNotEmpty) {
        await _localDB.batchAddCustomTags(tagsToInsert);
      }
    }

    // 3. Custom Palettes
    final rawPalettes = envelope['custom_palettes'];
    if (rawPalettes is List) {
      for (final item in rawPalettes) {
        if (item is! Map<String, dynamic>) continue;
        final isDeleted = item['is_deleted'] == true || item['is_deleted'] == 1;
        if (isDeleted) continue;
        final colors = item['colors'];
        if (colors is! List || colors.length < 5) continue;
        await _paletteService.saveCustomPalette(MoodPalette.fromMap(item));
      }
    }

    // 4. Reminders
    final rawReminders = envelope['reminders'];
    if (rawReminders is List) {
      for (final item in rawReminders) {
        if (item is! Map<String, dynamic>) continue;
        final isDeleted = item['is_deleted'] == true || item['is_deleted'] == 1;
        if (isDeleted) continue;
        final msg = item['message']?.toString() ?? '';
        if (msg.startsWith('pawenc1:')) continue;
        await _reminderService.saveReminder(Reminder.fromJson(item));
      }
    }

    // 5. Non-biometric appearance settings (never let backup alter biometric lock!)
    final rawSettings = envelope['settings'];
    if (rawSettings is Map<String, dynamic>) {
      try {
        final prefs = await SharedPreferences.getInstance();
        final isAmoled = rawSettings['is_amoled'] == true;
        if (isAmoled) {
          await prefs.setString('app_theme_mode', 'amoled');
        } else if (rawSettings['theme_mode'] is String) {
          await prefs.setString('app_theme_mode', rawSettings['theme_mode'] as String);
        }
        if (rawSettings['active_palette_id'] is String &&
            (rawSettings['active_palette_id'] as String).isNotEmpty) {
          await prefs.setString(
            'active_palette_id',
            rawSettings['active_palette_id'] as String,
          );
        }
        await prefs.setInt('settings_updated_at', DateTime.now().toUtc().millisecondsSinceEpoch);
        await prefs.setBool('settings_is_synced', false);
      } catch (_) {}
    }

    // 6. Entries (marked isSynced: false so offline imports push on next sync)
    final existingEntries = await _localDB.getAllEntries();
    final existingMap = <String, DayEntry>{for (final e in existingEntries) e.date: e};
    final total = rawEntries.length;
    onProgress?.call(0, total);

    final entriesToUpsert = <DayEntry>[];
    int processed = 0;

    for (final item in rawEntries) {
      processed++;
      if (processed % 20 == 0 || processed == total) {
        onProgress?.call(processed, total);
        await Future<void>.delayed(Duration.zero);
      }
      if (item is! Map<String, dynamic>) continue;
      if (item['is_deleted'] == true || item['is_deleted'] == 1) continue;

      final rawDate = item['date']?.toString();
      if (rawDate == null || rawDate.isEmpty) continue;
      final isoDate = normalizeToIsoDate(rawDate);

      final parsed = DayEntry.fromJson({
        ...item,
        'id': existingMap[isoDate]?.id ?? item['id'] ?? const Uuid().v4(),
        'date': isoDate,
      });

      final safeImages = await MediaPathGuard.sanitizeImageReferences(
        parsed.images,
        entryImagesDirOverride: entryImagesDirOverride,
        configuredBaseUrl: configuredBaseUrl,
      );

      final audioDir = await MediaPathGuard.resolveEntryAudioDirPath();
      final safeAudioNotes = parsed.audioNotes.map((a) {
        String? safeUrl;
        if (a.url != null &&
            a.url!.isNotEmpty &&
            MediaPathGuard.isAllowedRemoteAudioUrl(a.url!, configuredBaseUrl)) {
          safeUrl = MediaPathGuard.stripAccessTokenQuery(a.url!);
        }
        String? safeLocal;
        if (audioDir != null &&
            a.localPath != null &&
            a.localPath!.isNotEmpty &&
            MediaPathGuard.isPathWithinEntryAudio(a.localPath!, audioDir)) {
          safeLocal = p.canonicalize(a.localPath!);
        }
        return AudioAttachment(
          id: a.id,
          durationMs: a.durationMs,
          transcript: a.transcript,
          mimeType: a.mimeType,
          url: safeUrl,
          localPath: safeLocal,
          createdAt: a.createdAt,
        );
      }).toList();

      final dayEntry = parsed.copyWith(
        images: safeImages,
        audioNotes: safeAudioNotes,
        isSynced: false,
        updatedAt: DateTime.now().toUtc().millisecondsSinceEpoch,
      );
      entriesToUpsert.add(dayEntry);
      existingMap[isoDate] = dayEntry;
    }

    await _localDB.batchUpsertEntries(entriesToUpsert);
    await LocalDatabase.markTaxonomyDirty();
    return entriesToUpsert.length;
  }

  Future<int> _importV1Array(
    List<dynamic> rawList, {
    void Function(int current, int total)? onProgress,
    String? entryImagesDirOverride,
    required String configuredBaseUrl,
  }) async {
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

    // Pre-load all existing entries for O(1) in-memory resolution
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
            continue;
          }

          habitsMap[resolvedHabitName] = val;

          final habitKeyLower = resolvedHabitName.toLowerCase();
          if (!categoryMap.containsKey(habitKeyLower)) {
            final formattedName = resolvedHabitName.length > 1
                ? '${resolvedHabitName[0].toUpperCase()}${resolvedHabitName.substring(1)}'
                : resolvedHabitName.toUpperCase();
            final habitCat = CategoryItem(
              name: formattedName,
              type: CategoryType.counter,
              unit: habitKeyLower.contains('min') || habitKeyLower.contains('time')
                  ? 'min'
                  : 'count',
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
        images = await MediaPathGuard.sanitizeImageReferences(
          rawImages.map((e) => e.toString()).toList(),
          entryImagesDirOverride: entryImagesDirOverride,
          configuredBaseUrl: configuredBaseUrl,
        );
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

    await _localDB.batchUpsertEntries(entriesToUpsert);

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
