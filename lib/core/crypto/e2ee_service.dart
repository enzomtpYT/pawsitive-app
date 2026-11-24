import 'dart:convert';
import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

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
  static const String _prefUnlockedDek = 'e2ee_vault_unlocked_dek_b64';
  static const String _prefLastKnownStatus = 'e2ee_vault_last_status';

  final AesGcm _aesGcm = AesGcm.with256bits();
  final ValueNotifier<VaultStatus> statusNotifier = ValueNotifier<VaultStatus>(VaultStatus.off);

  SecretKey? _dek;

  VaultStatus get status => statusNotifier.value;
  bool get isUnlocked => _dek != null;

  /// Call at app startup to restore local unlocked DEK if available.
  /// Native Android/iOS crypto acceleration is auto-registered via `cryptography_flutter`.
  Future<VaultStatus> boot() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedDekB64 = prefs.getString(_prefUnlockedDek);
      if (savedDekB64 != null && savedDekB64.isNotEmpty) {
        final dekBytes = base64.decode(savedDekB64);
        if (dekBytes.length == 32) {
          _dek = SecretKey(dekBytes);
          _setStatus(VaultStatus.unlocked);
          return VaultStatus.unlocked;
        }
      }

      final savedStatusStr = prefs.getString(_prefLastKnownStatus);
      if (savedStatusStr == 'locked' || savedStatusStr == 'unlocked') {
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

  /// Checks the backend registry for active E2EE vault status.
  Future<VaultStatus> checkServerRegistry({
    required String baseUrl,
    required String token,
  }) async {
    try {
      final normalizedBase = baseUrl.endsWith('/')
          ? baseUrl.substring(0, baseUrl.length - 1)
          : baseUrl;
      final uri = Uri.parse('$normalizedBase/api/v1/e2ee/slots');
      final res = await http.get(uri, headers: {
        'Authorization': 'Bearer $token',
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
            _setStatus(VaultStatus.locked);
            return VaultStatus.locked;
          }
        } else {
          _setStatus(VaultStatus.off);
          return VaultStatus.off;
        }
      }
    } catch (_) {}
    return statusNotifier.value;
  }

  /// Unlocks the vault by downloading the server's phrase slot and deriving the KEK.
  Future<bool> unlockWithPassphrase({
    required String baseUrl,
    required String token,
    required String passphrase,
  }) async {
    try {
      final normalizedBase = baseUrl.endsWith('/')
          ? baseUrl.substring(0, baseUrl.length - 1)
          : baseUrl;
      final uri = Uri.parse('$normalizedBase/api/v1/e2ee/slots');
      final res = await http.get(uri, headers: {
        'Authorization': 'Bearer $token',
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
      final iterations = (slotData['iterations'] as num?)?.toInt() ?? pbkdf2Iterations;

      if (saltB64 == null || ivB64 == null || blobB64 == null) return false;

      final salt = base64.decode(saltB64);
      final iv = base64.decode(ivB64);
      final cipherWithTag = base64.decode(blobB64);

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
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefUnlockedDek, base64.encode(dekBytes));
      _setStatus(VaultStatus.unlocked);
      return true;
    } catch (_) {
      return false;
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
      final iterations = (kit['iterations'] as num?)?.toInt() ??
          (phrase['iterations'] as num?)?.toInt() ??
          pbkdf2Iterations;

      if (saltB64 == null || ivB64 == null || blobB64 == null) return false;

      final salt = base64.decode(saltB64);
      final iv = base64.decode(ivB64);
      final cipherWithTag = base64.decode(blobB64);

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
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefUnlockedDek, base64.encode(dekBytes));
      _setStatus(VaultStatus.unlocked);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Creates a brand-new vault, wrapping a fresh DEK and pushing slots to the server.
  Future<Map<String, dynamic>> createVault({
    required String baseUrl,
    required String token,
    required String passphrase,
  }) async {
    if (passphrase.length < 8) {
      throw Exception('Passphrase must be at least 8 characters');
    }

    final currentStatus = await checkServerRegistry(baseUrl: baseUrl, token: token);
    if (currentStatus != VaultStatus.off) {
      throw Exception('An encrypted vault already exists for this account. Please unlock with your passphrase instead of creating a new vault.');
    }

    final dek = await _aesGcm.newSecretKey();
    final dekBytes = await dek.extractBytes();

    final salt = _aesGcm.newNonce(); // 12-16 bytes random salt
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

    final slotsPayload = {
      'slots': [
        {
          'slot': 'phrase',
          'wrap_type': 'passphrase',
          'data': phraseData,
        },
        {
          'slot': 'state',
          'wrap_type': 'state',
          'data': {'enabled': true},
        },
      ]
    };

    final normalizedBase = baseUrl.endsWith('/')
        ? baseUrl.substring(0, baseUrl.length - 1)
        : baseUrl;
    final uri = Uri.parse('$normalizedBase/api/v1/e2ee/slots');
    final res = await http.put(
      uri,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode(slotsPayload),
    ).timeout(const Duration(seconds: 15));

    if (res.statusCode != 200) {
      throw Exception('Failed to push vault slots to server (HTTP ${res.statusCode})');
    }

    _dek = SecretKey(dekBytes);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefUnlockedDek, base64.encode(dekBytes));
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

    if (cipherWithTag.length < 16) throw Exception('Ciphertext too short');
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

  /// Encrypts binary photo bytes using standard `PAW1` header + 12-byte nonce + AES-GCM tag.
  Future<Uint8List> encryptPhotoBytes(Uint8List clearBytes) async {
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
    if (bytes.length > 32 &&
        bytes[0] == 0x50 &&
        bytes[1] == 0x41 &&
        bytes[2] == 0x57 &&
        bytes[3] == 0x31) {
      if (_dek == null) throw Exception('Vault is locked');
      final nonce = bytes.sublist(4, 16);
      final cipherWithTag = bytes.sublist(16);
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
