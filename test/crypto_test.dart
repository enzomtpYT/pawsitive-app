import 'dart:convert';
import 'dart:typed_data';
import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Cryptography Interop Tests', () {
    test('AES-GCM-256 encrypt & decrypt roundtrip', () async {
      final algorithm = AesGcm.with256bits();
      final secretKey = await algorithm.newSecretKey();

      const clearText = 'Hello E2EE World! 🔒';
      final clearBytes = utf8.encode(clearText);

      final secretBox = await algorithm.encrypt(
        clearBytes,
        secretKey: secretKey,
      );

      final ivB64 = base64.encode(secretBox.nonce);
      final cipherWithTag = secretBox.concatenation(nonce: false);
      final cipherB64 = base64.encode(cipherWithTag);

      final envelope = 'pawenc1:$ivB64:$cipherB64';

      final parts = envelope.split(':');
      expect(parts.length, 3);
      expect(parts[0], 'pawenc1');

      final parsedIv = base64.decode(parts[1]);
      final parsedData = base64.decode(parts[2]);

      final cipherText = parsedData.sublist(0, parsedData.length - 16);
      final macBytes = parsedData.sublist(parsedData.length - 16);

      final decryptedBytes = await algorithm.decrypt(
        SecretBox(cipherText, nonce: parsedIv, mac: Mac(macBytes)),
        secretKey: secretKey,
      );

      expect(utf8.decode(decryptedBytes), clearText);
    });

    test('Binary photo encryption PAW1 header roundtrip', () async {
      final algorithm = AesGcm.with256bits();
      final secretKey = await algorithm.newSecretKey();

      final fakeJpeg = Uint8List.fromList(List.generate(1024, (i) => i % 256));

      final nonce = algorithm.newNonce();
      final secretBox = await algorithm.encrypt(
        fakeJpeg,
        secretKey: secretKey,
        nonce: nonce,
      );

      final cipherWithTag = secretBox.concatenation(nonce: false);
      final encryptedBytes = Uint8List(4 + 12 + cipherWithTag.length);
      encryptedBytes.setRange(0, 4, [0x50, 0x41, 0x57, 0x31]); // PAW1
      encryptedBytes.setRange(4, 16, nonce);
      encryptedBytes.setRange(16, encryptedBytes.length, cipherWithTag);

      expect(encryptedBytes[0], 0x50);
      expect(encryptedBytes[1], 0x41);
      expect(encryptedBytes[2], 0x57);
      expect(encryptedBytes[3], 0x31);

      final parsedNonce = encryptedBytes.sublist(4, 16);
      final parsedPayload = encryptedBytes.sublist(16);
      final cipherText = parsedPayload.sublist(0, parsedPayload.length - 16);
      final mac = Mac(parsedPayload.sublist(parsedPayload.length - 16));

      final decrypted = await algorithm.decrypt(
        SecretBox(cipherText, nonce: parsedNonce, mac: mac),
        secretKey: secretKey,
      );

      expect(Uint8List.fromList(decrypted), equals(fakeJpeg));
    });

    test('PBKDF2 key derivation and JWK unwrapping roundtrip', () async {
      const passphrase = 'test-passphrase-123';
      final salt = Uint8List.fromList(List.generate(16, (i) => i * 7 % 256));

      final pbkdf2 = Pbkdf2(
        macAlgorithm: Hmac.sha256(),
        iterations: 10000, // fast in unit test
        bits: 256,
      );

      final kek = await pbkdf2.deriveKey(
        secretKey: SecretKey(utf8.encode(passphrase)),
        nonce: salt,
      );

      // Create a DEK
      final aesGcm = AesGcm.with256bits();
      final dek = await aesGcm.newSecretKey();
      final dekBytes = await dek.extractBytes();

      // Wrap DEK JWK
      final jwk = {
        'kty': 'oct',
        'k': base64Url.encode(dekBytes).replaceAll('=', ''),
        'alg': 'A256GCM',
        'ext': true,
        'key_ops': ['encrypt', 'decrypt'],
      };

      final jwkJson = jsonEncode(jwk);
      final wrapNonce = aesGcm.newNonce();
      final wrappedBox = await aesGcm.encrypt(
        utf8.encode(jwkJson),
        secretKey: kek,
        nonce: wrapNonce,
      );

      // Unwrap
      final unwrappedBytes = await aesGcm.decrypt(
        wrappedBox,
        secretKey: kek,
      );
      final unwrappedJson = jsonDecode(utf8.decode(unwrappedBytes)) as Map<String, dynamic>;
      String k = unwrappedJson['k'] as String;
      while (k.length % 4 != 0) {
        k += '=';
      }
      final recoveredBytes = base64Url.decode(k);
      expect(recoveredBytes, equals(dekBytes));
    });
  });
}
