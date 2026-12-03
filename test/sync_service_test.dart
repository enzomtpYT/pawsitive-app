import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:pawsitive/core/crypto/e2ee_service.dart';
import 'package:pawsitive/core/database/local_database.dart';
import 'package:pawsitive/core/network/sync_service.dart';
import 'package:pawsitive/core/security/secure_storage_service.dart';
import 'package:pawsitive/features/entry/data/datasources/custom_palette_service.dart';
import 'package:pawsitive/features/entry/domain/models/category_item.dart';
import 'package:pawsitive/features/entry/domain/models/day_entry.dart';
import 'package:pawsitive/features/entry/domain/models/mood_score.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class MockHttpClient extends http.BaseClient {
  final Future<http.Response> Function(http.BaseRequest request) handler;

  MockHttpClient(this.handler);

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final response = await handler(request);
    return http.StreamedResponse(
      Stream.value(response.bodyBytes),
      response.statusCode,
      headers: response.headers,
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    SecureStorageService.instance.setAdapterForTesting(InMemorySecureStorageAdapter());
    await E2eeService.instance.resetForTesting(status: VaultStatus.off);
    final db = await LocalDatabase.instance.database;
    await db.delete('day_entries');
    await db.delete('custom_tags');
    await db.delete('categories');
  });

  group('SyncService Unified Push & Pull Tests', () {
    test('syncNow returns false if not authenticated or base URL is empty', () async {
      final sync = SyncService();
      expect((await sync.syncNow()).success, isFalse);

      await sync.setBaseUrl('https://test.backend');
      expect((await sync.syncNow()).success, isFalse); // token still empty
    });

    test('syncNow pushes local data and pulls delta updates with LWW resolution', () async {
      final sync = SyncService();
      await sync.setBaseUrl('https://test.backend');
      await sync.setToken('valid_jwt_token');

      final db = LocalDatabase.instance;

      // 1. Setup local entry, category, tag, custom palette, reminder
      final localEntry = DayEntry(
        id: 'entry-local-1',
        date: '2026-10-15',
        score: 4,
        scores: [4],
        notes: 'Local note',
        createdAt: 1000,
        updatedAt: 1000,
        isSynced: false,
      );
      await db.upsertEntry(localEntry);

      final localCat = CategoryItem(
        id: 'cat-local-1',
        name: 'Work',
        type: CategoryType.tags,
        sortOrder: 1,
      );
      await db.upsertCategory(localCat);

      final localTag = CustomTag(
        id: 'tag-local-1',
        categoryId: 'cat-local-1',
        name: 'Meeting',
        createdAt: 1000,
      );
      await db.addCustomTag(localTag);

      final paletteService = CustomPaletteService();
      await paletteService.saveCustomPalette(const MoodPalette(
        id: 'pal-custom-1',
        name: 'Sunrise',
        colorValues: [0xFF111111, 0xFF222222, 0xFF333333, 0xFF444444, 0xFF555555],
        isCustom: true,
      ));

      Map<String, dynamic>? pushedBody;
      String? pulledQuery;

      final mockClient = MockHttpClient((request) async {
        if (request.method == 'POST' && request.url.path == '/api/v1/sync/push') {
          final bodyStr = (request as http.Request).body;
          pushedBody = jsonDecode(bodyStr);
          return http.Response(
            jsonEncode({
              'status': 'ok',
              'synced_entry_ids': ['entry-local-1'],
              'synced_category_ids': ['cat-local-1'],
              'synced_tag_ids': ['tag-local-1'],
              'synced_palette_ids': ['pal-custom-1'],
              'synced_reminder_ids': [],
              'settings_synced': true,
              'server_timestamp': 5000,
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }

        if (request.method == 'GET' && request.url.path == '/api/v1/sync/pull') {
          pulledQuery = request.url.query;
          // Simulate remote has a newer version of the 2026-10-15 entry (LWW should win)
          // plus a new category, tag, palette, reminder, and settings
          return http.Response(
            jsonEncode({
              'entries': [
                {
                  'id': 'entry-local-1',
                  'date': '2026-10-15',
                  'score': 5,
                  'scores': [5],
                  'palette_id': 'classic',
                  'notes': 'Remote updated notes',
                  'tags': ['Focus'],
                  'emotions': ['Happy'],
                  'images': [],
                  'habits': {},
                  'created_at': 1000,
                  'updated_at': 3000, // Newer than local updatedAt: 1000
                  'is_deleted': false,
                },
                {
                  'id': 'entry-remote-2',
                  'date': '2026-10-16',
                  'score': 3,
                  'scores': [3],
                  'palette_id': 'classic',
                  'notes': 'New remote entry',
                  'tags': [],
                  'emotions': [],
                  'images': [],
                  'habits': {},
                  'created_at': 2500,
                  'updated_at': 2500,
                  'is_deleted': false,
                }
              ],
              'categories': [
                {
                  'id': 'cat-remote-2',
                  'name': 'Fitness',
                  'type': 'counter',
                  'unit': 'reps',
                  'sort_order': 2,
                  'updated_at': 2000,
                  'is_deleted': false,
                }
              ],
              'custom_tags': [
                {
                  'id': 'tag-remote-2',
                  'category_id': 'cat-remote-2',
                  'name': 'Pushups',
                  'created_at': 2000,
                  'updated_at': 2000,
                  'is_deleted': false,
                }
              ],
              'custom_palettes': [
                {
                  'id': 'pal-remote-2',
                  'name': 'Nordic Frost',
                  'colors': [0xFF101010, 0xFF202020, 0xFF303030, 0xFF404040, 0xFF505050],
                  'is_custom': true,
                  'updated_at': 2000,
                  'is_deleted': false,
                }
              ],
              'reminders': [
                {
                  'id': 'rem-remote-1',
                  'hour': 21,
                  'minute': 30,
                  'message': 'Evening reflection',
                  'is_enabled': true,
                  'updated_at': 2000,
                  'is_deleted': false,
                }
              ],
              'settings': {
                'theme_mode': 'dark',
                'is_amoled': true,
                'active_palette_id': 'sunset',
                'biometric_lock_enabled': true,
                'updated_at': 4000,
              },
              'server_timestamp': 6000,
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }

        return http.Response('Not Found', 404);
      });

      final result = await sync.syncNow(client: mockClient);
      expect(result.success, isTrue);

      // Verify push payload
      expect(pushedBody, isNotNull);
      expect((pushedBody!['entries'] as List).length, 1);
      expect(pushedBody!['entries'][0]['id'], 'entry-local-1');
      expect((pushedBody!['categories'] as List).length, 1);
      expect(pushedBody!['categories'][0]['id'], 'cat-local-1');
      expect((pushedBody!['custom_tags'] as List).length, 1);
      expect(pushedBody!['custom_tags'][0]['id'], 'tag-local-1');
      expect((pushedBody!['custom_palettes'] as List).length, 1);
      expect(pushedBody!['custom_palettes'][0]['id'], 'pal-custom-1');
      expect(pushedBody!['settings']['theme_mode'], isNotNull);

      // Verify pull query used initial cursor 0
      expect(pulledQuery, contains('since=0'));

      // Verify local database after pull
      final entries = await db.getAllEntries();
      expect(entries.length, 2);

      final entry15 = await db.getEntryByDate('2026-10-15');
      expect(entry15, isNotNull);
      expect(entry15!.notes, 'Remote updated notes');
      expect(entry15.score, 5);
      expect(entry15.isSynced, isTrue);
      expect(entry15.updatedAt, 3000);

      final entry16 = await db.getEntryByDate('2026-10-16');
      expect(entry16, isNotNull);
      expect(entry16!.notes, 'New remote entry');

      final categories = await db.getAllCategories();
      expect(categories.any((c) => c.id == 'cat-remote-2'), isTrue);

      final tags = await db.getAllCustomTags();
      expect(tags.any((t) => t.id == 'tag-remote-2'), isTrue);

      final palettes = await paletteService.loadCustomPalettes();
      expect(palettes.any((p) => p.id == 'pal-remote-2'), isTrue);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getInt('last_sync_timestamp'), 6000);
      expect(prefs.getString('app_theme_mode'), 'amoled');
      expect(prefs.getString('active_palette_id'), 'sunset');
      // H9: Biometric app lock is strictly device-local and must NOT be overwritten by cloud sync
      expect(prefs.getBool('biometric_lock_enabled'), isNull);
    });

    test('LWW conflict resolution: older remote entry does not overwrite newer local entry', () async {
      final sync = SyncService();
      await sync.setBaseUrl('https://test.backend');
      await sync.setToken('valid_jwt_token');

      final db = LocalDatabase.instance;

      // Local has updated note at timestamp 9000
      final localEntry = DayEntry(
        id: 'entry-conflict-1',
        date: '2026-10-15',
        score: 5,
        notes: 'Local newer note',
        createdAt: 1000,
        updatedAt: 9000,
        isSynced: false,
      );
      await db.upsertEntry(localEntry);

      final mockClient = MockHttpClient((request) async {
        if (request.method == 'POST') {
          return http.Response(
            jsonEncode({'status': 'ok', 'synced_entry_ids': ['entry-conflict-1'], 'server_timestamp': 9500}),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (request.method == 'GET') {
          return http.Response(
            jsonEncode({
              'entries': [
                {
                  'id': 'entry-conflict-1',
                  'date': '2026-10-15',
                  'score': 2,
                  'scores': [2],
                  'palette_id': 'classic',
                  'notes': 'Stale remote note',
                  'tags': [],
                  'emotions': [],
                  'images': [],
                  'habits': {},
                  'created_at': 1000,
                  'updated_at': 5000, // Stale: older than local 9000
                  'is_deleted': false,
                }
              ],
              'categories': [],
              'custom_tags': [],
              'custom_palettes': [],
              'reminders': [],
              'server_timestamp': 9600,
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('Not Found', 404);
      });

      final result = await sync.syncNow(client: mockClient);
      expect(result.success, isTrue);

      final entry = await db.getEntryByDate('2026-10-15');
      expect(entry!.notes, 'Local newer note'); // Local version preserved
      expect(entry.score, 5);
      expect(entry.updatedAt, 9000);
    });
  });
}
