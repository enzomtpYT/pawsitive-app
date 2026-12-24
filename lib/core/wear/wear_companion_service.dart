import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../../features/entry/domain/models/day_entry.dart';
import '../../l10n/app_localizations.dart';
import '../database/local_database.dart';
import '../localization/locale_controller.dart';
import '../network/auth_api_service.dart';
import '../network/sync_service.dart';
import '../notifications/reminder_service.dart';

AppLocalizations _resolveWearL10n() {
  final code = LocaleController.instance.locale?.languageCode;
  if (code != null) {
    return lookupAppLocalizations(Locale(code == 'fr' ? 'fr' : 'en'));
  }
  try {
    final sys = WidgetsBinding.instance.platformDispatcher.locale.languageCode;
    return lookupAppLocalizations(Locale(sys == 'fr' ? 'fr' : 'en'));
  } catch (_) {
    return lookupAppLocalizations(const Locale('en'));
  }
}

class WearNode {
  final String id;
  final String displayName;

  const WearNode({required this.id, required this.displayName});
}

class WearConfigPushResult {
  final bool ok;
  final int connectedNodes;
  final String message;

  const WearConfigPushResult({
    required this.ok,
    this.connectedNodes = 0,
    required this.message,
  });
}

abstract class WearCompanionAdapter {
  Future<List<WearNode>> getConnectedNodes();
  Future<({bool ok, int connectedNodes, String? error})> pushConfigToWatch({
    required String serverUrl,
    required String accessToken,
    required bool allowCleartextLan,
    required List<String> favoriteTags,
  });
  Future<List<({String nodeId, String payload})>> drainPendingMoodCheckins();
  Future<List<({String nodeId, String payload})>> drainPendingTelemetryRelays();
  Future<bool> sendTelemetryRelayAck({
    required String nodeId,
    required int accepted,
    required int maxMeasuredAt,
  });
  void setCallbacks({
    void Function(String nodeId, String payload)? onMoodCheckin,
    void Function(String nodeId, String payload)? onTelemetryRelay,
  });
}

class MethodChannelWearCompanionAdapter implements WearCompanionAdapter {
  static const MethodChannel _channel =
      MethodChannel('com.enzomtp.pawsitive/wear');

  void Function(String nodeId, String payload)? _onMoodCheckin;
  void Function(String nodeId, String payload)? _onTelemetryRelay;
  bool _installed = false;

  void _ensureHandler() {
    if (_installed) return;
    _installed = true;
    _channel.setMethodCallHandler((call) async {
      final args = call.arguments;
      if (args is! Map) return;
      final nodeId = (args['node_id'] as String?) ?? '';
      final payload = (args['payload'] as String?) ?? '';
      if (payload.isEmpty) return;
      if (call.method == 'onWatchMoodCheckin') {
        _onMoodCheckin?.call(nodeId, payload);
      } else if (call.method == 'onWatchTelemetryRelay') {
        _onTelemetryRelay?.call(nodeId, payload);
      }
    });
  }

  @override
  void setCallbacks({
    void Function(String nodeId, String payload)? onMoodCheckin,
    void Function(String nodeId, String payload)? onTelemetryRelay,
  }) {
    _ensureHandler();
    _onMoodCheckin = onMoodCheckin;
    _onTelemetryRelay = onTelemetryRelay;
  }

  @override
  Future<List<WearNode>> getConnectedNodes() async {
    _ensureHandler();
    try {
      final raw =
          await _channel.invokeMethod<List<dynamic>>('getConnectedNodes');
      if (raw == null) return const [];
      return raw
          .whereType<Map>()
          .map((m) {
            return WearNode(
              id: (m['id'] as String?) ?? '',
              displayName: (m['displayName'] as String?) ?? 'Wear OS Watch',
            );
          })
          .where((n) => n.id.isNotEmpty)
          .toList();
    } on MissingPluginException {
      return const [];
    } on PlatformException {
      return const [];
    }
  }

  @override
  Future<({bool ok, int connectedNodes, String? error})> pushConfigToWatch({
    required String serverUrl,
    required String accessToken,
    required bool allowCleartextLan,
    required List<String> favoriteTags,
  }) async {
    _ensureHandler();
    try {
      final raw = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'pushConfigToWatch',
        {
          'server_url': serverUrl,
          'access_token': accessToken,
          'allow_cleartext_lan': allowCleartextLan,
          'favorite_tags': favoriteTags,
        },
      );
      if (raw == null) {
        return (
          ok: false,
          connectedNodes: 0,
          error: _resolveWearL10n().statCoreWearUnavailable
        );
      }
      return (
        ok: raw['ok'] == true,
        connectedNodes: (raw['connected_nodes'] as num?)?.toInt() ?? 0,
        error: raw['error'] as String?,
      );
    } on MissingPluginException {
      return (
        ok: false,
        connectedNodes: 0,
        error: _resolveWearL10n().statCoreWearPlayUnavailable
      );
    } on PlatformException catch (e) {
      return (
        ok: false,
        connectedNodes: 0,
        error: e.message ?? _resolveWearL10n().statCoreWearPushFailed
      );
    }
  }

  @override
  Future<List<({String nodeId, String payload})>>
      drainPendingMoodCheckins() async {
    _ensureHandler();
    try {
      final raw = await _channel
          .invokeMethod<List<dynamic>>('drainPendingMoodCheckins');
      if (raw == null) return const [];
      return raw
          .whereType<Map>()
          .map((m) => (
                nodeId: (m['node_id'] as String?) ?? '',
                payload: (m['payload'] as String?) ?? '',
              ))
          .where((e) => e.payload.isNotEmpty)
          .toList();
    } on MissingPluginException {
      return const [];
    } on PlatformException {
      return const [];
    }
  }

  @override
  Future<List<({String nodeId, String payload})>>
      drainPendingTelemetryRelays() async {
    _ensureHandler();
    try {
      final raw = await _channel
          .invokeMethod<List<dynamic>>('drainPendingTelemetryRelays');
      if (raw == null) return const [];
      return raw
          .whereType<Map>()
          .map((m) => (
                nodeId: (m['node_id'] as String?) ?? '',
                payload: (m['payload'] as String?) ?? '',
              ))
          .where((e) => e.payload.isNotEmpty)
          .toList();
    } on MissingPluginException {
      return const [];
    } on PlatformException {
      return const [];
    }
  }

  @override
  Future<bool> sendTelemetryRelayAck({
    required String nodeId,
    required int accepted,
    required int maxMeasuredAt,
  }) async {
    _ensureHandler();
    try {
      return (await _channel.invokeMethod<bool>('sendTelemetryRelayAck', {
            'node_id': nodeId,
            'accepted': accepted,
            'max_measured_at': maxMeasuredAt,
          })) ??
          false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }
}

class WearCompanionService {
  static final WearCompanionService instance = WearCompanionService();
  static const String _processedIdsKey = 'pawsitive_wear_processed_checkin_ids';

  WearCompanionAdapter adapter;
  final http.Client _sharedClient = http.Client();
  VoidCallback? onEntriesUpdated;

  WearCompanionService({WearCompanionAdapter? adapter})
      : adapter = adapter ?? MethodChannelWearCompanionAdapter();

  Future<List<WearNode>> getConnectedNodes() => adapter.getConnectedNodes();

  /// Pushes the phone's current server URL, LAN HTTP flag, and favorite tags to the connected
  /// Wear OS watch over Data Layer without requiring PAT-minting permissions.
  Future<WearConfigPushResult> syncServerConfigToWatch({
    LocalDatabase? db,
  }) async {
    final l10n = _resolveWearL10n();
    final sync = SyncService.instance;
    final baseUrl = (await sync.getBaseUrl()).trim();
    if (baseUrl.isEmpty) {
      return WearConfigPushResult(
        ok: false,
        message: l10n.statCoreWearConfigureUrlFirst,
      );
    }
    final allowCleartext = await sync.getAllowInsecureHttp();
    if (!(await sync.isBaseUrlAllowed(baseUrl))) {
      return WearConfigPushResult(
        ok: false,
        message: l10n.statCoreWearHttpsRequired,
      );
    }
    final database = db ?? LocalDatabase.instance;
    final tags = await database.getAllCustomTags();
    final favoriteTags = tags
        .map((t) => t.name.trim())
        .where((s) => s.isNotEmpty)
        .take(12)
        .toList();

    final push = await adapter.pushConfigToWatch(
      serverUrl: baseUrl,
      accessToken: '',
      allowCleartextLan: allowCleartext,
      favoriteTags: favoriteTags,
    );
    if (!push.ok) {
      return WearConfigPushResult(
        ok: false,
        message: push.error ?? l10n.statCoreWearUnreachable,
      );
    }
    return WearConfigPushResult(
      ok: true,
      connectedNodes: push.connectedNodes,
      message: push.connectedNodes > 0
          ? l10n.statCoreWearSyncedCount(push.connectedNodes)
          : l10n.statCoreWearQueued,
    );
  }

  /// Mints a least-privilege (`telemetry:write`, `telemetry:read`) Personal Access Token
  /// and pushes server URL + PAT + favorite tags to the paired Wear OS watch over Data Layer.
  /// If the phone's auth token lacks token-minting scope, still pushes `server_url` +
  /// `favorite_tags` so the user never has to type the URL on the watch.
  Future<WearConfigPushResult> autoPairConnectedWatch({
    http.Client? client,
    LocalDatabase? db,
  }) async {
    final l10n = _resolveWearL10n();
    final sync = SyncService.instance;
    final baseUrl = (await sync.getBaseUrl()).trim();
    final authToken = await sync.getToken();
    if (baseUrl.isEmpty || authToken == null || authToken.isEmpty) {
      return WearConfigPushResult(
        ok: false,
        message: l10n.statCoreWearSignInFirst,
      );
    }

    final allowCleartext = await sync.getAllowInsecureHttp();
    if (!(await sync.isBaseUrlAllowed(baseUrl))) {
      return WearConfigPushResult(
        ok: false,
        message: l10n.statCoreWearHttpsRequired,
      );
    }

    // Mint a dedicated least-privilege telemetry PAT (zero diary access!)
    String scopedToken = '';
    try {
      final created = await AuthApiService.instance.createToken(
        name: 'Wear OS Auto-Pair',
        scopes: const ['telemetry:write', 'telemetry:read'],
        client: client,
      );
      scopedToken = created.rawToken.trim();
    } catch (_) {
      // Phone token may not have token-minting scope; still push server_url + favorite_tags below.
    }

    final database = db ?? LocalDatabase.instance;
    final tags = await database.getAllCustomTags();
    final favoriteTags = tags
        .map((t) => t.name.trim())
        .where((s) => s.isNotEmpty)
        .take(12)
        .toList();

    final push = await adapter.pushConfigToWatch(
      serverUrl: baseUrl,
      accessToken: scopedToken,
      allowCleartextLan: allowCleartext,
      favoriteTags: favoriteTags,
    );
    if (!push.ok) {
      return WearConfigPushResult(
        ok: false,
        message: push.error ?? l10n.statCoreWearUnreachable,
      );
    }

    if (scopedToken.isEmpty) {
      return WearConfigPushResult(
        ok: true,
        connectedNodes: push.connectedNodes,
        message: push.connectedNodes > 0
            ? l10n.statCoreWearUrlSentGetCode
            : l10n.statCoreWearUrlQueuedOpenPair,
      );
    }

    return WearConfigPushResult(
      ok: true,
      connectedNodes: push.connectedNodes,
      message: push.connectedNodes > 0
          ? l10n.statCoreWearAutoPairedCount(push.connectedNodes)
          : l10n.statCoreWearAutoPairQueued,
    );
  }

  /// Parses a `/pawsitive/mood_checkin` JSON payload from WatchApp and persists it into SQLite
  /// (`isSynced: false` so standard client-side E2EE encryption & sync uploads it safely).
  Future<DayEntry?> ingestWatchMoodPayload(
    String payloadJson, {
    LocalDatabase? db,
  }) async {
    try {
      final decoded = jsonDecode(payloadJson);
      if (decoded is! Map<String, dynamic>) return null;

      final checkinId = (decoded['id'] as String?)?.trim() ?? '';
      final score = (decoded['score'] as num?)?.toInt();
      if (score == null || score < 1 || score > 5) return null;

      // Deduplicate retried BT deliveries by watch check-in UUID
      if (checkinId.isNotEmpty) {
        final prefs = await SharedPreferences.getInstance();
        final seen = prefs.getStringList(_processedIdsKey) ?? <String>[];
        if (seen.contains(checkinId)) return null;
        seen.add(checkinId);
        if (seen.length > 100) {
          seen.removeRange(0, seen.length - 100);
        }
        await prefs.setStringList(_processedIdsKey, seen);
      }

      final tsMs = (decoded['timestamp_ms'] as num?)?.toInt() ??
          DateTime.now().toUtc().millisecondsSinceEpoch;
      final localDt = DateTime.fromMillisecondsSinceEpoch(tsMs).toLocal();
      final dateKey = ReminderService.formatDateKey(localDt);

      final incomingTags = (decoded['tags'] as List<dynamic>?)
              ?.map((e) => e.toString().trim())
              .where((s) => s.isNotEmpty)
              .toList() ??
          const <String>[];
      final incomingNote = (decoded['note'] as String?)?.trim();

      final database = db ?? LocalDatabase.instance;
      final existing = await database.getEntryByDate(dateKey);

      final DayEntry updated;
      if (existing != null && !existing.isDeleted) {
        final mergedTags = <String>{...existing.tags, ...incomingTags}.toList();
        final paddedTs = [
          ...existing.scoreTimestamps,
          if (existing.scoreTimestamps.length < existing.scores.length)
            ...List<int>.filled(
              existing.scores.length - existing.scoreTimestamps.length,
              0,
            ),
          tsMs,
        ];
        final mergedNote = (incomingNote == null || incomingNote.isEmpty)
            ? existing.notes
            : (existing.notes != null && existing.notes!.trim().isNotEmpty
                ? '${existing.notes!.trim()}\n$incomingNote'
                : incomingNote);
        updated = existing.copyWith(
          score: score,
          scores: [...existing.scores, score],
          scoreTimestamps: paddedTs,
          tags: mergedTags,
          notes: mergedNote,
          isSynced: false,
          updatedAt: tsMs,
        );
      } else {
        updated = DayEntry(
          date: dateKey,
          score: score,
          scores: [score],
          scoreTimestamps: [tsMs],
          paletteId: 'classic',
          tags: incomingTags,
          notes: (incomingNote != null && incomingNote.isNotEmpty)
              ? incomingNote
              : null,
          isSynced: false,
          createdAt: tsMs,
          updatedAt: tsMs,
        );
      }

      await database.upsertEntry(updated);
      await ReminderService.instance.onEntryLoggedForDate(dateKey);
      onEntriesUpdated?.call();
      return updated;
    } catch (_) {
      return null;
    }
  }

  /// Forwards a `/pawsitive/telemetry_relay` payload from WatchApp to `POST /api/v1/data/batch`
  /// and sends `/pawsitive/telemetry_relay_ack` back to the watch node on success.
  Future<int> forwardTelemetryRelayPayload(
    String nodeId,
    String payloadJson, {
    http.Client? client,
  }) async {
    final sync = SyncService.instance;
    final rawBase = (await sync.getBaseUrl()).trim();
    final token = await sync.getToken();
    if (rawBase.isEmpty || token == null || token.isEmpty) return 0;
    if (!(await sync.isBaseUrlAllowed(rawBase))) return 0;

    try {
      final decoded = jsonDecode(payloadJson);
      if (decoded is! Map<String, dynamic>) return 0;
      final rawSamples = decoded['samples'];
      if (rawSamples is! List || rawSamples.isEmpty) return 0;

      final normalizedSamples = <Map<String, dynamic>>[];
      int maxMeasuredAt = 0;
      for (final item in rawSamples.whereType<Map>()) {
        final m = Map<String, dynamic>.from(item);
        final measuredAt = (m['measured_at'] as num?)?.toInt() ?? 0;
        if (measuredAt > maxMeasuredAt) maxMeasuredAt = measuredAt;
        final dataRaw = m['data'];
        if (dataRaw is! Map) continue;
        final data = Map<String, dynamic>.from(dataRaw);
        // Normalize watch flat `battery` -> nested `battery_level.percent` if needed
        if (data['battery_level'] == null && data['battery'] is num) {
          final pct = (data.remove('battery') as num).toInt().clamp(0, 100);
          data['battery_level'] = {'percent': pct};
        }
        normalizedSamples.add({
          'measured_at': measuredAt,
          'data': data,
        });
      }
      if (normalizedSamples.isEmpty) return 0;

      var rootUrl = rawBase;
      while (rootUrl.endsWith('/')) {
        rootUrl = rootUrl.substring(0, rootUrl.length - 1);
      }
      if (rootUrl.endsWith('/api/v1')) {
        rootUrl = rootUrl.substring(0, rootUrl.length - 7);
      }

      final httpClient = client ?? _sharedClient;
      final res = await httpClient
          .post(
            Uri.parse('$rootUrl/api/v1/data/batch'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer ${token.trim()}',
            },
            body: jsonEncode({'samples': normalizedSamples}),
          )
          .timeout(const Duration(seconds: 15));

      if (res.statusCode == 200 || res.statusCode == 201) {
        if (nodeId.isNotEmpty) {
          await adapter.sendTelemetryRelayAck(
            nodeId: nodeId,
            accepted: normalizedSamples.length,
            maxMeasuredAt: maxMeasuredAt,
          );
        }
        return normalizedSamples.length;
      }
      return 0;
    } catch (_) {
      return 0;
    }
  }

  /// Attaches live Bluetooth Data Layer listeners and drains any buffered offline messages.
  Future<void> initialize({
    VoidCallback? onEntriesUpdatedCallback,
    LocalDatabase? db,
    http.Client? client,
  }) async {
    if (onEntriesUpdatedCallback != null) {
      onEntriesUpdated = onEntriesUpdatedCallback;
    }
    adapter.setCallbacks(
      onMoodCheckin: (_, payload) {
        ingestWatchMoodPayload(payload, db: db);
      },
      onTelemetryRelay: (nodeId, payload) {
        forwardTelemetryRelayPayload(nodeId, payload, client: client);
      },
    );
    await drainAllPending(db: db, client: client);
  }

  Future<void> drainAllPending({
    LocalDatabase? db,
    http.Client? client,
  }) async {
    final moods = await adapter.drainPendingMoodCheckins();
    for (final m in moods) {
      await ingestWatchMoodPayload(m.payload, db: db);
    }
    final relays = await adapter.drainPendingTelemetryRelays();
    for (final r in relays) {
      await forwardTelemetryRelayPayload(r.nodeId, r.payload, client: client);
    }
  }
}
