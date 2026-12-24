import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:http/http.dart' as http;
import '../../features/stats/domain/hrv_calculator.dart';
import '../../l10n/app_localizations.dart';
import '../health/health_connect_service.dart';
import '../localization/locale_controller.dart';
import '../security/biometric_service.dart';
import 'sync_service.dart';

class BleHeartRateReading {
  final int heartRate;
  final bool sensorContactSupported;
  final bool sensorContactDetected;
  final int? energyExpendedJ;
  final List<double> rrIntervalsMs;

  const BleHeartRateReading({
    required this.heartRate,
    this.sensorContactSupported = false,
    this.sensorContactDetected = false,
    this.energyExpendedJ,
    this.rrIntervalsMs = const [],
  });
}

class TelemetrySamplePoint {
  final DateTime timestamp;
  final int bpm;

  const TelemetrySamplePoint({
    required this.timestamp,
    required this.bpm,
  });
}

class DailyHeartRatePoint {
  final String date;
  final int minBpm;
  final double avgBpm;
  final int maxBpm;
  final int restingBpm;
  final int sampleCount;
  final double zoneRestingMin;
  final double zoneLightMin;
  final double zoneCardioMin;
  final double zonePeakMin;
  final double? avgHrvRmssd;

  const DailyHeartRatePoint({
    required this.date,
    required this.minBpm,
    required this.avgBpm,
    required this.maxBpm,
    required this.restingBpm,
    required this.sampleCount,
    required this.zoneRestingMin,
    required this.zoneLightMin,
    required this.zoneCardioMin,
    required this.zonePeakMin,
    this.avgHrvRmssd,
  });

  factory DailyHeartRatePoint.fromJson(Map<String, dynamic> json) {
    return DailyHeartRatePoint(
      date: (json['date'] as String?) ?? '',
      minBpm: (json['min_bpm'] as num?)?.toInt() ?? 0,
      avgBpm: (json['avg_bpm'] as num?)?.toDouble() ?? 0,
      maxBpm: (json['max_bpm'] as num?)?.toInt() ?? 0,
      restingBpm: (json['resting_bpm'] as num?)?.toInt() ?? 0,
      sampleCount: (json['sample_count'] as num?)?.toInt() ?? 0,
      zoneRestingMin: (json['zone_resting_min'] as num?)?.toDouble() ?? 0,
      zoneLightMin: (json['zone_light_min'] as num?)?.toDouble() ?? 0,
      zoneCardioMin: (json['zone_cardio_min'] as num?)?.toDouble() ?? 0,
      zonePeakMin: (json['zone_peak_min'] as num?)?.toDouble() ?? 0,
      avgHrvRmssd: (json['avg_hrv_rmssd'] as num?)?.toDouble(),
    );
  }
}

class TelemetryState {
  final int? latestBpm;
  final int? batteryPercent;
  final HrvMetrics? latestHrv;
  final bool bleStreaming;
  final bool wsConnected;
  final bool isScanning;
  final bool ingestionPaused;
  final String? deviceName;
  final String? deviceId;
  final String statusMessage;
  final List<TelemetrySamplePoint> recentSamples;

  const TelemetryState({
    this.latestBpm,
    this.batteryPercent,
    this.latestHrv,
    this.bleStreaming = false,
    this.wsConnected = false,
    this.isScanning = false,
    this.ingestionPaused = false,
    this.deviceName,
    this.deviceId,
    this.statusMessage = '',
    this.recentSamples = const [],
  });

  bool get isLive => bleStreaming || wsConnected;

  TelemetryState copyWith({
    int? latestBpm,
    bool clearLatestBpm = false,
    int? batteryPercent,
    HrvMetrics? latestHrv,
    bool clearLatestHrv = false,
    bool? bleStreaming,
    bool? wsConnected,
    bool? isScanning,
    bool? ingestionPaused,
    String? deviceName,
    String? deviceId,
    String? statusMessage,
    List<TelemetrySamplePoint>? recentSamples,
  }) {
    return TelemetryState(
      latestBpm: clearLatestBpm ? null : (latestBpm ?? this.latestBpm),
      batteryPercent: batteryPercent ?? this.batteryPercent,
      latestHrv: clearLatestHrv ? null : (latestHrv ?? this.latestHrv),
      bleStreaming: bleStreaming ?? this.bleStreaming,
      wsConnected: wsConnected ?? this.wsConnected,
      isScanning: isScanning ?? this.isScanning,
      ingestionPaused: ingestionPaused ?? this.ingestionPaused,
      deviceName: deviceName ?? this.deviceName,
      deviceId: deviceId ?? this.deviceId,
      statusMessage: statusMessage ?? this.statusMessage,
      recentSamples: recentSamples ?? this.recentSamples,
    );
  }
}

class TelemetryService {
  static final TelemetryService instance = TelemetryService();

  static AppLocalizations _l10n() {
    final code = LocaleController.instance.locale?.languageCode;
    if (code != null) {
      return lookupAppLocalizations(Locale(code == 'fr' ? 'fr' : 'en'));
    }
    try {
      final sys =
          WidgetsBinding.instance.platformDispatcher.locale.languageCode;
      return lookupAppLocalizations(Locale(sys == 'fr' ? 'fr' : 'en'));
    } catch (_) {
      return lookupAppLocalizations(const Locale('en'));
    }
  }

  static final Guid heartRateServiceUuid = Guid('180d');
  static final Guid heartRateMeasurementCharUuid = Guid('2a37');
  static final Guid batteryServiceUuid = Guid('180f');
  static final Guid batteryLevelCharUuid = Guid('2a19');

  static const int _maxSamples = 60;
  static const MethodChannel _bleChannel =
      MethodChannel('com.enzomtp.pawsitive/ble');

  /// Requests Android 12+ (`BLUETOOTH_SCAN`, `BLUETOOTH_CONNECT`, `POST_NOTIFICATIONS`)
  /// runtime permissions while suppressing spurious app-lock prompts.
  Future<bool> requestBlePermissions() async {
    try {
      final granted = await BiometricService.instance.runWithLockSuppressed(
        () => _bleChannel.invokeMethod<bool>('requestBlePermissions'),
      );
      return granted ?? true;
    } on MissingPluginException {
      return true;
    } on PlatformException {
      return false;
    }
  }

  Future<void> _startBleForegroundService(String deviceName,
      {int bpm = 0}) async {
    try {
      await _bleChannel.invokeMethod<void>('startForegroundService', {
        'deviceName': deviceName,
        'bpm': bpm,
      });
    } on MissingPluginException {
      // Ignored on non-Android platforms or host tests
    } on PlatformException {
      // Ignored if foreground service cannot start on this platform
    }
  }

  Future<void> _updateBleForegroundNotification(
      String deviceName, int bpm) async {
    try {
      await _bleChannel.invokeMethod<void>('updateForegroundNotification', {
        'deviceName': deviceName,
        'bpm': bpm,
      });
    } on MissingPluginException {
      // Ignored on non-Android platforms or host tests
    } on PlatformException {
      // Ignored if notification update fails on this platform
    }
  }

  Future<void> _stopBleForegroundService() async {
    try {
      await _bleChannel.invokeMethod<void>('stopForegroundService');
    } on MissingPluginException {
      // Ignored on non-Android platforms or host tests
    } on PlatformException {
      // Ignored if foreground service is already stopped
    }
  }

  final SyncService _syncService = SyncService.instance;
  final ValueNotifier<TelemetryState> stateNotifier =
      ValueNotifier<TelemetryState>(const TelemetryState());

  BluetoothDevice? _connectedDevice;
  StreamSubscription<List<int>>? _hrSubscription;
  StreamSubscription<List<int>>? _batterySubscription;
  StreamSubscription<BluetoothConnectionState>? _connectionSubscription;
  StreamSubscription<bool>? _isScanningSubscription;

  WebSocket? _ws;
  StreamSubscription<dynamic>? _wsSubscription;
  final http.Client _sharedClient = http.Client();
  DateTime? _lastBleIngestAt;
  DateTime? _lastHrvPersistAt;
  String? _cachedBleBaseUrl;
  String? _cachedBleToken;
  final List<double> _rrBuffer = <double>[];
  final List<double> _pendingRrForIngest = <double>[];
  static const int _maxRrBufferSize = 120;

  TelemetryService() {
    try {
      _isScanningSubscription = FlutterBluePlus.isScanning.listen((scanning) {
        stateNotifier.value =
            stateNotifier.value.copyWith(isScanning: scanning);
      });
    } catch (_) {
      // Ignored in test environment where FlutterBluePlus is unmocked
    }
  }

  /// Parses a Bluetooth LE GATT Heart Rate Measurement (0x2A37) byte array.
  static BleHeartRateReading? parseBleHeartRatePacket(List<int> bytes) {
    if (bytes.length < 2) {
      return null;
    }

    final flags = bytes[0] & 0xFF;
    final isUint16 = (flags & 0x01) != 0;
    final contactBits = (flags >> 1) & 0x03;
    final contactSupported = (contactBits & 0x02) != 0;
    final contactDetected = contactBits == 0x03;
    final hasEnergyExpended = (flags & 0x08) != 0;
    final hasRrIntervals = (flags & 0x10) != 0;

    int offset = 1;
    int bpm;
    if (isUint16) {
      if (bytes.length < offset + 2) return null;
      bpm = (bytes[offset] & 0xFF) | ((bytes[offset + 1] & 0xFF) << 8);
      offset += 2;
    } else {
      bpm = bytes[offset] & 0xFF;
      offset += 1;
    }

    int? energyExpended;
    if (hasEnergyExpended) {
      if (bytes.length < offset + 2) return null;
      energyExpended =
          (bytes[offset] & 0xFF) | ((bytes[offset + 1] & 0xFF) << 8);
      offset += 2;
    }

    final rrIntervals = <double>[];
    if (hasRrIntervals) {
      while (offset + 1 < bytes.length) {
        final rawRr =
            (bytes[offset] & 0xFF) | ((bytes[offset + 1] & 0xFF) << 8);
        rrIntervals.add((rawRr / 1024.0) * 1000.0);
        offset += 2;
      }
    }

    return BleHeartRateReading(
      heartRate: bpm,
      sensorContactSupported: contactSupported,
      sensorContactDetected: contactDetected,
      energyExpendedJ: energyExpended,
      rrIntervalsMs: rrIntervals,
    );
  }

  /// Parses a Bluetooth LE GATT Battery Level (0x2A19) characteristic payload.
  static int? parseBleBatteryPacket(List<int> bytes) {
    if (bytes.isEmpty) return null;
    final pct = bytes[0] & 0xFF;
    return pct.clamp(0, 100);
  }

  static String _resolveRootUrl(String rawBaseUrl) {
    var trimmed = rawBaseUrl.trim();
    while (trimmed.endsWith('/')) {
      trimmed = trimmed.substring(0, trimmed.length - 1);
    }
    if (trimmed.endsWith('/api/v1')) {
      return trimmed.substring(0, trimmed.length - 7);
    }
    return trimmed;
  }

  List<TelemetrySamplePoint> _appendSample(int bpm, DateTime ts) {
    final current = stateNotifier.value.recentSamples;
    final next = List<TelemetrySamplePoint>.from(current)
      ..add(TelemetrySamplePoint(timestamp: ts, bpm: bpm));
    if (next.length > _maxSamples) {
      return next.sublist(next.length - _maxSamples);
    }
    return next;
  }

  void clearSamples() {
    _rrBuffer.clear();
    _pendingRrForIngest.clear();
    stateNotifier.value = stateNotifier.value.copyWith(
      clearLatestBpm: true,
      clearLatestHrv: true,
      recentSamples: const [],
    );
  }

  /// Appends incoming BLE RR-intervals (ms) into the rolling window and computes
  /// updated RMSSD/SDNN HRV metrics when at least 2 valid intervals exist.
  HrvMetrics? recordRrIntervals(List<double> intervalsMs) {
    if (intervalsMs.isEmpty) return stateNotifier.value.latestHrv;
    for (final rr in intervalsMs) {
      if (rr.isFinite &&
          rr >= HrvCalculator.minPhysiologicalRrMs &&
          rr <= HrvCalculator.maxPhysiologicalRrMs) {
        _rrBuffer.add(rr);
        _pendingRrForIngest.add(rr);
      }
    }
    if (_rrBuffer.length > _maxRrBufferSize) {
      _rrBuffer.removeRange(0, _rrBuffer.length - _maxRrBufferSize);
    }
    if (_pendingRrForIngest.length > _maxRrBufferSize) {
      _pendingRrForIngest.removeRange(
        0,
        _pendingRrForIngest.length - _maxRrBufferSize,
      );
    }
    final metrics = HrvCalculator.compute(_rrBuffer);
    if (metrics != null) {
      stateNotifier.value = stateNotifier.value.copyWith(latestHrv: metrics);
    }
    return metrics;
  }

  /// Builds the live telemetry WebSocket v2 URL without embedding tokens in query parameters.
  static String buildWebSocketUrl(String rawBaseUrl) {
    final rootUrl = _resolveRootUrl(rawBaseUrl);
    final wsBase = rootUrl.startsWith('https://')
        ? rootUrl.replaceFirst('https://', 'wss://')
        : rootUrl.startsWith('http://')
            ? rootUrl.replaceFirst('http://', 'ws://')
            : 'wss://$rootUrl';
    return '$wsBase/api/v2/data/real_time?types=heart_rate,battery_level,ingestion_pause';
  }

  /// Strips tokens, credentials, and URLs from exception messages before surfacing in UI state.
  static String sanitizeErrorMessage(Object error) {
    var msg = error.toString();
    msg =
        msg.replaceAll(RegExp(r'paw_pat_[A-Za-z0-9._-]+'), '[redacted-token]');
    msg = msg.replaceAll(
      RegExp(r'(Bearer\s+)[A-Za-z0-9._~+/=-]+', caseSensitive: false),
      r'$1[redacted]',
    );
    msg = msg.replaceAll(
      RegExp(r'(access_token=)[^&\s]+', caseSensitive: false),
      r'$1[redacted]',
    );
    msg = msg.replaceAll(
      RegExp(r'(?:https?|wss?)://[^\s,)\]]+', caseSensitive: false),
      '[server-url]',
    );
    if (msg.length > 160) {
      msg = '${msg.substring(0, 157)}...';
    }
    return msg;
  }

  /// Connects to the backend WebSocket v2 live stream to observe wearable heart rate on the phone.
  Future<bool> connectWebSocket({
    String? baseUrlOverride,
    String? tokenOverride,
  }) async {
    await disconnectWebSocket();

    final rawUrl = baseUrlOverride ?? await _syncService.getBaseUrl();
    final token = tokenOverride ?? await _syncService.getToken();
    final rootUrl = _resolveRootUrl(rawUrl);

    if (rootUrl.isEmpty || token == null || token.trim().isEmpty) {
      stateNotifier.value = stateNotifier.value.copyWith(
        wsConnected: false,
        statusMessage: _l10n().statCoreTelConfigureSync,
      );
      return false;
    }

    if (SyncService.isInsecureHttpUrl(rootUrl) &&
        !(await _syncService.getAllowInsecureHttp())) {
      stateNotifier.value = stateNotifier.value.copyWith(
        wsConnected: false,
        statusMessage: _l10n().statCoreTelHttpsRequired,
      );
      return false;
    }

    final wsUri = buildWebSocketUrl(rootUrl);

    stateNotifier.value = stateNotifier.value.copyWith(
      statusMessage: _l10n().statCoreTelConnectingWs,
    );

    try {
      final socket = await WebSocket.connect(
        wsUri,
        headers: {
          'Authorization': 'Bearer ${token.trim()}',
        },
      ).timeout(const Duration(seconds: 10));
      _ws = socket;
      stateNotifier.value = stateNotifier.value.copyWith(
        wsConnected: true,
        statusMessage: _l10n().statCoreTelConnectedWs,
      );

      _wsSubscription = socket.listen(
        _handleWsMessage,
        onError: (_) {
          stateNotifier.value = stateNotifier.value.copyWith(
            wsConnected: false,
            statusMessage: _l10n().statCoreTelWsError,
          );
          _cleanupWs();
        },
        onDone: () {
          if (stateNotifier.value.wsConnected) {
            stateNotifier.value = stateNotifier.value.copyWith(
              wsConnected: false,
              statusMessage: _l10n().statCoreTelWsDisconnected,
            );
          }
          _cleanupWs();
        },
      );
      return true;
    } catch (e) {
      stateNotifier.value = stateNotifier.value.copyWith(
        wsConnected: false,
        statusMessage: _l10n().statCoreTelWsFailed(sanitizeErrorMessage(e)),
      );
      return false;
    }
  }

  void _handleWsMessage(dynamic raw) {
    if (raw is! String) return;
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return;

    final plainInt = int.tryParse(trimmed);
    if (plainInt != null && plainInt > 0 && plainInt <= 300) {
      final now = DateTime.now();
      stateNotifier.value = stateNotifier.value.copyWith(
        latestBpm: plainInt,
        recentSamples: _appendSample(plainInt, now),
      );
      return;
    }

    try {
      final decoded = jsonDecode(trimmed);
      if (decoded is! Map<String, dynamic>) return;

      final type = decoded['type'];
      final data = decoded['data'] is Map<String, dynamic>
          ? decoded['data'] as Map<String, dynamic>
          : null;

      if (type == 'ingestion_pause' || decoded.containsKey('ingestionPause')) {
        final paused = decoded.containsKey('ingestionPause')
            ? true
            : (data?['paused'] == true || decoded['paused'] == true);
        stateNotifier.value =
            stateNotifier.value.copyWith(ingestionPaused: paused);
        return;
      }

      int? bat;
      final batteryLevelObj = decoded['batteryLevel'] is Map<String, dynamic>
          ? decoded['batteryLevel'] as Map<String, dynamic>
          : data?['battery_level'] is Map<String, dynamic>
              ? data!['battery_level'] as Map<String, dynamic>
              : null;
      final rawBat = batteryLevelObj?['percent'] ??
          data?['percent'] ??
          data?['battery'] ??
          decoded['percent'] ??
          decoded['battery'];
      if (rawBat is num) {
        bat = rawBat.toInt().clamp(0, 100);
      }

      if (type == 'battery_level' && bat != null) {
        stateNotifier.value = stateNotifier.value.copyWith(batteryPercent: bat);
        return;
      }

      final hrObj = decoded['heartRate'] is Map<String, dynamic>
          ? decoded['heartRate'] as Map<String, dynamic>
          : null;
      final rawHrv =
          hrObj?['hrv_rmssd'] ?? data?['hrv_rmssd'] ?? decoded['hrv_rmssd'];
      HrvMetrics? parsedHrv;
      if (rawHrv is num && rawHrv >= 1 && rawHrv <= 300) {
        final rmssd = rawHrv.toDouble();
        parsedHrv = HrvMetrics(
          rmssdMs: rmssd,
          sdnnMs: stateNotifier.value.latestHrv?.sdnnMs ?? 0,
          meanRrMs: stateNotifier.value.latestHrv?.meanRrMs ?? 0,
          validIntervalCount:
              stateNotifier.value.latestHrv?.validIntervalCount ?? 0,
          recoveryStatus: HrvCalculator.classifyRecovery(rmssd),
        );
      }
      final rawHr = hrObj?['bpm'] ??
          data?['heart_rate'] ??
          decoded['heart_rate'] ??
          decoded['bpm'];
      if (rawHr is num) {
        final bpm = rawHr.round();
        if (bpm > 0 && bpm <= 300) {
          final now = DateTime.now();
          stateNotifier.value = stateNotifier.value.copyWith(
            latestBpm: bpm,
            batteryPercent: bat ?? stateNotifier.value.batteryPercent,
            latestHrv: parsedHrv ?? stateNotifier.value.latestHrv,
            ingestionPaused: false,
            recentSamples: _appendSample(bpm, now),
          );
        }
      } else if (bat != null || parsedHrv != null) {
        stateNotifier.value = stateNotifier.value.copyWith(
          batteryPercent: bat ?? stateNotifier.value.batteryPercent,
          latestHrv: parsedHrv ?? stateNotifier.value.latestHrv,
        );
      }
    } catch (_) {
      // Ignore malformed frames
    }
  }

  void _cleanupWs() {
    _wsSubscription?.cancel();
    _wsSubscription = null;
    _ws = null;
  }

  Future<void> disconnectWebSocket() async {
    final socket = _ws;
    _cleanupWs();
    if (socket != null) {
      try {
        await socket.close();
      } catch (_) {}
    }
    if (stateNotifier.value.wsConnected) {
      stateNotifier.value = stateNotifier.value.copyWith(
        wsConnected: false,
        statusMessage: _l10n().statCoreTelDisconnectedStream,
      );
    }
  }

  /// Pushes a live heart rate, optional battery level, and optional HRV/RR-intervals to `POST /api/v1/data`.
  Future<bool> ingestTelemetrySample({
    required int heartRate,
    int? batteryPercent,
    List<double>? rrIntervalsMs,
    double? hrvRmssd,
    int? measuredAt,
    String? baseUrlOverride,
    String? tokenOverride,
    http.Client? client,
  }) async {
    final rawUrl = baseUrlOverride ?? await _syncService.getBaseUrl();
    final token = tokenOverride ?? await _syncService.getToken();
    final rootUrl = _resolveRootUrl(rawUrl);
    if (rootUrl.isEmpty || token == null || token.trim().isEmpty) {
      return false;
    }

    final httpClient = client ?? _sharedClient;
    final ts = measuredAt ?? DateTime.now().toUtc().millisecondsSinceEpoch;

    try {
      final dataMap = <String, dynamic>{
        'heart_rate': heartRate,
      };
      if (batteryPercent != null) {
        dataMap['battery_level'] = {'percent': batteryPercent.clamp(0, 100)};
      }
      if (rrIntervalsMs != null && rrIntervalsMs.isNotEmpty) {
        final validRr = rrIntervalsMs
            .where((rr) =>
                rr.isFinite &&
                rr >= HrvCalculator.minPhysiologicalRrMs &&
                rr <= HrvCalculator.maxPhysiologicalRrMs)
            .take(_maxRrBufferSize)
            .map((rr) => (rr * 10).round() / 10.0)
            .toList();
        if (validRr.isNotEmpty) {
          dataMap['rr_intervals_ms'] = validRr;
        }
      }
      if (hrvRmssd != null &&
          hrvRmssd.isFinite &&
          hrvRmssd >= 1 &&
          hrvRmssd <= 300) {
        dataMap['hrv_rmssd'] = (hrvRmssd * 10).round() / 10.0;
      }

      final res = await httpClient
          .post(
            Uri.parse('$rootUrl/api/v1/data'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer ${token.trim()}',
            },
            body: jsonEncode({
              'measured_at': ts,
              'data': dataMap,
            }),
          )
          .timeout(const Duration(seconds: 8));

      if (res.statusCode == 200 || res.statusCode == 201) {
        stateNotifier.value = stateNotifier.value.copyWith(
          latestBpm: heartRate,
          batteryPercent: batteryPercent ?? stateNotifier.value.batteryPercent,
          statusMessage: _l10n().statCoreTelPushedBpm(heartRate),
        );
        return true;
      }
      if (res.statusCode == 423) {
        stateNotifier.value = stateNotifier.value.copyWith(
          ingestionPaused: true,
          statusMessage: _l10n().statCoreTelServerPaused423,
        );
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  /// Toggles server-side telemetry ingestion pause (`POST` or `DELETE /api/v1/data/ingestion_pause`).
  Future<bool> setIngestionPaused(
    bool paused, {
    String? baseUrlOverride,
    String? tokenOverride,
    http.Client? client,
  }) async {
    final rawUrl = baseUrlOverride ?? await _syncService.getBaseUrl();
    final token = tokenOverride ?? await _syncService.getToken();
    final rootUrl = _resolveRootUrl(rawUrl);
    if (rootUrl.isEmpty || token == null || token.trim().isEmpty) {
      return false;
    }

    final httpClient = client ?? _sharedClient;
    final uri = Uri.parse('$rootUrl/api/v1/data/ingestion_pause');
    final headers = {
      'Authorization': 'Bearer ${token.trim()}',
      if (paused) 'Content-Type': 'application/json',
    };

    try {
      final res = paused
          ? await httpClient
              .post(
                uri,
                headers: headers,
                body: jsonEncode({'duration_seconds': 3600}),
              )
              .timeout(const Duration(seconds: 8))
          : await httpClient
              .delete(uri, headers: headers)
              .timeout(const Duration(seconds: 8));
      if (res.statusCode == 200) {
        stateNotifier.value = stateNotifier.value.copyWith(
          ingestionPaused: paused,
          statusMessage: paused
              ? _l10n().statHrIngestionPausedSnack
              : _l10n().statHrIngestionResumedSnack,
        );
        return true;
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  /// Fetches server telemetry statistics (`24h`, `7d`, `30d`) from `GET /api/v1/statistics`.
  Future<Map<String, dynamic>?> fetchStatistics({
    String timeRange = '24h',
    String? baseUrlOverride,
    String? tokenOverride,
    http.Client? client,
  }) async {
    final rawUrl = baseUrlOverride ?? await _syncService.getBaseUrl();
    final token = tokenOverride ?? await _syncService.getToken();
    final rootUrl = _resolveRootUrl(rawUrl);
    if (rootUrl.isEmpty || token == null || token.trim().isEmpty) {
      return null;
    }

    final httpClient = client ?? _sharedClient;

    try {
      final res = await httpClient.get(
        Uri.parse('$rootUrl/api/v1/statistics?time_range=$timeRange'),
        headers: {'Authorization': 'Bearer ${token.trim()}'},
      ).timeout(const Duration(seconds: 8));
      if (res.statusCode == 200) {
        return jsonDecode(res.body) as Map<String, dynamic>;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Fetches per-day aggregated heart rate history (`GET /api/v1/statistics/daily?days=N`).
  Future<List<DailyHeartRatePoint>> fetchDailyHistory({
    int days = 90,
    String? baseUrlOverride,
    String? tokenOverride,
    http.Client? client,
  }) async {
    final rawUrl = baseUrlOverride ?? await _syncService.getBaseUrl();
    final token = tokenOverride ?? await _syncService.getToken();
    final rootUrl = _resolveRootUrl(rawUrl);
    if (rootUrl.isEmpty || token == null || token.trim().isEmpty) {
      return const [];
    }

    final httpClient = client ?? _sharedClient;

    try {
      final res = await httpClient.get(
        Uri.parse('$rootUrl/api/v1/statistics/daily?days=$days'),
        headers: {'Authorization': 'Bearer ${token.trim()}'},
      ).timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body);
        if (decoded is Map<String, dynamic> && decoded['days'] is List) {
          return (decoded['days'] as List)
              .whereType<Map<String, dynamic>>()
              .map(DailyHeartRatePoint.fromJson)
              .where((d) => d.date.isNotEmpty)
              .toList();
        }
      }
      return const [];
    } catch (_) {
      return const [];
    }
  }

  /// Approves a 6-digit Wear OS pairing code (`POST /api/v1/watch/pair/approve`).
  Future<({bool ok, String message})> approveWatchPairingCode(
    String code, {
    String deviceName = 'Wear OS Smartwatch',
    String? baseUrlOverride,
    String? tokenOverride,
    http.Client? client,
  }) async {
    final l10n = _l10n();
    final clean = code.trim();
    if (clean.length != 6 || int.tryParse(clean) == null) {
      return (ok: false, message: l10n.statCoreTelEnter6Digit);
    }

    final rawUrl = baseUrlOverride ?? await _syncService.getBaseUrl();
    final token = tokenOverride ?? await _syncService.getToken();
    final rootUrl = _resolveRootUrl(rawUrl);
    if (rootUrl.isEmpty || token == null || token.trim().isEmpty) {
      return (ok: false, message: l10n.statCoreTelConfigureSyncPeriod);
    }

    final httpClient = client ?? _sharedClient;

    try {
      final res = await httpClient
          .post(
            Uri.parse('$rootUrl/api/v1/watch/pair/approve'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer ${token.trim()}',
            },
            body: jsonEncode({
              'code': clean,
              'device_name': deviceName,
            }),
          )
          .timeout(const Duration(seconds: 10));

      if (res.statusCode == 200 || res.statusCode == 201) {
        return (
          ok: true,
          message: l10n.statCoreTelWatchPaired,
        );
      }
      return (
        ok: false,
        message: l10n.statCoreTelPairingFailedHttp(res.statusCode),
      );
    } catch (e) {
      return (
        ok: false,
        message: l10n.statCoreTelApproveFailed(sanitizeErrorMessage(e))
      );
    }
  }

  /// Scans for Bluetooth LE devices.
  Stream<List<ScanResult>> get scanResults => FlutterBluePlus.scanResults;

  Future<void> startScan(
      {Duration timeout = const Duration(seconds: 15)}) async {
    try {
      final permitted = await requestBlePermissions();
      if (!permitted) {
        stateNotifier.value = stateNotifier.value.copyWith(
          isScanning: false,
          statusMessage: _l10n().statCoreTelBlePermDenied,
        );
        return;
      }

      if (await FlutterBluePlus.isSupported == false) {
        stateNotifier.value = stateNotifier.value.copyWith(
          statusMessage: _l10n().statCoreTelBleUnsupported,
        );
        return;
      }

      stateNotifier.value = stateNotifier.value.copyWith(
        isScanning: true,
        statusMessage: _l10n().statCoreTelBleScanning,
      );

      await FlutterBluePlus.startScan(
        timeout: timeout,
        androidUsesFineLocation: false,
      );
    } catch (e) {
      stateNotifier.value = stateNotifier.value.copyWith(
        isScanning: false,
        statusMessage:
            _l10n().statCoreTelBleScanFailed(sanitizeErrorMessage(e)),
      );
    }
  }

  Future<void> stopScan() async {
    try {
      await FlutterBluePlus.stopScan();
      stateNotifier.value = stateNotifier.value.copyWith(isScanning: false);
    } catch (_) {}
  }

  /// Connects to a selected BLE Device and subscribes to Heart Rate (0x180D) and Battery (0x180F).
  Future<bool> connectToBleDevice(BluetoothDevice device) async {
    await stopScan();
    await disconnectBleDevice();

    final name = device.platformName.isNotEmpty
        ? device.platformName
        : (device.advName.isNotEmpty
            ? device.advName
            : _l10n().statCoreTelBleDefaultName);

    stateNotifier.value = stateNotifier.value.copyWith(
      deviceName: name,
      deviceId: device.remoteId.str,
      statusMessage: _l10n().statCoreTelBleConnecting(name),
    );

    try {
      await device.connect(
        license: License.nonprofit,
        timeout: const Duration(seconds: 12),
        autoConnect: false,
      );
      _connectedDevice = device;

      _connectionSubscription =
          device.connectionState.listen((connectionState) {
        if (connectionState == BluetoothConnectionState.disconnected) {
          stateNotifier.value = stateNotifier.value.copyWith(
            bleStreaming: false,
            statusMessage: _l10n().statCoreTelBleDisconnectedFrom(name),
          );
          _cleanupSubscriptions();
        }
      });

      final services = await device.discoverServices();
      BluetoothCharacteristic? hrChar;
      BluetoothCharacteristic? batChar;

      for (final s in services) {
        if (s.uuid == heartRateServiceUuid) {
          for (final c in s.characteristics) {
            if (c.uuid == heartRateMeasurementCharUuid) {
              hrChar = c;
            }
          }
        } else if (s.uuid == batteryServiceUuid) {
          for (final c in s.characteristics) {
            if (c.uuid == batteryLevelCharUuid) {
              batChar = c;
            }
          }
        }
      }

      if (hrChar == null) {
        stateNotifier.value = stateNotifier.value.copyWith(
          bleStreaming: false,
          statusMessage: _l10n().statCoreTelBleNoHrService(name),
        );
        return false;
      }

      if (batChar != null) {
        try {
          if (batChar.properties.read) {
            final val = await batChar.read();
            final bat = parseBleBatteryPacket(val);
            if (bat != null) {
              stateNotifier.value =
                  stateNotifier.value.copyWith(batteryPercent: bat);
            }
          }
          if (batChar.properties.notify) {
            await batChar.setNotifyValue(true);
            _batterySubscription = batChar.onValueReceived.listen((bytes) {
              final bat = parseBleBatteryPacket(bytes);
              if (bat != null) {
                stateNotifier.value =
                    stateNotifier.value.copyWith(batteryPercent: bat);
              }
            });
          }
        } catch (_) {}
      }

      _cachedBleBaseUrl = await _syncService.getBaseUrl();
      _cachedBleToken = await _syncService.getToken();
      _lastBleIngestAt = null;

      await hrChar.setNotifyValue(true);
      _hrSubscription = hrChar.onValueReceived.listen((bytes) {
        final reading = parseBleHeartRatePacket(bytes);
        if (reading != null &&
            reading.heartRate >= 25 &&
            reading.heartRate <= 255) {
          final now = DateTime.now();
          HrvMetrics? hrvMetrics = stateNotifier.value.latestHrv;
          if (reading.rrIntervalsMs.isNotEmpty) {
            hrvMetrics = recordRrIntervals(reading.rrIntervalsMs);
          }
          stateNotifier.value = stateNotifier.value.copyWith(
            latestBpm: reading.heartRate,
            latestHrv: hrvMetrics,
            bleStreaming: true,
            statusMessage:
                _l10n().statCoreTelBleStreaming(reading.heartRate, name),
            recentSamples: _appendSample(reading.heartRate, now),
          );
          // Periodically persist daily HRV RMSSD into today's health_metrics (at most every 30s)
          if (hrvMetrics != null &&
              hrvMetrics.validIntervalCount >= 5 &&
              (_lastHrvPersistAt == null ||
                  now.difference(_lastHrvPersistAt!).inSeconds >= 30)) {
            _lastHrvPersistAt = now;
            final todayIso =
                '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
            unawaited(
              HealthConnectService.instance
                  .recordDailyHrv(todayIso, hrvMetrics.rmssdMs),
            );
          }
          // Throttle BLE HTTP uploads & foreground notification updates to >= 2s cadence
          final lastPush = _lastBleIngestAt;
          if (lastPush == null ||
              now.difference(lastPush).inMilliseconds >= 2000) {
            _lastBleIngestAt = now;
            final rrBatch = List<double>.from(_pendingRrForIngest);
            _pendingRrForIngest.clear();
            unawaited(
                _updateBleForegroundNotification(name, reading.heartRate));
            unawaited(ingestTelemetrySample(
              heartRate: reading.heartRate,
              batteryPercent: stateNotifier.value.batteryPercent,
              rrIntervalsMs: rrBatch.isNotEmpty ? rrBatch : null,
              hrvRmssd: hrvMetrics?.rmssdMs,
              baseUrlOverride: _cachedBleBaseUrl,
              tokenOverride: _cachedBleToken,
            ));
          }
        }
      });

      unawaited(_startBleForegroundService(name));

      stateNotifier.value = stateNotifier.value.copyWith(
        bleStreaming: true,
        deviceName: name,
        deviceId: device.remoteId.str,
        statusMessage: _l10n().statCoreTelBleConnected(name),
      );
      return true;
    } catch (e) {
      await disconnectBleDevice();
      stateNotifier.value = stateNotifier.value.copyWith(
        bleStreaming: false,
        statusMessage:
            _l10n().statCoreTelBleConnFailed(sanitizeErrorMessage(e)),
      );
      return false;
    }
  }

  void dispose() {
    _isScanningSubscription?.cancel();
    _isScanningSubscription = null;
    _cleanupSubscriptions();
    _cleanupWs();
  }

  void _cleanupSubscriptions() {
    _hrSubscription?.cancel();
    _hrSubscription = null;
    _batterySubscription?.cancel();
    _batterySubscription = null;
    _connectionSubscription?.cancel();
    _connectionSubscription = null;
    _connectedDevice = null;
  }

  Future<void> disconnectBleDevice() async {
    // Capture device reference BEFORE clearing subscriptions so disconnect() actually executes!
    final device = _connectedDevice;
    _cleanupSubscriptions();
    _cachedBleBaseUrl = null;
    _cachedBleToken = null;
    _lastBleIngestAt = null;
    _lastHrvPersistAt = null;
    _rrBuffer.clear();
    _pendingRrForIngest.clear();
    await _stopBleForegroundService();
    if (device != null) {
      try {
        await device.disconnect();
      } catch (_) {}
    }
    stateNotifier.value = stateNotifier.value.copyWith(
      bleStreaming: false,
      statusMessage: _l10n().statCoreTelBleMonitorDisconnected,
    );
  }
}
