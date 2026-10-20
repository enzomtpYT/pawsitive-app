import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

class BiometricService {
  static final BiometricService instance = BiometricService._internal();
  BiometricService._internal();

  final LocalAuthentication _auth = LocalAuthentication();
  static const String _lockEnabledKey = 'pref_biometric_lock_enabled';

  Future<bool> isBiometricAvailable() async {
    try {
      final canCheck = await _auth.canCheckBiometrics;
      final isSupported = await _auth.isDeviceSupported();
      return canCheck || isSupported;
    } on PlatformException {
      return false;
    }
  }

  bool isAuthenticating = false;
  int _externalActivityCount = 0;

  /// True while a biometric prompt or an intentional in-app external activity
  /// (camera, photo picker, file picker, permission dialog) is active.
  bool get isSuppressingLock => isAuthenticating || _externalActivityCount > 0;

  /// Runs an external activity (such as ImagePicker or FilePicker) while
  /// suppressing automatic app-lock on lifecycle pause/resume transitions.
  Future<T> runWithLockSuppressed<T>(Future<T> Function() action) async {
    _externalActivityCount++;
    try {
      return await action();
    } finally {
      // Allow trailing AppLifecycleState.resumed callbacks from the native activity
      // to settle before re-arming background lock detection.
      await Future.delayed(const Duration(milliseconds: 600));
      _externalActivityCount--;
    }
  }

  Future<bool> authenticate({String reason = 'Authenticate to access Pawsitive'}) async {
    if (isAuthenticating) return false;
    isAuthenticating = true;
    try {
      return await _auth.authenticate(
        localizedReason: reason,
        options: const AuthenticationOptions(
          biometricOnly: false,
          stickyAuth: true,
          useErrorDialogs: true,
        ),
      );
    } on PlatformException {
      return false;
    } finally {
      // Delay resetting isAuthenticating so any AppLifecycleState.resumed emitted
      // upon biometric dialog dismissal does not trigger a false-positive background lock.
      await Future.delayed(const Duration(milliseconds: 400));
      isAuthenticating = false;
    }
  }

  Future<bool> isLockEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_lockEnabledKey) ?? false;
  }

  Future<void> setLockEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_lockEnabledKey, enabled);
    await prefs.setBool('biometric_lock_enabled', enabled);
    await prefs.setInt('settings_updated_at', DateTime.now().toUtc().millisecondsSinceEpoch);
    await prefs.setBool('settings_is_synced', false);
  }
}
