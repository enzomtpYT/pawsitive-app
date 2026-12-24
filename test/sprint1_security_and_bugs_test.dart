import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;
import 'package:pawsitive/core/crypto/e2ee_service.dart';
import 'package:pawsitive/core/database/local_database.dart';
import 'package:pawsitive/core/network/sync_service.dart';
import 'package:pawsitive/core/network/telemetry_service.dart';
import 'package:pawsitive/core/notifications/reminder_service.dart';
import 'package:pawsitive/core/security/biometric_service.dart';
import 'package:pawsitive/core/security/media_path_guard.dart';
import 'package:pawsitive/core/security/secure_storage_service.dart';
import 'package:pawsitive/features/entry/data/datasources/backup_service.dart';
import 'package:pawsitive/features/entry/data/datasources/custom_palette_service.dart';
import 'package:pawsitive/features/entry/domain/models/category_item.dart';
import 'package:pawsitive/features/entry/domain/models/day_entry.dart';
import 'package:pawsitive/features/entry/domain/models/mood_score.dart';
import 'package:pawsitive/features/entry/presentation/screens/day_detail_screen.dart';
import 'package:pawsitive/features/entry/presentation/widgets/photo_memories_card.dart';
import 'package:pawsitive/features/reminders/domain/models/reminder.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late InMemorySecureStorageAdapter secureStore;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    secureStore = InMemorySecureStorageAdapter();
    SecureStorageService.instance.setAdapterForTesting(secureStore);
    await E2eeService.instance.resetForTesting(status: VaultStatus.off);
    PhotoMemoryImage.clearMemoryCache();

    final db = await LocalDatabase.instance.database;
    await db.delete('day_entries');
    await db.delete('custom_tags');
    await db.delete('categories');
  });

  group('C5 — Locked-Vault Sync Abort & Photo Refusal', () {
    test('syncNow aborts ALL outbound pushes (entries, taxonomy, photos, self-heal) when vault is locked', () async {
      final sync = SyncService();
      await sync.setBaseUrl('https://vault.example.com');
      await sync.setToken('paw_pat_locked_test');

      final tempDir = await Directory.systemTemp.createTemp('pawsitive_c5_');
      addTearDown(() => tempDir.delete(recursive: true));
      final entryImagesDir = Directory(p.join(tempDir.path, 'entry_images'));
      await entryImagesDir.create(recursive: true);
      final localPhoto = File(p.join(entryImagesDir.path, 'secret_photo.jpg'));
      await localPhoto.writeAsBytes([0xFF, 0xD8, 0xFF, 0xE0, 1, 2, 3, 4]);

      final db = LocalDatabase.instance;
      await db.upsertEntry(DayEntry(
        id: 'e-secret-1',
        date: '2026-11-01',
        score: 4,
        notes: 'Top secret plaintext journal',
        images: [localPhoto.path],
        isSynced: false,
      ));
      await db.upsertCategory(CategoryItem(
        id: 'cat-secret',
        name: 'Private Category',
        type: CategoryType.tags,
      ));
      await db.addCustomTag(CustomTag(
        id: 'tag-secret',
        categoryId: 'cat-secret',
        name: 'Private Tag',
      ));

      int pushCalls = 0;
      int photoUploadCalls = 0;

      final mockClient = MockClient((http.Request req) async {
        if (req.url.path == '/api/v1/e2ee/slots') {
          return http.Response(
            jsonEncode({
              'slots': [
                {'slot': 'state', 'wrap_type': 'state', 'data': {'enabled': true}},
              ],
            }),
            200,
          );
        }
        if (req.url.path == '/api/v1/sync/push') {
          pushCalls++;
          return http.Response(jsonEncode({'synced_entry_ids': []}), 200);
        }
        if (req.url.path == '/api/v1/media/photos') {
          photoUploadCalls++;
          return http.Response(jsonEncode({'download_url': '/api/v1/media/photos/abc'}), 201);
        }
        if (req.url.path == '/api/v1/sync/pull') {
          // Server reports 0 entries (would normally trigger self-healing push!)
          return http.Response(
            jsonEncode({
              'entries': [],
              'categories': [],
              'custom_tags': [],
              'custom_palettes': [],
              'reminders': [],
              'total_server_entries': 0,
              'server_timestamp': 9999,
            }),
            200,
          );
        }
        return http.Response('Not Found', 404);
      });

      final result = await sync.syncNow(
        client: mockClient,
        entryImagesDirOverride: entryImagesDir.path,
      );

      expect(E2eeService.instance.status, equals(VaultStatus.locked));
      expect(result.success, isFalse);
      expect(pushCalls, equals(0), reason: 'No sync/push or self-heal push may run while vault is locked');
      expect(photoUploadCalls, equals(0), reason: 'No photo upload may run while vault is locked');

      // Direct uploadEntryPhoto must also refuse while locked
      final directUpload = await sync.uploadEntryPhoto(
        localPhoto,
        entryImagesDirOverride: entryImagesDir.path,
        client: mockClient,
      );
      expect(directUpload, isNull);
      expect(photoUploadCalls, equals(0));
    });
  });

  group('C6 — Keystore Secure Storage Migration & Device Slot', () {
    test('Auth token migrates from plaintext SharedPreferences to SecureStorage and deletes legacy key', () async {
      SharedPreferences.setMockInitialValues({'auth_jwt_token': 'paw_pat_legacy_secret'});
      final sync = SyncService();

      final token = await sync.getToken();
      expect(token, equals('paw_pat_legacy_secret'));

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.containsKey('auth_jwt_token'), isFalse);
      expect(await secureStore.read('auth_jwt_token'), equals('paw_pat_legacy_secret'));
    });

    test('E2EE DEK migrates from plaintext SharedPreferences to Keystore-wrapped blob and deletes legacy key', () async {
      final rawDek = Uint8List.fromList(List<int>.generate(32, (i) => i + 10));
      SharedPreferences.setMockInitialValues({
        'e2ee_vault_unlocked_dek_b64': base64.encode(rawDek),
      });

      final status = await E2eeService.instance.boot();
      expect(status, equals(VaultStatus.unlocked));
      expect(E2eeService.instance.isUnlocked, isTrue);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.containsKey('e2ee_vault_unlocked_dek_b64'), isFalse);
      expect(await secureStore.read('e2ee_device_wrapped_dek_json'), isNotNull);
      expect(await secureStore.read('e2ee_device_kek_b64'), isNotNull);

      // Re-booting restores the DEK from the Keystore-wrapped blob cleanly
      final encrypted = await E2eeService.instance.encryptString('migrated secret');
      final rebootStatus = await E2eeService.instance.boot();
      expect(rebootStatus, equals(VaultStatus.unlocked));
      expect(await E2eeService.instance.decryptString(encrypted), equals('migrated secret'));
    });

    test('createVault uses 16-byte PBKDF2 salt and registers Keystore-wrapped device:<uuid> slot', () async {
      Map<String, dynamic>? capturedPutBody;
      final mockClient = MockClient((http.Request req) async {
        if (req.method == 'GET' && req.url.path == '/api/v1/e2ee/slots') {
          return http.Response(jsonEncode({'slots': []}), 200);
        }
        if (req.method == 'PUT' && req.url.path == '/api/v1/e2ee/slots') {
          capturedPutBody = jsonDecode(req.body) as Map<String, dynamic>;
          return http.Response(jsonEncode({'slots': capturedPutBody!['slots']}), 200);
        }
        return http.Response('Not Found', 404);
      });

      final kit = await E2eeService.instance.createVault(
        baseUrl: 'https://vault.example.com',
        token: 'paw_pat_token',
        passphrase: '  leading and trailing spaces  ',
        client: mockClient,
      );

      final saltBytes = base64.decode((kit['phrase'] as Map<String, dynamic>)['salt'] as String);
      expect(saltBytes.length, equals(16));

      final slots = (capturedPutBody!['slots'] as List<dynamic>).cast<Map<String, dynamic>>();
      expect(slots.any((s) => s['slot'] == 'phrase'), isTrue);
      expect(slots.any((s) => s['slot'] == 'state'), isTrue);
      expect(
        slots.any((s) =>
            (s['slot'] as String).startsWith('device:') &&
            s['wrap_type'] == 'device'),
        isTrue,
      );
    });
  });

  group('C9 — Media Path Confinement & Backup Import Sanitization', () {
    test('BackupService strips path traversal, out-of-bounds files, bad photoIds, and external URLs', () async {
      final tempDir = await Directory.systemTemp.createTemp('pawsitive_c9_');
      addTearDown(() => tempDir.delete(recursive: true));
      final entryImagesDir = Directory(p.join(tempDir.path, 'entry_images'));
      await entryImagesDir.create(recursive: true);
      final allowedLocal = p.join(entryImagesDir.path, 'memory_1.jpg');
      final traversalPath = p.join(entryImagesDir.path, '..', 'databases', 'pawsitive.db');

      final backupJson = jsonEncode([
        {
          'date': '2026-11-02',
          'type': 'MOOD',
          'scores': [5],
          'notes': 'Path test',
          'tags': [],
          'images': [
            allowedLocal,
            traversalPath,
            '/etc/passwd',
            '/data/data/com.enzomtp.pawsitive/shared_prefs/FlutterSharedPreferences.xml',
            'file:///etc/hosts',
            'https://evil.attacker.tld/steal.jpg',
            '/api/v1/media/photos/../../etc/shadow',
            '/api/v1/media/photos/valid_id-123?access_token=leaked_secret',
            'https://sync.example.com/api/v1/media/photos/photo_99',
          ],
        }
      ]);

      final count = await BackupService().importFromJson(
        backupJson,
        entryImagesDirOverride: entryImagesDir.path,
        configuredBaseUrlOverride: 'https://sync.example.com',
      );
      expect(count, equals(1));

      final entry = await LocalDatabase.instance.getEntryByDate('2026-11-02');
      expect(entry, isNotNull);
      expect(entry!.images, equals([
        p.canonicalize(allowedLocal),
        '/api/v1/media/photos/valid_id-123',
        'https://sync.example.com/api/v1/media/photos/photo_99',
      ]));
    });

    test('MediaPathGuard validates photoId regex strictly', () {
      expect(MediaPathGuard.isValidPhotoId('abcDEF_123-456'), isTrue);
      expect(MediaPathGuard.isValidPhotoId('../secret'), isFalse);
      expect(MediaPathGuard.isValidPhotoId('abc/def'), isFalse);
      expect(MediaPathGuard.isValidPhotoId('abc.jpg'), isFalse);
    });

    test('SyncService.uploadEntryPhoto refuses files outside entry_images', () async {
      final tempDir = await Directory.systemTemp.createTemp('pawsitive_c9_upload_');
      addTearDown(() => tempDir.delete(recursive: true));
      final entryImagesDir = Directory(p.join(tempDir.path, 'entry_images'));
      await entryImagesDir.create(recursive: true);
      final outsideFile = File(p.join(tempDir.path, 'outside.db'));
      await outsideFile.writeAsString('sensitive');

      final sync = SyncService();
      await sync.setBaseUrl('https://sync.example.com');
      await sync.setToken('paw_pat_test');

      bool networkCalled = false;
      final mockClient = MockClient((_) async {
        networkCalled = true;
        return http.Response('{}', 201);
      });

      final res = await sync.uploadEntryPhoto(
        outsideFile,
        entryImagesDirOverride: entryImagesDir.path,
        client: mockClient,
      );
      expect(res, isNull);
      expect(networkCalled, isFalse);
    });
  });

  group('H9 — Biometric App Lock Remote-Disable Protection', () {
    test('Remote sync settings cannot disable local biometric lock', () async {
      await BiometricService.instance.setLockEnabled(true);
      expect(await BiometricService.instance.isLockEnabled(), isTrue);
      expect(BiometricService.instance.isLockEnabledSync, isTrue);

      final sync = SyncService();
      await sync.setBaseUrl('https://sync.example.com');
      await sync.setToken('paw_pat_test');

      final mockClient = MockClient((http.Request req) async {
        if (req.url.path == '/api/v1/sync/push') {
          return http.Response(jsonEncode({'synced_entry_ids': []}), 200);
        }
        if (req.url.path == '/api/v1/sync/pull') {
          return http.Response(
            jsonEncode({
              'entries': [],
              'categories': [],
              'custom_tags': [],
              'custom_palettes': [],
              'reminders': [],
              'settings': {
                'theme_mode': 'dark',
                'is_amoled': false,
                'active_palette_id': 'ocean',
                'biometric_lock_enabled': false,
                'updated_at': 9999999999999,
              },
              'server_timestamp': 9999999999999,
            }),
            200,
          );
        }
        return http.Response('Not Found', 404);
      });

      final res = await sync.syncNow(client: mockClient);
      expect(res.success, isTrue);
      expect(await BiometricService.instance.isLockEnabled(), isTrue);
    });
  });

  group('H10 — PAW1 Double-Encrypt Guard, Photo Decryption, WS Auth & HTTPS Opt-In', () {
    test('encryptPhotoBytes never double-encrypts PAW1 payloads and decryptPhotoBytes roundtrips', () async {
      final rawDek = Uint8List.fromList(List<int>.generate(32, (i) => i + 1));
      SharedPreferences.setMockInitialValues({
        'e2ee_vault_unlocked_dek_b64': base64.encode(rawDek),
      });
      await E2eeService.instance.boot();

      final rawPhoto = Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 1, 2, 3, 4, 5, 6, 7, 8]);
      final once = await E2eeService.instance.encryptPhotoBytes(rawPhoto);
      final twice = await E2eeService.instance.encryptPhotoBytes(once);

      expect(E2eeService.isEncryptedPhotoBytes(once), isTrue);
      expect(twice, equals(once), reason: 'PAW1 payload must not be double-encrypted');
      expect(await E2eeService.instance.decryptPhotoBytes(twice), equals(rawPhoto));
    });

    testWidgets('PhotoMemoryImage fetches remote encrypted photo via Authorization header (no query token) and decrypts it',
        (WidgetTester tester) async {
      late Uint8List encryptedPng;
      await tester.runAsync(() async {
        final rawDek = Uint8List.fromList(List<int>.generate(32, (i) => i + 3));
        SharedPreferences.setMockInitialValues({
          'e2ee_vault_unlocked_dek_b64': base64.encode(rawDek),
        });
        await E2eeService.instance.boot();

        final sync = SyncService.instance;
        await sync.setBaseUrl('https://photos.example.com');
        await sync.setToken('paw_pat_photo_secret');

        // Minimal valid 1x1 transparent PNG
        final pngBytes = base64.decode(
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8/5+hHgAHggJ/PchI7wAAAABJRU5ErkJggg==',
        );
        encryptedPng = await E2eeService.instance.encryptPhotoBytes(pngBytes);
      });

      Uri? capturedUri;
      String? capturedAuthHeader;

      final mockClient = MockClient((http.Request req) async {
        capturedUri = req.url;
        capturedAuthHeader = req.headers['Authorization'];
        return http.Response.bytes(encryptedPng, 200);
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PhotoMemoryImage(
              imgPath: '/api/v1/media/photos/photo_123',
              httpClient: mockClient,
            ),
          ),
        ),
      );
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump();

      expect(capturedUri, isNotNull);
      expect(capturedUri.toString(), isNot(contains('access_token')));
      expect(capturedAuthHeader, equals('Bearer paw_pat_photo_secret'));
      expect(find.byType(Image), findsOneWidget);
    });

    test('TelemetryService WS URL omits access_token and sanitizes sensitive error text', () {
      final wsUrl = TelemetryService.buildWebSocketUrl('https://host.example.com/api/v1/');
      expect(wsUrl, equals('wss://host.example.com/api/v2/data/real_time?types=heart_rate,battery_level,ingestion_pause'));
      expect(wsUrl, isNot(contains('access_token')));

      final sanitized = TelemetryService.sanitizeErrorMessage(
        'Handshake failed for wss://secret.host/ws?access_token=abc123 with Bearer paw_pat_supersecret99',
      );
      expect(sanitized, isNot(contains('abc123')));
      expect(sanitized, isNot(contains('paw_pat_supersecret99')));
      expect(sanitized, isNot(contains('secret.host')));
    });

    test('HTTPS is enforced by default and HTTP requires explicit opt-in', () async {
      final sync = SyncService();
      expect(await sync.isBaseUrlAllowed('https://secure.example.com'), isTrue);
      expect(await sync.isBaseUrlAllowed('http://192.168.1.10:8080'), isFalse);

      await sync.setAllowInsecureHttp(true);
      expect(await sync.isBaseUrlAllowed('http://192.168.1.10:8080'), isTrue);
    });
  });

  group('Protocol Compatibility Handshake (min_client_version & protocol_version)', () {
    test('detects incompatible min_client_version, protocol mismatch, exact match, and compatible minor', () async {
      final sync = SyncService();
      await sync.setBaseUrl('https://compat.example.com');

      // 1. Server mandates newer client version
      final updateReqClient = MockClient((_) async => http.Response(
            jsonEncode({
              'version': '1.4.0',
              'protocol_version': 1,
              'min_client_version': '1.4.0',
            }),
            200,
          ));
      final updateRes = await sync.checkServerCompatibility(client: updateReqClient);
      expect(updateRes.status, equals(ServerCompatibilityStatus.incompatible));
      expect(updateRes.details, contains('1.4.0'));

      // 2. Server bumps protocol_version
      final protoClient = MockClient((_) async => http.Response(
            jsonEncode({
              'version': '1.3.0',
              'protocol_version': 2,
              'min_client_version': '1.0.0',
            }),
            200,
          ));
      final protoRes = await sync.checkServerCompatibility(client: protoClient);
      expect(protoRes.status, equals(ServerCompatibilityStatus.incompatible));

      // 3. Exact match
      final matchClient = MockClient((_) async => http.Response(
            jsonEncode({
              'version': '1.3.1',
              'protocol_version': 1,
              'min_client_version': '1.3.1',
            }),
            200,
          ));
      final matchRes = await sync.checkServerCompatibility(client: matchClient);
      expect(matchRes.status, equals(ServerCompatibilityStatus.match));

      // 4. Compatible minor upgrade on server
      final compatClient = MockClient((_) async => http.Response(
            jsonEncode({
              'version': '1.5.0',
              'protocol_version': 1,
              'min_client_version': '1.3.0',
            }),
            200,
          ));
      final compatRes = await sync.checkServerCompatibility(client: compatClient);
      expect(compatRes.status, equals(ServerCompatibilityStatus.compatible));
    });
  });

  group('Multi-Category Tag Isolation & Soft-Delete Tombstones', () {
    testWidgets('DayDetailScreen isolates tags per CategoryType.tags category without duplication',
        (WidgetTester tester) async {
      await tester.runAsync(() async {
        final db = LocalDatabase.instance;
        await db.upsertCategory(CategoryItem(
          id: 'cat_activities',
          name: 'Activities',
          type: CategoryType.tags,
          sortOrder: 0,
        ));
        await db.upsertCategory(CategoryItem(
          id: 'cat_selfcare',
          name: 'Self-Care',
          type: CategoryType.tags,
          sortOrder: 1,
        ));
        await db.addCustomTag(CustomTag(categoryId: 'cat_activities', name: 'Running'));
        await db.addCustomTag(CustomTag(categoryId: 'cat_selfcare', name: 'Meditation'));
      });

      final entry = DayEntry(
        id: 'entry_multi_cat',
        date: '2026-11-05',
        score: 4,
        scores: const [4],
        tags: const ['Running', 'Meditation'],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: DayDetailScreen(
            date: DateTime(2026, 11, 5),
            initialEntry: entry,
            palette: MoodPalette.classic,
            onSave: (_) {},
            startInEditMode: true,
          ),
        ),
      );
      for (int i = 0; i < 6; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
        await tester.pump();
      }

      // Each tag must appear ONLY ONCE (inside its own category card), NOT duplicated across both cards
      expect(find.text('Activities'), findsOneWidget);
      expect(find.text('Self-Care'), findsOneWidget);
      expect(find.text('Running'), findsOneWidget);
      expect(find.text('Meditation'), findsOneWidget);

      // Removing 'Running' from Activities must leave 'Meditation' intact in Self-Care
      final runningChip = find.ancestor(of: find.text('Running'), matching: find.byType(InputChip));
      final deleteIcon = find.descendant(of: runningChip, matching: find.byType(InkWell));
      if (deleteIcon.evaluate().isNotEmpty) {
        await tester.tap(deleteIcon.last);
        await tester.pump();
        expect(find.text('Running'), findsNothing);
        expect(find.text('Meditation'), findsOneWidget);
      }
    });

    test('Deleting categories, tags, palettes, and reminders records tombstones, sets dirty flag, and prevents resurrection', () async {
      final db = LocalDatabase.instance;
      final paletteService = CustomPaletteService();
      final reminderService = ReminderService.instance;
      final prefs = await SharedPreferences.getInstance();

      await db.upsertCategory(CategoryItem(id: 'cat-del', name: 'TempCat', type: CategoryType.tags));
      await db.addCustomTag(CustomTag(id: 'tag-del', categoryId: 'cat-del', name: 'TempTag'));
      await paletteService.saveCustomPalette(const MoodPalette(
        id: 'pal-del',
        name: 'TempPal',
        colorValues: [1, 2, 3, 4, 5],
        isCustom: true,
      ));
      expect(prefs.getBool('taxonomy_is_dirty'), isTrue);

      await prefs.setBool('taxonomy_is_dirty', false);
      await reminderService.saveReminder(const Reminder(
        id: 'rem-del',
        hour: 9,
        minute: 0,
        message: 'Morning check',
      ));
      expect(prefs.getBool('taxonomy_is_dirty'), isTrue);

      // Delete all four
      await prefs.setBool('taxonomy_is_dirty', false);
      await db.deleteCustomTag('tag-del');
      await db.deleteCategory('cat-del');
      await paletteService.deleteCustomPalette('pal-del');
      await reminderService.deleteReminder('rem-del');
      expect(prefs.getBool('taxonomy_is_dirty'), isTrue);

      // Active queries hide deleted items, while tombstone queries retain them
      expect((await db.getAllCategories()).any((c) => c.id == 'cat-del'), isFalse);
      expect((await db.getAllCategoriesIncludingDeleted()).any((c) => c.id == 'cat-del' && c.isDeleted), isTrue);
      expect((await db.getAllCustomTags()).any((t) => t.id == 'tag-del'), isFalse);
      expect((await db.getAllCustomTagsIncludingDeleted()).any((t) => t.id == 'tag-del' && t.isDeleted), isTrue);
      expect((await paletteService.loadCustomPalettes()).any((p) => p.id == 'pal-del'), isFalse);
      expect((await paletteService.loadCustomPalettesIncludingDeleted()).any((p) => p.id == 'pal-del' && p.isDeleted), isTrue);
      expect((await reminderService.getReminders()).any((r) => r.id == 'rem-del'), isFalse);
      expect((await reminderService.getRemindersIncludingDeleted()).any((r) => r.id == 'rem-del' && r.isDeleted), isTrue);

      // Stale remote snapshot (updated_at: 100) must NOT resurrect locally deleted items
      await db.applyRemoteCategories([
        {'id': 'cat-del', 'name': 'TempCat', 'type': 'tags', 'sort_order': 0, 'updated_at': 100, 'is_deleted': false},
      ]);
      await db.applyRemoteTags([
        {'id': 'tag-del', 'category_id': 'cat-del', 'name': 'TempTag', 'created_at': 100, 'updated_at': 100, 'is_deleted': false},
      ]);
      await paletteService.applyRemotePalettes([
        {'id': 'pal-del', 'name': 'TempPal', 'colors': [1, 2, 3, 4, 5], 'is_custom': true, 'updated_at': 100, 'is_deleted': false},
      ]);
      await reminderService.applyRemoteReminders([
        {'id': 'rem-del', 'hour': 9, 'minute': 0, 'message': 'Morning check', 'is_enabled': true, 'updated_at': 100, 'is_deleted': false},
      ]);

      expect((await db.getAllCategories()).any((c) => c.id == 'cat-del'), isFalse);
      expect((await db.getAllCustomTags()).any((t) => t.id == 'tag-del'), isFalse);
      expect((await paletteService.loadCustomPalettes()).any((p) => p.id == 'pal-del'), isFalse);
      expect((await reminderService.getReminders()).any((r) => r.id == 'rem-del'), isFalse);
    });
  });

  group('E2EE KDF & Import Size Guard', () {
    test('clampIterations enforces 100,000..5,000,000 bounds', () {
      expect(E2eeService.clampIterations(1), equals(100000));
      expect(E2eeService.clampIterations(99999999), equals(5000000));
      expect(E2eeService.clampIterations(650000), equals(650000));
    });

    test('BackupService enforces 25 MB import file limit constant', () {
      expect(BackupService.maxImportFileBytes, equals(25 * 1024 * 1024));
    });
  });
}
