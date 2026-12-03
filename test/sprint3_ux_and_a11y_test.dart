import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pawsitive/core/crypto/e2ee_service.dart';
import 'package:pawsitive/core/database/local_database.dart';
import 'package:pawsitive/core/network/auth_api_service.dart';
import 'package:pawsitive/core/network/sync_service.dart';
import 'package:pawsitive/core/notifications/reminder_service.dart';
import 'package:pawsitive/core/security/secure_storage_service.dart';
import 'package:pawsitive/features/diary/presentation/screens/diary_screen.dart';
import 'package:pawsitive/features/entry/data/datasources/backup_service.dart';
import 'package:pawsitive/features/entry/data/datasources/custom_palette_service.dart';
import 'package:pawsitive/features/entry/data/repositories/tag_repository.dart';
import 'package:pawsitive/features/entry/domain/models/category_item.dart';
import 'package:pawsitive/features/entry/domain/models/day_entry.dart';
import 'package:pawsitive/features/entry/domain/models/mood_score.dart';
import 'package:pawsitive/features/entry/presentation/screens/categories_management_screen.dart';
import 'package:pawsitive/features/entry/presentation/widgets/day_cell_widget.dart';
import 'package:pawsitive/features/entry/presentation/widgets/mood_logger_sheet.dart';
import 'package:pawsitive/features/entry/presentation/widgets/photo_memories_card.dart';
import 'package:pawsitive/features/reminders/domain/models/reminder.dart';
import 'package:pawsitive/main.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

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
    SyncService.instance.resetBackoff();
    SyncService.instance.connectivityCheckerForTesting = null;
    final db = await LocalDatabase.instance.database;
    await db.delete('day_entries');
    await db.delete('custom_tags');
    await db.delete('categories');
  });

  group('Diary 2.0 — Search, Mood/Tag/Emotion Filters, Emotions & Habits Display', () {
    final sampleEntries = [
      DayEntry(
        id: 'd1',
        date: '2026-11-10',
        score: 5,
        scores: const [4, 5],
        notes: 'Morning hike in the pine forest',
        tags: const ['Hiking', 'Outdoors'],
        emotions: const ['Grateful', 'Energized'],
        habits: const {'Water': 8, 'Reading': 30},
        images: const ['/api/v1/media/photos/photo_1'],
      ),
      DayEntry(
        id: 'd2',
        date: '2026-11-09',
        score: 2,
        scores: const [2],
        notes: 'Rainy commute and tired afternoon',
        tags: const ['Work'],
        emotions: const ['Tired'],
        habits: const {'Coffee': 3},
      ),
    ];

    testWidgets('renders emotions, habits pills, PhotoMemoryImage, and filters by search & mood score',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: DiaryScreen(
            entries: sampleEntries,
            palette: MoodPalette.classic,
            onEntryTap: (_, __) {},
          ),
        ),
      );
      await tester.pump();

      // Both entries render with emotions, habits, and PhotoMemoryImage
      expect(find.textContaining('Morning hike'), findsOneWidget);
      expect(find.textContaining('Rainy commute'), findsOneWidget);
      expect(find.text('Grateful'), findsOneWidget);
      expect(find.text('Water: 8'), findsOneWidget);
      expect(find.text('Coffee: 3'), findsOneWidget);
      expect(find.byType(PhotoMemoryImage), findsOneWidget);

      // Search by emotion filters to matching entry only
      await tester.enterText(find.byType(TextField), 'Energized');
      await tester.pump();
      expect(find.textContaining('Morning hike'), findsOneWidget);
      expect(find.textContaining('Rainy commute'), findsNothing);

      // Clear search, then filter by mood score 2
      await tester.tap(find.byTooltip('Clear search'));
      await tester.pump();
      await tester.tap(find.text('2 · Bad'));
      await tester.pump();
      expect(find.textContaining('Rainy commute'), findsOneWidget);
      expect(find.textContaining('Morning hike'), findsNothing);
    });
  });

  group('V2 Full Backup Roundtrip & Remote Photo DELETE', () {
    test('exportToV2Json and importFromJson preserve entries, categories, tags, palettes, reminders, and settings',
        () async {
      final db = LocalDatabase.instance;
      final paletteService = CustomPaletteService();
      final reminderService = ReminderService.instance;
      final backupService = BackupService();

      await db.upsertCategory(CategoryItem(
        id: 'cat-v2',
        name: 'Mindfulness',
        type: CategoryType.tags,
        sortOrder: 0,
      ));
      await db.addCustomTag(CustomTag(
        id: 'tag-v2',
        categoryId: 'cat-v2',
        name: 'Breathing',
      ));
      await paletteService.saveCustomPalette(const MoodPalette(
        id: 'pal-v2',
        name: 'Aurora',
        colorValues: [0xFF111111, 0xFF222222, 0xFF333333, 0xFF444444, 0xFF555555],
        isCustom: true,
      ));
      await reminderService.saveReminder(const Reminder(
        id: 'rem-v2',
        hour: 21,
        minute: 15,
        message: 'Nightly check-in',
        isEnabled: false,
      ));
      await db.upsertEntry(DayEntry(
        id: 'entry-v2',
        date: '2026-11-12',
        score: 4,
        scores: const [3, 4],
        notes: 'V2 roundtrip note',
        tags: const ['Breathing'],
        emotions: const ['Calm'],
        habits: const {'Water': 6},
        images: const ['/api/v1/media/photos/v2_photo_1'],
      ));

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('app_theme_mode', 'amoled');
      await prefs.setString('active_palette_id', 'pal-v2');

      final v2Json = await backupService.exportToV2Json();
      final decoded = jsonDecode(v2Json) as Map<String, dynamic>;
      expect(decoded['version'], equals(2));
      expect((decoded['settings'] as Map<String, dynamic>).containsKey('biometric_lock_enabled'), isFalse);

      // Wipe all local state before importing
      final rawDb = await db.database;
      await rawDb.delete('day_entries');
      await rawDb.delete('custom_tags');
      await rawDb.delete('categories');
      SharedPreferences.setMockInitialValues({});

      final importedCount = await backupService.importFromJson(
        v2Json,
        configuredBaseUrlOverride: 'https://sync.example.com',
      );
      expect(importedCount, equals(1));

      final restoredEntry = await db.getEntryByDate('2026-11-12');
      expect(restoredEntry, isNotNull);
      expect(restoredEntry!.notes, equals('V2 roundtrip note'));
      expect(restoredEntry.isSynced, isFalse);
      expect(restoredEntry.images, equals(['/api/v1/media/photos/v2_photo_1']));

      expect((await db.getAllCategories()).any((c) => c.name == 'Mindfulness'), isTrue);
      expect((await db.getAllCustomTags()).any((t) => t.name == 'Breathing'), isTrue);
      expect((await paletteService.loadCustomPalettes()).any((p) => p.id == 'pal-v2'), isTrue);
      expect((await reminderService.getReminders()).any((r) => r.id == 'rem-v2'), isTrue);

      final restoredPrefs = await SharedPreferences.getInstance();
      expect(restoredPrefs.getString('app_theme_mode'), equals('amoled'));
      expect(restoredPrefs.getString('active_palette_id'), equals('pal-v2'));
    });

    test('SyncService.deleteRemotePhoto sends DELETE /api/v1/media/photos/{photo_id} with Bearer auth', () async {
      final sync = SyncService();
      await sync.setBaseUrl('https://sync.example.com');
      await sync.setToken('paw_pat_media');

      String? capturedMethod;
      String? capturedPath;
      String? capturedAuth;

      final mockClient = MockClient((http.Request req) async {
        capturedMethod = req.method;
        capturedPath = req.url.path;
        capturedAuth = req.headers['Authorization'];
        return http.Response('', 204);
      });

      final ok = await sync.deleteRemotePhoto('/api/v1/media/photos/abc_123', client: mockClient);
      expect(ok, isTrue);
      expect(capturedMethod, equals('DELETE'));
      expect(capturedPath, equals('/api/v1/media/photos/abc_123'));
      expect(capturedAuth, equals('Bearer paw_pat_media'));

      // Rejects invalid traversal photoId
      final rejected = await sync.deleteRemotePhoto('/api/v1/media/photos/../../etc/passwd', client: mockClient);
      expect(rejected, isFalse);
    });
  });

  group('AuthApiService — OAuth2 PKCE, Quick-Login QR, PATs & Sessions', () {
    test('generates RFC 7636 S256 PKCE pair and parses Quick-Login payloads', () async {
      final pkce = await AuthApiService.generatePkcePair();
      expect(pkce.method, equals('S256'));
      expect(pkce.verifier.length, greaterThanOrEqualTo(43));
      expect(pkce.challenge, isNotEmpty);
      expect(pkce.challenge, isNot(equals(pkce.verifier)));

      final fromUri = AuthApiService.parseQuickLoginPayload(
        'pawsitive://login?server=https%3A%2F%2Fpawsitive.example.com&token=paw_pat_qr123',
      );
      expect(fromUri, isNotNull);
      expect(fromUri!.serverUrl, equals('https://pawsitive.example.com'));
      expect(fromUri.token, equals('paw_pat_qr123'));

      final fromJson = AuthApiService.parseQuickLoginPayload(
        jsonEncode({'server_url': 'https://home.example.com', 'token': 'paw_pat_json'}),
      );
      expect(fromJson, isNotNull);
      expect(fromJson!.serverUrl, equals('https://home.example.com'));
      expect(fromJson.token, equals('paw_pat_json'));

      expect(AuthApiService.parseQuickLoginPayload('javascript:alert(1)'), isNull);
    });

    test('lists/creates/revokes PATs and lists/revokes sessions matching Backend Sprint 2 contract', () async {
      await SyncService.instance.setBaseUrl('https://auth.example.com');
      await SyncService.instance.setToken('jwt_interactive_token');

      final mockClient = MockClient((http.Request req) async {
        if (req.method == 'GET' && req.url.path == '/api/v1/auth/tokens') {
          return http.Response(
            jsonEncode([
              {
                'id': 'tok-1',
                'name': 'Phone Sync',
                'token_prefix': 'paw_pat_abc123',
                'scopes': ['diary:sync'],
                'is_revoked': false,
                'created_at': 1000,
              }
            ]),
            200,
          );
        }
        if (req.method == 'POST' && req.url.path == '/api/v1/auth/tokens') {
          return http.Response(
            jsonEncode({
              'id': 'tok-2',
              'name': 'Backup',
              'token_prefix': 'paw_pat_new456',
              'scopes': ['backup:export'],
              'is_revoked': false,
              'created_at': 2000,
              'raw_token': 'paw_pat_new456_secretbody',
            }),
            201,
          );
        }
        if (req.method == 'DELETE' && req.url.path == '/api/v1/auth/tokens/tok-1') {
          return http.Response('', 204);
        }
        if (req.method == 'GET' && req.url.path == '/api/v1/auth/sessions') {
          return http.Response(
            jsonEncode({
              'sessions': [
                {
                  'id': 'sess-1',
                  'jti': 'jti-1',
                  'client_id': 'web-dashboard',
                  'token_class': 'interactive',
                  'scopes': ['*'],
                  'created_at': 1000,
                  'expires_at': 9000,
                }
              ],
            }),
            200,
          );
        }
        if (req.method == 'POST' && req.url.path == '/api/v1/auth/sessions/revoke-all') {
          return http.Response(jsonEncode({'status': 'ok', 'revoked_count': 2}), 200);
        }
        return http.Response('Not Found', 404);
      });

      final api = AuthApiService.instance;
      final tokens = await api.listTokens(client: mockClient);
      expect(tokens, hasLength(1));
      expect(tokens.first.name, equals('Phone Sync'));

      final created = await api.createToken(
        name: 'Backup',
        scopes: const ['backup:export'],
        client: mockClient,
      );
      expect(created.rawToken, equals('paw_pat_new456_secretbody'));
      expect(await api.revokeToken('tok-1', client: mockClient), isTrue);

      final sessions = await api.listSessions(client: mockClient);
      expect(sessions, hasLength(1));
      expect(sessions.first.clientId, equals('web-dashboard'));
      expect(await api.revokeAllSessions(client: mockClient), equals(2));
    });
  });

  group('Categories Rename/Unit Edit & Delete Confirmation Dialog', () {
    test('TagRepository.renameCategory cascades counter rename into historical entries', () async {
      final db = LocalDatabase.instance;
      final repo = TagRepository();

      await repo.saveCategory(CategoryItem(
        id: 'cat-water',
        name: 'Water',
        type: CategoryType.counter,
        unit: 'cups',
      ));
      await db.upsertEntry(DayEntry(
        id: 'e-habit',
        date: '2026-11-14',
        score: 4,
        habits: const {'Water': 5},
        isSynced: true,
      ));

      await repo.renameCategory('cat-water', 'Hydration', unit: 'glasses');

      final cats = await repo.getAllCategories();
      final updatedCat = cats.firstWhere((c) => c.id == 'cat-water');
      expect(updatedCat.name, equals('Hydration'));
      expect(updatedCat.unit, equals('glasses'));

      final updatedEntry = await db.getEntryByDate('2026-11-14');
      expect(updatedEntry!.habits['Hydration'], equals(5.0));
      expect(updatedEntry.habits.containsKey('Water'), isFalse);
      expect(updatedEntry.isSynced, isFalse);
    });

    testWidgets('CategoriesManagementScreen requires confirmation before deleting category',
        (WidgetTester tester) async {
      await tester.runAsync(() async {
        await LocalDatabase.instance.upsertCategory(CategoryItem(
          id: 'cat-confirm-del',
          name: 'Reading',
          type: CategoryType.counter,
          unit: 'pages',
        ));
      });

      await tester.pumpWidget(const MaterialApp(home: CategoriesManagementScreen()));
      for (int i = 0; i < 4; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
        await tester.pump();
      }

      expect(find.text('Reading'), findsOneWidget);

      await tester.tap(find.byTooltip('Category options'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete category'));
      await tester.pumpAndSettle();

      // Confirmation dialog must appear and cancelling keeps the category
      expect(find.text('Delete "Reading"?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('Reading'), findsOneWidget);
    });
  });

  group('WCAG Contrast, MoodLoggerSheet, Backoff Sync & Adaptive NavigationRail', () {
    test('DayCellWidget selects dark text on bright mood colors and white text on dark colors', () {
      expect(DayCellWidget.contrastTextColorFor(const Color(0xFFFFEE58)), equals(Colors.black87));
      expect(DayCellWidget.contrastTextColorFor(const Color(0xFF1E3A8A)), equals(Colors.white));
    });

    testWidgets('MoodLoggerSheet logs a 1-tap mood check-in directly', (WidgetTester tester) async {
      int? loggedScore;
      String? loggedNote;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MoodLoggerSheet(
              date: DateTime(2026, 11, 15),
              palette: MoodPalette.classic,
              onQuickLog: (score, note) async {
                loggedScore = score;
                loggedNote = note;
              },
              onOpenFullEditor: () {},
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.enterText(find.byType(TextField), 'Feeling great');
      await tester.tap(find.text('Very Good'));
      await tester.pump();

      expect(loggedScore, equals(5));
      expect(loggedNote, equals('Feeling great'));
    });

    test('SyncService enforces connectivity check and exponential backoff on failures', () async {
      expect(SyncService.computeBackoffDelay(1), equals(const Duration(seconds: 30)));
      expect(SyncService.computeBackoffDelay(2), equals(const Duration(seconds: 60)));
      expect(SyncService.computeBackoffDelay(3), equals(const Duration(seconds: 120)));
      expect(SyncService.computeBackoffDelay(10), equals(const Duration(seconds: 600)));

      final sync = SyncService();
      await sync.setBaseUrl('https://sync.example.com');
      await sync.setToken('paw_pat_backoff');

      // 1. Offline device skips network completely and sets offline state
      int networkCalls = 0;
      final failingClient = MockClient((_) async {
        networkCalls++;
        return http.Response('Server Error', 500);
      });

      sync.connectivityCheckerForTesting = () async => false;
      final offlineRes = await sync.syncIfChanged(client: failingClient);
      expect(offlineRes.success, isFalse);
      expect(networkCalls, equals(0));
      expect(sync.statusNotifier.value.state, equals(SyncBannerState.offline));

      // 2. Online failure activates exponential backoff and suppresses immediate retry
      sync.connectivityCheckerForTesting = () async => true;
      await LocalDatabase.instance.upsertEntry(DayEntry(
        id: 'e-backoff',
        date: '2026-11-16',
        score: 3,
        isSynced: false,
      ));

      final t0 = DateTime(2026, 11, 16, 12, 0, 0);
      final firstFail = await sync.syncIfChanged(client: failingClient, nowOverride: t0);
      expect(firstFail.success, isFalse);
      expect(sync.consecutiveFailures, equals(1));
      expect(sync.isBackoffActive(now: t0.add(const Duration(seconds: 10))), isTrue);
      expect(sync.statusNotifier.value.state, equals(SyncBannerState.backoff));

      final callsBeforeBackoffSkip = networkCalls;
      final skipped = await sync.syncIfChanged(
        client: failingClient,
        nowOverride: t0.add(const Duration(seconds: 10)),
      );
      expect(skipped.success, isFalse);
      expect(networkCalls, equals(callsBeforeBackoffSkip));
    });

    testWidgets('PawsitiveApp adapts between NavigationBar (phone) and NavigationRail (tablet)',
        (WidgetTester tester) async {
      // Tablet viewport (>= 600dp)
      tester.view.physicalSize = const Size(900, 700);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(const PawsitiveApp());
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(NavigationRail), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);

      // Phone viewport (< 600dp)
      tester.view.physicalSize = const Size(400, 800);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.byType(NavigationRail), findsNothing);
    });
  });
}
