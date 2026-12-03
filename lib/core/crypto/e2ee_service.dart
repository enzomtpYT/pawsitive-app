import 'dart:convert';
import 'dart:math';
import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import '../security/secure_storage_service.dart';

enum VaultStatus {
  off,
  locked,
  unlocked,
}

class E2eeService {
  static final E2eeService instance = E2eeService._internal();
  E2eeService._internal();

  static const String payloadPrefix = 'pawenc1:';
  static const int pbkdf2Iterations = 650000;
  static const int minPbkdf2Iterations = 100000;
  static const int maxPbkdf2Iterations = 5000000;
  static const int pbkdf2SaltLengthBytes = 16;

  /// Legacy plaintext SharedPreferences key (migrated and deleted on boot).
  static const String _prefUnlockedDek = 'e2ee_vault_unlocked_dek_b64';
  static const String _prefLastKnownStatus = 'e2ee_vault_last_status';

  /// SecureStorage (Android Keystore) keys for device-wrapped DEK storage.
  static const String _secureDeviceUuidKey = 'e2ee_device_uuid';
  static const String _secureDeviceKekKey = 'e2ee_device_kek_b64';
  static const String _secureWrappedDekKey = 'e2ee_device_wrapped_dek_json';

  static final Random _secureRandom = Random.secure();

  final AesGcm _aesGcm = AesGcm.with256bits();
  final ValueNotifier<VaultStatus> statusNotifier =
      ValueNotifier<VaultStatus>(VaultStatus.off);

  SecretKey? _dek;

  VaultStatus get status => statusNotifier.value;
  bool get isUnlocked => _dek != null;

  static Uint8List _randomBytes(int length) {
    return Uint8List.fromList(
      List<int>.generate(length, (_) => _secureRandom.nextInt(256)),
    );
  }

  static int clampIterations(int? iterations) {
    final value = iterations ?? pbkdf2Iterations;
    if (value < minPbkdf2Iterations) return minPbkdf2Iterations;
    if (value > maxPbkdf2Iterations) return maxPbkdf2Iterations;
    return value;
  }

  /// Returns `true` when [bytes] carry the `PAW1` encrypted photo header + minimum framing
  /// (4-byte magic + 12-byte GCM nonce + 16-byte GCM auth tag = 32 bytes).
  static bool isEncryptedPhotoBytes(Uint8List bytes) {
    return bytes.length >= 32 &&
        bytes[0] == 0x50 &&
        bytes[1] == 0x41 &&
        bytes[2] == 0x57 &&
        bytes[3] == 0x31;
  }

  static String _normalizeBaseUrl(String baseUrl) {
    var normalized = baseUrl.trim();
    while (normalized.endsWith('/')) {
      normalized = normalized.substring(0, normalized.length - 1);
    }
    if (normalized.endsWith('/api/v1')) {
      normalized = normalized.substring(0, normalized.length - 7);
    }
    return normalized;
  }

  Future<String> _getOrCreateDeviceUuid() async {
    final secure = SecureStorageService.instance;
    final existing = await secure.read(_secureDeviceUuidKey);
    if (existing != null && RegExp(r'^[A-Za-z0-9_-]{8,100}$').hasMatch(existing)) {
      return existing;
    }
    final fresh = const Uuid().v4();
    await secure.write(_secureDeviceUuidKey, fresh);
    return fresh;
  }

  Future<SecretKey> _getOrCreateDeviceKek() async {
    final secure = SecureStorageService.instance;
    final existingB64 = await secure.read(_secureDeviceKekKey);
    if (existingB64 != null && existingB64.isNotEmpty) {
      try {
        final bytes = base64.decode(existingB64);
        if (bytes.length == 32) {
          return SecretKey(bytes);
        }
      } catch (_) {}
    }
    final keyBytes = _randomBytes(32);
    await secure.write(_secureDeviceKekKey, base64.encode(keyBytes));
    return SecretKey(keyBytes);
  }

  Future<Map<String, dynamic>> _wrapDekForDevice(List<int> dekBytes) async {
    final deviceKek = await _getOrCreateDeviceKek();
    final nonce = _aesGcm.newNonce();
    final jwk = {
      'kty': 'oct',
      'k': base64Url.encode(dekBytes).replaceAll('=', ''),
      'alg': 'A256GCM',
      'ext': true,
      'key_ops': ['encrypt', 'decrypt'],
    };
    final box = await _aesGcm.encrypt(
      utf8.encode(jsonEncode(jwk)),
      secretKey: deviceKek,
      nonce: nonce,
    );
    final cipherWithTag = box.concatenation(nonce: false);
    return {
      'iv': base64.encode(nonce),
      'blob': base64.encode(cipherWithTag),
      'alg': 'A256GCM',
    };
  }

  Future<List<int>?> _unwrapDekFromDevice(Map<String, dynamic> wrappedData) async {
    final secure = SecureStorageService.instance;
    final existingKekB64 = await secure.read(_secureDeviceKekKey);
    if (existingKekB64 == null || existingKekB64.isEmpty) return null;

    final kekBytes = base64.decode(existingKekB64);
    if (kekBytes.length != 32) return null;

    final ivB64 = wrappedData['iv'] as String?;
    final blobB64 = wrappedData['blob'] as String?;
    if (ivB64 == null || blobB64 == null) return null;

    final iv = base64.decode(ivB64);
    final cipherWithTag = base64.decode(blobB64);
    if (iv.length != 12 || cipherWithTag.length < 16) return null;

    final cipherText = cipherWithTag.sublist(0, cipherWithTag.length - 16);
    final mac = Mac(cipherWithTag.sublist(cipherWithTag.length - 16));

    final rawJwkBytes = await _aesGcm.decrypt(
      SecretBox(cipherText, nonce: iv, mac: mac),
      secretKey: SecretKey(kekBytes),
    );
    final jwk = jsonDecode(utf8.decode(rawJwkBytes)) as Map<String, dynamic>;
    var k = jwk['k'] as String? ?? '';
    while (k.length % 4 != 0) {
      k += '=';
    }
    final dekBytes = base64Url.decode(k);
    return dekBytes.length == 32 ? dekBytes : null;
  }

  /// Stores the DEK wrapped under the Android Keystore-backed device KEK,
  /// and wipes any legacy plaintext SharedPreferences DEK entry.
  Future<Map<String, dynamic>> _persistUnlockedDekSecurely(List<int> dekBytes) async {
    final wrapped = await _wrapDekForDevice(dekBytes);
    final secure = SecureStorageService.instance;
    await secure.write(_secureWrappedDekKey, jsonEncode(wrapped));
    await secure.delete(_prefUnlockedDek);

    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefUnlockedDek);
    return wrapped;
  }

  /// Best-effort registration of this device's Keystore-wrapped `device:<uuid>` slot
  /// with the backend E2EE slot registry. Safe to fail silently when offline.
  Future<bool> registerDeviceSlot({
    required String baseUrl,
    required String token,
    Map<String, dynamic>? wrappedData,
    http.Client? client,
  }) async {
    if (_dek == null || baseUrl.trim().isEmpty || token.trim().isEmpty) {
      return false;
    }
    try {
      final deviceUuid = await _getOrCreateDeviceUuid();
      final dekBytes = await _dek!.extractBytes();
      final payloadData = wrappedData ?? await _wrapDekForDevice(dekBytes);
      final normalizedBase = _normalizeBaseUrl(baseUrl);
      final uri = Uri.parse('$normalizedBase/api/v1/e2ee/slots');
      final httpClient = client ?? http.Client();
      try {
        final res = await httpClient
            .put(
              uri,
              headers: {
                'Content-Type': 'application/json',
                'Authorization': 'Bearer ${token.trim()}',
              },
              body: jsonEncode({
                'slots': [
                  {
                    'slot': 'device:$deviceUuid',
                    'wrap_type': 'device',
                    'data': payloadData,
                  },
                ],
              }),
            )
            .timeout(const Duration(seconds: 10));
        return res.statusCode == 200;
      } finally {
        if (client == null) {
          httpClient.close();
        }
      }
    } catch (_) {
      return false;
    }
  }

  /// Call at app startup to restore the Keystore-wrapped DEK if available,
  /// migrating and purging any legacy plaintext SharedPreferences DEK.
  Future<VaultStatus> boot() async {
    try {
      final secure = SecureStorageService.instance;
      final prefs = await SharedPreferences.getInstance();

      // 1. Primary path: unwrap DEK from Android Keystore-backed device slot
      final wrappedRaw = await secure.read(_secureWrappedDekKey);
      if (wrappedRaw != null && wrappedRaw.isNotEmpty) {
        try {
          final wrappedMap = jsonDecode(wrappedRaw) as Map<String, dynamic>;
          final dekBytes = await _unwrapDekFromDevice(wrappedMap);
          if (dekBytes != null && dekBytes.length == 32) {
            _dek = SecretKey(dekBytes);
            // Ensure legacy plaintext key is purged even if still present
            if (prefs.containsKey(_prefUnlockedDek)) {
              await prefs.remove(_prefUnlockedDek);
            }
            _setStatus(VaultStatus.unlocked);
            return VaultStatus.unlocked;
          }
        } catch (_) {}
      }

      // 2. One-time migration from legacy plaintext SharedPreferences (or raw secure key)
      final legacySecureB64 = await secure.read(_prefUnlockedDek);
      final legacyPrefB64 = prefs.getString(_prefUnlockedDek);
      final migrationB64 = (legacySecureB64 != null && legacySecureB64.isNotEmpty)
          ? legacySecureB64
          : legacyPrefB64;

      if (migrationB64 != null && migrationB64.isNotEmpty) {
        try {
          final dekBytes = base64.decode(migrationB64);
          if (dekBytes.length == 32) {
            _dek = SecretKey(dekBytes);
            await _persistUnlockedDekSecurely(dekBytes);
            _setStatus(VaultStatus.unlocked);
            return VaultStatus.unlocked;
          }
        } catch (_) {}
        // Remove invalid legacy entries
        await prefs.remove(_prefUnlockedDek);
        await secure.delete(_prefUnlockedDek);
      }

      final savedStatusStr = prefs.getString(_prefLastKnownStatus);
      if (savedStatusStr == 'locked' || savedStatusStr == 'unlocked') {
        _dek = null;
        _setStatus(VaultStatus.locked);
        return VaultStatus.locked;
      }
    } catch (_) {}
    return statusNotifier.value;
  }

  void _setStatus(VaultStatus next) {
    statusNotifier.value = next;
    SharedPreferences.getInstance().then((prefs) {
      prefs.setString(_prefLastKnownStatus, next.name);
    });
  }

  @visibleForTesting
  Future<void> resetForTesting({VaultStatus status = VaultStatus.off}) async {
    _dek = null;
    statusNotifier.value = status;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefUnlockedDek);
    await prefs.setString(_prefLastKnownStatus, status.name);
    final secure = SecureStorageService.instance;
    await secure.delete(_secureWrappedDekKey);
    await secure.delete(_prefUnlockedDek);
  }

  /// Checks the backend registry for active E2EE vault status.
  Future<VaultStatus> checkServerRegistry({
    required String baseUrl,
    required String token,
    http.Client? client,
  }) async {
    final httpClient = client ?? http.Client();
    try {
      final normalizedBase = _normalizeBaseUrl(baseUrl);
      final uri = Uri.parse('$normalizedBase/api/v1/e2ee/slots');
      final res = await httpClient.get(uri, headers: {
        'Authorization': 'Bearer ${token.trim()}',
      }).timeout(const Duration(seconds: 10));

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        final slots = (data['slots'] as List<dynamic>?) ?? [];
        final hasEnabledState = slots.any((s) =>
            s is Map &&
            s['slot'] == 'state' &&
            s['data'] is Map &&
            (s['data'] as Map)['enabled'] == true);

        if (hasEnabledState) {
          if (_dek != null) {
            _setStatus(VaultStatus.unlocked);
            return VaultStatus.unlocked;
          } else {
            // Attempt automatic unwrap if this device has a registered Keystore-wrapped slot
            final deviceUuid = await SecureStorageService.instance.read(_secureDeviceUuidKey);
            if (deviceUuid != null && deviceUuid.isNotEmpty) {
              final deviceSlotName = 'device:$deviceUuid';
              final deviceSlot = slots.firstWhere(
                (s) => s is Map && s['slot'] == deviceSlotName && s['data'] is Map,
                orElse: () => null,
              );
              if (deviceSlot != null) {
                try {
                  final dekBytes = await _unwrapDekFromDevice(
                    Map<String, dynamic>.from(deviceSlot['data'] as Map),
                  );
                  if (dekBytes != null && dekBytes.length == 32) {
                    _dek = SecretKey(dekBytes);
                    await _persistUnlockedDekSecurely(dekBytes);
                    _setStatus(VaultStatus.unlocked);
                    return VaultStatus.unlocked;
                  }
                } catch (_) {}
              }
            }
            _setStatus(VaultStatus.locked);
            return VaultStatus.locked;
          }
        } else {
          _setStatus(VaultStatus.off);
          return VaultStatus.off;
        }
      }
    } catch (_) {
    } finally {
      if (client == null) {
        httpClient.close();
      }
    }
    return statusNotifier.value;
  }

  /// Unlocks the vault by downloading the server's phrase slot and deriving the KEK.
  Future<bool> unlockWithPassphrase({
    required String baseUrl,
    required String token,
    required String passphrase,
    http.Client? client,
  }) async {
    final httpClient = client ?? http.Client();
    try {
      final normalizedBase = _normalizeBaseUrl(baseUrl);
      final uri = Uri.parse('$normalizedBase/api/v1/e2ee/slots');
      final res = await httpClient.get(uri, headers: {
        'Authorization': 'Bearer ${token.trim()}',
      }).timeout(const Duration(seconds: 10));

      if (res.statusCode != 200) return false;

      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final slots = (data['slots'] as List<dynamic>?) ?? [];
      final phraseSlot = slots.firstWhere(
        (s) => s is Map && s['slot'] == 'phrase',
        orElse: () => null,
      );

      if (phraseSlot == null) return false;
      final slotData = phraseSlot['data'] as Map<String, dynamic>;

      final saltB64 = slotData['salt'] as String?;
      final ivB64 = slotData['iv'] as String?;
      final blobB64 = slotData['blob'] as String?;
      final iterations = clampIterations((slotData['iterations'] as num?)?.toInt());

      if (saltB64 == null || ivB64 == null || blobB64 == null) return false;

      final salt = base64.decode(saltB64);
      final iv = base64.decode(ivB64);
      final cipherWithTag = base64.decode(blobB64);

      if (salt.isEmpty || iv.length != 12 || cipherWithTag.length < 16) {
        return false;
      }

      final pbkdf2 = Pbkdf2(
        macAlgorithm: Hmac.sha256(),
        iterations: iterations,
        bits: 256,
      );

      final kek = await pbkdf2.deriveKey(
        secretKey: SecretKey(utf8.encode(passphrase)),
        nonce: salt,
      );

      final cipherText = cipherWithTag.sublist(0, cipherWithTag.length - 16);
      final mac = Mac(cipherWithTag.sublist(cipherWithTag.length - 16));

      final rawJwkBytes = await _aesGcm.decrypt(
        SecretBox(cipherText, nonce: iv, mac: mac),
        secretKey: kek,
      );

      final jwk = jsonDecode(utf8.decode(rawJwkBytes)) as Map<String, dynamic>;
      String k = jwk['k'] as String;
      while (k.length % 4 != 0) {
        k += '=';
      }
      final dekBytes = base64Url.decode(k);
      if (dekBytes.length != 32) return false;

      _dek = SecretKey(dekBytes);
      final wrapped = await _persistUnlockedDekSecurely(dekBytes);
      _setStatus(VaultStatus.unlocked);

      // Register Keystore-wrapped device:<uuid> slot on server (best-effort)
      await registerDeviceSlot(
        baseUrl: baseUrl,
        token: token,
        wrappedData: wrapped,
        client: client,
      );
      return true;
    } catch (_) {
      return false;
    } finally {
      if (client == null) {
        httpClient.close();
      }
    }
  }

  /// Unlocks using an imported recovery kit JSON string and user's passphrase.
  Future<bool> unlockWithRecoveryKit({
    required String recoveryKitJson,
    required String passphrase,
  }) async {
    try {
      final kit = jsonDecode(recoveryKitJson) as Map<String, dynamic>;
      final phrase = kit['phrase'] as Map<String, dynamic>;

      final saltB64 = phrase['salt'] as String?;
      final ivB64 = phrase['iv'] as String?;
      final blobB64 = phrase['blob'] as String?;
      final rawIterations = (kit['iterations'] as num?)?.toInt() ??
          (phrase['iterations'] as num?)?.toInt();
      final iterations = clampIterations(rawIterations);

      if (saltB64 == null || ivB64 == null || blobB64 == null) return false;

      final salt = base64.decode(saltB64);
      final iv = base64.decode(ivB64);
      final cipherWithTag = base64.decode(blobB64);

      if (salt.isEmpty || iv.length != 12 || cipherWithTag.length < 16) {
        return false;
      }

      final pbkdf2 = Pbkdf2(
        macAlgorithm: Hmac.sha256(),
        iterations: iterations,
        bits: 256,
      );

      final kek = await pbkdf2.deriveKey(
        secretKey: SecretKey(utf8.encode(passphrase)),
        nonce: salt,
      );

      final cipherText = cipherWithTag.sublist(0, cipherWithTag.length - 16);
      final mac = Mac(cipherWithTag.sublist(cipherWithTag.length - 16));

      final rawJwkBytes = await _aesGcm.decrypt(
        SecretBox(cipherText, nonce: iv, mac: mac),
        secretKey: kek,
      );

      final jwk = jsonDecode(utf8.decode(rawJwkBytes)) as Map<String, dynamic>;
      String k = jwk['k'] as String;
      while (k.length % 4 != 0) {
        k += '=';
      }
      final dekBytes = base64Url.decode(k);
      if (dekBytes.length != 32) return false;

      _dek = SecretKey(dekBytes);
      await _persistUnlockedDekSecurely(dekBytes);
      _setStatus(VaultStatus.unlocked);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Creates a brand-new vault, wrapping a fresh DEK and pushing phrase, device, and state slots.
  Future<Map<String, dynamic>> createVault({
    required String baseUrl,
    required String token,
    required String passphrase,
    http.Client? client,
  }) async {
    if (passphrase.length < 8) {
      throw Exception('Passphrase must be at least 8 characters');
    }

    final currentStatus = await checkServerRegistry(
      baseUrl: baseUrl,
      token: token,
      client: client,
    );
    if (currentStatus != VaultStatus.off) {
      throw Exception(
        'An encrypted vault already exists for this account. Please unlock with your passphrase instead of creating a new vault.',
      );
    }

    final dek = await _aesGcm.newSecretKey();
    final dekBytes = await dek.extractBytes();

    final salt = _randomBytes(pbkdf2SaltLengthBytes); // 16-byte CSPRNG salt
    final pbkdf2 = Pbkdf2(
      macAlgorithm: Hmac.sha256(),
      iterations: pbkdf2Iterations,
      bits: 256,
    );

    final kek = await pbkdf2.deriveKey(
      secretKey: SecretKey(utf8.encode(passphrase)),
      nonce: salt,
    );

    final jwk = {
      'kty': 'oct',
      'k': base64Url.encode(dekBytes).replaceAll('=', ''),
      'alg': 'A256GCM',
      'ext': true,
      'key_ops': ['encrypt', 'decrypt'],
    };

    final phraseNonce = _aesGcm.newNonce();
    final phraseBox = await _aesGcm.encrypt(
      utf8.encode(jsonEncode(jwk)),
      secretKey: kek,
      nonce: phraseNonce,
    );

    final phraseCipherWithTag = phraseBox.concatenation(nonce: false);

    final phraseData = {
      'salt': base64.encode(salt),
      'iv': base64.encode(phraseNonce),
      'blob': base64.encode(phraseCipherWithTag),
      'iterations': pbkdf2Iterations,
    };

    final deviceUuid = await _getOrCreateDeviceUuid();
    final deviceWrappedData = await _wrapDekForDevice(dekBytes);

    final slotsPayload = {
      'slots': [
        {
          'slot': 'phrase',
          'wrap_type': 'passphrase',
          'data': phraseData,
        },
        {
          'slot': 'device:$deviceUuid',
          'wrap_type': 'device',
          'data': deviceWrappedData,
        },
        {
          'slot': 'state',
          'wrap_type': 'state',
          'data': {'enabled': true},
        },
      ]
    };

    final normalizedBase = _normalizeBaseUrl(baseUrl);
    final uri = Uri.parse('$normalizedBase/api/v1/e2ee/slots');
    final httpClient = client ?? http.Client();
    try {
      final res = await httpClient
          .put(
            uri,
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer ${token.trim()}',
            },
            body: jsonEncode(slotsPayload),
          )
          .timeout(const Duration(seconds: 15));

      if (res.statusCode != 200) {
        throw Exception('Failed to push vault slots to server (HTTP ${res.statusCode})');
      }
    } finally {
      if (client == null) {
        httpClient.close();
      }
    }

    _dek = SecretKey(dekBytes);
    await _persistUnlockedDekSecurely(dekBytes);
    _setStatus(VaultStatus.unlocked);

    return {
      'version': 1,
      'created_at': DateTime.now().millisecondsSinceEpoch,
      'kdf': 'PBKDF2-SHA-256',
      'iterations': pbkdf2Iterations,
      'phrase': phraseData,
    };
  }

  /// Locks the vault locally, clearing in-memory and stored DEK.
  Future<void> lock() async {
    _dek = null;
    final secure = SecureStorageService.instance;
    await secure.delete(_secureWrappedDekKey);
    await secure.delete(_prefUnlockedDek);
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefUnlockedDek);
    _setStatus(VaultStatus.locked);
  }

  // ----- Encryption / Decryption Helpers -----

  /// Encrypts a string into standard `pawenc1:<base64-iv>:<base64-ciphertext+tag>` format.
  Future<String> encryptString(String plaintext) async {
    if (plaintext.startsWith(payloadPrefix)) return plaintext; // Never double-encrypt!
    if (_dek == null) throw Exception('Vault is locked');
    final nonce = _aesGcm.newNonce();
    final box = await _aesGcm.encrypt(
      utf8.encode(plaintext),
      secretKey: _dek!,
      nonce: nonce,
    );
    final cipherWithTag = box.concatenation(nonce: false);
    return '$payloadPrefix${base64.encode(nonce)}:${base64.encode(cipherWithTag)}';
  }

  /// Decrypts a `pawenc1:` string. Returns the string as-is if not encrypted.
  Future<String> decryptString(String ciphertext) async {
    if (!ciphertext.startsWith(payloadPrefix)) return ciphertext;
    if (_dek == null) throw Exception('Vault is locked');

    final parts = ciphertext.substring(payloadPrefix.length).split(':');
    if (parts.length != 2) throw Exception('Malformed ciphertext envelope');

    final nonce = base64.decode(parts[0]);
    final cipherWithTag = base64.decode(parts[1]);

    if (nonce.length != 12 || cipherWithTag.length < 16) {
      throw Exception('Ciphertext too short or invalid nonce');
    }
    final cipherText = cipherWithTag.sublist(0, cipherWithTag.length - 16);
    final mac = Mac(cipherWithTag.sublist(cipherWithTag.length - 16));

    final decrypted = await _aesGcm.decrypt(
      SecretBox(cipherText, nonce: nonce, mac: mac),
      secretKey: _dek!,
    );
    final out = utf8.decode(decrypted);
    if (out.startsWith(payloadPrefix)) {
      try {
        return await decryptString(out);
      } catch (_) {
        return out;
      }
    }
    return out;
  }

  /// Encrypts an arbitrary JSON map into a `pawenc1:` payload envelope.
  Future<String> encryptPayload(Map<String, dynamic> data) async {
    return encryptString(jsonEncode(data));
  }

  /// Decrypts a `pawenc1:` payload envelope back into a Map.
  Future<Map<String, dynamic>> decryptPayload(String payloadStr) async {
    final jsonStr = await decryptString(payloadStr);
    return jsonDecode(jsonStr) as Map<String, dynamic>;
  }

  /// Returns true if [bytes] begins with the `PAW1` encrypted binary header.
  static bool isBinaryEncrypted(Uint8List bytes) => isEncryptedPhotoBytes(bytes);

  /// Encrypts binary media bytes (photos or audio memos) using `PAW1` framing.
  Future<Uint8List> encryptBinaryBytes(Uint8List clearBytes) =>
      encryptPhotoBytes(clearBytes);

  /// Decrypts `PAW1`-framed binary media bytes (photos or audio memos).
  Future<Uint8List> decryptBinaryBytes(Uint8List bytes) =>
      decryptPhotoBytes(bytes);

  /// Encrypts binary photo bytes using standard `PAW1` header + 12-byte nonce + AES-GCM tag.
  /// Never double-encrypts payloads that already carry the `PAW1` magic header.
  Future<Uint8List> encryptPhotoBytes(Uint8List clearBytes) async {
    if (isEncryptedPhotoBytes(clearBytes)) {
      return clearBytes; // Never double-encrypt!
    }
    if (_dek == null) throw Exception('Vault is locked');
    final nonce = _aesGcm.newNonce();
    final box = await _aesGcm.encrypt(
      clearBytes,
      secretKey: _dek!,
      nonce: nonce,
    );
    final cipherWithTag = box.concatenation(nonce: false);
    final out = Uint8List(4 + 12 + cipherWithTag.length);
    out.setRange(0, 4, [0x50, 0x41, 0x57, 0x31]); // 'PAW1'
    out.setRange(4, 16, nonce);
    out.setRange(16, out.length, cipherWithTag);
    return out;
  }

  /// Decrypts binary photo bytes if they start with `PAW1`. Returns input as-is if unencrypted.
  Future<Uint8List> decryptPhotoBytes(Uint8List bytes) async {
    if (bytes.length >= 4 &&
        bytes[0] == 0x50 &&
        bytes[1] == 0x41 &&
        bytes[2] == 0x57 &&
        bytes[3] == 0x31) {
      if (bytes.length < 32) {
        throw Exception('Malformed encrypted photo payload');
      }
      if (_dek == null) throw Exception('Vault is locked');
      final nonce = bytes.sublist(4, 16);
      final cipherWithTag = bytes.sublist(16);
      if (cipherWithTag.length < 16) {
        throw Exception('Ciphertext too short');
      }
      final cipherText = cipherWithTag.sublist(0, cipherWithTag.length - 16);
      final mac = Mac(cipherWithTag.sublist(cipherWithTag.length - 16));

      final decrypted = await _aesGcm.decrypt(
        SecretBox(cipherText, nonce: nonce, mac: mac),
        secretKey: _dek!,
      );
      return Uint8List.fromList(decrypted);
    }
    return bytes;
  }
}
