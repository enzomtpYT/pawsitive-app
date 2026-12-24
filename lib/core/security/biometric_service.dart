import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../l10n/app_localizations.dart';
import '../localization/locale_controller.dart';

class BiometricService {
  static final BiometricService instance = BiometricService._internal();
  BiometricService._internal();

  static const MethodChannel _securityChannel =
      MethodChannel('com.enzomtp.pawsitive/security');
  static const String _lockEnabledKey = 'pref_biometric_lock_enabled';
  static const String _blockScreenshotsKey = 'pref_block_screenshots';

  final LocalAuthentication _auth = LocalAuthentication();

  /// Cached lock-enabled flag so `AppLifecycleState.inactive` can engage the lock
  /// synchronously without waiting for an async SharedPreferences read.
  bool _cachedLockEnabled = false;
  bool get isLockEnabledSync => _cachedLockEnabled;

  /// Reactive indicator of whether the app lock barrier is currently engaged.
  /// Used by `HomeScreen` to pause background auto-sync and defer notification navigation.
  final ValueNotifier<bool> isAppLockedNotifier = ValueNotifier<bool>(false);

  Future<bool> isBiometricAvailable() async {
    try {
      final canCheck = await _auth.canCheckBiometrics;
      final isSupported = await _auth.isDeviceSupported();
      return canCheck || isSupported;
    } on PlatformException {
      return false;
    } on MissingPluginException {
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

  /// Toggles Android `WindowManager.LayoutParams.FLAG_SECURE` to prevent screenshots
  /// and Recents app-switcher snapshots while biometric lock is enabled.
  Future<void> setSecureScreen(bool enabled) async {
    try {
      await _securityChannel
          .invokeMethod<void>('setSecureFlag', {'enabled': enabled});
    } on MissingPluginException {
      // Ignored on non-Android platforms or headless unit tests
    } on PlatformException {
      // Ignored if platform cannot toggle window flag
    }
  }

  /// Hydrates cached lock state and applies `FLAG_SECURE` per user preference before `runApp()`.
  Future<bool> initialize() async {
    final enabled = await isLockEnabled();
    final blockScreenshots = await isScreenshotBlockingEnabled();
    await setSecureScreen(blockScreenshots);
    isAppLockedNotifier.value = enabled;
    return enabled;
  }

  /// Returns whether Android `FLAG_SECURE` screenshot blocking is enabled.
  /// Defaults to the Biometric App Lock state until the user explicitly toggles it.
  Future<bool> isScreenshotBlockingEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.containsKey(_blockScreenshotsKey)) {
      return prefs.getBool(_blockScreenshotsKey) ?? false;
    }
    return isLockEnabled();
  }

  /// Persists the device-local screenshot blocking setting and updates `FLAG_SECURE` immediately.
  Future<void> setScreenshotBlockingEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_blockScreenshotsKey, enabled);
    await setSecureScreen(enabled);
  }

  AppLocalizations _l10n() {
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

  Future<bool> authenticate({String? reason}) async {
    if (isAuthenticating) return false;
    isAuthenticating = true;
    try {
      return await _auth.authenticate(
        localizedReason: reason ?? _l10n().statCoreBiometricReason,
        options: const AuthenticationOptions(
          biometricOnly: false,
          stickyAuth: true,
          useErrorDialogs: true,
        ),
      );
    } on PlatformException {
      return false;
    } on MissingPluginException {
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
    final enabled = prefs.getBool(_lockEnabledKey) ??
        prefs.getBool('biometric_lock_enabled') ??
        false;
    _cachedLockEnabled = enabled;
    return enabled;
  }

  /// Persists the biometric lock setting strictly device-locally (never synced to cloud)
  /// and updates Android `FLAG_SECURE` only if the user has not explicitly customized it.
  Future<void> setLockEnabled(bool enabled) async {
    _cachedLockEnabled = enabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_lockEnabledKey, enabled);
    await prefs.setBool('biometric_lock_enabled', enabled);
    final effectiveBlock = prefs.containsKey(_blockScreenshotsKey)
        ? (prefs.getBool(_blockScreenshotsKey) ?? false)
        : enabled;
    await setSecureScreen(effectiveBlock);
  }
}
