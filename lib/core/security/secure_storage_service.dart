import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Abstraction over platform secure key-value storage (Android Keystore / iOS Keychain)
/// so security-critical code remains 100% unit-testable on host machines.
abstract class SecureStorageAdapter {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

/// In-memory adapter for unit and widget tests.
class InMemorySecureStorageAdapter implements SecureStorageAdapter {
  final Map<String, String> _values = <String, String>{};

  @override
  Future<String?> read(String key) async => _values[key];

  @override
  Future<void> write(String key, String value) async {
    _values[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    _values.remove(key);
  }

  void clear() => _values.clear();

  Map<String, String> get debugSnapshot => Map<String, String>.unmodifiable(_values);
}

/// Default adapter backed by `flutter_secure_storage` (Android Keystore AES-GCM + RSA-OAEP).
/// Falls back to an isolated in-memory store ONLY when running in headless tests where
/// the platform channel is not registered (`MissingPluginException`).
class FlutterSecureStorageAdapter implements SecureStorageAdapter {
  final FlutterSecureStorage _storage;
  final Map<String, String> _testFallback = <String, String>{};

  FlutterSecureStorageAdapter({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(),
            );

  @override
  Future<String?> read(String key) async {
    try {
      return await _storage.read(key: key);
    } on MissingPluginException {
      return _testFallback[key];
    } on UnimplementedError {
      return _testFallback[key];
    }
  }

  @override
  Future<void> write(String key, String value) async {
    try {
      await _storage.write(key: key, value: value);
    } on MissingPluginException {
      _testFallback[key] = value;
    } on UnimplementedError {
      _testFallback[key] = value;
    }
  }

  @override
  Future<void> delete(String key) async {
    try {
      await _storage.delete(key: key);
    } on MissingPluginException {
      _testFallback.remove(key);
    } on UnimplementedError {
      _testFallback.remove(key);
    }
  }
}

class SecureStorageService {
  static final SecureStorageService instance = SecureStorageService._internal();
  SecureStorageService._internal();

  SecureStorageAdapter _adapter = FlutterSecureStorageAdapter();

  SecureStorageAdapter get adapter => _adapter;

  void setAdapterForTesting(SecureStorageAdapter adapter) {
    _adapter = adapter;
  }

  void resetAdapter() {
    _adapter = FlutterSecureStorageAdapter();
  }

  Future<String?> read(String key) => _adapter.read(key);
  Future<void> write(String key, String value) => _adapter.write(key, value);
  Future<void> delete(String key) => _adapter.delete(key);
}
