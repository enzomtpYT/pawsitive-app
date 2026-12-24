import 'package:flutter/widgets.dart';
import '../../l10n/app_localizations.dart';

/// Non-null access to localized strings. Falls back to English when the
/// localization delegates are not installed (e.g. isolated widget tests).
extension L10nContext on BuildContext {
  AppLocalizations get l10n =>
      AppLocalizations.of(this) ?? lookupAppLocalizations(const Locale('en'));
}
