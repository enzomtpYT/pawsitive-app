import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Manages the user's selected locale, persisted locally via SharedPreferences.
/// A `null` locale means "follow system locale".
class LocaleController extends ChangeNotifier {
  static final LocaleController instance = LocaleController();
  static const String _prefsKey = 'app_locale';
  static const List<String> supportedLanguageCodes = ['en', 'fr'];

  Locale? _locale;
  Locale? get locale => _locale;

  /// Loads the persisted locale preference from SharedPreferences.
  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final code = prefs.getString(_prefsKey);
    if (code != null && supportedLanguageCodes.contains(code)) {
      _locale = Locale(code);
    } else {
      _locale = null;
    }
    notifyListeners();
  }

  /// Sets the active locale (`null` for system default) and persists it.
  Future<void> setLocale(Locale? newLocale) async {
    if (newLocale != null &&
        !supportedLanguageCodes.contains(newLocale.languageCode)) {
      return;
    }
    if (_locale == newLocale) return;
    _locale = newLocale;
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    if (newLocale == null) {
      await prefs.remove(_prefsKey);
    } else {
      await prefs.setString(_prefsKey, newLocale.languageCode);
    }
  }
}
