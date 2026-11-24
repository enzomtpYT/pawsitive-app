import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../features/entry/data/datasources/custom_palette_service.dart';
import '../../features/entry/domain/models/category_item.dart';
import '../../features/entry/domain/models/day_entry.dart';
import '../../features/entry/domain/models/mood_score.dart';
import '../../features/reminders/domain/models/reminder.dart';
import '../crypto/e2ee_service.dart';
import '../database/local_database.dart';
import '../notifications/reminder_service.dart';

enum ServerCompatibilityStatus {
  match,
  compatible,
  incompatible,
  offline,
}

class ServerCompatibilityResult {
  final bool reachable;
  final String? serverVersion;
  final int? protocolVersion;
  final String? minClientVersion;
  final ServerCompatibilityStatus status;
  final String details;

  const ServerCompatibilityResult({
    required this.reachable,
    this.serverVersion,
    this.protocolVersion,
    this.minClientVersion,
    required this.status,
    required this.details,
  });
}

class SyncResult {
  final bool success;
  final int entriesPushed;
  final int entriesPulled;
  final bool otherChanges;

  const SyncResult({
    required this.success,
    this.entriesPushed = 0,
    this.entriesPulled = 0,
    this.otherChanges = false,
  });

  bool get hasChanges => entriesPushed > 0 || entriesPulled > 0 || otherChanges;
}

class SyncService {
  static final SyncService instance = SyncService();

  static const String _defaultBaseUrl = ''; // Configured by user in Settings
  static const String _keyToken = 'auth_jwt_token';
  static const String _keyBaseUrl = 'backend_base_url';
  static const String _keyLastSync = 'last_sync_timestamp';

  final LocalDatabase _localDB = LocalDatabase.instance;
  final CustomPaletteService _paletteService = CustomPaletteService();
  final ReminderService _reminderService = ReminderService.instance;
  final http.Client _sharedClient = http.Client();

  static String _normalizeUrl(String url) {
    var trimmed = url.trim();
    while (trimmed.endsWith('/')) {
      trimmed = trimmed.substring(0, trimmed.length - 1);
    }
    return trimmed;
  }

  Future<String> getBaseUrl() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyBaseUrl) ?? _defaultBaseUrl;
  }

  Future<void> setBaseUrl(String url) async {
    final prefs = await SharedPreferences.getInstance();
    final normalized = _normalizeUrl(url);
    final prev = _normalizeUrl(prefs.getString(_keyBaseUrl) ?? '');
    await prefs.setString(_keyBaseUrl, normalized);
    if (prev.isNotEmpty && prev != normalized) {
      await resetSyncState();
    }
  }

  Future<String?> getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyToken);
  }

  Future<void> setToken(String token) async {
    final prefs = await SharedPreferences.getInstance();
    final trimmed = token.trim();
    final prev = (prefs.getString(_keyToken) ?? '').trim();
    await prefs.setString(_keyToken, trimmed);
    if (prev.isNotEmpty && prev != trimmed) {
      await resetSyncState();
    }
  }

  Future<int> getLastSync() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_keyLastSync) ?? 0;
  }

  Future<void> setLastSync(int timestamp) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_keyLastSync, timestamp);
  }

  Future<void> resetSyncState() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_keyLastSync, 0);
    await prefs.setBool('settings_is_synced', false);
    await _localDB.resetAllEntriesSyncStatus();
  }

  Future<void> clearAuth() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyToken);
    await resetSyncState();
  }

  Future<String?> uploadEntryPhoto(File photoFile, {String? entryId}) async {
    final token = await getToken();
    if (token == null || token.isEmpty) return null;
    final baseUrl = _normalizeUrl(await getBaseUrl());
    if (baseUrl.isEmpty) return null;

    try {
      final rootUrl = baseUrl.endsWith('/api/v1')
          ? baseUrl.substring(0, baseUrl.length - 7)
          : baseUrl.endsWith('/api/v1/')
              ? baseUrl.substring(0, baseUrl.length - 8)
              : baseUrl;
      final uri = Uri.parse('$rootUrl/api/v1/media/photos');
      final request = http.MultipartRequest('POST', uri);
      request.headers['Authorization'] = 'Bearer $token';
      if (entryId != null) {
        request.fields['entry_id'] = entryId;
      }

      if (E2eeService.instance.status != VaultStatus.off && E2eeService.instance.isUnlocked) {
        final clearBytes = await photoFile.readAsBytes();
        final encBytes = await E2eeService.instance.encryptPhotoBytes(clearBytes);
        request.files.add(http.MultipartFile.fromBytes('file', encBytes, filename: 'photo.bin'));
      } else {
        request.files.add(await http.MultipartFile.fromPath('file', photoFile.path));
      }

      final streamedResponse = await request.send().timeout(const Duration(seconds: 30));
      final response = await http.Response.fromStream(streamedResponse);
      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        return data['download_url'] as String?;
      }
    } catch (_) {}
    return null;
  }

  Future<SyncResult> syncNow({http.Client? client, bool forceFullSync = false}) async {
    final token = await getToken();
    if (token == null || token.isEmpty) {
      // Offline / not authenticated yet
      return const SyncResult(success: false);
    }

    final baseUrl = _normalizeUrl(await getBaseUrl());
    if (baseUrl.isEmpty) {
      return const SyncResult(success: false);
    }

    if (forceFullSync) {
      await resetSyncState();
    }

    final httpClient = client ?? _sharedClient;

    final prefs = await SharedPreferences.getInstance();
    final lastSync = prefs.getInt(_keyLastSync) ?? 0;
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;

    try {
      // Refresh vault status from server if configured
      await E2eeService.instance.checkServerRegistry(baseUrl: baseUrl, token: token);
      final isVaultActive = E2eeService.instance.status != VaultStatus.off;
      final isVaultUnlocked = E2eeService.instance.isUnlocked;

      // 0. Auto-upload any entries with local image paths to server media storage
      final entriesWithLocalImages = await _localDB.getEntriesWithLocalImages();
      bool localPhotosUploaded = false;
      if (entriesWithLocalImages.isNotEmpty) {
        try {
          final appDir = await getApplicationDocumentsDirectory();
          final imgDir = Directory(p.join(appDir.path, 'entry_images'));
          if (!await imgDir.exists()) {
            await imgDir.create(recursive: true);
          }

          for (final entry in entriesWithLocalImages) {
            final updatedImages = <String>[];
            bool entryChanged = false;

            for (final img in entry.images) {
              if (!img.startsWith('http://') &&
                  !img.startsWith('https://') &&
                  !img.startsWith('/api/')) {
                final file = File(img);
                if (await file.exists()) {
                  final downloadUrl = await uploadEntryPhoto(file, entryId: entry.id);
                  if (downloadUrl != null && downloadUrl.isNotEmpty) {
                    final photoId = downloadUrl.split('/').last.split('?').first;
                    final cachedTarget = p.join(imgDir.path, '$photoId.jpg');
                    if (file.path != cachedTarget && !File(cachedTarget).existsSync()) {
                      try {
                        await file.copy(cachedTarget);
                      } catch (_) {}
                    }
                    updatedImages.add(downloadUrl);
                    entryChanged = true;
                    localPhotosUploaded = true;
                  } else {
                    updatedImages.add(img);
                  }
                } else {
                  updatedImages.add(img);
                }
              } else {
                updatedImages.add(img);
              }
            }

            if (entryChanged) {
              final updatedEntry = entry.copyWith(
                images: updatedImages,
                isSynced: false,
                updatedAt: entry.updatedAt,
              );
              await _localDB.upsertEntry(updatedEntry);
            }
          }
        } catch (_) {}
      }

      // 1. PUSH local state (entries, categories, custom tags, palettes, reminders, settings)
      final unsynced = forceFullSync
          ? await _localDB.getAllEntriesIncludingDeleted()
          : await _localDB.getUnsyncedEntries();
      final isTaxonomyDirty = prefs.getBool('taxonomy_is_dirty') ?? false;
      final shouldPushTaxonomy = lastSync == 0 || forceFullSync || isTaxonomyDirty;

      final categories = shouldPushTaxonomy ? await _localDB.getAllCategories() : <CategoryItem>[];
      final customTags = shouldPushTaxonomy ? await _localDB.getAllCustomTags() : <CustomTag>[];
      final customPalettes = shouldPushTaxonomy ? await _paletteService.loadCustomPalettes() : <MoodPalette>[];
      final reminders = shouldPushTaxonomy ? await _reminderService.getReminders() : <Reminder>[];

      final settingsIsSynced = prefs.getBool('settings_is_synced') ?? true;
      final settingsUpdatedAt = prefs.getInt('settings_updated_at') ?? 0;
      final rawThemeMode = prefs.getString('app_theme_mode') ?? 'system';
      final isAmoled = rawThemeMode == 'amoled';
      final normalizedThemeMode = isAmoled ? 'dark' : rawThemeMode;
      final biometricEnabled = prefs.getBool('pref_biometric_lock_enabled') ??
          prefs.getBool('biometric_lock_enabled') ??
          false;

      Map<String, dynamic>? settingsPayload;
      if ((!settingsIsSynced && settingsUpdatedAt > 0) || forceFullSync || lastSync == 0) {
        settingsPayload = {
          'theme_mode': normalizedThemeMode,
          'is_amoled': isAmoled,
          'active_palette_id': prefs.getString('active_palette_id') ?? 'classic',
          'biometric_lock_enabled': biometricEnabled,
          'extra_prefs': <String, dynamic>{},
          'updated_at': settingsUpdatedAt > 0 ? settingsUpdatedAt : 1,
        };
      }

      final taxonomyTimestamp = lastSync == 0 ? 1 : now;

      List<Map<String, dynamic>> outboundEntries = [];
      if (isVaultActive) {
        if (isVaultUnlocked) {
          for (final e in unsynced) {
            final payload = await E2eeService.instance.encryptPayload({
              'score': e.score,
              'scores': e.scores,
              'palette_id': e.paletteId,
              'notes': e.notes,
              'tags': e.tags,
              'emotions': e.emotions,
              'habits': e.habits,
              'images': e.images,
            });
            outboundEntries.add({
              'id': e.id,
              'date': e.date,
              'created_at': e.createdAt,
              'updated_at': e.updatedAt,
              'is_deleted': e.isDeleted,
              'is_encrypted': true,
              'payload': payload,
              'score': 1,
              'scores': jsonEncode([1]),
              'palette_id': 'classic',
              'notes': null,
              'tags': jsonEncode([]),
              'emotions': jsonEncode([]),
              'habits': jsonEncode({}),
              'images': jsonEncode([]),
            });
          }
        } else {
          // Vault is locked on this device: withhold entry pushes rather than leaking plaintext
          outboundEntries = [];
        }
      } else {
        outboundEntries = unsynced.map((e) => e.toJson()).toList();
      }

      final mappedCategories = await Future.wait(categories.map((c) async => {
            'id': c.id,
            'name': (isVaultActive && isVaultUnlocked)
                ? await E2eeService.instance.encryptString(c.name)
                : c.name,
            'type': c.type.id == 'tag' ? 'tags' : c.type.id,
            'unit': c.unit,
            'sort_order': c.sortOrder,
            'updated_at': taxonomyTimestamp,
            'is_deleted': false,
          }));

      final mappedTags = await Future.wait(customTags.map((t) async => {
            'id': t.id,
            'category_id': t.categoryId,
            'name': (isVaultActive && isVaultUnlocked)
                ? await E2eeService.instance.encryptString(t.name)
                : t.name,
            'created_at': t.createdAt,
            'updated_at': t.createdAt,
            'is_deleted': false,
          }));

      final mappedReminders = await Future.wait(reminders.map((r) async => {
            'id': r.id,
            'hour': r.hour,
            'minute': r.minute,
            'message': (isVaultActive && isVaultUnlocked)
                ? await E2eeService.instance.encryptString(r.effectiveMessage)
                : r.effectiveMessage,
            'is_enabled': r.isEnabled,
            'updated_at': taxonomyTimestamp,
            'is_deleted': false,
          }));

      final pushPayload = <String, dynamic>{
        'entries': outboundEntries,
        'categories': mappedCategories,
        'custom_tags': mappedTags,
        'custom_palettes': customPalettes
            .map((p) => {
                  'id': p.id,
                  'name': p.name,
                  'colors': p.colorValues,
                  'is_custom': p.isCustom,
                  'updated_at': taxonomyTimestamp,
                  'is_deleted': false,
                })
            .toList(),
        'reminders': mappedReminders,
        if (settingsPayload != null) 'settings': settingsPayload,
      };

      final pushResponse = await httpClient
          .post(
            Uri.parse('$baseUrl/api/v1/sync/push'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode(pushPayload),
          )
          .timeout(const Duration(seconds: 15));

      int pushedEntriesCount = 0;
      if (pushResponse.statusCode != 200) {
        return const SyncResult(success: false);
      }

      final resData = jsonDecode(pushResponse.body);
      final syncedEntryIds = (resData['synced_entry_ids'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [];
      pushedEntriesCount = syncedEntryIds.length;
      if (syncedEntryIds.isNotEmpty) {
        await _localDB.markEntriesSynced(syncedEntryIds);
      }
      if (settingsPayload != null) {
        await prefs.setBool('settings_is_synced', true);
      }
      if (shouldPushTaxonomy) {
        await prefs.setBool('taxonomy_is_dirty', false);
      }

      // 2. PULL remote updates since last sync cursor
      final pullResponse = await httpClient
          .get(
            Uri.parse('$baseUrl/api/v1/sync/pull?since=$lastSync'),
            headers: {
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(const Duration(seconds: 15));

      if (pullResponse.statusCode != 200) {
        return SyncResult(success: false, entriesPushed: pushedEntriesCount);
      }

      final pullData = jsonDecode(pullResponse.body);

      // Day Entries
      final rawEntries = (pullData['entries'] as List<dynamic>?) ?? [];
      if (rawEntries.isNotEmpty) {
        final List<DayEntry> remoteEntries = [];
        for (final item in rawEntries) {
          final map = item as Map<String, dynamic>;
          final isEncrypted = map['is_encrypted'] == true || map['is_encrypted'] == 1;
          final payload = map['payload'] as String?;
          if (isEncrypted && payload != null) {
            if (!isVaultUnlocked) {
              // Vault is locked on this device: skip to avoid overwriting local plaintext
              continue;
            }
            try {
              final dec = await E2eeService.instance.decryptPayload(payload);
              remoteEntries.add(DayEntry(
                id: map['id'] as String,
                userId: map['user_id'] as String?,
                date: map['date'] as String,
                score: (dec['score'] as num?)?.toInt() ?? 1,
                scores: (dec['scores'] as List<dynamic>?)
                        ?.map((s) => (s as num).toInt())
                        .toList() ??
                    [1],
                paletteId: (dec['palette_id'] as String?) ?? 'classic',
                notes: dec['notes'] as String?,
                tags: (dec['tags'] as List<dynamic>?)
                        ?.map((t) => t.toString())
                        .toList() ??
                    [],
                emotions: (dec['emotions'] as List<dynamic>?)
                        ?.map((e) => e.toString())
                        .toList() ??
                    [],
                images: (dec['images'] as List<dynamic>?)
                        ?.map((i) => i.toString())
                        .toList() ??
                    [],
                habits: (dec['habits'] as Map<String, dynamic>?)?.map(
                        (k, v) => MapEntry(k, (v as num).toDouble())) ??
                    {},
                createdAt: (map['created_at'] as num).toInt(),
                updatedAt: (map['updated_at'] as num).toInt(),
                isSynced: true,
                isDeleted: map['is_deleted'] == true || map['is_deleted'] == 1,
              ));
            } catch (_) {
              continue;
            }
          } else {
            remoteEntries.add(DayEntry.fromJson(map));
          }
        }
        if (remoteEntries.isNotEmpty) {
          await _localDB.applyRemoteEntries(remoteEntries);
        }
      }

      // Self-healing check: if the server has fewer active entries than our local DB
      final totalServerEntries = (pullData['total_server_entries'] as num?)?.toInt();
      if (!forceFullSync && totalServerEntries != null) {
        final allLocalActive = await _localDB.getAllEntries();
        if (allLocalActive.length > totalServerEntries) {
          final allIncludingDeleted = await _localDB.getAllEntriesIncludingDeleted();
          final healEntries = (isVaultActive && isVaultUnlocked)
              ? await Future.wait(allIncludingDeleted.map((e) async {
                  final payload = await E2eeService.instance.encryptPayload({
                    'score': e.score,
                    'scores': e.scores,
                    'palette_id': e.paletteId,
                    'notes': e.notes,
                    'tags': e.tags,
                    'emotions': e.emotions,
                    'habits': e.habits,
                    'images': e.images,
                  });
                  return {
                    'id': e.id,
                    'date': e.date,
                    'created_at': e.createdAt,
                    'updated_at': e.updatedAt,
                    'is_deleted': e.isDeleted,
                    'is_encrypted': true,
                    'payload': payload,
                    'score': 1,
                    'scores': jsonEncode([1]),
                    'palette_id': 'classic',
                    'notes': null,
                    'tags': jsonEncode([]),
                    'emotions': jsonEncode([]),
                    'habits': jsonEncode({}),
                    'images': jsonEncode([]),
                  };
                }))
              : allIncludingDeleted.map((e) => e.toJson()).toList();

          final healResponse = await httpClient
              .post(
                Uri.parse('$baseUrl/api/v1/sync/push'),
                headers: {
                  'Content-Type': 'application/json',
                  'Authorization': 'Bearer $token',
                },
                body: jsonEncode({
                  'entries': healEntries,
                }),
              )
              .timeout(const Duration(seconds: 20));
          if (healResponse.statusCode == 200) {
            final healData = jsonDecode(healResponse.body);
            final healedIds = (healData['synced_entry_ids'] as List<dynamic>?)
                    ?.map((e) => e.toString())
                    .toList() ??
                [];
            if (healedIds.isNotEmpty) {
              await _localDB.markEntriesSynced(healedIds);
            }
          }
        }
      }

      // Categories
      final rawCategories = (pullData['categories'] as List<dynamic>?)
              ?.map((e) => e as Map<String, dynamic>)
              .toList() ??
          [];
      if (rawCategories.isNotEmpty) {
        final processedCategories = <Map<String, dynamic>>[];
        for (final cat in rawCategories) {
          final c = Map<String, dynamic>.from(cat);
          final rawName = c['name'] as String? ?? '';
          if (rawName.startsWith(E2eeService.payloadPrefix)) {
            if (!isVaultUnlocked) {
              continue; // Vault is locked: keep existing local plaintext category
            }
            try {
              final decrypted = await E2eeService.instance.decryptString(rawName);
              if (decrypted.startsWith(E2eeService.payloadPrefix)) {
                continue; // Still encrypted (wrong key or double-wrapped), preserve local
              }
              c['name'] = decrypted;
            } catch (_) {
              continue;
            }
          }
          processedCategories.add(c);
        }
        await _localDB.applyRemoteCategories(processedCategories);
      }

      // Custom Tags
      final rawTags = (pullData['custom_tags'] as List<dynamic>?)
              ?.map((e) => e as Map<String, dynamic>)
              .toList() ??
          [];
      if (rawTags.isNotEmpty) {
        final processedTags = <Map<String, dynamic>>[];
        for (final tag in rawTags) {
          final t = Map<String, dynamic>.from(tag);
          final rawName = t['name'] as String? ?? '';
          if (rawName.startsWith(E2eeService.payloadPrefix)) {
            if (!isVaultUnlocked) {
              continue; // Vault is locked: keep existing local plaintext tag
            }
            try {
              final decrypted = await E2eeService.instance.decryptString(rawName);
              if (decrypted.startsWith(E2eeService.payloadPrefix)) {
                continue; // Still encrypted (wrong key), preserve local
              }
              t['name'] = decrypted;
            } catch (_) {
              continue;
            }
          }
          processedTags.add(t);
        }
        await _localDB.applyRemoteTags(processedTags);
      }

      // Custom Palettes
      final rawPalettes = (pullData['custom_palettes'] as List<dynamic>?)
              ?.map((e) => e as Map<String, dynamic>)
              .toList() ??
          [];
      if (rawPalettes.isNotEmpty) {
        await _paletteService.applyRemotePalettes(rawPalettes);
      }

      // Reminders
      final rawReminders = (pullData['reminders'] as List<dynamic>?)
              ?.map((e) => e as Map<String, dynamic>)
              .toList() ??
          [];
      if (rawReminders.isNotEmpty) {
        final processedReminders = <Map<String, dynamic>>[];
        for (final rem in rawReminders) {
          final r = Map<String, dynamic>.from(rem);
          final rawMsg = r['message'] as String? ?? '';
          if (rawMsg.startsWith(E2eeService.payloadPrefix)) {
            if (!isVaultUnlocked) {
              continue; // Keep local reminder intact
            }
            try {
              final decrypted = await E2eeService.instance.decryptString(rawMsg);
              if (decrypted.startsWith(E2eeService.payloadPrefix)) {
                continue;
              }
              r['message'] = decrypted;
            } catch (_) {
              continue;
            }
          }
          processedReminders.add(r);
        }
        await _reminderService.applyRemoteReminders(processedReminders);
      }

      // User Settings (LWW comparison)
      final rawSettings = pullData['settings'] as Map<String, dynamic>?;
      if (rawSettings != null) {
        final remoteUpdatedAt = (rawSettings['updated_at'] as num?)?.toInt() ?? 0;
        final localUpdatedAt = prefs.getInt('settings_updated_at') ?? 0;
        if (remoteUpdatedAt >= localUpdatedAt) {
          final remoteAmoled = rawSettings['is_amoled'] == true;
          if (remoteAmoled) {
            await prefs.setString('app_theme_mode', 'amoled');
          } else if (rawSettings['theme_mode'] is String) {
            await prefs.setString('app_theme_mode', rawSettings['theme_mode'] as String);
          }
          if (rawSettings['biometric_lock_enabled'] is bool) {
            final lockVal = rawSettings['biometric_lock_enabled'] as bool;
            await prefs.setBool('biometric_lock_enabled', lockVal);
            await prefs.setBool('pref_biometric_lock_enabled', lockVal);
          }
          if (rawSettings['active_palette_id'] is String) {
            await prefs.setString(
              'active_palette_id',
              rawSettings['active_palette_id'] as String,
            );
          }
          await prefs.setInt('settings_updated_at', remoteUpdatedAt);
          await prefs.setBool('settings_is_synced', true);
        }
      }

      final serverTimestamp =
          (pullData['server_timestamp'] as num?)?.toInt() ?? now;
      await prefs.setInt(_keyLastSync, serverTimestamp);

      final otherChanges = rawCategories.isNotEmpty ||
          rawTags.isNotEmpty ||
          rawPalettes.isNotEmpty ||
          rawReminders.isNotEmpty ||
          rawSettings != null ||
          localPhotosUploaded;

      return SyncResult(
        success: true,
        entriesPushed: pushedEntriesCount,
        entriesPulled: rawEntries.length,
        otherChanges: otherChanges,
      );
    } catch (e) {
      // Safe local-first fallback if network is offline or backend unreachable
      return const SyncResult(success: false);
    }
  }

  Future<void> enableJournalEncryption(String passphrase) async {
    final token = await getToken();
    final baseUrl = await getBaseUrl();
    if (token == null || token.isEmpty || baseUrl.isEmpty) {
      throw Exception('Server URL and Auth Token must be configured first');
    }
    await E2eeService.instance.createVault(
      baseUrl: baseUrl,
      token: token,
      passphrase: passphrase,
    );
    await _localDB.resetAllEntriesSyncStatus();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('taxonomy_is_dirty', true);
    await syncNow(forceFullSync: true);
  }

  Future<bool> hasLocalDirtyRecords() async {
    final hasUnsyncedEntries = await _localDB.hasUnsyncedChanges();
    if (hasUnsyncedEntries) return true;

    final hasLocalImages = await _localDB.hasLocalImageReferences();
    if (hasLocalImages) return true;

    final prefs = await SharedPreferences.getInstance();
    final isTaxonomyDirty = prefs.getBool('taxonomy_is_dirty') ?? false;
    if (isTaxonomyDirty) return true;

    final settingsIsSynced = prefs.getBool('settings_is_synced') ?? true;
    final settingsUpdatedAt = prefs.getInt('settings_updated_at') ?? 0;
    if (!settingsIsSynced && settingsUpdatedAt > 0) return true;

    return false;
  }

  Future<bool> checkServerChanges({http.Client? client}) async {
    final token = await getToken();
    if (token == null || token.isEmpty) return false;

    final baseUrl = _normalizeUrl(await getBaseUrl());
    if (baseUrl.isEmpty) return false;

    final lastSync = await getLastSync();
    final httpClient = client ?? _sharedClient;

    try {
      final res = await httpClient
          .get(
            Uri.parse('$baseUrl/api/v1/sync/status?since=$lastSync'),
            headers: {'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(seconds: 10));

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        return (data['has_changes'] as bool?) ?? false;
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  Future<SyncResult> syncIfChanged({http.Client? client}) async {
    final isDirty = await hasLocalDirtyRecords();
    if (isDirty) {
      return await syncNow(client: client);
    }

    final hasServerChanges = await checkServerChanges(client: client);
    if (hasServerChanges) {
      return await syncNow(client: client);
    }

    return const SyncResult(success: true, entriesPushed: 0, entriesPulled: 0);
  }

  Future<ServerCompatibilityResult> checkServerCompatibility({http.Client? client}) async {
    final rawBaseUrl = await getBaseUrl();
    if (rawBaseUrl.trim().isEmpty) {
      return const ServerCompatibilityResult(
        reachable: false,
        status: ServerCompatibilityStatus.offline,
        details: 'No sync server configured',
      );
    }

    final normalized = _normalizeUrl(rawBaseUrl);
    final rootUrl = normalized.endsWith('/api/v1')
        ? normalized.substring(0, normalized.length - 7)
        : normalized;
    final healthUri = Uri.parse('$rootUrl/health');

    final httpClient = client ?? _sharedClient;

    try {
      final res = await httpClient.get(healthUri).timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) {
        return ServerCompatibilityResult(
          reachable: false,
          status: ServerCompatibilityStatus.offline,
          details: 'Server returned HTTP ${res.statusCode}',
        );
      }

      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final serverVersion = (data['version'] as String?) ?? '1.2.0';
      final protocolVersion = (data['protocol_version'] as num?)?.toInt() ?? 1;
      final minClientVersion = (data['min_client_version'] as String?) ?? '1.0.0';

      const clientVersion = '1.2.0'; // Pawsitive App build version

      final cParts = clientVersion.split('.').map((p) => int.tryParse(p) ?? 0).toList();
      final sParts = serverVersion.split('.').map((p) => int.tryParse(p) ?? 0).toList();

      ServerCompatibilityStatus status = ServerCompatibilityStatus.compatible;
      String details = 'Compatible with server';

      if (serverVersion == clientVersion) {
        status = ServerCompatibilityStatus.match;
        details = 'Exact version match';
      } else if (cParts.isNotEmpty && sParts.isNotEmpty && cParts[0] != sParts[0]) {
        status = ServerCompatibilityStatus.incompatible;
        details = 'Major version mismatch (Client v$clientVersion vs Server v$serverVersion)';
      } else {
        status = ServerCompatibilityStatus.compatible;
        details = 'Minor/patch difference (Client v$clientVersion vs Server v$serverVersion)';
      }

      return ServerCompatibilityResult(
        reachable: true,
        serverVersion: serverVersion,
        protocolVersion: protocolVersion,
        minClientVersion: minClientVersion,
        status: status,
        details: details,
      );
    } catch (e) {
      return ServerCompatibilityResult(
        reachable: false,
        status: ServerCompatibilityStatus.offline,
        details: e.toString(),
      );
    }
  }
}
