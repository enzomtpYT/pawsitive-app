import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:pawsitive/core/crypto/e2ee_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('E2eeService Tests', () {
    test('Encrypt and decrypt string', () async {
      final service = E2eeService.instance;
      // We can manually populate an unlocked DEK for testing via mock prefs or createVault mock
      final prefs = await SharedPreferences.getInstance();
      final testDekBytes = Uint8List(32)..fillRange(0, 32, 7);
      await prefs.setString('e2ee_vault_unlocked_dek_b64', base64.encode(testDekBytes));
      await service.boot();

      expect(service.isUnlocked, isTrue);

      const message = 'Hello Secret World 123! 🌟';
      final encrypted = await service.encryptString(message);
      expect(encrypted.startsWith('pawenc1:'), isTrue);

      final decrypted = await service.decryptString(encrypted);
      expect(decrypted, equals(message));
    });

    test('Encrypt and decrypt binary photo bytes with PAW1 header', () async {
      final service = E2eeService.instance;
      final rawPhoto = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10]);

      final encryptedBytes = await service.encryptPhotoBytes(rawPhoto);
      expect(encryptedBytes.length, greaterThan(rawPhoto.length + 16));
      expect(encryptedBytes.sublist(0, 4), equals([0x50, 0x41, 0x57, 0x31])); // PAW1

      final decryptedBytes = await service.decryptPhotoBytes(encryptedBytes);
      expect(decryptedBytes, equals(rawPhoto));
    });

    test('Plaintext strings and non-PAW1 photo bytes pass through safely', () async {
      final service = E2eeService.instance;
      const plain = 'Normal Plaintext Note';
      expect(await service.decryptString(plain), equals(plain));

      final rawPhoto = Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 1, 2, 3]);
      final result = await service.decryptPhotoBytes(rawPhoto);
      expect(result, equals(rawPhoto));
    });

    test('Locking clears DEK and prevents encryption', () async {
      final service = E2eeService.instance;
      await service.lock();
      expect(service.isUnlocked, isFalse);
      expect(service.status, equals(VaultStatus.locked));

      expect(() => service.encryptString('test'), throwsException);
    });
  });
}
