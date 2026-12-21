import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../database/local_database.dart';
import '../security/biometric_service.dart';

enum HealthConnectAvailability {
  available,
  updateRequired,
  unavailable,
}

class HealthImportResult {
  final int daysWithData;
  final int entriesUpdated;
  final Map<String, Map<String, double>> importedByDate;

  const HealthImportResult({
    required this.daysWithData,
    required this.entriesUpdated,
    required this.importedByDate,
  });
}

abstract class HealthConnectAdapter {
  Future<HealthConnectAvailability> isAvailable();
  Future<bool> hasPermissions();
  Future<bool> requestPermissions();
  Future<Map<String, Map<String, double>>> readDailySummary({int days = 7});
}

class MethodChannelHealthConnectAdapter implements HealthConnectAdapter {
  static const MethodChannel _channel =
      MethodChannel('com.enzomtp.pawsitive/health_connect');

  @override
  Future<HealthConnectAvailability> isAvailable() async {
    try {
      final res = await _channel.invokeMethod<String>('isAvailable');
      switch (res) {
        case 'available':
          return HealthConnectAvailability.available;
        case 'update_required':
          return HealthConnectAvailability.updateRequired;
        default:
          return HealthConnectAvailability.unavailable;
      }
    } on MissingPluginException {
      return HealthConnectAvailability.unavailable;
    } on PlatformException {
      return HealthConnectAvailability.unavailable;
    }
  }

  @override
  Future<bool> hasPermissions() async {
    try {
      return (await _channel.invokeMethod<bool>('hasPermissions')) ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<bool> requestPermissions() async {
    try {
      return await BiometricService.instance.runWithLockSuppressed(
        () async =>
            (await _channel.invokeMethod<bool>('requestPermissions')) ?? false,
      );
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<Map<String, Map<String, double>>> readDailySummary({int days = 7}) async {
    try {
      final raw = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'readDailySummary',
        {'days': days.clamp(1, 30)},
      );
      if (raw == null) return const {};
      final result = <String, Map<String, double>>{};
      raw.forEach((dayKey, metricsVal) {
        if (dayKey is String && metricsVal is Map) {
          final parsed = <String, double>{};
          metricsVal.forEach((k, v) {
            if (k is String && v is num && v.isFinite) {
              parsed[k] = v.toDouble();
            }
          });
          if (parsed.isNotEmpty) {
            result[dayKey] = parsed;
          }
        }
      });
      return result;
    } on MissingPluginException {
      return const {};
    } on PlatformException {
      return const {};
    }
  }
}

class HealthConnectService {
  static final HealthConnectService instance = HealthConnectService();

  static const String prefEnabled = 'health_connect_enabled';
  static const String prefLastImportMs = 'health_connect_last_import_ms';
  static const String prefDailyCache = 'health_connect_daily_cache';

  static const Set<String> allowedMetricKeys = {
    'sleep_minutes',
    'deep_sleep_min',
    'rem_sleep_min',
    'steps',
    'active_kcal',
    'hrv_rmssd_ms',
    'resting_hr',
  };

  HealthConnectAdapter adapter;

  HealthConnectService({HealthConnectAdapter? adapter})
      : adapter = adapter ?? MethodChannelHealthConnectAdapter();

  Future<bool> isEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(prefEnabled) ?? false;
  }

  Future<void> setEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(prefEnabled, enabled);
  }

  Future<int?> getLastImportMs() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(prefLastImportMs);
  }

  Future<HealthConnectAvailability> checkAvailability() => adapter.isAvailable();
  Future<bool> hasPermissions() => adapter.hasPermissions();
  Future<bool> requestPermissions() => adapter.requestPermissions();

  /// Sanitizes a raw metric map to finite non-negative allowed keys.
  static Map<String, double> sanitizeMetrics(Map<String, double> raw) {
    final out = <String, double>{};
    raw.forEach((key, value) {
      if (allowedMetricKeys.contains(key) && value.isFinite && value >= 0) {
        out[key] = value;
      }
    });
    return out;
  }

  /// Returns any cached Health Connect metrics for [isoDate] (useful when
  /// opening a day that does not yet have a saved mood entry).
  Future<Map<String, double>> getCachedMetricsForDate(String isoDate) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(prefDailyCache);
      if (raw == null || raw.isEmpty) return const {};
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return const {};
      final dayMap = decoded[isoDate];
      if (dayMap is! Map) return const {};
      final out = <String, double>{};
      dayMap.forEach((k, v) {
        if (k is String && v is num && v.isFinite) {
          out[k] = v.toDouble();
        }
      });
      return sanitizeMetrics(out);
    } catch (_) {
      return const {};
    }
  }

  /// Silently imports the last [days] from Health Connect if the feature is
  /// enabled, permissions are granted, and the last import is older than
  /// [cooldown] (defaults to 24 hours / 1 day).
  Future<HealthImportResult?> importIfStale({
    Duration cooldown = const Duration(hours: 24),
    int days = 7,
    LocalDatabase? db,
  }) async {
    try {
      if (!await isEnabled()) return null;
      final lastMs = await getLastImportMs();
      final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
      if (lastMs != null && (nowMs - lastMs) < cooldown.inMilliseconds) {
        return null;
      }
      final availability = await checkAvailability();
      if (availability != HealthConnectAvailability.available) return null;
      if (!await hasPermissions()) return null;
      return await importRecentDays(days: days, db: db);
    } catch (_) {
      return null;
    }
  }

  /// Reads the last [days] from Android Health Connect, caches them locally,
  /// and merges them into matching SQLite `day_entries` (`isSynced: false` so
  /// they are client-side E2EE encrypted before any cloud push).
  Future<HealthImportResult> importRecentDays({
    int days = 7,
    LocalDatabase? db,
  }) async {
    final database = db ?? LocalDatabase.instance;
    final rawSummary = await adapter.readDailySummary(days: days);
    final cleanedSummary = <String, Map<String, double>>{};

    int updatedCount = 0;
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;

    for (final entry in rawSummary.entries) {
      final dateKey = entry.key.trim();
      if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(dateKey)) continue;
      final metrics = sanitizeMetrics(entry.value);
      if (metrics.isEmpty) continue;
      cleanedSummary[dateKey] = metrics;

      final existing = await database.getEntryByDate(dateKey);
      if (existing != null && !existing.isDeleted) {
        final merged = <String, double>{
          ...existing.healthMetrics,
          ...metrics,
        };
        if (!_mapsEqual(existing.healthMetrics, merged)) {
          await database.upsertEntry(
            existing.copyWith(
              healthMetrics: merged,
              isSynced: false,
              updatedAt: nowMs,
            ),
          );
          updatedCount++;
        }
      }
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      final existingCacheRaw = prefs.getString(prefDailyCache);
      final cache = <String, dynamic>{};
      if (existingCacheRaw != null && existingCacheRaw.isNotEmpty) {
        final decoded = jsonDecode(existingCacheRaw);
        if (decoded is Map) {
          decoded.forEach((k, v) {
            if (k is String) cache[k] = v;
          });
        }
      }
      for (final item in cleanedSummary.entries) {
        cache[item.key] = item.value;
      }
      // Keep at most the most recent 30 days in the cache
      final sortedKeys = cache.keys.toList()..sort();
      while (sortedKeys.length > 30) {
        cache.remove(sortedKeys.removeAt(0));
      }
      await prefs.setString(prefDailyCache, jsonEncode(cache));
      await prefs.setInt(prefLastImportMs, nowMs);
    } catch (_) {
      // Cache persistence is best-effort
    }

    return HealthImportResult(
      daysWithData: cleanedSummary.length,
      entriesUpdated: updatedCount,
      importedByDate: cleanedSummary,
    );
  }

  /// Persists a single day's HRV RMSSD measurement (e.g., from BLE streaming)
  /// into today's `day_entries.health_metrics` if an entry exists, and into the
  /// daily health cache so new entries created later today inherit it.
  Future<void> recordDailyHrv(
    String isoDate,
    double rmssdMs, {
    LocalDatabase? db,
  }) async {
    if (!rmssdMs.isFinite || rmssdMs <= 0 || rmssdMs > 300) return;
    final rounded = (rmssdMs * 10).round() / 10.0;
    final database = db ?? LocalDatabase.instance;

    final existing = await database.getEntryByDate(isoDate);
    if (existing != null && !existing.isDeleted) {
      final current = existing.healthMetrics['hrv_rmssd_ms'];
      if (current == null || (current - rounded).abs() >= 0.5) {
        final merged = <String, double>{
          ...existing.healthMetrics,
          'hrv_rmssd_ms': rounded,
        };
        await database.upsertEntry(
          existing.copyWith(
            healthMetrics: merged,
            isSynced: false,
            updatedAt: DateTime.now().toUtc().millisecondsSinceEpoch,
          ),
        );
      }
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      final cache = <String, dynamic>{};
      final raw = prefs.getString(prefDailyCache);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          decoded.forEach((k, v) {
            if (k is String) cache[k] = v;
          });
        }
      }
      final dayMap = cache[isoDate] is Map
          ? Map<String, dynamic>.from(cache[isoDate] as Map)
          : <String, dynamic>{};
      dayMap['hrv_rmssd_ms'] = rounded;
      cache[isoDate] = dayMap;
      await prefs.setString(prefDailyCache, jsonEncode(cache));
    } catch (_) {
      // Best-effort cache update
    }
  }

  static bool _mapsEqual(Map<String, double> a, Map<String, double> b) {
    if (a.length != b.length) return false;
    for (final entry in a.entries) {
      if (b[entry.key] != entry.value) return false;
    }
    return true;
  }
}
