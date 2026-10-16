import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../../features/entry/domain/models/day_entry.dart';
import '../database/local_database.dart';

class SyncService {
  static const String _defaultBaseUrl = ''; // Configured by user in Settings
  static const String _keyToken = 'auth_jwt_token';
  static const String _keyBaseUrl = 'backend_base_url';
  static const String _keyLastSync = 'last_sync_timestamp';

  final LocalDatabase _localDB = LocalDatabase.instance;

  Future<String> getBaseUrl() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyBaseUrl) ?? _defaultBaseUrl;
  }

  Future<void> setBaseUrl(String url) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyBaseUrl, url);
  }

  Future<String?> getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyToken);
  }

  Future<void> setToken(String token) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyToken, token);
  }

  Future<void> clearAuth() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyToken);
  }

  Future<bool> syncNow() async {
    final token = await getToken();
    if (token == null || token.isEmpty) {
      // Offline / not authenticated yet
      return false;
    }

    final baseUrl = await getBaseUrl();
    if (baseUrl.trim().isEmpty) {
      return false;
    }

    final prefs = await SharedPreferences.getInstance();
    final lastSync = prefs.getInt(_keyLastSync) ?? 0;

    try {
      // 1. PUSH unsynced records
      final unsynced = await _localDB.getUnsyncedEntries();
      if (unsynced.isNotEmpty) {
        final pushResponse = await http
            .post(
              Uri.parse('$baseUrl/api/v1/sync/entries/push'),
              headers: {
                'Content-Type': 'application/json',
                'Authorization': 'Bearer $token',
              },
              body: jsonEncode({
                'entries': unsynced.map((e) => e.toJson()).toList(),
              }),
            )
            .timeout(const Duration(seconds: 15));

        if (pushResponse.statusCode == 200) {
          final resData = jsonDecode(pushResponse.body);
          final syncedIds = (resData['synced_ids'] as List<dynamic>?)
                  ?.map((e) => e.toString())
                  .toList() ??
              [];
          await _localDB.markEntriesSynced(syncedIds);
        }
      }

      // 2. PULL remote updates since last sync
      final pullResponse = await http
          .get(
            Uri.parse('$baseUrl/api/v1/sync/entries/pull?since=$lastSync'),
            headers: {
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(const Duration(seconds: 15));

      if (pullResponse.statusCode == 200) {
        final pullData = jsonDecode(pullResponse.body);
        final rawEntries = (pullData['entries'] as List<dynamic>?) ?? [];
        final remoteEntries = rawEntries
            .map((e) => DayEntry.fromJson(e as Map<String, dynamic>))
            .toList();

        if (remoteEntries.isNotEmpty) {
          await _localDB.applyRemoteEntries(remoteEntries);
        }

        final serverTimestamp = (pullData['server_timestamp'] as num?)?.toInt() ??
            DateTime.now().toUtc().millisecondsSinceEpoch;
        await prefs.setInt(_keyLastSync, serverTimestamp);
      }

      return true;
    } catch (e) {
      // Network failure or backend offline - safe local-first fallback
      return false;
    }
  }
}
