import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:pawsitive/core/crypto/e2ee_service.dart';
import 'package:pawsitive/core/database/local_database.dart';
import 'package:pawsitive/core/health/health_connect_service.dart';
import 'package:pawsitive/core/media/audio_memo_service.dart';
import 'package:pawsitive/core/network/sync_service.dart';
import 'package:pawsitive/core/network/telemetry_service.dart';
import 'package:pawsitive/core/security/secure_storage_service.dart';
import 'package:pawsitive/features/entry/data/datasources/backup_service.dart';
import 'package:pawsitive/features/entry/domain/habit_goal_helper.dart';
import 'package:pawsitive/features/entry/domain/models/category_item.dart';
import 'package:pawsitive/features/entry/domain/models/day_entry.dart';
import 'package:pawsitive/features/entry/domain/models/mood_score.dart';
import 'package:pawsitive/features/entry/presentation/screens/day_detail_screen.dart';
import 'package:pawsitive/features/entry/presentation/widgets/emotion_timeline_card.dart';
import 'package:pawsitive/features/stats/domain/hrv_calculator.dart';

class _FakeHealthConnectAdapter implements HealthConnectAdapter {
  final Map<String, Map<String, double>> summary;

  _FakeHealthConnectAdapter({
    this.summary = const {},
  });

  @override
  Future<HealthConnectAvailability> isAvailable() async =>
      HealthConnectAvailability.available;

  @override
  Future<bool> hasPermissions() async => true;

  @override
  Future<bool> requestPermissions() async => true;

  @override
  Future<Map<String, Map<String, double>>> readDailySummary({int days = 7}) async =>
      summary;
}

class _FakeAudioMemoAdapter implements AudioMemoAdapter {
  bool granted = true;
  String? activeRecordPath;
  String? lastPlayedPath;
  VoidCallback? _onDone;

  @override
  Future<bool> requestAudioPermission() async => granted;

  @override
  Future<bool> startRecording(String outputPath) async {
    activeRecordPath = outputPath;
    await File(outputPath).writeAsBytes([0x00, 0x00, 0x00, 0x18, 0x66, 0x74, 0x79, 0x70]);
    return true;
  }

  @override
  Future<AudioRecordingResult?> stopRecording() async {
    final pth = activeRecordPath;
    activeRecordPath = null;
    if (pth == null) return null;
    return AudioRecordingResult(path: pth, durationMs: 4200);
  }

  @override
  Future<bool> playAudio(String path) async {
    lastPlayedPath = path;
    return File(path).existsSync();
  }

  @override
  Future<void> stopPlayback() async {
    _onDone?.call();
  }

  @override
  Future<bool> isSpeechAvailable() async => true;

  @override
  Future<bool> startSpeechToText() async => true;

  @override
  Future<void> stopSpeechToText() async {}

  @override
  void setCallbacks({
    VoidCallback? onPlaybackCompleted,
    void Function(String text, bool isFinal)? onSpeechResult,
    void Function(int code)? onSpeechError,
  }) {
    _onDone = onPlaybackCompleted;
  }
}

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    SecureStorageService.instance.setAdapterForTesting(InMemorySecureStorageAdapter());
    await E2eeService.instance.resetForTesting(status: VaultStatus.off);
    SyncService.instance.connectivityCheckerForTesting = () async => true;
    SyncService.instance.resetBackoff();
    TelemetryService.instance.clearSamples();
    final db = await LocalDatabase.instance.database;
    await db.delete('day_entries');
    await db.delete('categories');
    await db.delete('custom_tags');
  });

  group('HrvCalculator (RMSSD / SDNN & Artifact Rejection)', () {
    test('computes accurate RMSSD, SDNN, and recovery classification', () {
      // Alternating 800, 860, 800, 860, ... => successive diffs all +/-60 ms => RMSSD = 60.0 ms
      final rr = <double>[800, 860, 800, 860, 800, 860, 800, 860];
      final metrics = HrvCalculator.compute(rr);
      expect(metrics, isNotNull);
      expect(metrics!.rmssdMs, closeTo(60.0, 0.1));
      expect(metrics.sdnnMs, greaterThan(25.0));
      expect(metrics.validIntervalCount, equals(8));
      expect(metrics.recoveryStatus, equals(RecoveryStatus.high));
    });

    test('rejects out-of-range artifacts and >25% ectopic beats', () {
      final noisy = <double>[
        120, // artifact < 250ms
        820,
        840,
        1500, // >25% jump from median ~830ms (ectopic)
        810,
        850,
        3000, // artifact > 2500ms
        830,
      ];
      final filtered = HrvCalculator.filterIntervals(noisy);
      expect(filtered, equals([820, 840, 810, 850, 830]));

      final metrics = HrvCalculator.compute(noisy);
      expect(metrics, isNotNull);
      expect(metrics!.validIntervalCount, equals(5));
      expect(metrics.rmssdMs, closeTo(28.72, 0.2));
    });

    test('returns null for fewer than 2 valid intervals and classifies tiers', () {
      expect(HrvCalculator.compute([800]), isNull);
      expect(HrvCalculator.compute([100, 4000]), isNull);
      expect(HrvCalculator.classifyRecovery(75), equals(RecoveryStatus.high));
      expect(HrvCalculator.classifyRecovery(45), equals(RecoveryStatus.balanced));
      expect(HrvCalculator.classifyRecovery(25), equals(RecoveryStatus.low));
      expect(HrvCalculator.classifyRecovery(14), equals(RecoveryStatus.low));
    });
  });

  group('SQLite v4 Schema & Backup V2 Roundtrip', () {
    test('persists score_timestamps, audio_notes, health_metrics, and category goals', () async {
      final db = LocalDatabase.instance;
      final cat = CategoryItem(
        id: 'cat_water',
        name: 'Water',
        type: CategoryType.counter,
        unit: 'glasses',
        goalValue: 8,
        goalPeriod: 'daily',
      );
      await db.upsertCategory(cat);

      final loadedCats = await db.getAllCategories();
      expect(loadedCats.length, equals(1));
      expect(loadedCats.first.goalValue, equals(8.0));
      expect(loadedCats.first.goalPeriod, equals('daily'));

      await db.renameCategory(
        'cat_water',
        'Hydration',
        unit: 'cups',
        goalValue: 50,
        goalPeriod: 'weekly',
        updateGoal: true,
      );
      final updatedCat = (await db.getAllCategories()).first;
      expect(updatedCat.name, equals('Hydration'));
      expect(updatedCat.goalValue, equals(50.0));
      expect(updatedCat.goalPeriod, equals('weekly'));

      final memo = AudioAttachment(
        id: 'memo-1',
        durationMs: 12500,
        transcript: 'Great walk today',
        mimeType: 'audio/mp4',
        url: '/api/v1/media/audio/memo-1',
      );
      final entry = DayEntry(
        id: 'entry-v4-1',
        date: '2026-12-03',
        score: 5,
        scores: [3, 5],
        scoreTimestamps: [1733210000000, 1733230000000],
        notes: 'Feeling refreshed',
        audioNotes: [memo],
        healthMetrics: {
          'sleep_minutes': 450,
          'deep_sleep_min': 95,
          'steps': 9400,
          'hrv_rmssd_ms': 62.5,
        },
      );
      await db.upsertEntry(entry);

      final reloaded = await db.getEntryByDate('2026-12-03');
      expect(reloaded, isNotNull);
      expect(reloaded!.scoreTimestamps, equals([1733210000000, 1733230000000]));
      expect(reloaded.audioNotes.length, equals(1));
      expect(reloaded.audioNotes.first.transcript, equals('Great walk today'));
      expect(reloaded.healthMetrics['sleep_minutes'], equals(450));
      expect(reloaded.healthMetrics['hrv_rmssd_ms'], equals(62.5));

      // V2 Backup roundtrip
      final backupSvc = BackupService();
      final exportedJson = await backupSvc.exportToV2Json();
      final rawDb = await db.database;
      await rawDb.delete('day_entries');
      await rawDb.delete('categories');

      final importedCount = await backupSvc.importFromJson(
        exportedJson,
        configuredBaseUrlOverride: 'https://sync.example.com',
      );
      expect(importedCount, equals(1));

      final afterImport = await db.getEntryByDate('2026-12-03');
      expect(afterImport!.scoreTimestamps, equals([1733210000000, 1733230000000]));
      expect(afterImport.audioNotes.first.url, equals('/api/v1/media/audio/memo-1'));
      expect(afterImport.healthMetrics['steps'], equals(9400));

      final importedCat = (await db.getAllCategories()).first;
      expect(importedCat.goalValue, equals(50.0));
      expect(importedCat.goalPeriod, equals('weekly'));
    });
  });

  group('Sprint 4 E2EE Sync & PAW1 Encrypted Audio', () {
    test('encrypts score_timestamps, audio_notes, health_metrics inside pawenc1 payload and zeroes outer fields', () async {
      final sync = SyncService.instance;
      await sync.setBaseUrl('https://e2ee.example.com');
      await sync.setToken('paw_pat_testtoken123456');

      // Unlock vault via createVault mock
      final vaultSlots = <Map<String, dynamic>>[];
      final setupClient = MockClient((req) async {
        if (req.url.path.contains('/api/v1/e2ee/slots') &&
            (req.method == 'POST' || req.method == 'PUT')) {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          final incoming = body['slots'];
          if (incoming is List) {
            for (final item in incoming.whereType<Map>()) {
              final m = Map<String, dynamic>.from(item);
              vaultSlots.removeWhere((s) => s['slot'] == m['slot']);
              vaultSlots.add(m);
            }
          }
          return http.Response(jsonEncode({'ok': true}), 200);
        }
        return http.Response(jsonEncode({'slots': vaultSlots}), 200);
      });
      await E2eeService.instance.createVault(
        baseUrl: 'https://e2ee.example.com',
        token: 'paw_pat_testtoken123456',
        passphrase: 'strong-sprint4-passphrase',
        client: setupClient,
      );

      final db = LocalDatabase.instance;
      await db.upsertCategory(CategoryItem(
        id: 'cat_meditate',
        name: 'Meditation',
        type: CategoryType.duration,
        goalValue: 20,
        goalPeriod: 'daily',
      ));
      await db.upsertEntry(DayEntry(
        id: 'enc-entry-1',
        date: '2026-12-03',
        score: 4,
        scores: [4],
        scoreTimestamps: [1733220000000],
        notes: 'Secret reflection',
        audioNotes: [
          AudioAttachment(
            id: 'aud-1',
            durationMs: 6000,
            transcript: 'Private voice memo',
            url: '/api/v1/media/audio/aud-1',
            localPath: '/data/user/0/secret/entry_audio/aud-1.m4a',
          ),
        ],
        healthMetrics: {'sleep_minutes': 480, 'hrv_rmssd_ms': 71.2},
        isSynced: false,
      ));

      Map<String, dynamic>? pushedBody;
      final syncClient = MockClient((req) async {
        if (req.url.path.endsWith('/api/v1/e2ee/slots')) {
          return http.Response(jsonEncode({'slots': vaultSlots}), 200);
        }
        if (req.url.path.endsWith('/api/v1/sync/push')) {
          pushedBody = jsonDecode(req.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode({'synced_entry_ids': ['enc-entry-1']}),
            200,
          );
        }
        if (req.url.path.endsWith('/api/v1/sync/pull')) {
          // Echo back the pushed encrypted entry to verify decrypt roundtrip!
          return http.Response(
            jsonEncode({
              'server_timestamp': DateTime.now().toUtc().millisecondsSinceEpoch,
              'entries': pushedBody!['entries'],
              'categories': [],
              'custom_tags': [],
              'custom_palettes': [],
              'reminders': [],
            }),
            200,
          );
        }
        return http.Response('{}', 404);
      });

      final res = await sync.syncNow(client: syncClient, forceFullSync: true);
      expect(res.success, isTrue);
      expect(pushedBody, isNotNull);

      final pushedEntry = (pushedBody!['entries'] as List).first as Map<String, dynamic>;
      expect(pushedEntry['is_encrypted'], isTrue);
      expect(pushedEntry['score_timestamps'], equals('[]'));
      expect(pushedEntry['audio_notes'], equals('[]'));
      expect(pushedEntry['health_metrics'], equals('{}'));
      expect(pushedEntry['payload'].toString(), startsWith('pawenc1:'));

      // Verify decrypted payload strips local_path and keeps sprint 4 fields
      final dec = await E2eeService.instance.decryptPayload(pushedEntry['payload'] as String);
      expect(dec['score_timestamps'], equals([1733220000000]));
      expect((dec['health_metrics'] as Map)['sleep_minutes'], equals(480));
      final wireAud = (dec['audio_notes'] as List).first as Map<String, dynamic>;
      expect(wireAud['transcript'], equals('Private voice memo'));
      expect(wireAud.containsKey('local_path'), isFalse);

      // Verify category goal fields pushed
      final pushedCat = (pushedBody!['categories'] as List).first as Map<String, dynamic>;
      expect(pushedCat['goal_value'], equals(20.0));
      expect(pushedCat['goal_period'], equals('daily'));

      // Verify pulled entry restored cleanly in SQLite
      final pulled = await db.getEntryByDate('2026-12-03');
      expect(pulled!.scoreTimestamps, equals([1733220000000]));
      expect(pulled.healthMetrics['hrv_rmssd_ms'], equals(71.2));
      expect(pulled.audioNotes.first.transcript, equals('Private voice memo'));
    });

    test('encrypts/decrypts PAW1 audio bytes, refuses upload when vault locked, and supports AudioMemoService', () async {
      final tempDir = await Directory.systemTemp.createTemp('paw_audio_test_');
      addTearDown(() => tempDir.delete(recursive: true));

      final sync = SyncService.instance;
      await sync.setBaseUrl('https://media.example.com');
      await sync.setToken('paw_pat_audio123456');

      // Unlock vault
      final setupClient = MockClient((_) async => http.Response('{"ok":true}', 200));
      await E2eeService.instance.createVault(
        baseUrl: 'https://media.example.com',
        token: 'paw_pat_audio123456',
        passphrase: 'audio-test-passphrase',
        client: setupClient,
      );

      final sampleBytes = Uint8List.fromList([0x00, 0x00, 0x00, 0x20, 0x66, 0x74, 0x79, 0x70, 1, 2, 3, 4]);
      final enc = await E2eeService.instance.encryptBinaryBytes(sampleBytes);
      expect(E2eeService.isBinaryEncrypted(enc), isTrue);
      // Double-encrypt guard
      final encAgain = await E2eeService.instance.encryptBinaryBytes(enc);
      expect(encAgain, equals(enc));
      final dec = await E2eeService.instance.decryptBinaryBytes(enc);
      expect(dec, equals(sampleBytes));

      // Upload while unlocked -> sends PAW1 encrypted bytes
      final localAudio = File(p.join(tempDir.path, 'memo.m4a'));
      await localAudio.writeAsBytes(sampleBytes);

      Uint8List? uploadedPayload;
      String? deletedPath;
      final mediaClient = MockClient.streaming((req, bodyStream) async {
        final rawBody = await bodyStream.toBytes();
        if (req.method == 'POST' && req.url.path.endsWith('/api/v1/media/audio')) {
          uploadedPayload = Uint8List.fromList(rawBody);
          return http.StreamedResponse(
            Stream.value(utf8.encode(jsonEncode({
              'id': 'audio_abc123',
              'download_url': '/api/v1/media/audio/audio_abc123',
            }))),
            201,
          );
        }
        if (req.method == 'GET' && req.url.path.endsWith('/api/v1/media/audio/audio_abc123')) {
          expect(req.headers['Authorization'], equals('Bearer paw_pat_audio123456'));
          return http.StreamedResponse(Stream.value(enc), 200);
        }
        if (req.method == 'DELETE' && req.url.path.endsWith('/api/v1/media/audio/audio_abc123')) {
          deletedPath = req.url.path;
          return http.StreamedResponse(const Stream.empty(), 204);
        }
        return http.StreamedResponse(const Stream.empty(), 404);
      });

      final remoteUrl = await sync.uploadEntryAudio(
        localAudio,
        entryId: 'e1',
        durationMs: 4200,
        entryAudioDirOverride: tempDir.path,
        client: mediaClient,
      );
      expect(remoteUrl, equals('/api/v1/media/audio/audio_abc123'));
      expect(uploadedPayload, isNotNull);
      expect(utf8.decode(uploadedPayload!, allowMalformed: true), contains('PAW1'));

      // Download & decrypt via Bearer
      final downloaded = await sync.downloadAudioBytes(
        remoteUrl!,
        client: mediaClient,
      );
      expect(downloaded, equals(sampleBytes));

      // Lock vault -> uploadEntryAudio MUST refuse without making any HTTP request
      await E2eeService.instance.lock();
      bool calledWhileLocked = false;
      final lockedClient = MockClient((_) async {
        calledWhileLocked = true;
        return http.Response('{"download_url":"/api/v1/media/audio/bad"}', 201);
      });
      final refused = await sync.uploadEntryAudio(
        localAudio,
        entryAudioDirOverride: tempDir.path,
        client: lockedClient,
      );
      expect(refused, isNull);
      expect(calledWhileLocked, isFalse);

      // AudioMemoService record -> play -> delete
      final fakeAdapter = _FakeAudioMemoAdapter();
      final audioSvc = AudioMemoService(adapter: fakeAdapter);
      expect(await audioSvc.startRecording(entryAudioDirOverride: tempDir.path), isTrue);
      final attachment = await audioSvc.stopRecording(entryAudioDirOverride: tempDir.path);
      expect(attachment, isNotNull);
      expect(attachment!.durationMs, equals(4200));
      expect(
        await audioSvc.playAttachment(attachment, entryAudioDirOverride: tempDir.path),
        isTrue,
      );
      await audioSvc.deleteAttachment(
        attachment.copyWith(url: '/api/v1/media/audio/audio_abc123'),
        entryAudioDirOverride: tempDir.path,
        client: mediaClient,
      );
      expect(File(attachment.localPath!).existsSync(), isFalse);
      expect(deletedPath, equals('/api/v1/media/audio/audio_abc123'));
    });
  });

  group('HealthConnectService Auto-Import', () {
    test('merges daily metrics into existing SQLite entries (isSynced=false) and caches others', () async {
      final db = LocalDatabase.instance;
      await db.upsertEntry(DayEntry(
        id: 'hc-day-1',
        date: '2026-12-03',
        score: 4,
        scores: [4],
        isSynced: true,
      ));

      final hc = HealthConnectService(
        adapter: _FakeHealthConnectAdapter(
          summary: {
            '2026-12-03': {
              'sleep_minutes': 440,
              'deep_sleep_min': 88,
              'rem_sleep_min': 102,
              'steps': 8120,
              'active_kcal': 510,
              'resting_hr': 56,
              'hrv_rmssd_ms': 64.5,
              'unknown_field': 999, // must be stripped
            },
            '2026-12-02': {
              'steps': 6500,
            },
          },
        ),
      );

      final result = await hc.importRecentDays(days: 7, db: db);
      expect(result.daysWithData, equals(2));
      expect(result.entriesUpdated, equals(1));

      final updated = await db.getEntryByDate('2026-12-03');
      expect(updated!.isSynced, isFalse);
      expect(updated.healthMetrics['sleep_minutes'], equals(440));
      expect(updated.healthMetrics['steps'], equals(8120));
      expect(updated.healthMetrics.containsKey('unknown_field'), isFalse);

      // Day without entry is cached without creating a bogus mood entry
      expect(await db.getEntryByDate('2026-12-02'), isNull);
      final cached = await hc.getCachedMetricsForDate('2026-12-02');
      expect(cached['steps'], equals(6500));
    });
  });

  group('HabitGoalHelper (Daily & Weekly ISO Progress)', () {
    test('computes daily and ISO-week Mon..Sun progress accurately', () {
      final dailyCat = CategoryItem(
        id: 'cat_water',
        name: 'Water',
        type: CategoryType.counter,
        goalValue: 8,
        goalPeriod: 'daily',
      );
      final dailyProg = HabitGoalHelper.computeProgress(
        category: dailyCat,
        currentDayValue: 6,
        currentDate: DateTime(2026, 12, 3),
      );
      expect(dailyProg, isNotNull);
      expect(dailyProg!.ratio, closeTo(0.75, 0.001));
      expect(dailyProg.isAchieved, isFalse);

      final weeklyCat = CategoryItem(
        id: 'cat_run',
        name: 'Running',
        type: CategoryType.duration,
        goalValue: 150,
        goalPeriod: 'weekly',
      );
      // 2026-12-03 is Thursday; ISO week is Mon 2026-11-30 .. Sun 2026-12-06
      final weekEntries = [
        DayEntry(date: '2026-11-29', score: 4, habits: {'Running': 90}), // prev week (excluded)
        DayEntry(date: '2026-11-30', score: 4, habits: {'Running': 45}), // Mon (included)
        DayEntry(date: '2026-12-02', score: 5, habits: {'Running': 60}), // Wed (included)
        DayEntry(date: '2026-12-03', score: 5, habits: {'Running': 10}), // Thu (replaced by currentDayValue)
      ];
      final weeklyProg = HabitGoalHelper.computeProgress(
        category: weeklyCat,
        currentDayValue: 50,
        currentDate: DateTime(2026, 12, 3),
        weekEntries: weekEntries,
      );
      expect(weeklyProg, isNotNull);
      expect(weeklyProg!.currentValue, equals(155.0)); // 45 + 60 + 50
      expect(weeklyProg.isAchieved, isTrue);
      expect(weeklyProg.ratio, equals(1.0));
    });
  });

  group('TelemetryService HRV Ingestion & Daily Parsing', () {
    test('buffers RR intervals, sends rr_intervals_ms & hrv_rmssd to POST /api/v1/data, and parses avg_hrv_rmssd', () async {
      final telemetry = TelemetryService.instance;
      final metrics = telemetry.recordRrIntervals([800, 860, 800, 860, 800, 860]);
      expect(metrics, isNotNull);
      expect(telemetry.stateNotifier.value.latestHrv!.rmssdMs, closeTo(60.0, 0.1));

      Map<String, dynamic>? sentBody;
      final client = MockClient((req) async {
        if (req.url.path.endsWith('/api/v1/data')) {
          sentBody = jsonDecode(req.body) as Map<String, dynamic>;
          return http.Response('{"ok":true}', 200);
        }
        if (req.url.path.endsWith('/api/v1/statistics/daily')) {
          return http.Response(
            jsonEncode({
              'days': [
                {
                  'date': '2026-12-03',
                  'min_bpm': 55,
                  'avg_bpm': 71.5,
                  'max_bpm': 132,
                  'resting_bpm': 58,
                  'sample_count': 420,
                  'zone_resting_min': 30,
                  'zone_light_min': 15,
                  'zone_cardio_min': 5,
                  'zone_peak_min': 0,
                  'avg_hrv_rmssd': 58.4,
                },
              ],
            }),
            200,
          );
        }
        return http.Response('{}', 404);
      });

      final ok = await telemetry.ingestTelemetrySample(
        heartRate: 72,
        rrIntervalsMs: [800, 860, 820],
        hrvRmssd: 60.0,
        baseUrlOverride: 'https://hr.example.com',
        tokenOverride: 'paw_pat_hrtoken1234',
        client: client,
      );
      expect(ok, isTrue);
      final data = sentBody!['data'] as Map<String, dynamic>;
      expect(data['rr_intervals_ms'], equals([800.0, 860.0, 820.0]));
      expect(data['hrv_rmssd'], equals(60.0));

      final daily = await telemetry.fetchDailyHistory(
        days: 7,
        baseUrlOverride: 'https://hr.example.com',
        tokenOverride: 'paw_pat_hrtoken1234',
        client: client,
      );
      expect(daily.length, equals(1));
      expect(daily.first.avgHrvRmssd, closeTo(58.4, 0.01));
    });
  });

  group('Sprint 4 Widgets (Timestamps, Goals & Health Summary)', () {
    testWidgets('EmotionTimelineCard renders check-in timestamp chip', (tester) async {
      final ts = DateTime(2026, 12, 3, 14, 30).toUtc().millisecondsSinceEpoch;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: EmotionTimelineCard(
              scores: const [4],
              scoreTimestamps: [ts],
              palette: MoodPalette.classic,
              onScoreChanged: (_, __) {},
              onScoreDeleted: (_) {},
              onAddScore: (_) {},
              onTimestampChanged: (_, __) {},
            ),
          ),
        ),
      );
      expect(find.byIcon(Icons.schedule_rounded), findsOneWidget);
    });

    testWidgets('DayDetailScreen displays Health Summary, Habit Goal bar, and Voice Memos card', (tester) async {
      await tester.runAsync(() async {
        await LocalDatabase.instance.upsertCategory(CategoryItem(
          id: 'cat_steps_goal',
          name: 'Walks',
          type: CategoryType.counter,
          unit: 'walks',
          goalValue: 2,
          goalPeriod: 'daily',
        ));
      });

      final entry = DayEntry(
        date: '2026-12-03',
        score: 5,
        scores: [5],
        scoreTimestamps: [DateTime(2026, 12, 3, 9, 15).toUtc().millisecondsSinceEpoch],
        habits: {'Walks': 1},
        healthMetrics: {'sleep_minutes': 420, 'steps': 7500, 'hrv_rmssd_ms': 68.0},
      );

      await tester.pumpWidget(
        MaterialApp(
          home: DayDetailScreen(
            date: DateTime(2026, 12, 3),
            initialEntry: entry,
            palette: MoodPalette.classic,
            startInEditMode: true,
            onSave: (_) {},
          ),
        ),
      );

      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 200));
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Health Summary'), findsOneWidget);
      expect(find.text('Daily Goal'), findsOneWidget);
      expect(find.text('Dictate'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Voice Memos'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Voice Memos'), findsOneWidget);
    });
  });
}
