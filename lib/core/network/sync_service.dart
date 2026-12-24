import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import '../../features/entry/data/datasources/custom_palette_service.dart';
import '../../features/entry/domain/models/category_item.dart';
import '../../features/entry/domain/models/day_entry.dart';
import '../../features/entry/domain/models/mood_score.dart';
import '../../features/reminders/domain/models/reminder.dart';
import '../../l10n/app_localizations.dart';
import '../crypto/e2ee_service.dart';
import '../database/local_database.dart';
import '../localization/locale_controller.dart';
import '../notifications/reminder_service.dart';
import '../security/media_path_guard.dart';
import '../security/secure_storage_service.dart';

enum SyncBannerState {
  idle,
  syncing,
  synced,
  offline,
  backoff,
}

class SyncStatusSnapshot {
  final SyncBannerState state;
  final int consecutiveFailures;
  final DateTime? nextRetryAt;
  final String? detail;

  const SyncStatusSnapshot({
    required this.state,
    this.consecutiveFailures = 0,
    this.nextRetryAt,
    this.detail,
  });
}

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

  static const String clientVersion = '1.3.1';
  static const int supportedProtocolVersion = 1;

  static const String _defaultBaseUrl = ''; // Configured by user in Settings
  static const String _keyToken = 'auth_jwt_token';
  static const String _keyBaseUrl = 'backend_base_url';
  static const String _keyLastSync = 'last_sync_timestamp';
  static const String _keyAllowInsecureHttp = 'allow_insecure_http';
  static const MethodChannel _securityChannel =
      MethodChannel('com.enzomtp.pawsitive/security');

  final LocalDatabase _localDB = LocalDatabase.instance;
  final CustomPaletteService _paletteService = CustomPaletteService();
  final ReminderService _reminderService = ReminderService.instance;
  final http.Client _sharedClient = http.Client();

  /// Reactive sync status for the non-intrusive AppBar sync pill.
  final ValueNotifier<SyncStatusSnapshot> statusNotifier =
      ValueNotifier<SyncStatusSnapshot>(
    const SyncStatusSnapshot(state: SyncBannerState.idle),
  );

  int _consecutiveFailures = 0;
  DateTime? _nextRetryAt;

  /// Injectable network availability probe for deterministic unit tests.
  Future<bool> Function()? connectivityCheckerForTesting;

  int get consecutiveFailures => _consecutiveFailures;
  DateTime? get nextRetryAt => _nextRetryAt;

  /// Computes exponential backoff duration: 30s, 60s, 120s, 240s, 480s, capped at 600s.
  static Duration computeBackoffDelay(int failureCount) {
    if (failureCount <= 0) return Duration.zero;
    final shift = (failureCount - 1).clamp(0, 5);
    final seconds = (30 * (1 << shift)).clamp(30, 600);
    return Duration(seconds: seconds);
  }

  bool isBackoffActive({DateTime? now}) {
    final retryAt = _nextRetryAt;
    if (retryAt == null) return false;
    return (now ?? DateTime.now()).isBefore(retryAt);
  }

  void resetBackoff() {
    _consecutiveFailures = 0;
    _nextRetryAt = null;
  }

  void _recordSyncFailure({DateTime? now, String? detail}) {
    _consecutiveFailures++;
    final delay = computeBackoffDelay(_consecutiveFailures);
    _nextRetryAt = (now ?? DateTime.now()).add(delay);
    statusNotifier.value = SyncStatusSnapshot(
      state: SyncBannerState.backoff,
      consecutiveFailures: _consecutiveFailures,
      nextRetryAt: _nextRetryAt,
      detail: detail ?? 'Retry in ${delay.inSeconds}s',
    );
  }

  /// Checks native Android `ConnectivityManager` availability (falls back to `true` in host tests).
  Future<bool> isNetworkAvailable() async {
    if (connectivityCheckerForTesting != null) {
      return await connectivityCheckerForTesting!();
    }
    try {
      final online =
          await _securityChannel.invokeMethod<bool>('isNetworkAvailable');
      return online ?? true;
    } on MissingPluginException {
      return true;
    } on PlatformException {
      return true;
    }
  }

  /// Deletes an orphaned remote photo on the server (`DELETE /api/v1/media/photos/{photo_id}`).
  Future<bool> deleteRemotePhoto(String remoteRef,
      {http.Client? client}) async {
    final token = await getToken();
    if (token == null || token.isEmpty) return false;
    final baseUrl = _normalizeUrl(await getBaseUrl());
    if (baseUrl.isEmpty || !(await isBaseUrlAllowed(baseUrl))) return false;
    if (!MediaPathGuard.isAllowedRemoteImageUrl(remoteRef, baseUrl))
      return false;

    final photoId = MediaPathGuard.extractValidatedPhotoId(remoteRef);
    if (photoId == null) return false;

    final rootUrl = baseUrl.endsWith('/api/v1')
        ? baseUrl.substring(0, baseUrl.length - 7)
        : baseUrl;
    final uri = Uri.parse('$rootUrl/api/v1/media/photos/$photoId');
    final httpClient = client ?? _sharedClient;
    try {
      final res = await httpClient.delete(
        uri,
        headers: {'Authorization': 'Bearer $token'},
      ).timeout(const Duration(seconds: 10));
      return res.statusCode == 204 ||
          res.statusCode == 200 ||
          res.statusCode == 404;
    } catch (_) {
      return false;
    }
  }

  /// Deletes an orphaned remote audio memo on the server (`DELETE /api/v1/media/audio/{audio_id}`).
  Future<bool> deleteRemoteAudio(String remoteRef,
      {http.Client? client}) async {
    final token = await getToken();
    if (token == null || token.isEmpty) return false;
    final baseUrl = _normalizeUrl(await getBaseUrl());
    if (baseUrl.isEmpty || !(await isBaseUrlAllowed(baseUrl))) return false;
    if (!MediaPathGuard.isAllowedRemoteAudioUrl(remoteRef, baseUrl))
      return false;

    final audioId = MediaPathGuard.extractValidatedPhotoId(remoteRef);
    if (audioId == null) return false;

    final rootUrl = baseUrl.endsWith('/api/v1')
        ? baseUrl.substring(0, baseUrl.length - 7)
        : baseUrl;
    final uri = Uri.parse('$rootUrl/api/v1/media/audio/$audioId');
    final httpClient = client ?? _sharedClient;
    try {
      final res = await httpClient.delete(
        uri,
        headers: {'Authorization': 'Bearer $token'},
      ).timeout(const Duration(seconds: 10));
      return res.statusCode == 204 ||
          res.statusCode == 200 ||
          res.statusCode == 404;
    } catch (_) {
      return false;
    }
  }

  /// Uploads an audio memo file (`POST /api/v1/media/audio`).
  /// Refuses whenever the E2EE vault is locked or file is outside `<appDocs>/entry_audio/`.
  Future<String?> uploadEntryAudio(
    File audioFile, {
    String? entryId,
    int? durationMs,
    String? entryAudioDirOverride,
    http.Client? client,
  }) async {
    final vaultStatus = E2eeService.instance.status;
    if (vaultStatus == VaultStatus.locked ||
        (vaultStatus != VaultStatus.off && !E2eeService.instance.isUnlocked)) {
      return null;
    }

    final token = await getToken();
    if (token == null || token.isEmpty) return null;
    final baseUrl = _normalizeUrl(await getBaseUrl());
    if (baseUrl.isEmpty || !(await isBaseUrlAllowed(baseUrl))) return null;

    final audioDirPath = await MediaPathGuard.resolveEntryAudioDirPath(
      overrideDirPath: entryAudioDirOverride,
    );
    if (audioDirPath == null ||
        !MediaPathGuard.isPathWithinEntryAudio(audioFile.path, audioDirPath)) {
      return null;
    }

    try {
      final rootUrl = baseUrl.endsWith('/api/v1')
          ? baseUrl.substring(0, baseUrl.length - 7)
          : baseUrl.endsWith('/api/v1/')
              ? baseUrl.substring(0, baseUrl.length - 8)
              : baseUrl;
      final uri = Uri.parse('$rootUrl/api/v1/media/audio');
      final request = http.MultipartRequest('POST', uri);
      request.headers['Authorization'] = 'Bearer $token';
      if (entryId != null && entryId.isNotEmpty) {
        request.fields['entry_id'] = entryId;
      }
      if (durationMs != null && durationMs >= 0) {
        request.fields['duration_ms'] = durationMs.toString();
      }

      if (vaultStatus != VaultStatus.off) {
        if (!E2eeService.instance.isUnlocked) return null;
        final clearBytes = await audioFile.readAsBytes();
        final encBytes =
            await E2eeService.instance.encryptBinaryBytes(clearBytes);
        request.files.add(
          http.MultipartFile.fromBytes('file', encBytes, filename: 'memo.bin'),
        );
      } else {
        request.files
            .add(await http.MultipartFile.fromPath('file', audioFile.path));
      }

      final streamedResponse = client != null
          ? await client.send(request).timeout(const Duration(seconds: 30))
          : await request.send().timeout(const Duration(seconds: 30));
      final response = await http.Response.fromStream(streamedResponse);
      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final downloadUrl = data['download_url'] as String?;
        if (downloadUrl != null &&
            MediaPathGuard.isAllowedRemoteAudioUrl(downloadUrl, baseUrl)) {
          return MediaPathGuard.stripAccessTokenQuery(downloadUrl);
        }
      }
    } catch (_) {
      // Network or I/O failure handled gracefully
    }
    return null;
  }

  /// Downloads and decrypts (if `PAW1`-framed) an audio memo via `Authorization: Bearer`.
  Future<Uint8List?> downloadAudioBytes(
    String remoteRef, {
    http.Client? client,
  }) async {
    final token = await getToken();
    if (token == null || token.isEmpty) return null;
    final baseUrl = _normalizeUrl(await getBaseUrl());
    if (baseUrl.isEmpty || !(await isBaseUrlAllowed(baseUrl))) return null;
    if (!MediaPathGuard.isAllowedRemoteAudioUrl(remoteRef, baseUrl))
      return null;

    final cleanRef = MediaPathGuard.stripAccessTokenQuery(remoteRef);
    final rootUrl = baseUrl.endsWith('/api/v1')
        ? baseUrl.substring(0, baseUrl.length - 7)
        : baseUrl;
    final uri = cleanRef.startsWith('http://') ||
            cleanRef.startsWith('https://')
        ? Uri.parse(cleanRef)
        : Uri.parse('$rootUrl${cleanRef.startsWith('/') ? '' : '/'}$cleanRef');

    final httpClient = client ?? _sharedClient;
    try {
      final res = await httpClient.get(
        uri,
        headers: {'Authorization': 'Bearer $token'},
      ).timeout(const Duration(seconds: 30));
      if (res.statusCode != 200) return null;
      return await E2eeService.instance.decryptBinaryBytes(res.bodyBytes);
    } catch (_) {
      return null;
    }
  }

  static List<Map<String, dynamic>> _audioNotesToWire(
      List<AudioAttachment> notes) {
    return notes.map((a) {
      final m = a.toMap();
      m.remove('local_path');
      return m;
    }).toList();
  }

  static List<AudioAttachment> _sanitizePulledAudioNotes(
    List<AudioAttachment> notes,
    String baseUrl,
  ) {
    final safe = <AudioAttachment>[];
    for (final a in notes) {
      String? safeUrl;
      if (a.url != null && a.url!.isNotEmpty) {
        if (MediaPathGuard.isAllowedRemoteAudioUrl(a.url!, baseUrl)) {
          safeUrl = MediaPathGuard.stripAccessTokenQuery(a.url!);
        }
      }
      safe.add(
        a.copyWith(
          url: safeUrl,
          clearLocalPath: true,
        ),
      );
    }
    return safe;
  }

  static String _normalizeUrl(String url) {
    var trimmed = url.trim();
    while (trimmed.endsWith('/')) {
      trimmed = trimmed.substring(0, trimmed.length - 1);
    }
    return trimmed;
  }

  static bool isInsecureHttpUrl(String url) {
    final lower = url.trim().toLowerCase();
    return lower.startsWith('http://') || lower.startsWith('ws://');
  }

  static bool isValidServerUrl(String url) {
    final trimmed = url.trim();
    if (trimmed.isEmpty) return false;
    final uri = Uri.tryParse(trimmed);
    if (uri == null) return false;
    return (uri.scheme == 'https' || uri.scheme == 'http') &&
        uri.host.isNotEmpty;
  }

  /// Compares two semantic version strings (`major.minor.patch`, ignoring `-pre`/`+build`).
  /// Returns `< 0` if `a < b`, `0` if equal, `> 0` if `a > b`.
  static int compareSemver(String a, String b) {
    List<int> parse(String v) {
      final clean = v
          .trim()
          .replaceFirst(RegExp(r'^[vV]'), '')
          .split(RegExp(r'[-+]'))
          .first;
      final parts = clean.split('.');
      return List<int>.generate(
        3,
        (i) => i < parts.length ? (int.tryParse(parts[i]) ?? 0) : 0,
      );
    }

    final pa = parse(a);
    final pb = parse(b);
    for (int i = 0; i < 3; i++) {
      if (pa[i] != pb[i]) return pa[i].compareTo(pb[i]);
    }
    return 0;
  }

  Future<bool> getAllowInsecureHttp() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keyAllowInsecureHttp) ?? false;
  }

  Future<void> setAllowInsecureHttp(bool allow) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyAllowInsecureHttp, allow);
  }

  Future<bool> isBaseUrlAllowed(String url) async {
    final trimmed = _normalizeUrl(url);
    if (!isValidServerUrl(trimmed)) return false;
    if (trimmed.toLowerCase().startsWith('https://')) return true;
    if (trimmed.toLowerCase().startsWith('http://')) {
      return await getAllowInsecureHttp();
    }
    return false;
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

  /// Reads the auth token from Android Keystore (`SecureStorageService`).
  /// Performs a one-time migration from legacy plaintext `SharedPreferences`
  /// and deletes the old plaintext key immediately.
  Future<String?> getToken() async {
    final secure = SecureStorageService.instance;
    final secureToken = await secure.read(_keyToken);
    if (secureToken != null && secureToken.isNotEmpty) {
      // Ensure legacy plaintext SharedPreferences copy is always removed
      final prefs = await SharedPreferences.getInstance();
      if (prefs.containsKey(_keyToken)) {
        await prefs.remove(_keyToken);
      }
      return secureToken;
    }

    final prefs = await SharedPreferences.getInstance();
    final legacyToken = prefs.getString(_keyToken);
    if (legacyToken != null && legacyToken.trim().isNotEmpty) {
      final trimmed = legacyToken.trim();
      await secure.write(_keyToken, trimmed);
      await prefs.remove(_keyToken);
      return trimmed;
    }
    return null;
  }

  Future<void> setToken(String token) async {
    final trimmed = token.trim();
    final prev = ((await getToken()) ?? '').trim();
    final secure = SecureStorageService.instance;
    if (trimmed.isEmpty) {
      await secure.delete(_keyToken);
    } else {
      await secure.write(_keyToken, trimmed);
    }
    // Never keep auth token in plaintext SharedPreferences
    final prefs = await SharedPreferences.getInstance();
    if (prefs.containsKey(_keyToken)) {
      await prefs.remove(_keyToken);
    }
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
    await SecureStorageService.instance.delete(_keyToken);
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyToken);
    await resetSyncState();
  }

  Future<String?> uploadEntryPhoto(
    File photoFile, {
    String? entryId,
    String? entryImagesDirOverride,
    http.Client? client,
  }) async {
    // C5: Refuse photo upload whenever the E2EE vault is locked (never fall back to plaintext!)
    final vaultStatus = E2eeService.instance.status;
    if (vaultStatus == VaultStatus.locked ||
        (vaultStatus != VaultStatus.off && !E2eeService.instance.isUnlocked)) {
      return null;
    }

    final token = await getToken();
    if (token == null || token.isEmpty) return null;
    final baseUrl = _normalizeUrl(await getBaseUrl());
    if (baseUrl.isEmpty || !(await isBaseUrlAllowed(baseUrl))) return null;

    // C9: Strictly confine photo uploads to `<appDocs>/entry_images/`
    final imgDirPath = await MediaPathGuard.resolveEntryImagesDirPath(
      overrideDirPath: entryImagesDirOverride,
    );
    if (imgDirPath == null ||
        !MediaPathGuard.isPathWithinEntryImages(photoFile.path, imgDirPath)) {
      return null;
    }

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

      if (vaultStatus != VaultStatus.off) {
        if (!E2eeService.instance.isUnlocked) return null;
        final clearBytes = await photoFile.readAsBytes();
        final encBytes =
            await E2eeService.instance.encryptPhotoBytes(clearBytes);
        request.files.add(
          http.MultipartFile.fromBytes('file', encBytes, filename: 'photo.bin'),
        );
      } else {
        request.files
            .add(await http.MultipartFile.fromPath('file', photoFile.path));
      }

      final streamedResponse = client != null
          ? await client.send(request).timeout(const Duration(seconds: 30))
          : await request.send().timeout(const Duration(seconds: 30));
      final response = await http.Response.fromStream(streamedResponse);
      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final downloadUrl = data['download_url'] as String?;
        if (downloadUrl != null &&
            MediaPathGuard.isAllowedRemoteImageUrl(downloadUrl, baseUrl)) {
          return MediaPathGuard.stripAccessTokenQuery(downloadUrl);
        }
      }
    } catch (_) {}
    return null;
  }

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

  Future<SyncResult> syncNow({
    http.Client? client,
    bool forceFullSync = false,
    String? entryImagesDirOverride,
    String? entryAudioDirOverride,
    DateTime? nowOverride,
  }) async {
    final token = await getToken();
    if (token == null || token.isEmpty) {
      // Offline / not authenticated yet
      return const SyncResult(success: false);
    }

    final baseUrl = _normalizeUrl(await getBaseUrl());
    if (baseUrl.isEmpty || !(await isBaseUrlAllowed(baseUrl))) {
      return const SyncResult(success: false);
    }

    if (!(await isNetworkAvailable())) {
      statusNotifier.value = SyncStatusSnapshot(
        state: SyncBannerState.offline,
        detail: _l10n().statCoreSyncOffline,
      );
      return const SyncResult(success: false);
    }

    statusNotifier.value = SyncStatusSnapshot(
      state: SyncBannerState.syncing,
      detail: _l10n().statCoreSyncSyncing,
    );

    if (forceFullSync) {
      await resetSyncState();
    }

    final httpClient = client ?? _sharedClient;

    final prefs = await SharedPreferences.getInstance();
    final lastSync = prefs.getInt(_keyLastSync) ?? 0;
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;

    try {
      // Refresh vault status from server if configured
      await E2eeService.instance.checkServerRegistry(
        baseUrl: baseUrl,
        token: token,
        client: httpClient,
      );
      final isVaultActive = E2eeService.instance.status != VaultStatus.off;
      final isVaultUnlocked = E2eeService.instance.isUnlocked;
      final isVaultLocked = isVaultActive && !isVaultUnlocked;

      bool localPhotosUploaded = false;
      int pushedEntriesCount = 0;

      // C5: When E2EE vault is active and locked on this device, ABORT ALL outbound pushes
      // (skip step 0 photo uploads, withhold entries/categories/tags/palettes/reminders/settings,
      // and skip self-healing pushes) so zero plaintext ever leaves the device.
      if (!isVaultLocked) {
        // 0. Auto-upload any entries with confined local image paths to server media storage
        final entriesWithLocalImages =
            await _localDB.getEntriesWithLocalImages();
        if (entriesWithLocalImages.isNotEmpty) {
          try {
            final imgDir = await MediaPathGuard.ensureEntryImagesDir(
              overrideDirPath: entryImagesDirOverride,
            );

            for (final entry in entriesWithLocalImages) {
              final updatedImages = <String>[];
              bool entryChanged = false;

              for (final img in entry.images) {
                if (!MediaPathGuard.isRemoteImageRef(img)) {
                  // C9: Refuse to upload out-of-bounds local paths
                  if (!MediaPathGuard.isPathWithinEntryImages(
                      img, imgDir.path)) {
                    entryChanged = true;
                    continue;
                  }
                  final file = File(p.canonicalize(img));
                  if (await file.exists()) {
                    final downloadUrl = await uploadEntryPhoto(
                      file,
                      entryId: entry.id,
                      entryImagesDirOverride: imgDir.path,
                      client: client,
                    );
                    if (downloadUrl != null && downloadUrl.isNotEmpty) {
                      final photoId =
                          MediaPathGuard.extractValidatedPhotoId(downloadUrl);
                      if (photoId != null) {
                        final cachedTarget =
                            p.join(imgDir.path, '$photoId.jpg');
                        if (MediaPathGuard.isPathWithinEntryImages(
                                cachedTarget, imgDir.path) &&
                            file.path != cachedTarget &&
                            !File(cachedTarget).existsSync()) {
                          try {
                            await file.copy(cachedTarget);
                          } catch (_) {}
                        }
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
                } else if (MediaPathGuard.isAllowedRemoteImageUrl(
                    img, baseUrl)) {
                  updatedImages.add(MediaPathGuard.stripAccessTokenQuery(img));
                } else {
                  entryChanged = true;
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

        // 0b. Auto-upload any entries with confined local voice/audio memos
        final entriesWithLocalAudio = await _localDB.getEntriesWithLocalAudio();
        if (entriesWithLocalAudio.isNotEmpty) {
          try {
            final audioDir = await MediaPathGuard.ensureEntryAudioDir(
              overrideDirPath: entryAudioDirOverride,
            );
            for (final entry in entriesWithLocalAudio) {
              final updatedAudio = <AudioAttachment>[];
              bool entryChanged = false;
              for (final memo in entry.audioNotes) {
                final hasRemote = memo.url != null &&
                    memo.url!.isNotEmpty &&
                    MediaPathGuard.isAllowedRemoteAudioUrl(memo.url!, baseUrl);
                if (!hasRemote &&
                    memo.localPath != null &&
                    memo.localPath!.isNotEmpty) {
                  if (!MediaPathGuard.isPathWithinEntryAudio(
                    memo.localPath!,
                    audioDir.path,
                  )) {
                    updatedAudio.add(memo.copyWith(clearLocalPath: true));
                    entryChanged = true;
                    continue;
                  }
                  final file = File(p.canonicalize(memo.localPath!));
                  if (await file.exists()) {
                    final downloadUrl = await uploadEntryAudio(
                      file,
                      entryId: entry.id,
                      durationMs: memo.durationMs,
                      entryAudioDirOverride: audioDir.path,
                      client: client,
                    );
                    if (downloadUrl != null && downloadUrl.isNotEmpty) {
                      updatedAudio.add(memo.copyWith(url: downloadUrl));
                      entryChanged = true;
                      localPhotosUploaded = true;
                    } else {
                      updatedAudio.add(memo);
                    }
                  } else {
                    updatedAudio.add(memo);
                  }
                } else {
                  updatedAudio.add(memo);
                }
              }
              if (entryChanged) {
                await _localDB.upsertEntry(
                  entry.copyWith(
                    audioNotes: updatedAudio,
                    isSynced: false,
                    updatedAt: entry.updatedAt,
                  ),
                );
              }
            }
          } catch (_) {
            // Audio auto-upload failure is retried on next sync
          }
        }

        // 1. PUSH local state (entries, categories, custom tags, palettes, reminders, settings)
        final unsynced = forceFullSync
            ? await _localDB.getAllEntriesIncludingDeleted()
            : await _localDB.getUnsyncedEntries();
        final isTaxonomyDirty = prefs.getBool('taxonomy_is_dirty') ?? false;
        final shouldPushTaxonomy =
            lastSync == 0 || forceFullSync || isTaxonomyDirty;

        final categories = shouldPushTaxonomy
            ? await _localDB.getAllCategoriesIncludingDeleted()
            : <CategoryItem>[];
        final customTags = shouldPushTaxonomy
            ? await _localDB.getAllCustomTagsIncludingDeleted()
            : <CustomTag>[];
        final customPalettes = shouldPushTaxonomy
            ? await _paletteService.loadCustomPalettesIncludingDeleted()
            : <MoodPalette>[];
        final reminders = shouldPushTaxonomy
            ? await _reminderService.getRemindersIncludingDeleted()
            : <Reminder>[];

        final settingsIsSynced = prefs.getBool('settings_is_synced') ?? true;
        final settingsUpdatedAt = prefs.getInt('settings_updated_at') ?? 0;
        final rawThemeMode = prefs.getString('app_theme_mode') ?? 'system';
        final isAmoled = rawThemeMode == 'amoled';
        final normalizedThemeMode = isAmoled ? 'dark' : rawThemeMode;

        // H9: biometric_lock_enabled is strictly device-local and intentionally omitted from cloud sync.
        Map<String, dynamic>? settingsPayload;
        if ((!settingsIsSynced && settingsUpdatedAt > 0) ||
            forceFullSync ||
            lastSync == 0) {
          settingsPayload = {
            'theme_mode': normalizedThemeMode,
            'is_amoled': isAmoled,
            'active_palette_id':
                prefs.getString('active_palette_id') ?? 'classic',
            'extra_prefs': <String, dynamic>{},
            'updated_at': settingsUpdatedAt > 0 ? settingsUpdatedAt : 1,
          };
        }

        final taxonomyTimestamp = lastSync == 0 ? 1 : now;

        List<Map<String, dynamic>> outboundEntries = [];
        if (isVaultActive && isVaultUnlocked) {
          for (final e in unsynced) {
            final wireAudio = _audioNotesToWire(e.audioNotes);
            final payload = await E2eeService.instance.encryptPayload({
              'score': e.score,
              'scores': e.scores,
              'score_timestamps': e.scoreTimestamps,
              'palette_id': e.paletteId,
              'notes': e.notes,
              'tags': e.tags,
              'emotions': e.emotions,
              'habits': e.habits,
              'images': e.images,
              'audio_notes': wireAudio,
              'health_metrics': e.healthMetrics,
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
              'score_timestamps': jsonEncode([]),
              'palette_id': 'classic',
              'notes': null,
              'tags': jsonEncode([]),
              'emotions': jsonEncode([]),
              'habits': jsonEncode({}),
              'images': jsonEncode([]),
              'audio_notes': jsonEncode([]),
              'health_metrics': jsonEncode({}),
            });
          }
        } else {
          outboundEntries = unsynced.map((e) {
            final map = e.toJson();
            map['audio_notes'] = jsonEncode(_audioNotesToWire(e.audioNotes));
            return map;
          }).toList();
        }

        final mappedCategories = await Future.wait(categories.map((c) async => {
              'id': c.id,
              'name': (isVaultActive && isVaultUnlocked)
                  ? await E2eeService.instance.encryptString(c.name)
                  : c.name,
              'type': c.type.id == 'tag' ? 'tags' : c.type.id,
              'unit': c.unit,
              'goal_value': (c.goalValue != null && c.goalValue! > 0)
                  ? c.goalValue
                  : null,
              'goal_period': (c.goalValue != null &&
                      c.goalValue! > 0 &&
                      (c.goalPeriod == 'daily' || c.goalPeriod == 'weekly'))
                  ? c.goalPeriod
                  : null,
              'sort_order': c.sortOrder,
              'updated_at': c.updatedAt > 0 ? c.updatedAt : taxonomyTimestamp,
              'is_deleted': c.isDeleted,
            }));

        final mappedTags = await Future.wait(customTags.map((t) async => {
              'id': t.id,
              'category_id': t.categoryId,
              'name': (isVaultActive && isVaultUnlocked)
                  ? await E2eeService.instance.encryptString(t.name)
                  : t.name,
              'created_at': t.createdAt,
              'updated_at': t.updatedAt > 0 ? t.updatedAt : t.createdAt,
              'is_deleted': t.isDeleted,
            }));

        final mappedReminders = await Future.wait(reminders.map((r) async => {
              'id': r.id,
              'hour': r.hour,
              'minute': r.minute,
              'message': (isVaultActive && isVaultUnlocked)
                  ? await E2eeService.instance.encryptString(r.effectiveMessage)
                  : r.effectiveMessage,
              'is_enabled': r.isEnabled,
              'days': r.days,
              'skip_if_logged': r.skipIfLogged,
              'updated_at': r.updatedAt > 0 ? r.updatedAt : taxonomyTimestamp,
              'is_deleted': r.isDeleted,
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
                    'updated_at':
                        p.updatedAt > 0 ? p.updatedAt : taxonomyTimestamp,
                    'is_deleted': p.isDeleted,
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

        if (pushResponse.statusCode != 200) {
          _recordSyncFailure(
              now: nowOverride, detail: 'HTTP ${pushResponse.statusCode}');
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
      }

      // 2. PULL remote updates since last sync cursor
      final pullResponse = await httpClient.get(
        Uri.parse('$baseUrl/api/v1/sync/pull?since=$lastSync'),
        headers: {
          'Authorization': 'Bearer $token',
        },
      ).timeout(const Duration(seconds: 15));

      if (pullResponse.statusCode != 200) {
        _recordSyncFailure(
            now: nowOverride, detail: 'HTTP ${pullResponse.statusCode}');
        return SyncResult(success: false, entriesPushed: pushedEntriesCount);
      }

      final pullData = jsonDecode(pullResponse.body);

      // Day Entries
      final rawEntries = (pullData['entries'] as List<dynamic>?) ?? [];
      if (rawEntries.isNotEmpty) {
        final List<DayEntry> remoteEntries = [];
        for (final item in rawEntries) {
          final map = item as Map<String, dynamic>;
          final isEncrypted =
              map['is_encrypted'] == true || map['is_encrypted'] == 1;
          final payload = map['payload'] as String?;
          if (isEncrypted && payload != null) {
            if (!isVaultUnlocked) {
              // Vault is locked on this device: skip to avoid overwriting local plaintext
              continue;
            }
            try {
              final dec = await E2eeService.instance.decryptPayload(payload);
              final rawImages = (dec['images'] as List<dynamic>?)
                      ?.map((i) => i.toString())
                      .toList() ??
                  [];
              final safeImages = await MediaPathGuard.sanitizeImageReferences(
                rawImages,
                entryImagesDirOverride: entryImagesDirOverride,
                configuredBaseUrl: baseUrl,
              );
              final rawScoreTimestamps =
                  (dec['score_timestamps'] as List<dynamic>?)
                          ?.map((t) => (t as num).toInt())
                          .toList() ??
                      const <int>[];
              final rawAudioNotes = (dec['audio_notes'] as List<dynamic>?)
                      ?.whereType<Map>()
                      .map((m) =>
                          AudioAttachment.fromMap(Map<String, dynamic>.from(m)))
                      .toList() ??
                  const <AudioAttachment>[];
              final safeAudioNotes =
                  _sanitizePulledAudioNotes(rawAudioNotes, baseUrl);
              final rawHealthMetrics = <String, double>{};
              if (dec['health_metrics'] is Map) {
                (dec['health_metrics'] as Map).forEach((k, v) {
                  if (v is num) rawHealthMetrics[k.toString()] = v.toDouble();
                });
              }
              remoteEntries.add(DayEntry(
                id: map['id'] as String,
                userId: map['user_id'] as String?,
                date: map['date'] as String,
                score: (dec['score'] as num?)?.toInt() ?? 1,
                scores: (dec['scores'] as List<dynamic>?)
                        ?.map((s) => (s as num).toInt())
                        .toList() ??
                    [1],
                scoreTimestamps: rawScoreTimestamps,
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
                images: safeImages,
                audioNotes: safeAudioNotes,
                habits: (dec['habits'] as Map<String, dynamic>?)
                        ?.map((k, v) => MapEntry(k, (v as num).toDouble())) ??
                    {},
                healthMetrics: rawHealthMetrics,
                createdAt: (map['created_at'] as num).toInt(),
                updatedAt: (map['updated_at'] as num).toInt(),
                isSynced: true,
                isDeleted: map['is_deleted'] == true || map['is_deleted'] == 1,
              ));
            } catch (_) {
              continue;
            }
          } else {
            final parsed = DayEntry.fromJson(map);
            final safeImages = await MediaPathGuard.sanitizeImageReferences(
              parsed.images,
              entryImagesDirOverride: entryImagesDirOverride,
              configuredBaseUrl: baseUrl,
            );
            final safeAudioNotes =
                _sanitizePulledAudioNotes(parsed.audioNotes, baseUrl);
            remoteEntries.add(parsed.copyWith(
              images: safeImages,
              audioNotes: safeAudioNotes,
              updatedAt: parsed.updatedAt,
            ));
          }
        }
        if (remoteEntries.isNotEmpty) {
          await _localDB.applyRemoteEntries(remoteEntries);
        }
      }

      // Self-healing check: ONLY execute when vault is NOT locked (C5).
      final totalServerEntries =
          (pullData['total_server_entries'] as num?)?.toInt();
      if (!isVaultLocked && !forceFullSync && totalServerEntries != null) {
        final allLocalActive = await _localDB.getAllEntries();
        if (allLocalActive.length > totalServerEntries) {
          final allIncludingDeleted =
              await _localDB.getAllEntriesIncludingDeleted();
          final healEntries = (isVaultActive && isVaultUnlocked)
              ? await Future.wait(allIncludingDeleted.map((e) async {
                  final payload = await E2eeService.instance.encryptPayload({
                    'score': e.score,
                    'scores': e.scores,
                    'score_timestamps': e.scoreTimestamps,
                    'palette_id': e.paletteId,
                    'notes': e.notes,
                    'tags': e.tags,
                    'emotions': e.emotions,
                    'habits': e.habits,
                    'images': e.images,
                    'audio_notes': _audioNotesToWire(e.audioNotes),
                    'health_metrics': e.healthMetrics,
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
                    'score_timestamps': jsonEncode([]),
                    'palette_id': 'classic',
                    'notes': null,
                    'tags': jsonEncode([]),
                    'emotions': jsonEncode([]),
                    'habits': jsonEncode({}),
                    'images': jsonEncode([]),
                    'audio_notes': jsonEncode([]),
                    'health_metrics': jsonEncode({}),
                  };
                }))
              : allIncludingDeleted.map((e) {
                  final map = e.toJson();
                  map['audio_notes'] =
                      jsonEncode(_audioNotesToWire(e.audioNotes));
                  return map;
                }).toList();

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
              final decrypted =
                  await E2eeService.instance.decryptString(rawName);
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
              final decrypted =
                  await E2eeService.instance.decryptString(rawName);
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
              final decrypted =
                  await E2eeService.instance.decryptString(rawMsg);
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

      // User Settings (LWW comparison) — H9: NEVER let cloud sync overwrite local biometric lock!
      final rawSettings = pullData['settings'] as Map<String, dynamic>?;
      if (rawSettings != null) {
        final remoteUpdatedAt =
            (rawSettings['updated_at'] as num?)?.toInt() ?? 0;
        final localUpdatedAt = prefs.getInt('settings_updated_at') ?? 0;
        if (remoteUpdatedAt >= localUpdatedAt) {
          final remoteAmoled = rawSettings['is_amoled'] == true;
          if (remoteAmoled) {
            await prefs.setString('app_theme_mode', 'amoled');
          } else if (rawSettings['theme_mode'] is String) {
            await prefs.setString(
                'app_theme_mode', rawSettings['theme_mode'] as String);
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

      // Only advance cursor if vault wasn't locked (so once unlocked we pull encrypted items cleanly)
      if (!isVaultLocked) {
        final serverTimestamp =
            (pullData['server_timestamp'] as num?)?.toInt() ?? now;
        await prefs.setInt(_keyLastSync, serverTimestamp);
      }

      final otherChanges = rawCategories.isNotEmpty ||
          rawTags.isNotEmpty ||
          rawPalettes.isNotEmpty ||
          rawReminders.isNotEmpty ||
          rawSettings != null ||
          localPhotosUploaded;

      if (isVaultLocked) {
        statusNotifier.value = SyncStatusSnapshot(
          state: SyncBannerState.offline,
          detail: _l10n().statCoreSyncVaultLocked,
        );
      } else {
        resetBackoff();
        statusNotifier.value = SyncStatusSnapshot(
          state: SyncBannerState.synced,
          detail: _l10n().statCoreSyncSynced,
        );
      }

      return SyncResult(
        success: !isVaultLocked,
        entriesPushed: pushedEntriesCount,
        entriesPulled: isVaultLocked ? 0 : rawEntries.length,
        otherChanges: otherChanges,
      );
    } catch (e) {
      // Safe local-first fallback if network is offline or backend unreachable
      _recordSyncFailure(now: nowOverride);
      return const SyncResult(success: false);
    }
  }

  Future<void> enableJournalEncryption(String passphrase) async {
    final token = await getToken();
    final baseUrl = await getBaseUrl();
    if (token == null || token.isEmpty || baseUrl.isEmpty) {
      throw Exception('Server URL and Auth Token must be configured first');
    }
    if (!(await isBaseUrlAllowed(baseUrl))) {
      throw Exception(
          'HTTPS is required unless insecure LAN HTTP is explicitly enabled');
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

    final entriesWithLocalAudio = await _localDB.getEntriesWithLocalAudio();
    if (entriesWithLocalAudio.isNotEmpty) return true;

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
    if (baseUrl.isEmpty || !(await isBaseUrlAllowed(baseUrl))) return false;

    final lastSync = await getLastSync();
    final httpClient = client ?? _sharedClient;

    try {
      final res = await httpClient.get(
        Uri.parse('$baseUrl/api/v1/sync/status?since=$lastSync'),
        headers: {'Authorization': 'Bearer $token'},
      ).timeout(const Duration(seconds: 10));

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        return (data['has_changes'] as bool?) ?? false;
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  Future<SyncResult> syncIfChanged({
    http.Client? client,
    bool bypassBackoff = false,
    DateTime? nowOverride,
  }) async {
    if (!bypassBackoff && isBackoffActive(now: nowOverride)) {
      return const SyncResult(success: false);
    }

    final token = await getToken();
    final baseUrl = _normalizeUrl(await getBaseUrl());
    if (token == null || token.isEmpty || baseUrl.isEmpty) {
      return const SyncResult(success: false);
    }

    if (!(await isNetworkAvailable())) {
      statusNotifier.value = SyncStatusSnapshot(
        state: SyncBannerState.offline,
        detail: _l10n().statCoreSyncOffline,
      );
      return const SyncResult(success: false);
    }

    final isDirty = await hasLocalDirtyRecords();
    if (isDirty) {
      return await syncNow(client: client, nowOverride: nowOverride);
    }

    final hasServerChanges = await checkServerChanges(client: client);
    if (hasServerChanges) {
      return await syncNow(client: client, nowOverride: nowOverride);
    }

    resetBackoff();
    statusNotifier.value = SyncStatusSnapshot(
      state: SyncBannerState.synced,
      detail: _l10n().statCoreSyncSynced,
    );
    return const SyncResult(success: true, entriesPushed: 0, entriesPulled: 0);
  }

  Future<ServerCompatibilityResult> checkServerCompatibility(
      {http.Client? client}) async {
    final l10n = _l10n();
    final rawBaseUrl = await getBaseUrl();
    if (rawBaseUrl.trim().isEmpty) {
      return ServerCompatibilityResult(
        reachable: false,
        status: ServerCompatibilityStatus.offline,
        details: l10n.statCoreSyncNoServer,
      );
    }

    final normalized = _normalizeUrl(rawBaseUrl);
    if (!(await isBaseUrlAllowed(normalized))) {
      return ServerCompatibilityResult(
        reachable: false,
        status: ServerCompatibilityStatus.offline,
        details: l10n.statCoreSyncHttpsRequired,
      );
    }

    final rootUrl = normalized.endsWith('/api/v1')
        ? normalized.substring(0, normalized.length - 7)
        : normalized;
    final healthUri = Uri.parse('$rootUrl/health');

    final httpClient = client ?? _sharedClient;

    try {
      final res =
          await httpClient.get(healthUri).timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) {
        return ServerCompatibilityResult(
          reachable: false,
          status: ServerCompatibilityStatus.offline,
          details: l10n.statCoreSyncHttpStatus(res.statusCode),
        );
      }

      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final serverVersion = (data['version'] as String?) ?? clientVersion;
      final protocolVersion = (data['protocol_version'] as num?)?.toInt() ?? 1;
      final minClientVersion =
          (data['min_client_version'] as String?) ?? '1.0.0';

      final cMajor = int.tryParse(clientVersion.split('.').first) ?? 0;
      final sMajor = int.tryParse(serverVersion.split('.').first) ?? 0;

      ServerCompatibilityStatus status = ServerCompatibilityStatus.compatible;
      String details = l10n.statCoreSyncCompatible;

      if (protocolVersion != supportedProtocolVersion) {
        status = ServerCompatibilityStatus.incompatible;
        details = l10n.statCoreSyncProtocolUnsupported(
          protocolVersion,
          supportedProtocolVersion,
        );
      } else if (compareSemver(clientVersion, minClientVersion) < 0) {
        status = ServerCompatibilityStatus.incompatible;
        details = l10n.statCoreSyncUpdateRequired(
          minClientVersion,
          clientVersion,
        );
      } else if (serverVersion == clientVersion) {
        status = ServerCompatibilityStatus.match;
        details = l10n.statCoreSyncExactMatch;
      } else if (cMajor != sMajor) {
        status = ServerCompatibilityStatus.incompatible;
        details = l10n.statCoreSyncMajorMismatch(clientVersion, serverVersion);
      } else {
        status = ServerCompatibilityStatus.compatible;
        details = l10n.statCoreSyncMinorDiff(clientVersion, serverVersion);
      }

      return ServerCompatibilityResult(
        reachable: true,
        serverVersion: serverVersion,
        protocolVersion: protocolVersion,
        minClientVersion: minClientVersion,
        status: status,
        details: details,
      );
    } catch (_) {
      return ServerCompatibilityResult(
        reachable: false,
        status: ServerCompatibilityStatus.offline,
        details: l10n.statCoreSyncUnreachable,
      );
    }
  }
}
