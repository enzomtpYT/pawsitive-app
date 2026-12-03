import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:pawsitive/core/crypto/e2ee_service.dart';
import 'package:pawsitive/core/database/local_database.dart';
import 'package:pawsitive/core/network/sync_service.dart';
import 'package:pawsitive/core/notifications/reminder_service.dart';
import 'package:pawsitive/core/platform/home_widget_service.dart';
import 'package:pawsitive/core/security/secure_storage_service.dart';
import 'package:pawsitive/core/wear/wear_companion_service.dart';
import 'package:pawsitive/features/entry/data/datasources/backup_service.dart';
import 'package:pawsitive/features/entry/domain/models/category_item.dart';
import 'package:pawsitive/features/entry/domain/models/day_entry.dart';
import 'package:pawsitive/features/reminders/domain/models/reminder.dart';

class _FakeHomeWidgetAdapter implements HomeWidgetAdapter {
  HomeWidgetPayload? lastPayload;
  List<Map<String, dynamic>> pendingMoods = [];
  String? initialShortcut;

  @override
  Future<bool> updateWidgetState(HomeWidgetPayload payload) async {
    lastPayload = payload;
    return true;
  }

  @override
  Future<List<Map<String, dynamic>>> drainPendingWidgetMoods() async {
    final copy = List<Map<String, dynamic>>.from(pendingMoods);
    pendingMoods = [];
    return copy;
  }

  @override
  Future<String?> consumeInitialShortcut() async {
    final s = initialShortcut;
    initialShortcut = null;
    return s;
  }

  @override
  void setCallbacks({
    ValueChanged<String>? onShortcutLaunched,
    VoidCallback? onWidgetMoodLogged,
  }) {}
}

class _FakeWearAdapter implements WearCompanionAdapter {
  Map<String, dynamic>? lastPushedConfig;
  List<({String nodeId, String payload})> pendingMoods = [];
  List<({String nodeId, String payload})> pendingRelays = [];
  Map<String, dynamic>? lastRelayAck;

  @override
  Future<List<WearNode>> getConnectedNodes() async =>
      const [WearNode(id: 'watch-1', displayName: 'Pixel Watch')];

  @override
  Future<({bool ok, int connectedNodes, String? error})> pushConfigToWatch({
    required String serverUrl,
    required String accessToken,
    required bool allowCleartextLan,
    required List<String> favoriteTags,
  }) async {
    lastPushedConfig = {
      'server_url': serverUrl,
      'access_token': accessToken,
      'allow_cleartext_lan': allowCleartextLan,
      'favorite_tags': favoriteTags,
    };
    return (ok: true, connectedNodes: 1, error: null);
  }

  @override
  Future<List<({String nodeId, String payload})>> drainPendingMoodCheckins() async {
    final copy = List.of(pendingMoods);
    pendingMoods = [];
    return copy;
  }

  @override
  Future<List<({String nodeId, String payload})>> drainPendingTelemetryRelays() async {
    final copy = List.of(pendingRelays);
    pendingRelays = [];
    return copy;
  }

  @override
  Future<bool> sendTelemetryRelayAck({
    required String nodeId,
    required int accepted,
    required int maxMeasuredAt,
  }) async {
    lastRelayAck = {
      'node_id': nodeId,
      'accepted': accepted,
      'max_measured_at': maxMeasuredAt,
    };
    return true;
  }

  @override
  void setCallbacks({
    void Function(String nodeId, String payload)? onMoodCheckin,
    void Function(String nodeId, String payload)? onTelemetryRelay,
  }) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    SecureStorageService.instance.setAdapterForTesting(InMemorySecureStorageAdapter());
    await E2eeService.instance.resetForTesting(status: VaultStatus.off);
    SyncService.instance.connectivityCheckerForTesting = () async => true;
    SyncService.instance.resetBackoff();
    final db = await LocalDatabase.instance.database;
    await db.delete('day_entries');
    await db.delete('categories');
    await db.delete('custom_tags');
  });

  group('Smart Reminders (days, skip_if_logged, inline quick-log actions)', () {
    test('Reminder model normalizes days, formats daysLabel, and roundtrips JSON & Backup V2', () async {
      final r = Reminder.fromJson({
        'id': 'rem-weekdays',
        'hour': 20,
        'minute': 30,
        'message': 'Evening check-in',
        'is_enabled': true,
        'days': [5, 1, 3, 1, 99, 2, 4],
        'skip_if_logged': 1,
      });
      expect(r.days, equals([1, 2, 3, 4, 5]));
      expect(r.daysLabel, equals('Weekdays'));
      expect(r.skipIfLogged, isTrue);

      final weekends = r.copyWith(days: [7, 6]);
      expect(weekends.daysLabel, equals('Weekends'));

      // Legacy payload omitting days & skip_if_logged defaults gracefully
      final legacy = Reminder.fromJson({
        'id': 'rem-legacy',
        'hour': 9,
        'minute': 0,
        'message': 'Morning',
      });
      expect(legacy.days, equals([1, 2, 3, 4, 5, 6, 7]));
      expect(legacy.daysLabel, equals('Daily'));
      expect(legacy.skipIfLogged, isFalse);

      // Save and verify V2 Backup export preserves days & skip_if_logged
      await ReminderService.instance.saveReminder(r);
      final v2Json = await BackupService().exportToV2Json();
      final decoded = jsonDecode(v2Json) as Map<String, dynamic>;
      final exportedRem = (decoded['reminders'] as List).first as Map<String, dynamic>;
      expect(exportedRem['days'], equals([1, 2, 3, 4, 5]));
      expect(exportedRem['skip_if_logged'], isTrue);
    });

    test('computeScheduledDates respects ISO weekday mask and skipIfLogged for today', () {
      // 2026-12-03 is Thursday (ISO weekday 4) at 10:00
      final now = DateTime(2026, 12, 3, 10, 0);
      const reminder = Reminder(
        id: 'rem-1',
        hour: 20,
        minute: 0,
        days: [4, 6], // Thu & Sat only
        skipIfLogged: true,
      );

      final whenNotLogged = ReminderService.computeScheduledDates(
        reminder,
        now: now,
        horizonDays: 7,
        todayAlreadyLogged: false,
      );
      expect(whenNotLogged.length, equals(2));
      expect(whenNotLogged[0], equals(DateTime(2026, 12, 3, 20, 0))); // Thu
      expect(whenNotLogged[1], equals(DateTime(2026, 12, 5, 20, 0))); // Sat

      final whenLogged = ReminderService.computeScheduledDates(
        reminder,
        now: now,
        horizonDays: 7,
        todayAlreadyLogged: true,
      );
      expect(whenLogged.length, equals(1));
      expect(whenLogged.first, equals(DateTime(2026, 12, 5, 20, 0))); // Skipped Thu!
    });

    test('inline 1-5 notification action logs mood with timestamp directly into SQLite', () async {
      expect(ReminderService.parseQuickMoodActionId('quick_mood_4'), equals(4));
      expect(ReminderService.parseQuickMoodActionId('quick_mood_9'), isNull);
      expect(ReminderService.parseQuickMoodActionId(null), isNull);

      final refNow = DateTime(2026, 12, 3, 20, 15);
      const response = NotificationResponse(
        notificationResponseType: NotificationResponseType.selectedNotificationAction,
        actionId: 'quick_mood_5',
        payload: 'open_date:2026-12-03',
      );
      final saved = await ReminderService.handleQuickMoodActionResponse(
        response,
        now: refNow,
      );
      expect(saved, isNotNull);
      expect(saved!.date, equals('2026-12-03'));
      expect(saved.score, equals(5));
      expect(saved.scoreTimestamps.length, equals(1));

      final reloaded = await LocalDatabase.instance.getEntryByDate('2026-12-03');
      expect(reloaded, isNotNull);
      expect(reloaded!.score, equals(5));
      expect(reloaded.isSynced, isFalse);
    });
  });

  group('Android Home Screen Widgets Payload & Pending Queue', () {
    test('builds accurate streak, 7d summary, and drains 1-tap widget moods into SQLite', () async {
      final now = DateTime(2026, 12, 3, 18, 0);
      final entries = [
        DayEntry(date: '2026-12-01', score: 3),
        DayEntry(date: '2026-12-02', score: 4),
        DayEntry(date: '2026-12-03', score: 5),
      ];
      final payload = HomeWidgetService.buildPayload(
        entries: entries,
        latestBpm: 72,
        latestHrv: 64.5,
        now: now,
      );
      expect(payload.todayScore, equals(5));
      expect(payload.todayLabel, contains('5/5'));
      expect(payload.streakDays, equals(3));
      expect(payload.weekSummary, contains('3 4 5'));
      expect(payload.latestBpm, equals(72));
      expect(payload.latestHrv, closeTo(64.5, 0.01));

      final fakeAdapter = _FakeHomeWidgetAdapter()
        ..pendingMoods = [
          {
            'score': 4,
            'timestamp_ms': DateTime(2026, 12, 3, 19, 30).toUtc().millisecondsSinceEpoch,
          },
        ];
      final widgetSvc = HomeWidgetService(adapter: fakeAdapter);
      final imported = await widgetSvc.drainPendingWidgetMoods();
      expect(imported, equals(1));

      final saved = await LocalDatabase.instance.getEntryByDate('2026-12-03');
      expect(saved, isNotNull);
      expect(saved!.score, equals(4));
      expect(saved.scoreTimestamps.length, equals(1));
    });
  });

  group('Wear OS Data Layer Phone Companion Bridge', () {
    test('autoPairConnectedWatch mints least-privilege telemetry PAT and pushes /pawsitive/config', () async {
      final sync = SyncService.instance;
      await sync.setBaseUrl('https://wear.example.com');
      await sync.setToken('user_jwt_token_secret');
      await LocalDatabase.instance.addCustomTag(
        CustomTag(id: 't1', categoryId: 'cat_activities', name: 'Running'),
      );

      Map<String, dynamic>? patReqBody;
      final client = MockClient((req) async {
        if (req.url.path.endsWith('/api/v1/auth/tokens') && req.method == 'POST') {
          patReqBody = jsonDecode(req.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode({
              'id': 'pat-wear-1',
              'name': 'Wear OS Auto-Pair',
              'token_prefix': 'paw_pat_1234',
              'scopes': ['telemetry:write', 'telemetry:read'],
              'created_at': 1733260000000,
              'raw_token': 'paw_pat_scoped_watch_token_999',
            }),
            201,
          );
        }
        return http.Response('{}', 404);
      });

      final fakeWear = _FakeWearAdapter();
      final wearSvc = WearCompanionService(adapter: fakeWear);
      final res = await wearSvc.autoPairConnectedWatch(client: client);
      expect(res.ok, isTrue);
      expect(res.connectedNodes, equals(1));
      expect(patReqBody!['scopes'], equals(['telemetry:write', 'telemetry:read']));
      expect(fakeWear.lastPushedConfig!['access_token'], equals('paw_pat_scoped_watch_token_999'));
      expect(fakeWear.lastPushedConfig!['favorite_tags'], contains('Running'));
    });

    test('ingests /pawsitive/mood_checkin into SQLite (deduped) and relays /pawsitive/telemetry_relay to /data/batch', () async {
      final fakeWear = _FakeWearAdapter();
      final wearSvc = WearCompanionService(adapter: fakeWear);

      final ts = DateTime(2026, 12, 3, 15, 45).toUtc().millisecondsSinceEpoch;
      final moodJson = jsonEncode({
        'id': 'watch-mood-uuid-1',
        'score': 4,
        'timestamp_ms': ts,
        'tags': ['Walk', 'Sunny'],
        'note': 'Dictated from watch',
      });

      final first = await wearSvc.ingestWatchMoodPayload(moodJson);
      expect(first, isNotNull);
      expect(first!.score, equals(4));
      expect(first.tags, containsAll(['Walk', 'Sunny']));
      expect(first.notes, equals('Dictated from watch'));
      expect(first.isSynced, isFalse);

      // Retried BT delivery with same UUID must be deduplicated
      final dup = await wearSvc.ingestWatchMoodPayload(moodJson);
      expect(dup, isNull);

      // Telemetry relay forwarding to POST /api/v1/data/batch + ack
      await SyncService.instance.setBaseUrl('https://wear.example.com');
      await SyncService.instance.setToken('paw_pat_relay123');
      Map<String, dynamic>? batchBody;
      final relayClient = MockClient((req) async {
        if (req.url.path.endsWith('/api/v1/data/batch') && req.method == 'POST') {
          batchBody = jsonDecode(req.body) as Map<String, dynamic>;
          return http.Response(jsonEncode({'accepted': 1}), 200);
        }
        return http.Response('{}', 404);
      });

      final relayJson = jsonEncode({
        'samples': [
          {
            'measured_at': ts,
            'data': {
              'heart_rate': 78,
              'battery': 85,
              'rr_intervals_ms': [810.0, 835.0],
              'hrv_rmssd': 42.5,
            },
          },
        ],
      });
      final accepted = await wearSvc.forwardTelemetryRelayPayload(
        'watch-node-1',
        relayJson,
        client: relayClient,
      );
      expect(accepted, equals(1));
      final sample0 = (batchBody!['samples'] as List).first as Map<String, dynamic>;
      expect((sample0['data'] as Map)['battery_level'], equals({'percent': 85}));
      expect(fakeWear.lastRelayAck!['accepted'], equals(1));
      expect(fakeWear.lastRelayAck!['max_measured_at'], equals(ts));
    });
  });
}
