import '../../l10n/app_localizations.dart';

/// Translates known default/starter category names dynamically into the active
/// locale while preserving any user-customized category names verbatim.
class CategoryDisplayHelper {
  static String localizedName(String rawName, AppLocalizations? l10n) {
    if (l10n == null) return rawName;
    final normalized = rawName.trim().toLowerCase();
    switch (normalized) {
      case 'emotions':
      case 'émotions':
        return l10n.defaultCategoryEmotions;
      case 'activities':
      case 'activités':
        return l10n.defaultCategoryActivities;
      case 'self-care':
      case 'bien-être':
        return l10n.defaultCategorySelfCare;
      case 'meditation':
      case 'méditation':
        return l10n.defaultCategoryMeditation;
      case 'workouts':
      case 'entraînements':
        return l10n.defaultCategoryWorkouts;
      case 'water intake':
      case 'hydratation':
        return l10n.defaultCategoryWaterIntake;
      case 'exercise':
      case 'exercice':
        return l10n.defaultCategoryExercise;
      case 'sleep':
      case 'sommeil':
        return l10n.defaultCategorySleep;
      default:
        return rawName;
    }
  }
}
