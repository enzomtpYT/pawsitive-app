import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_fr.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
      : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
    delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('fr')
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'Pawsitive'**
  String get appTitle;

  /// No description provided for @navCalendar.
  ///
  /// In en, this message translates to:
  /// **'Calendar'**
  String get navCalendar;

  /// No description provided for @navDiary.
  ///
  /// In en, this message translates to:
  /// **'Diary'**
  String get navDiary;

  /// No description provided for @navStats.
  ///
  /// In en, this message translates to:
  /// **'Stats'**
  String get navStats;

  /// No description provided for @navHeartRate.
  ///
  /// In en, this message translates to:
  /// **'Heart Rate'**
  String get navHeartRate;

  /// No description provided for @navSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get navSettings;

  /// No description provided for @navToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get navToday;

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// No description provided for @settingsLanguage.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get settingsLanguage;

  /// No description provided for @settingsLanguageSystem.
  ///
  /// In en, this message translates to:
  /// **'System Default'**
  String get settingsLanguageSystem;

  /// No description provided for @settingsLanguageEn.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get settingsLanguageEn;

  /// No description provided for @settingsLanguageFr.
  ///
  /// In en, this message translates to:
  /// **'Français'**
  String get settingsLanguageFr;

  /// No description provided for @settingsAppearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get settingsAppearance;

  /// No description provided for @settingsTagsCategories.
  ///
  /// In en, this message translates to:
  /// **'Tags & Categories'**
  String get settingsTagsCategories;

  /// No description provided for @settingsTagsCategoriesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Activities, emotions, counter & duration habits'**
  String get settingsTagsCategoriesSubtitle;

  /// No description provided for @settingsCloudSync.
  ///
  /// In en, this message translates to:
  /// **'Cloud Sync'**
  String get settingsCloudSync;

  /// No description provided for @settingsSecurity.
  ///
  /// In en, this message translates to:
  /// **'Security & App Lock'**
  String get settingsSecurity;

  /// No description provided for @settingsReminders.
  ///
  /// In en, this message translates to:
  /// **'Reminders'**
  String get settingsReminders;

  /// No description provided for @settingsBackup.
  ///
  /// In en, this message translates to:
  /// **'Backup & Export'**
  String get settingsBackup;

  /// No description provided for @categoryTypeTags.
  ///
  /// In en, this message translates to:
  /// **'Tags (Chips)'**
  String get categoryTypeTags;

  /// No description provided for @categoryTypeCounter.
  ///
  /// In en, this message translates to:
  /// **'Numeric Counter (+/-)'**
  String get categoryTypeCounter;

  /// No description provided for @categoryTypeDuration.
  ///
  /// In en, this message translates to:
  /// **'Time / Duration (Hours & Minutes)'**
  String get categoryTypeDuration;

  /// No description provided for @defaultCategoryEmotions.
  ///
  /// In en, this message translates to:
  /// **'Emotions'**
  String get defaultCategoryEmotions;

  /// No description provided for @defaultCategoryActivities.
  ///
  /// In en, this message translates to:
  /// **'Activities'**
  String get defaultCategoryActivities;

  /// No description provided for @defaultCategorySelfCare.
  ///
  /// In en, this message translates to:
  /// **'Self-Care'**
  String get defaultCategorySelfCare;

  /// No description provided for @defaultCategoryMeditation.
  ///
  /// In en, this message translates to:
  /// **'Meditation'**
  String get defaultCategoryMeditation;

  /// No description provided for @defaultCategoryWorkouts.
  ///
  /// In en, this message translates to:
  /// **'Workouts'**
  String get defaultCategoryWorkouts;

  /// No description provided for @defaultCategoryWaterIntake.
  ///
  /// In en, this message translates to:
  /// **'Water Intake'**
  String get defaultCategoryWaterIntake;

  /// No description provided for @defaultCategoryExercise.
  ///
  /// In en, this message translates to:
  /// **'Exercise'**
  String get defaultCategoryExercise;

  /// No description provided for @defaultCategorySleep.
  ///
  /// In en, this message translates to:
  /// **'Sleep'**
  String get defaultCategorySleep;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @edit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get edit;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @confirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get confirm;

  /// No description provided for @entryMoodVeryBad.
  ///
  /// In en, this message translates to:
  /// **'Very Bad'**
  String get entryMoodVeryBad;

  /// No description provided for @entryMoodBad.
  ///
  /// In en, this message translates to:
  /// **'Bad'**
  String get entryMoodBad;

  /// No description provided for @entryMoodNeutral.
  ///
  /// In en, this message translates to:
  /// **'Neutral'**
  String get entryMoodNeutral;

  /// No description provided for @entryMoodGood.
  ///
  /// In en, this message translates to:
  /// **'Good'**
  String get entryMoodGood;

  /// No description provided for @entryMoodVeryGood.
  ///
  /// In en, this message translates to:
  /// **'Very Good'**
  String get entryMoodVeryGood;

  /// No description provided for @entryTagsCategoriesTitle.
  ///
  /// In en, this message translates to:
  /// **'Tags & Categories'**
  String get entryTagsCategoriesTitle;

  /// No description provided for @entryImportTemplatesTooltip.
  ///
  /// In en, this message translates to:
  /// **'Import Templates'**
  String get entryImportTemplatesTooltip;

  /// No description provided for @entryNewCategory.
  ///
  /// In en, this message translates to:
  /// **'New Category'**
  String get entryNewCategory;

  /// No description provided for @entryCategoryNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Category Name'**
  String get entryCategoryNameLabel;

  /// No description provided for @entryCategoryNameHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Symptoms, Drinks, Meditation'**
  String get entryCategoryNameHint;

  /// No description provided for @entryCategoryTypeLabel.
  ///
  /// In en, this message translates to:
  /// **'Category Type'**
  String get entryCategoryTypeLabel;

  /// No description provided for @entryUnitLabel.
  ///
  /// In en, this message translates to:
  /// **'Unit (e.g. glasses, km, times)'**
  String get entryUnitLabel;

  /// No description provided for @entryGoalTargetMinutesLabel.
  ///
  /// In en, this message translates to:
  /// **'Goal Target in minutes (optional)'**
  String get entryGoalTargetMinutesLabel;

  /// No description provided for @entryGoalTargetLabel.
  ///
  /// In en, this message translates to:
  /// **'Goal Target (optional)'**
  String get entryGoalTargetLabel;

  /// No description provided for @entryGoalTargetDurationHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. 30'**
  String get entryGoalTargetDurationHint;

  /// No description provided for @entryGoalTargetCounterHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. 8'**
  String get entryGoalTargetCounterHint;

  /// No description provided for @entryPeriodDaily.
  ///
  /// In en, this message translates to:
  /// **'Daily'**
  String get entryPeriodDaily;

  /// No description provided for @entryPeriodWeekly.
  ///
  /// In en, this message translates to:
  /// **'Weekly'**
  String get entryPeriodWeekly;

  /// No description provided for @entryCreate.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get entryCreate;

  /// No description provided for @entryEditCategoryTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit Category'**
  String get entryEditCategoryTitle;

  /// No description provided for @entryGoalTargetMinutesEditLabel.
  ///
  /// In en, this message translates to:
  /// **'Goal Target in minutes (leave blank to clear)'**
  String get entryGoalTargetMinutesEditLabel;

  /// No description provided for @entryGoalTargetEditLabel.
  ///
  /// In en, this message translates to:
  /// **'Goal Target (leave blank to clear)'**
  String get entryGoalTargetEditLabel;

  /// No description provided for @entryDeleteCategoryTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete \"{name}\"?'**
  String entryDeleteCategoryTitle(String name);

  /// No description provided for @entryDeleteCategoryBody.
  ///
  /// In en, this message translates to:
  /// **'This removes the category and its tag list from future logging. Existing journal entries keep their logged history.'**
  String get entryDeleteCategoryBody;

  /// No description provided for @entryNewCategoryTagTitle.
  ///
  /// In en, this message translates to:
  /// **'New {category} Tag'**
  String entryNewCategoryTagTitle(String category);

  /// No description provided for @entryTagHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Walking, Reading, Chill'**
  String get entryTagHint;

  /// No description provided for @entryAddTag.
  ///
  /// In en, this message translates to:
  /// **'Add Tag'**
  String get entryAddTag;

  /// No description provided for @entryRenameTagTitle.
  ///
  /// In en, this message translates to:
  /// **'Rename Tag'**
  String get entryRenameTagTitle;

  /// No description provided for @entryTagNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Tag Name'**
  String get entryTagNameLabel;

  /// No description provided for @entryTemplateCategoriesTitle.
  ///
  /// In en, this message translates to:
  /// **'Template Categories'**
  String get entryTemplateCategoriesTitle;

  /// No description provided for @entryImportedCategorySnack.
  ///
  /// In en, this message translates to:
  /// **'Imported \"{category}\" category!'**
  String entryImportedCategorySnack(String category);

  /// No description provided for @entryImportButton.
  ///
  /// In en, this message translates to:
  /// **'Import'**
  String get entryImportButton;

  /// No description provided for @entryCategoryBadgeTags.
  ///
  /// In en, this message translates to:
  /// **'TAGS'**
  String get entryCategoryBadgeTags;

  /// No description provided for @entryCategoryBadgeCounter.
  ///
  /// In en, this message translates to:
  /// **'COUNTER'**
  String get entryCategoryBadgeCounter;

  /// No description provided for @entryCategoryBadgeDuration.
  ///
  /// In en, this message translates to:
  /// **'DURATION'**
  String get entryCategoryBadgeDuration;

  /// No description provided for @entryUnitBadge.
  ///
  /// In en, this message translates to:
  /// **'Unit: {unit}'**
  String entryUnitBadge(String unit);

  /// No description provided for @entryGoalBadge.
  ///
  /// In en, this message translates to:
  /// **'Goal: {value}{unitSuffix}/{period}'**
  String entryGoalBadge(String value, String unitSuffix, String period);

  /// No description provided for @entryGoalPeriodDayShort.
  ///
  /// In en, this message translates to:
  /// **'day'**
  String get entryGoalPeriodDayShort;

  /// No description provided for @entryGoalPeriodWeekShort.
  ///
  /// In en, this message translates to:
  /// **'wk'**
  String get entryGoalPeriodWeekShort;

  /// No description provided for @entryMinuteShort.
  ///
  /// In en, this message translates to:
  /// **'m'**
  String get entryMinuteShort;

  /// No description provided for @entryHourShort.
  ///
  /// In en, this message translates to:
  /// **'h'**
  String get entryHourShort;

  /// No description provided for @entryMoveUpTooltip.
  ///
  /// In en, this message translates to:
  /// **'Move Up'**
  String get entryMoveUpTooltip;

  /// No description provided for @entryMoveDownTooltip.
  ///
  /// In en, this message translates to:
  /// **'Move Down'**
  String get entryMoveDownTooltip;

  /// No description provided for @entryAddTagTooltip.
  ///
  /// In en, this message translates to:
  /// **'Add tag'**
  String get entryAddTagTooltip;

  /// No description provided for @entryCategoryOptionsTooltip.
  ///
  /// In en, this message translates to:
  /// **'Category options'**
  String get entryCategoryOptionsTooltip;

  /// No description provided for @entryEditCategoryMenu.
  ///
  /// In en, this message translates to:
  /// **'Edit category'**
  String get entryEditCategoryMenu;

  /// No description provided for @entryDeleteCategoryMenu.
  ///
  /// In en, this message translates to:
  /// **'Delete category'**
  String get entryDeleteCategoryMenu;

  /// No description provided for @entryNoTagsYet.
  ///
  /// In en, this message translates to:
  /// **'No tags yet. Tap + to add one.'**
  String get entryNoTagsYet;

  /// No description provided for @entryCounterDescription.
  ///
  /// In en, this message translates to:
  /// **'Numeric counter (unit: {unit}). Shown as [- count +] on daily logs.'**
  String entryCounterDescription(String unit);

  /// No description provided for @entryDefaultUnitCount.
  ///
  /// In en, this message translates to:
  /// **'count'**
  String get entryDefaultUnitCount;

  /// No description provided for @entryDurationDescription.
  ///
  /// In en, this message translates to:
  /// **'Duration tracker (unit: {unit}). Logs time spent on daily logs.'**
  String entryDurationDescription(String unit);

  /// No description provided for @entryDefaultUnitMin.
  ///
  /// In en, this message translates to:
  /// **'min'**
  String get entryDefaultUnitMin;

  /// No description provided for @entrySpeechUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Speech recognition unavailable or microphone permission denied.'**
  String get entrySpeechUnavailable;

  /// No description provided for @entrySelectMoodBeforeSaving.
  ///
  /// In en, this message translates to:
  /// **'Please select at least one mood for today before saving.'**
  String get entrySelectMoodBeforeSaving;

  /// No description provided for @entryDeleteEntryTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete Entry?'**
  String get entryDeleteEntryTitle;

  /// No description provided for @entryDeleteEntryBody.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to delete the entry for {date}? This action cannot be undone.'**
  String entryDeleteEntryBody(String date);

  /// No description provided for @entryCustomTimeTitle.
  ///
  /// In en, this message translates to:
  /// **'Custom Time: {category}'**
  String entryCustomTimeTitle(String category);

  /// No description provided for @entryHoursLabel.
  ///
  /// In en, this message translates to:
  /// **'Hours'**
  String get entryHoursLabel;

  /// No description provided for @entryMinutesLabel.
  ///
  /// In en, this message translates to:
  /// **'Minutes'**
  String get entryMinutesLabel;

  /// No description provided for @entrySetButton.
  ///
  /// In en, this message translates to:
  /// **'Set'**
  String get entrySetButton;

  /// No description provided for @entryPreviousDayTooltip.
  ///
  /// In en, this message translates to:
  /// **'Previous Day'**
  String get entryPreviousDayTooltip;

  /// No description provided for @entryNextDayTooltip.
  ///
  /// In en, this message translates to:
  /// **'Next Day'**
  String get entryNextDayTooltip;

  /// No description provided for @entryEditEntryTooltip.
  ///
  /// In en, this message translates to:
  /// **'Edit Entry'**
  String get entryEditEntryTooltip;

  /// No description provided for @entryDoneEditingTooltip.
  ///
  /// In en, this message translates to:
  /// **'Done Editing'**
  String get entryDoneEditingTooltip;

  /// No description provided for @entryDeleteEntryTooltip.
  ///
  /// In en, this message translates to:
  /// **'Delete Entry'**
  String get entryDeleteEntryTooltip;

  /// No description provided for @entrySaveEntryTooltip.
  ///
  /// In en, this message translates to:
  /// **'Save Entry'**
  String get entrySaveEntryTooltip;

  /// No description provided for @entryCheckInsCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 check-in} other{{count} check-ins}}'**
  String entryCheckInsCount(int count);

  /// No description provided for @entryHabitsTitle.
  ///
  /// In en, this message translates to:
  /// **'Habits'**
  String get entryHabitsTitle;

  /// No description provided for @entryNotesTitle.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get entryNotesTitle;

  /// No description provided for @entryResetButton.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get entryResetButton;

  /// No description provided for @entryNoCategoriesTitle.
  ///
  /// In en, this message translates to:
  /// **'No categories set up yet'**
  String get entryNoCategoriesTitle;

  /// No description provided for @entryNoCategoriesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Go to Settings > Tags & Categories to import minimal templates or create your own custom categories.'**
  String get entryNoCategoriesSubtitle;

  /// No description provided for @entryListening.
  ///
  /// In en, this message translates to:
  /// **'Listening...'**
  String get entryListening;

  /// No description provided for @entryDictate.
  ///
  /// In en, this message translates to:
  /// **'Dictate'**
  String get entryDictate;

  /// No description provided for @entryWrite.
  ///
  /// In en, this message translates to:
  /// **'Write'**
  String get entryWrite;

  /// No description provided for @entryPreview.
  ///
  /// In en, this message translates to:
  /// **'Preview'**
  String get entryPreview;

  /// No description provided for @entryNoNotesPreview.
  ///
  /// In en, this message translates to:
  /// **'No notes entered yet. Tap Write above to add Markdown notes.'**
  String get entryNoNotesPreview;

  /// No description provided for @entryNotesHint.
  ///
  /// In en, this message translates to:
  /// **'Add reflections or details...\nUse the toolbar above for formatting!'**
  String get entryNotesHint;

  /// No description provided for @entryWeeklyGoal.
  ///
  /// In en, this message translates to:
  /// **'Weekly Goal'**
  String get entryWeeklyGoal;

  /// No description provided for @entryDailyGoal.
  ///
  /// In en, this message translates to:
  /// **'Daily Goal'**
  String get entryDailyGoal;

  /// No description provided for @entryHealthSleep.
  ///
  /// In en, this message translates to:
  /// **'Sleep'**
  String get entryHealthSleep;

  /// No description provided for @entryHealthDeepPrefix.
  ///
  /// In en, this message translates to:
  /// **'D'**
  String get entryHealthDeepPrefix;

  /// No description provided for @entryHealthRemPrefix.
  ///
  /// In en, this message translates to:
  /// **'R'**
  String get entryHealthRemPrefix;

  /// No description provided for @entryHealthSteps.
  ///
  /// In en, this message translates to:
  /// **'Steps'**
  String get entryHealthSteps;

  /// No description provided for @entryHealthActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get entryHealthActive;

  /// No description provided for @entryHealthRestingHr.
  ///
  /// In en, this message translates to:
  /// **'Resting HR'**
  String get entryHealthRestingHr;

  /// No description provided for @entryHealthHrvRmssd.
  ///
  /// In en, this message translates to:
  /// **'HRV RMSSD'**
  String get entryHealthHrvRmssd;

  /// No description provided for @entryHealthSummaryTitle.
  ///
  /// In en, this message translates to:
  /// **'Health Summary'**
  String get entryHealthSummaryTitle;

  /// No description provided for @entryNoTagsSelected.
  ///
  /// In en, this message translates to:
  /// **'No tags selected. Tap + to pick.'**
  String get entryNoTagsSelected;

  /// No description provided for @entryKcalUnit.
  ///
  /// In en, this message translates to:
  /// **'kcal'**
  String get entryKcalUnit;

  /// No description provided for @entryBpmUnit.
  ///
  /// In en, this message translates to:
  /// **'bpm'**
  String get entryBpmUnit;

  /// No description provided for @entryMsUnit.
  ///
  /// In en, this message translates to:
  /// **'ms'**
  String get entryMsUnit;

  /// No description provided for @entryImportFileTooLarge.
  ///
  /// In en, this message translates to:
  /// **'Selected backup file is too large (maximum allowed size is 25 MB).'**
  String get entryImportFileTooLarge;

  /// No description provided for @entryImportCompleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Import Complete'**
  String get entryImportCompleteTitle;

  /// No description provided for @entryImportSuccessCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Successfully imported 1 entry!} other{Successfully imported {count} entries!}}'**
  String entryImportSuccessCount(int count);

  /// No description provided for @entryOkButton.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get entryOkButton;

  /// No description provided for @entryImportDataTitle.
  ///
  /// In en, this message translates to:
  /// **'Import data'**
  String get entryImportDataTitle;

  /// No description provided for @entryImportFailedTitle.
  ///
  /// In en, this message translates to:
  /// **'Import Failed'**
  String get entryImportFailedTitle;

  /// No description provided for @entryBackToSettings.
  ///
  /// In en, this message translates to:
  /// **'Back to Settings'**
  String get entryBackToSettings;

  /// No description provided for @entryReadingFile.
  ///
  /// In en, this message translates to:
  /// **'Reading file...'**
  String get entryReadingFile;

  /// No description provided for @entryFinished.
  ///
  /// In en, this message translates to:
  /// **'Finished!'**
  String get entryFinished;

  /// No description provided for @entryImportingData.
  ///
  /// In en, this message translates to:
  /// **'Importing data'**
  String get entryImportingData;

  /// No description provided for @entryTodayLabel.
  ///
  /// In en, this message translates to:
  /// **'today'**
  String get entryTodayLabel;

  /// No description provided for @entryHasNotesLabel.
  ///
  /// In en, this message translates to:
  /// **'has notes'**
  String get entryHasNotesLabel;

  /// No description provided for @entryNotLoggedLabel.
  ///
  /// In en, this message translates to:
  /// **'not logged'**
  String get entryNotLoggedLabel;

  /// No description provided for @entryDayCellLoggedSemantics.
  ///
  /// In en, this message translates to:
  /// **'{date}{todayPart}, mood {mood} ({scores}){notesPart}'**
  String entryDayCellLoggedSemantics(String date, String todayPart, String mood,
      String scores, String notesPart);

  /// No description provided for @entryDayCellEmptySemantics.
  ///
  /// In en, this message translates to:
  /// **'{date}{todayPart}, not logged'**
  String entryDayCellEmptySemantics(String date, String todayPart);

  /// No description provided for @entryMoodEvolutionSemantics.
  ///
  /// In en, this message translates to:
  /// **'Mood evolution timeline: {items}'**
  String entryMoodEvolutionSemantics(String items);

  /// No description provided for @entryMoodEvolutionItem.
  ///
  /// In en, this message translates to:
  /// **'{mood} ({score} of 5)'**
  String entryMoodEvolutionItem(String mood, int score);

  /// No description provided for @entryReleaseToLog.
  ///
  /// In en, this message translates to:
  /// **'Release to log: {mood}'**
  String entryReleaseToLog(String mood);

  /// No description provided for @entryTapOrDragMood.
  ///
  /// In en, this message translates to:
  /// **'Tap or drag to log your first mood'**
  String get entryTapOrDragMood;

  /// No description provided for @entryTimeLabel.
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get entryTimeLabel;

  /// No description provided for @entryLowerMoodTooltip.
  ///
  /// In en, this message translates to:
  /// **'Lower mood'**
  String get entryLowerMoodTooltip;

  /// No description provided for @entryHigherMoodTooltip.
  ///
  /// In en, this message translates to:
  /// **'Higher mood'**
  String get entryHigherMoodTooltip;

  /// No description provided for @entryRemoveCheckInTooltip.
  ///
  /// In en, this message translates to:
  /// **'Remove check-in'**
  String get entryRemoveCheckInTooltip;

  /// No description provided for @entryMarkdownBoldTooltip.
  ///
  /// In en, this message translates to:
  /// **'Bold (**text**)'**
  String get entryMarkdownBoldTooltip;

  /// No description provided for @entryMarkdownBoldPlaceholder.
  ///
  /// In en, this message translates to:
  /// **'bold'**
  String get entryMarkdownBoldPlaceholder;

  /// No description provided for @entryMarkdownItalicTooltip.
  ///
  /// In en, this message translates to:
  /// **'Italic (*text*)'**
  String get entryMarkdownItalicTooltip;

  /// No description provided for @entryMarkdownItalicPlaceholder.
  ///
  /// In en, this message translates to:
  /// **'italic'**
  String get entryMarkdownItalicPlaceholder;

  /// No description provided for @entryMarkdownStrikeTooltip.
  ///
  /// In en, this message translates to:
  /// **'Strikethrough (~~text~~)'**
  String get entryMarkdownStrikeTooltip;

  /// No description provided for @entryMarkdownStrikePlaceholder.
  ///
  /// In en, this message translates to:
  /// **'strikethrough'**
  String get entryMarkdownStrikePlaceholder;

  /// No description provided for @entryMarkdownBulletTooltip.
  ///
  /// In en, this message translates to:
  /// **'Bullet List (- item)'**
  String get entryMarkdownBulletTooltip;

  /// No description provided for @entryMarkdownNumberedTooltip.
  ///
  /// In en, this message translates to:
  /// **'Numbered List (1. item)'**
  String get entryMarkdownNumberedTooltip;

  /// No description provided for @entryPreviousMonthTooltip.
  ///
  /// In en, this message translates to:
  /// **'Previous Month'**
  String get entryPreviousMonthTooltip;

  /// No description provided for @entryNextMonthTooltip.
  ///
  /// In en, this message translates to:
  /// **'Next Month'**
  String get entryNextMonthTooltip;

  /// No description provided for @entryMonthLoggedCount.
  ///
  /// In en, this message translates to:
  /// **'{logged}/{total} logged'**
  String entryMonthLoggedCount(int logged, int total);

  /// No description provided for @entryAddMoodCheckIn.
  ///
  /// In en, this message translates to:
  /// **'Add Mood Check-In'**
  String get entryAddMoodCheckIn;

  /// No description provided for @entryHowAreYouFeeling.
  ///
  /// In en, this message translates to:
  /// **'How are you feeling?'**
  String get entryHowAreYouFeeling;

  /// No description provided for @entryFullEditor.
  ///
  /// In en, this message translates to:
  /// **'Full Editor'**
  String get entryFullEditor;

  /// No description provided for @entryLogMoodSemantics.
  ///
  /// In en, this message translates to:
  /// **'Log mood {mood}, {value} out of 5'**
  String entryLogMoodSemantics(String mood, int value);

  /// No description provided for @entryQuickNoteHint.
  ///
  /// In en, this message translates to:
  /// **'Optional quick note (then tap a mood above)...'**
  String get entryQuickNoteHint;

  /// No description provided for @entryOnThisDayTitle.
  ///
  /// In en, this message translates to:
  /// **'On This Day'**
  String get entryOnThisDayTitle;

  /// No description provided for @entryMemoriesCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 memory from a previous year} other{{count} memories from previous years}}'**
  String entryMemoriesCount(int count);

  /// No description provided for @entryYearsAgo.
  ///
  /// In en, this message translates to:
  /// **'{years, plural, =1{1 year ago} other{{years} years ago}}'**
  String entryYearsAgo(int years);

  /// No description provided for @entrySelectingBackupFile.
  ///
  /// In en, this message translates to:
  /// **'Selecting backup file...'**
  String get entrySelectingBackupFile;

  /// No description provided for @entryImportError.
  ///
  /// In en, this message translates to:
  /// **'Import error: {error}'**
  String entryImportError(String error);

  /// No description provided for @entryLoadingStarterTemplates.
  ///
  /// In en, this message translates to:
  /// **'Loading starter templates...'**
  String get entryLoadingStarterTemplates;

  /// No description provided for @entryLoadedStarterTags.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Loaded 1 starter tag & category!} other{Loaded {count} starter tags & categories!}}'**
  String entryLoadedStarterTags(int count);

  /// No description provided for @entryErrorLoadingTemplates.
  ///
  /// In en, this message translates to:
  /// **'Error loading templates: {error}'**
  String entryErrorLoadingTemplates(String error);

  /// No description provided for @entryWelcomeTitle.
  ///
  /// In en, this message translates to:
  /// **'Welcome to Pawsitive'**
  String get entryWelcomeTitle;

  /// No description provided for @entryOnboardingSubtitle.
  ///
  /// In en, this message translates to:
  /// **'How would you like to set up your tracker?'**
  String get entryOnboardingSubtitle;

  /// No description provided for @entryProcessing.
  ///
  /// In en, this message translates to:
  /// **'Processing...'**
  String get entryProcessing;

  /// No description provided for @entryImportBackupTitle.
  ///
  /// In en, this message translates to:
  /// **'Import Backup File'**
  String get entryImportBackupTitle;

  /// No description provided for @entryImportBackupSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Restore a JSON backup from other apps or previous history.'**
  String get entryImportBackupSubtitle;

  /// No description provided for @entryLoadStarterTitle.
  ///
  /// In en, this message translates to:
  /// **'Load Starter Templates'**
  String get entryLoadStarterTitle;

  /// No description provided for @entryLoadStarterSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Start with minimal emotions, daily routines & self-care tags.'**
  String get entryLoadStarterSubtitle;

  /// No description provided for @entryStartBlankTitle.
  ///
  /// In en, this message translates to:
  /// **'Start Blank'**
  String get entryStartBlankTitle;

  /// No description provided for @entryStartBlankSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Clean slate. Create custom categories and tags on the fly.'**
  String get entryStartBlankSubtitle;

  /// No description provided for @entryFailedAddPhoto.
  ///
  /// In en, this message translates to:
  /// **'Failed to add photo: {error}'**
  String entryFailedAddPhoto(String error);

  /// No description provided for @entryAddMemoryPhoto.
  ///
  /// In en, this message translates to:
  /// **'Add Memory Photo'**
  String get entryAddMemoryPhoto;

  /// No description provided for @entryTakePhotoCamera.
  ///
  /// In en, this message translates to:
  /// **'Take Photo (Camera)'**
  String get entryTakePhotoCamera;

  /// No description provided for @entryChooseFromGallery.
  ///
  /// In en, this message translates to:
  /// **'Choose from Gallery'**
  String get entryChooseFromGallery;

  /// No description provided for @entryPhotosMemoriesTitle.
  ///
  /// In en, this message translates to:
  /// **'Photos & Memories'**
  String get entryPhotosMemoriesTitle;

  /// No description provided for @entryAddUpTo4Photos.
  ///
  /// In en, this message translates to:
  /// **'Add up to 4 photos to this day'**
  String get entryAddUpTo4Photos;

  /// No description provided for @entryDeletePhotoTooltip.
  ///
  /// In en, this message translates to:
  /// **'Delete Photo'**
  String get entryDeletePhotoTooltip;

  /// No description provided for @entryAddButton.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get entryAddButton;

  /// No description provided for @entryAddNewTagTooltip.
  ///
  /// In en, this message translates to:
  /// **'Add new tag'**
  String get entryAddNewTagTooltip;

  /// No description provided for @entryDoneButton.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get entryDoneButton;

  /// No description provided for @entrySearchTagsHint.
  ///
  /// In en, this message translates to:
  /// **'Search {count} tags...'**
  String entrySearchTagsHint(int count);

  /// No description provided for @entryNoTagsMatching.
  ///
  /// In en, this message translates to:
  /// **'No tags matching \"{query}\".\nTap + to create it!'**
  String entryNoTagsMatching(String query);

  /// No description provided for @entryNoTagsCreatedYet.
  ///
  /// In en, this message translates to:
  /// **'No tags created yet.\nTap + to add one!'**
  String get entryNoTagsCreatedYet;

  /// No description provided for @entryMicUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Microphone permission or recording unavailable on this device.'**
  String get entryMicUnavailable;

  /// No description provided for @entryAudioPlayError.
  ///
  /// In en, this message translates to:
  /// **'Unable to play audio memo (unlock E2EE vault or check connection).'**
  String get entryAudioPlayError;

  /// No description provided for @entryMemoTranscriptTitle.
  ///
  /// In en, this message translates to:
  /// **'Memo Transcript'**
  String get entryMemoTranscriptTitle;

  /// No description provided for @entryMemoTranscriptHint.
  ///
  /// In en, this message translates to:
  /// **'Add a short note or transcript...'**
  String get entryMemoTranscriptHint;

  /// No description provided for @entryVoiceMemosTitle.
  ///
  /// In en, this message translates to:
  /// **'Voice Memos'**
  String get entryVoiceMemosTitle;

  /// No description provided for @entryStopWithDuration.
  ///
  /// In en, this message translates to:
  /// **'Stop ({duration})'**
  String entryStopWithDuration(String duration);

  /// No description provided for @entryRecordButton.
  ///
  /// In en, this message translates to:
  /// **'Record'**
  String get entryRecordButton;

  /// No description provided for @entryRecordingMemo.
  ///
  /// In en, this message translates to:
  /// **'Recording audio memo...'**
  String get entryRecordingMemo;

  /// No description provided for @entryNoVoiceMemos.
  ///
  /// In en, this message translates to:
  /// **'No voice memos yet. Tap Record to capture a quick reflection.'**
  String get entryNoVoiceMemos;

  /// No description provided for @entryStopPlaybackTooltip.
  ///
  /// In en, this message translates to:
  /// **'Stop playback'**
  String get entryStopPlaybackTooltip;

  /// No description provided for @entryPlayMemoTooltip.
  ///
  /// In en, this message translates to:
  /// **'Play memo'**
  String get entryPlayMemoTooltip;

  /// No description provided for @entryAudioMemoWithDuration.
  ///
  /// In en, this message translates to:
  /// **'Audio memo · {duration}'**
  String entryAudioMemoWithDuration(String duration);

  /// No description provided for @entryEditTranscriptTooltip.
  ///
  /// In en, this message translates to:
  /// **'Edit transcript'**
  String get entryEditTranscriptTooltip;

  /// No description provided for @entryDeleteMemoTooltip.
  ///
  /// In en, this message translates to:
  /// **'Delete memo'**
  String get entryDeleteMemoTooltip;

  /// No description provided for @setAAppLockTitle.
  ///
  /// In en, this message translates to:
  /// **'Pawsitive is Locked'**
  String get setAAppLockTitle;

  /// No description provided for @setAAppLockSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Biometric security is enabled to keep your personal journal and memories safe.'**
  String get setAAppLockSubtitle;

  /// No description provided for @setAAppLockUnlockButton.
  ///
  /// In en, this message translates to:
  /// **'Unlock Now'**
  String get setAAppLockUnlockButton;

  /// No description provided for @setAPaletteCreateTitle.
  ///
  /// In en, this message translates to:
  /// **'Create Custom Palette'**
  String get setAPaletteCreateTitle;

  /// No description provided for @setAPaletteNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Palette Name'**
  String get setAPaletteNameLabel;

  /// No description provided for @setAPaletteNameHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Dreamy Twilight, Matcha Glow'**
  String get setAPaletteNameHint;

  /// No description provided for @setAPaletteSelectMood.
  ///
  /// In en, this message translates to:
  /// **'Select a mood to change its color:'**
  String get setAPaletteSelectMood;

  /// No description provided for @setAPaletteLivePreview.
  ///
  /// In en, this message translates to:
  /// **'Live Preview'**
  String get setAPaletteLivePreview;

  /// No description provided for @setAPalettePickColor.
  ///
  /// In en, this message translates to:
  /// **'Pick color for {mood} (#{index}):'**
  String setAPalettePickColor(String mood, int index);

  /// No description provided for @setAPaletteSaveButton.
  ///
  /// In en, this message translates to:
  /// **'Save Palette'**
  String get setAPaletteSaveButton;

  /// No description provided for @setAMoodVeryBad.
  ///
  /// In en, this message translates to:
  /// **'Very Bad'**
  String get setAMoodVeryBad;

  /// No description provided for @setAMoodBad.
  ///
  /// In en, this message translates to:
  /// **'Bad'**
  String get setAMoodBad;

  /// No description provided for @setAMoodNeutral.
  ///
  /// In en, this message translates to:
  /// **'Neutral'**
  String get setAMoodNeutral;

  /// No description provided for @setAMoodGood.
  ///
  /// In en, this message translates to:
  /// **'Good'**
  String get setAMoodGood;

  /// No description provided for @setAMoodVeryGood.
  ///
  /// In en, this message translates to:
  /// **'Very Good'**
  String get setAMoodVeryGood;

  /// No description provided for @setAMoodShortVeryBad.
  ///
  /// In en, this message translates to:
  /// **'Bad'**
  String get setAMoodShortVeryBad;

  /// No description provided for @setAMoodShortBad.
  ///
  /// In en, this message translates to:
  /// **'Bad'**
  String get setAMoodShortBad;

  /// No description provided for @setAMoodShortNeutral.
  ///
  /// In en, this message translates to:
  /// **'Neutral'**
  String get setAMoodShortNeutral;

  /// No description provided for @setAMoodShortGood.
  ///
  /// In en, this message translates to:
  /// **'Good'**
  String get setAMoodShortGood;

  /// No description provided for @setAMoodShortVeryGood.
  ///
  /// In en, this message translates to:
  /// **'Good'**
  String get setAMoodShortVeryGood;

  /// No description provided for @setAE2eeEnableTitle.
  ///
  /// In en, this message translates to:
  /// **'Enable E2EE Vault'**
  String get setAE2eeEnableTitle;

  /// No description provided for @setAE2eeEnableDesc.
  ///
  /// In en, this message translates to:
  /// **'Choose a strong passphrase (minimum 8 characters). Save this passphrase securely — the server cannot recover your journal without it or your recovery kit.'**
  String get setAE2eeEnableDesc;

  /// No description provided for @setAE2eePassphraseLabel.
  ///
  /// In en, this message translates to:
  /// **'Passphrase'**
  String get setAE2eePassphraseLabel;

  /// No description provided for @setAE2eeConfirmPassphraseLabel.
  ///
  /// In en, this message translates to:
  /// **'Confirm Passphrase'**
  String get setAE2eeConfirmPassphraseLabel;

  /// No description provided for @setAE2eePassphraseTooShort.
  ///
  /// In en, this message translates to:
  /// **'Passphrase must be at least 8 characters'**
  String get setAE2eePassphraseTooShort;

  /// No description provided for @setAE2eePassphraseMismatch.
  ///
  /// In en, this message translates to:
  /// **'Passphrases do not match'**
  String get setAE2eePassphraseMismatch;

  /// No description provided for @setAE2eeCreatedSynced.
  ///
  /// In en, this message translates to:
  /// **'E2EE Vault created and synced!'**
  String get setAE2eeCreatedSynced;

  /// No description provided for @setAE2eeEnableFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to enable vault: {error}'**
  String setAE2eeEnableFailed(String error);

  /// No description provided for @setAE2eeEnableButton.
  ///
  /// In en, this message translates to:
  /// **'Enable'**
  String get setAE2eeEnableButton;

  /// No description provided for @setAE2eeUnlockTitle.
  ///
  /// In en, this message translates to:
  /// **'Unlock E2EE Vault'**
  String get setAE2eeUnlockTitle;

  /// No description provided for @setAE2eeUnlockDesc.
  ///
  /// In en, this message translates to:
  /// **'Enter your vault passphrase to unlock your journal on this device:'**
  String get setAE2eeUnlockDesc;

  /// No description provided for @setAE2eeUnlockedSyncing.
  ///
  /// In en, this message translates to:
  /// **'Vault unlocked! Synchronizing...'**
  String get setAE2eeUnlockedSyncing;

  /// No description provided for @setAE2eeUnlockFailed.
  ///
  /// In en, this message translates to:
  /// **'Incorrect passphrase or unable to reach server'**
  String get setAE2eeUnlockFailed;

  /// No description provided for @setAE2eeUnlockButton.
  ///
  /// In en, this message translates to:
  /// **'Unlock'**
  String get setAE2eeUnlockButton;

  /// No description provided for @setAE2eeLinkTitle.
  ///
  /// In en, this message translates to:
  /// **'Link Vault with Recovery Kit'**
  String get setAE2eeLinkTitle;

  /// No description provided for @setAE2eeLinkDesc.
  ///
  /// In en, this message translates to:
  /// **'Paste your Recovery Kit JSON downloaded from the Web Dashboard or another device, and enter the vault passphrase:'**
  String get setAE2eeLinkDesc;

  /// No description provided for @setAE2eeRecoveryKitJsonLabel.
  ///
  /// In en, this message translates to:
  /// **'Recovery Kit JSON'**
  String get setAE2eeRecoveryKitJsonLabel;

  /// No description provided for @setAE2eeLinkedSyncing.
  ///
  /// In en, this message translates to:
  /// **'Vault linked and unlocked! Syncing...'**
  String get setAE2eeLinkedSyncing;

  /// No description provided for @setAE2eeLinkFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to unlock with provided kit/passphrase'**
  String get setAE2eeLinkFailed;

  /// No description provided for @setAE2eeLinkButton.
  ///
  /// In en, this message translates to:
  /// **'Link & Unlock'**
  String get setAE2eeLinkButton;

  /// No description provided for @setAE2eeRecoveryKitTitle.
  ///
  /// In en, this message translates to:
  /// **'Recovery Kit'**
  String get setAE2eeRecoveryKitTitle;

  /// No description provided for @setAE2eeRecoveryKitDesc.
  ///
  /// In en, this message translates to:
  /// **'Save this JSON snippet in a password manager or secure notes:'**
  String get setAE2eeRecoveryKitDesc;

  /// No description provided for @setAE2eeCopyJson.
  ///
  /// In en, this message translates to:
  /// **'Copy JSON'**
  String get setAE2eeCopyJson;

  /// No description provided for @setAE2eeRecoveryKitCopied.
  ///
  /// In en, this message translates to:
  /// **'Recovery kit copied to clipboard'**
  String get setAE2eeRecoveryKitCopied;

  /// No description provided for @setAE2eeRecoveryKitLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Unable to load recovery kit from server'**
  String get setAE2eeRecoveryKitLoadFailed;

  /// No description provided for @setAE2eeScreenTitle.
  ///
  /// In en, this message translates to:
  /// **'End-to-End Encryption'**
  String get setAE2eeScreenTitle;

  /// No description provided for @setAE2eeStatusUnlockedTitle.
  ///
  /// In en, this message translates to:
  /// **'Vault Unlocked & Active'**
  String get setAE2eeStatusUnlockedTitle;

  /// No description provided for @setAE2eeStatusLockedTitle.
  ///
  /// In en, this message translates to:
  /// **'Vault Locked'**
  String get setAE2eeStatusLockedTitle;

  /// No description provided for @setAE2eeStatusInactiveTitle.
  ///
  /// In en, this message translates to:
  /// **'Vault Inactive'**
  String get setAE2eeStatusInactiveTitle;

  /// No description provided for @setAE2eeStatusUnlockedDesc.
  ///
  /// In en, this message translates to:
  /// **'Zero-knowledge encryption (AES-256-GCM). Your journal notes, moods, photos, tags, categories, and reminders are encrypted on-device before syncing.'**
  String get setAE2eeStatusUnlockedDesc;

  /// No description provided for @setAE2eeStatusLockedDesc.
  ///
  /// In en, this message translates to:
  /// **'An E2EE vault exists on the server for your account, but is locked on this phone. Unlock with your passphrase to resume cloud sync.'**
  String get setAE2eeStatusLockedDesc;

  /// No description provided for @setAE2eeStatusInactiveDesc.
  ///
  /// In en, this message translates to:
  /// **'End-to-End Encryption is not enabled yet. Enable it to wrap all synced journal data with a passphrase only you know.'**
  String get setAE2eeStatusInactiveDesc;

  /// No description provided for @setAE2eeBadgeActive.
  ///
  /// In en, this message translates to:
  /// **'AES-256-GCM Active'**
  String get setAE2eeBadgeActive;

  /// No description provided for @setAE2eeBadgeLocked.
  ///
  /// In en, this message translates to:
  /// **'Requires Passphrase / Kit'**
  String get setAE2eeBadgeLocked;

  /// No description provided for @setAE2eeBadgePlaintext.
  ///
  /// In en, this message translates to:
  /// **'Plaintext Sync'**
  String get setAE2eeBadgePlaintext;

  /// No description provided for @setAE2eeLinkExistingButton.
  ///
  /// In en, this message translates to:
  /// **'Link Existing Vault'**
  String get setAE2eeLinkExistingButton;

  /// No description provided for @setAE2eeUnlockVaultButton.
  ///
  /// In en, this message translates to:
  /// **'Unlock Vault'**
  String get setAE2eeUnlockVaultButton;

  /// No description provided for @setAE2eeUnlockWithKitButton.
  ///
  /// In en, this message translates to:
  /// **'Unlock with Recovery Kit'**
  String get setAE2eeUnlockWithKitButton;

  /// No description provided for @setAE2eeExportKitButton.
  ///
  /// In en, this message translates to:
  /// **'Export / View Recovery Kit'**
  String get setAE2eeExportKitButton;

  /// No description provided for @setAE2eeLockDeviceButton.
  ///
  /// In en, this message translates to:
  /// **'Lock Vault on this Device'**
  String get setAE2eeLockDeviceButton;

  /// No description provided for @setAE2eeLockedSnackbar.
  ///
  /// In en, this message translates to:
  /// **'Vault locked on this device.'**
  String get setAE2eeLockedSnackbar;

  /// No description provided for @setASyncStatusReady.
  ///
  /// In en, this message translates to:
  /// **'Ready'**
  String get setASyncStatusReady;

  /// No description provided for @setASyncStatusFull.
  ///
  /// In en, this message translates to:
  /// **'Running full sync...'**
  String get setASyncStatusFull;

  /// No description provided for @setASyncStatusDelta.
  ///
  /// In en, this message translates to:
  /// **'Syncing delta...'**
  String get setASyncStatusDelta;

  /// No description provided for @setASyncStatusComplete.
  ///
  /// In en, this message translates to:
  /// **'Sync complete'**
  String get setASyncStatusComplete;

  /// No description provided for @setASyncStatusFailed.
  ///
  /// In en, this message translates to:
  /// **'Sync failed'**
  String get setASyncStatusFailed;

  /// No description provided for @setASyncStatusError.
  ///
  /// In en, this message translates to:
  /// **'Sync error — check connection and settings'**
  String get setASyncStatusError;

  /// No description provided for @setASyncInvalidUrl.
  ///
  /// In en, this message translates to:
  /// **'Server URL must start with https:// (or http:// for local LAN).'**
  String get setASyncInvalidUrl;

  /// No description provided for @setASyncHttpsEnforced.
  ///
  /// In en, this message translates to:
  /// **'HTTPS is enforced by default. Enable \"Allow insecure HTTP (LAN)\" below to connect over cleartext http://.'**
  String get setASyncHttpsEnforced;

  /// No description provided for @setASyncCredentialsSaved.
  ///
  /// In en, this message translates to:
  /// **'Cloud Sync credentials saved'**
  String get setASyncCredentialsSaved;

  /// No description provided for @setASyncEnterUrlFirst.
  ///
  /// In en, this message translates to:
  /// **'Please enter your Server URL first.'**
  String get setASyncEnterUrlFirst;

  /// No description provided for @setASyncEnterTokenFirst.
  ///
  /// In en, this message translates to:
  /// **'Please enter your Auth Token / API Key.'**
  String get setASyncEnterTokenFirst;

  /// No description provided for @setASyncFullComplete.
  ///
  /// In en, this message translates to:
  /// **'Full sync complete! All entries and settings synchronized.'**
  String get setASyncFullComplete;

  /// No description provided for @setASyncDeltaComplete.
  ///
  /// In en, this message translates to:
  /// **'Sync successful! Entries updated.'**
  String get setASyncDeltaComplete;

  /// No description provided for @setASyncEnterUrlBeforeOAuth.
  ///
  /// In en, this message translates to:
  /// **'Enter your Server URL before starting OAuth sign-in.'**
  String get setASyncEnterUrlBeforeOAuth;

  /// No description provided for @setASyncOAuthTitle.
  ///
  /// In en, this message translates to:
  /// **'OAuth2 PKCE Sign-In'**
  String get setASyncOAuthTitle;

  /// No description provided for @setASyncIdentityProvider.
  ///
  /// In en, this message translates to:
  /// **'Identity Provider'**
  String get setASyncIdentityProvider;

  /// No description provided for @setASyncLaunchBrowser.
  ///
  /// In en, this message translates to:
  /// **'Launch Browser Sign-In'**
  String get setASyncLaunchBrowser;

  /// No description provided for @setASyncOAuthPasteDesc.
  ///
  /// In en, this message translates to:
  /// **'Complete sign-in in your browser, then paste the callback URL or authorization code below:'**
  String get setASyncOAuthPasteDesc;

  /// No description provided for @setASyncCallbackLabel.
  ///
  /// In en, this message translates to:
  /// **'Callback URL or Code'**
  String get setASyncCallbackLabel;

  /// No description provided for @setASyncOAuthSuccess.
  ///
  /// In en, this message translates to:
  /// **'Signed in via OAuth2 PKCE!'**
  String get setASyncOAuthSuccess;

  /// No description provided for @setASyncOAuthFailed.
  ///
  /// In en, this message translates to:
  /// **'Code exchange failed. Check code and try again.'**
  String get setASyncOAuthFailed;

  /// No description provided for @setASyncCompleteSignIn.
  ///
  /// In en, this message translates to:
  /// **'Complete Sign-In'**
  String get setASyncCompleteSignIn;

  /// No description provided for @setASyncQuickLoginTitle.
  ///
  /// In en, this message translates to:
  /// **'QR / Quick-Login Payload'**
  String get setASyncQuickLoginTitle;

  /// No description provided for @setASyncQuickLoginDesc.
  ///
  /// In en, this message translates to:
  /// **'Scan a Pawsitive Quick-Login QR code or paste its pawsitive://login URI or JSON payload below:'**
  String get setASyncQuickLoginDesc;

  /// No description provided for @setASyncQuickLoginLabel.
  ///
  /// In en, this message translates to:
  /// **'Quick-Login URI or JSON'**
  String get setASyncQuickLoginLabel;

  /// No description provided for @setASyncQuickLoginInvalid.
  ///
  /// In en, this message translates to:
  /// **'Unrecognized QR / quick-login payload.'**
  String get setASyncQuickLoginInvalid;

  /// No description provided for @setASyncQuickLoginInsecure.
  ///
  /// In en, this message translates to:
  /// **'Payload uses cleartext http://. Enable \"Allow insecure HTTP (LAN)\" first.'**
  String get setASyncQuickLoginInsecure;

  /// No description provided for @setASyncApply.
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get setASyncApply;

  /// No description provided for @setASyncNeverSynced.
  ///
  /// In en, this message translates to:
  /// **'Never synced'**
  String get setASyncNeverSynced;

  /// No description provided for @setASyncConnectedServer.
  ///
  /// In en, this message translates to:
  /// **'Connected · Server v{version}'**
  String setASyncConnectedServer(String version);

  /// No description provided for @setASyncLocalOffline.
  ///
  /// In en, this message translates to:
  /// **'Local / Offline'**
  String get setASyncLocalOffline;

  /// No description provided for @setASyncLastSync.
  ///
  /// In en, this message translates to:
  /// **'Last sync: {time}'**
  String setASyncLastSync(String time);

  /// No description provided for @setASyncTestHealthTooltip.
  ///
  /// In en, this message translates to:
  /// **'Test server health'**
  String get setASyncTestHealthTooltip;

  /// No description provided for @setASyncCleartextWarning.
  ///
  /// In en, this message translates to:
  /// **'Cleartext HTTP / WS detected. Tokens and metadata are only protected by TLS when using https://. Only use http:// on a trusted private LAN.'**
  String get setASyncCleartextWarning;

  /// No description provided for @setASyncInsecureOptInInfo.
  ///
  /// In en, this message translates to:
  /// **'Insecure HTTP / WS opt-in is enabled for private LAN servers. Prefer https:// whenever available.'**
  String get setASyncInsecureOptInInfo;

  /// No description provided for @setASyncServerConfig.
  ///
  /// In en, this message translates to:
  /// **'Server Configuration'**
  String get setASyncServerConfig;

  /// No description provided for @setASyncServerUrlLabel.
  ///
  /// In en, this message translates to:
  /// **'Server URL'**
  String get setASyncServerUrlLabel;

  /// No description provided for @setASyncPatLabel.
  ///
  /// In en, this message translates to:
  /// **'Personal Access Token (paw_pat_...)'**
  String get setASyncPatLabel;

  /// No description provided for @setASyncAllowInsecureTitle.
  ///
  /// In en, this message translates to:
  /// **'Allow insecure HTTP / WS (LAN only)'**
  String get setASyncAllowInsecureTitle;

  /// No description provided for @setASyncAllowInsecureSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Required only for self-hosted local network servers without TLS'**
  String get setASyncAllowInsecureSubtitle;

  /// No description provided for @setASyncNowButton.
  ///
  /// In en, this message translates to:
  /// **'Sync Now'**
  String get setASyncNowButton;

  /// No description provided for @setASyncForceFullButton.
  ///
  /// In en, this message translates to:
  /// **'Force Full Re-Sync'**
  String get setASyncForceFullButton;

  /// No description provided for @setASyncQrQuickLoginButton.
  ///
  /// In en, this message translates to:
  /// **'QR Quick-Login'**
  String get setASyncQrQuickLoginButton;

  /// No description provided for @setASyncPatsSessionsTitle.
  ///
  /// In en, this message translates to:
  /// **'PATs & Active Sessions'**
  String get setASyncPatsSessionsTitle;

  /// No description provided for @setASyncPatsSessionsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Create/revoke scoped API tokens and sign out other sessions'**
  String get setASyncPatsSessionsSubtitle;

  /// No description provided for @setASecNever.
  ///
  /// In en, this message translates to:
  /// **'Never'**
  String get setASecNever;

  /// No description provided for @setASecNewPatTitle.
  ///
  /// In en, this message translates to:
  /// **'New Personal Access Token'**
  String get setASecNewPatTitle;

  /// No description provided for @setASecTokenLabel.
  ///
  /// In en, this message translates to:
  /// **'Token Label'**
  String get setASecTokenLabel;

  /// No description provided for @setASecTokenHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Pixel 9 Sync or Backup Script'**
  String get setASecTokenHint;

  /// No description provided for @setASecPermissionsScopes.
  ///
  /// In en, this message translates to:
  /// **'Permissions (Scopes)'**
  String get setASecPermissionsScopes;

  /// No description provided for @setAScopeDiarySyncLabel.
  ///
  /// In en, this message translates to:
  /// **'Diary Sync'**
  String get setAScopeDiarySyncLabel;

  /// No description provided for @setAScopeDiarySyncDesc.
  ///
  /// In en, this message translates to:
  /// **'Full two-way sync for entries, photos, tags, settings & E2EE slots'**
  String get setAScopeDiarySyncDesc;

  /// No description provided for @setAScopeDiaryReadLabel.
  ///
  /// In en, this message translates to:
  /// **'Diary Read-Only'**
  String get setAScopeDiaryReadLabel;

  /// No description provided for @setAScopeDiaryReadDesc.
  ///
  /// In en, this message translates to:
  /// **'Read-only access to entries, tags, photos & E2EE slots'**
  String get setAScopeDiaryReadDesc;

  /// No description provided for @setAScopeTelemetryWriteLabel.
  ///
  /// In en, this message translates to:
  /// **'Telemetry Write'**
  String get setAScopeTelemetryWriteLabel;

  /// No description provided for @setAScopeTelemetryWriteDesc.
  ///
  /// In en, this message translates to:
  /// **'Ingest live wearable heart rate & sensor telemetry'**
  String get setAScopeTelemetryWriteDesc;

  /// No description provided for @setAScopeTelemetryReadLabel.
  ///
  /// In en, this message translates to:
  /// **'Telemetry Read'**
  String get setAScopeTelemetryReadLabel;

  /// No description provided for @setAScopeTelemetryReadDesc.
  ///
  /// In en, this message translates to:
  /// **'Read live & historical heart rate data'**
  String get setAScopeTelemetryReadDesc;

  /// No description provided for @setAScopeBackupExportLabel.
  ///
  /// In en, this message translates to:
  /// **'Backup Export'**
  String get setAScopeBackupExportLabel;

  /// No description provided for @setAScopeBackupExportDesc.
  ///
  /// In en, this message translates to:
  /// **'Export encrypted account backup snapshots'**
  String get setAScopeBackupExportDesc;

  /// No description provided for @setAScopeFullAccessLabel.
  ///
  /// In en, this message translates to:
  /// **'Full Access (*)'**
  String get setAScopeFullAccessLabel;

  /// No description provided for @setAScopeFullAccessDesc.
  ///
  /// In en, this message translates to:
  /// **'Full administrative account access including token management'**
  String get setAScopeFullAccessDesc;

  /// No description provided for @setASecExpiration.
  ///
  /// In en, this message translates to:
  /// **'Expiration'**
  String get setASecExpiration;

  /// No description provided for @setASecExpiry30Days.
  ///
  /// In en, this message translates to:
  /// **'30 days'**
  String get setASecExpiry30Days;

  /// No description provided for @setASecExpiry90Days.
  ///
  /// In en, this message translates to:
  /// **'90 days'**
  String get setASecExpiry90Days;

  /// No description provided for @setASecExpiry1Year.
  ///
  /// In en, this message translates to:
  /// **'1 year'**
  String get setASecExpiry1Year;

  /// No description provided for @setASecExpiryNever.
  ///
  /// In en, this message translates to:
  /// **'Never expires'**
  String get setASecExpiryNever;

  /// No description provided for @setASecEnterLabelAndScope.
  ///
  /// In en, this message translates to:
  /// **'Enter a label and choose at least one scope.'**
  String get setASecEnterLabelAndScope;

  /// No description provided for @setASecTokenCreateFailed.
  ///
  /// In en, this message translates to:
  /// **'Token creation failed: {error}'**
  String setASecTokenCreateFailed(String error);

  /// No description provided for @setASecCreate.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get setASecCreate;

  /// No description provided for @setASecTokenCreatedTitle.
  ///
  /// In en, this message translates to:
  /// **'Token Created'**
  String get setASecTokenCreatedTitle;

  /// No description provided for @setASecTokenCreatedDesc.
  ///
  /// In en, this message translates to:
  /// **'Copy this token now — for your security it will never be shown again:'**
  String get setASecTokenCreatedDesc;

  /// No description provided for @setASecCopyToken.
  ///
  /// In en, this message translates to:
  /// **'Copy Token'**
  String get setASecCopyToken;

  /// No description provided for @setASecTokenCopied.
  ///
  /// In en, this message translates to:
  /// **'Token copied to clipboard'**
  String get setASecTokenCopied;

  /// No description provided for @setASecDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get setASecDone;

  /// No description provided for @setASecRevokeTokenTitle.
  ///
  /// In en, this message translates to:
  /// **'Revoke \"{name}\"?'**
  String setASecRevokeTokenTitle(String name);

  /// No description provided for @setASecRevokeTokenDesc.
  ///
  /// In en, this message translates to:
  /// **'Any device or script using this Personal Access Token will immediately lose access.'**
  String get setASecRevokeTokenDesc;

  /// No description provided for @setASecRevoke.
  ///
  /// In en, this message translates to:
  /// **'Revoke'**
  String get setASecRevoke;

  /// No description provided for @setASecTokenRevoked.
  ///
  /// In en, this message translates to:
  /// **'Revoked token \"{name}\"'**
  String setASecTokenRevoked(String name);

  /// No description provided for @setASecRevokeAllTitle.
  ///
  /// In en, this message translates to:
  /// **'Revoke All Active Sessions?'**
  String get setASecRevokeAllTitle;

  /// No description provided for @setASecRevokeAllDesc.
  ///
  /// In en, this message translates to:
  /// **'This signs out all browser and mobile OAuth sessions immediately. Scoped Personal Access Tokens remain active until individually revoked.'**
  String get setASecRevokeAllDesc;

  /// No description provided for @setASecRevokeAll.
  ///
  /// In en, this message translates to:
  /// **'Revoke All'**
  String get setASecRevokeAll;

  /// No description provided for @setASecRevokedSessionsCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Revoked 1 active session.} other{Revoked {count} active sessions.}}'**
  String setASecRevokedSessionsCount(int count);

  /// No description provided for @setASecRevokeSessionsFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to revoke sessions: {error}'**
  String setASecRevokeSessionsFailed(String error);

  /// No description provided for @setASecScreenTitle.
  ///
  /// In en, this message translates to:
  /// **'Tokens & Sessions'**
  String get setASecScreenTitle;

  /// No description provided for @setASecRefreshTooltip.
  ///
  /// In en, this message translates to:
  /// **'Refresh tokens and sessions'**
  String get setASecRefreshTooltip;

  /// No description provided for @setASecPatsTitle.
  ///
  /// In en, this message translates to:
  /// **'Personal Access Tokens'**
  String get setASecPatsTitle;

  /// No description provided for @setASecNewTokenButton.
  ///
  /// In en, this message translates to:
  /// **'New Token'**
  String get setASecNewTokenButton;

  /// No description provided for @setASecNoTokens.
  ///
  /// In en, this message translates to:
  /// **'No Personal Access Tokens created yet.'**
  String get setASecNoTokens;

  /// No description provided for @setASecTokenSubtitle.
  ///
  /// In en, this message translates to:
  /// **'{prefix}… · {scopes}\nLast used: {lastUsed}'**
  String setASecTokenSubtitle(String prefix, String scopes, String lastUsed);

  /// No description provided for @setASecRevokedChip.
  ///
  /// In en, this message translates to:
  /// **'Revoked'**
  String get setASecRevokedChip;

  /// No description provided for @setASecRevokeTokenTooltip.
  ///
  /// In en, this message translates to:
  /// **'Revoke token'**
  String get setASecRevokeTokenTooltip;

  /// No description provided for @setASecActiveSessionsTitle.
  ///
  /// In en, this message translates to:
  /// **'Active Sessions'**
  String get setASecActiveSessionsTitle;

  /// No description provided for @setASecNoSessions.
  ///
  /// In en, this message translates to:
  /// **'No active refresh sessions reported.'**
  String get setASecNoSessions;

  /// No description provided for @setASecSessionSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Created: {created}\nExpires: {expires}'**
  String setASecSessionSubtitle(String created, String expires);

  /// No description provided for @setABackupExportedTitle.
  ///
  /// In en, this message translates to:
  /// **'Backup Exported'**
  String get setABackupExportedTitle;

  /// No description provided for @setABackupSavedSize.
  ///
  /// In en, this message translates to:
  /// **'Your Pawsitive backup file has been saved ({sizeKb} KB):'**
  String setABackupSavedSize(String sizeKb);

  /// No description provided for @setABackupShareHint.
  ///
  /// In en, this message translates to:
  /// **'You can share this backup or save a copy to your device storage.'**
  String get setABackupShareHint;

  /// No description provided for @setABackupShare.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get setABackupShare;

  /// No description provided for @setABackupShareUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Share sheet unavailable; copy file path instead'**
  String get setABackupShareUnavailable;

  /// No description provided for @setABackupCopyPath.
  ///
  /// In en, this message translates to:
  /// **'Copy Path'**
  String get setABackupCopyPath;

  /// No description provided for @setABackupPathCopied.
  ///
  /// In en, this message translates to:
  /// **'File path copied to clipboard'**
  String get setABackupPathCopied;

  /// No description provided for @setABackupOk.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get setABackupOk;

  /// No description provided for @setABackupSavedV2.
  ///
  /// In en, this message translates to:
  /// **'Full V2 backup saved to chosen location!'**
  String get setABackupSavedV2;

  /// No description provided for @setABackupSavedV1.
  ///
  /// In en, this message translates to:
  /// **'Legacy V1 JSON backup saved!'**
  String get setABackupSavedV1;

  /// No description provided for @setABackupExportError.
  ///
  /// In en, this message translates to:
  /// **'Export error: {error}'**
  String setABackupExportError(String error);

  /// No description provided for @setABackupTitle.
  ///
  /// In en, this message translates to:
  /// **'Backup & Restore'**
  String get setABackupTitle;

  /// No description provided for @setABackupPortableTitle.
  ///
  /// In en, this message translates to:
  /// **'Portable JSON Backups'**
  String get setABackupPortableTitle;

  /// No description provided for @setABackupPortableDesc.
  ///
  /// In en, this message translates to:
  /// **'Import or export your complete journal, moods, tags, habits, and categories as standard JSON files.'**
  String get setABackupPortableDesc;

  /// No description provided for @setABackupImportButton.
  ///
  /// In en, this message translates to:
  /// **'Pick & Import Backup File'**
  String get setABackupImportButton;

  /// No description provided for @setABackupImportError.
  ///
  /// In en, this message translates to:
  /// **'Import error: {error}'**
  String setABackupImportError(String error);

  /// No description provided for @setABackupExportV2Button.
  ///
  /// In en, this message translates to:
  /// **'Export Full Backup (V2)'**
  String get setABackupExportV2Button;

  /// No description provided for @setABackupExportV1Button.
  ///
  /// In en, this message translates to:
  /// **'Export Standard JSON (Legacy V1)'**
  String get setABackupExportV1Button;

  /// No description provided for @setABackupSetupWizardTitle.
  ///
  /// In en, this message translates to:
  /// **'Initial Setup Wizard'**
  String get setABackupSetupWizardTitle;

  /// No description provided for @setABackupSetupWizardSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Re-import starter categories and mood templates'**
  String get setABackupSetupWizardSubtitle;

  /// No description provided for @setAAppearanceDeletePaletteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete \"{name}\"?'**
  String setAAppearanceDeletePaletteTitle(String name);

  /// No description provided for @setAAppearanceDeletePaletteDesc.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to delete this custom palette?'**
  String get setAAppearanceDeletePaletteDesc;

  /// No description provided for @setAAppearanceThemeMode.
  ///
  /// In en, this message translates to:
  /// **'Theme Mode'**
  String get setAAppearanceThemeMode;

  /// No description provided for @setAAppearanceThemeSystem.
  ///
  /// In en, this message translates to:
  /// **'System default'**
  String get setAAppearanceThemeSystem;

  /// No description provided for @setAAppearanceThemeSystemDesc.
  ///
  /// In en, this message translates to:
  /// **'Follow device settings'**
  String get setAAppearanceThemeSystemDesc;

  /// No description provided for @setAAppearanceThemeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get setAAppearanceThemeLight;

  /// No description provided for @setAAppearanceThemeLightDesc.
  ///
  /// In en, this message translates to:
  /// **'Clean bright layout'**
  String get setAAppearanceThemeLightDesc;

  /// No description provided for @setAAppearanceThemeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get setAAppearanceThemeDark;

  /// No description provided for @setAAppearanceThemeDarkDesc.
  ///
  /// In en, this message translates to:
  /// **'Material dark theme'**
  String get setAAppearanceThemeDarkDesc;

  /// No description provided for @setAAppearanceThemeAmoled.
  ///
  /// In en, this message translates to:
  /// **'AMOLED'**
  String get setAAppearanceThemeAmoled;

  /// No description provided for @setAAppearanceThemeAmoledDesc.
  ///
  /// In en, this message translates to:
  /// **'Pure black (#000000) for OLED battery saving'**
  String get setAAppearanceThemeAmoledDesc;

  /// No description provided for @setAAppearancePalettesTitle.
  ///
  /// In en, this message translates to:
  /// **'Mood Color Palettes'**
  String get setAAppearancePalettesTitle;

  /// No description provided for @setAAppearanceNewPalette.
  ///
  /// In en, this message translates to:
  /// **'New Palette'**
  String get setAAppearanceNewPalette;

  /// No description provided for @setAAppearanceCustomPalettes.
  ///
  /// In en, this message translates to:
  /// **'Your Custom Palettes'**
  String get setAAppearanceCustomPalettes;

  /// No description provided for @setAAppearanceBuiltinPalettes.
  ///
  /// In en, this message translates to:
  /// **'Built-in Palettes'**
  String get setAAppearanceBuiltinPalettes;

  /// No description provided for @setAAppearanceDeletePaletteTooltip.
  ///
  /// In en, this message translates to:
  /// **'Delete custom palette'**
  String get setAAppearanceDeletePaletteTooltip;

  /// No description provided for @setBBiometricsUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Biometrics unavailable on this device.'**
  String get setBBiometricsUnavailable;

  /// No description provided for @setBAuthReasonEnable.
  ///
  /// In en, this message translates to:
  /// **'Authenticate to enable Pawsitive app lock'**
  String get setBAuthReasonEnable;

  /// No description provided for @setBAuthFailedNotEnabled.
  ///
  /// In en, this message translates to:
  /// **'Authentication failed. App lock was not enabled.'**
  String get setBAuthFailedNotEnabled;

  /// No description provided for @setBAuthReasonDisable.
  ///
  /// In en, this message translates to:
  /// **'Authenticate to disable Pawsitive app lock'**
  String get setBAuthReasonDisable;

  /// No description provided for @setBAuthFailedRemainsEnabled.
  ///
  /// In en, this message translates to:
  /// **'Authentication failed. App lock remains enabled.'**
  String get setBAuthFailedRemainsEnabled;

  /// No description provided for @setBLockEnabled.
  ///
  /// In en, this message translates to:
  /// **'Biometric App Lock enabled'**
  String get setBLockEnabled;

  /// No description provided for @setBLockDisabled.
  ///
  /// In en, this message translates to:
  /// **'Biometric App Lock disabled'**
  String get setBLockDisabled;

  /// No description provided for @setBPrivacyEnabledIos.
  ///
  /// In en, this message translates to:
  /// **'App Switcher privacy screen enabled'**
  String get setBPrivacyEnabledIos;

  /// No description provided for @setBScreenshotsBlocked.
  ///
  /// In en, this message translates to:
  /// **'Screenshots & Recents preview blocked'**
  String get setBScreenshotsBlocked;

  /// No description provided for @setBPrivacyDisabledIos.
  ///
  /// In en, this message translates to:
  /// **'App Switcher privacy screen disabled'**
  String get setBPrivacyDisabledIos;

  /// No description provided for @setBScreenshotsAllowed.
  ///
  /// In en, this message translates to:
  /// **'Screenshots & Recents preview allowed'**
  String get setBScreenshotsAllowed;

  /// No description provided for @setBHealthInstallUpdate.
  ///
  /// In en, this message translates to:
  /// **'Please install or update Health Connect from the Play Store'**
  String get setBHealthInstallUpdate;

  /// No description provided for @setBHealthNotAvailable.
  ///
  /// In en, this message translates to:
  /// **'{platform} is not available on this device'**
  String setBHealthNotAvailable(String platform);

  /// No description provided for @setBHealthPermissionsDenied.
  ///
  /// In en, this message translates to:
  /// **'{platform} permissions were not granted'**
  String setBHealthPermissionsDenied(String platform);

  /// No description provided for @setBHealthAutoImportDisabled.
  ///
  /// In en, this message translates to:
  /// **'{platform} auto-import disabled'**
  String setBHealthAutoImportDisabled(String platform);

  /// No description provided for @setBHealthImported.
  ///
  /// In en, this message translates to:
  /// **'Imported {daysWithData}d from {platform} ({entriesUpdated} updated)'**
  String setBHealthImported(
      int daysWithData, String platform, int entriesUpdated);

  /// No description provided for @setBHealthNoRecords.
  ///
  /// In en, this message translates to:
  /// **'No {platform} records found in last {days} days'**
  String setBHealthNoRecords(String platform, int days);

  /// No description provided for @setBHealthReadFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to read {platform} data'**
  String setBHealthReadFailed(String platform);

  /// No description provided for @setBImportHistoryTitle.
  ///
  /// In en, this message translates to:
  /// **'Import health history'**
  String get setBImportHistoryTitle;

  /// No description provided for @setBLast7Days.
  ///
  /// In en, this message translates to:
  /// **'Last 7 days'**
  String get setBLast7Days;

  /// No description provided for @setBLast30Days.
  ///
  /// In en, this message translates to:
  /// **'Last 30 days'**
  String get setBLast30Days;

  /// No description provided for @setBLast30DaysHint.
  ///
  /// In en, this message translates to:
  /// **'Recommended for first sync'**
  String get setBLast30DaysHint;

  /// No description provided for @setBLast90Days.
  ///
  /// In en, this message translates to:
  /// **'Last 90 days'**
  String get setBLast90Days;

  /// No description provided for @setBLast90DaysHint.
  ///
  /// In en, this message translates to:
  /// **'Backfill 3 months of sleep, steps & HR'**
  String get setBLast90DaysHint;

  /// No description provided for @setBHealthUpdateRequired.
  ///
  /// In en, this message translates to:
  /// **'Health Connect app update required'**
  String get setBHealthUpdateRequired;

  /// No description provided for @setBHealthDescIos.
  ///
  /// In en, this message translates to:
  /// **'Apple Health syncs steps, sleep & heart rate on iPhone'**
  String get setBHealthDescIos;

  /// No description provided for @setBHealthDescAndroid.
  ///
  /// In en, this message translates to:
  /// **'Health Connect is not installed on this Android device'**
  String get setBHealthDescAndroid;

  /// No description provided for @setBHealthOptIn.
  ///
  /// In en, this message translates to:
  /// **'Opt in to import sleep, steps & resting heart rate'**
  String get setBHealthOptIn;

  /// No description provided for @setBHealthReady.
  ///
  /// In en, this message translates to:
  /// **'Enabled · Tap Sync now to import'**
  String get setBHealthReady;

  /// No description provided for @setBHealthLastImport.
  ///
  /// In en, this message translates to:
  /// **'Last import {dateTime}'**
  String setBHealthLastImport(String dateTime);

  /// No description provided for @setBThemeSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get setBThemeSystem;

  /// No description provided for @setBThemeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get setBThemeLight;

  /// No description provided for @setBThemeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get setBThemeDark;

  /// No description provided for @setBThemeAmoled.
  ///
  /// In en, this message translates to:
  /// **'AMOLED'**
  String get setBThemeAmoled;

  /// No description provided for @setBNotConfigured.
  ///
  /// In en, this message translates to:
  /// **'Not configured'**
  String get setBNotConfigured;

  /// No description provided for @setBConfiguredNeverSynced.
  ///
  /// In en, this message translates to:
  /// **'Configured · Never synced'**
  String get setBConfiguredNeverSynced;

  /// No description provided for @setBSyncedAt.
  ///
  /// In en, this message translates to:
  /// **'Synced {dateTime}'**
  String setBSyncedAt(String dateTime);

  /// No description provided for @setBPersonalization.
  ///
  /// In en, this message translates to:
  /// **'Personalization'**
  String get setBPersonalization;

  /// No description provided for @setBDailyReminders.
  ///
  /// In en, this message translates to:
  /// **'Daily Reminders'**
  String get setBDailyReminders;

  /// No description provided for @setBActiveReminders.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 active reminder} other{{count} active reminders}}'**
  String setBActiveReminders(int count);

  /// No description provided for @setBOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get setBOff;

  /// No description provided for @setBSyncSecurity.
  ///
  /// In en, this message translates to:
  /// **'Sync & Security'**
  String get setBSyncSecurity;

  /// No description provided for @setBVaultUnlocked.
  ///
  /// In en, this message translates to:
  /// **'Unlocked'**
  String get setBVaultUnlocked;

  /// No description provided for @setBVaultLocked.
  ///
  /// In en, this message translates to:
  /// **'Locked · Tap to unlock'**
  String get setBVaultLocked;

  /// No description provided for @setBVaultOff.
  ///
  /// In en, this message translates to:
  /// **'Off · Tap to encrypt sync'**
  String get setBVaultOff;

  /// No description provided for @setBE2ee.
  ///
  /// In en, this message translates to:
  /// **'End-to-End Encryption'**
  String get setBE2ee;

  /// No description provided for @setBTokensSessions.
  ///
  /// In en, this message translates to:
  /// **'Tokens & Sessions'**
  String get setBTokensSessions;

  /// No description provided for @setBTokensSessionsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'API keys, OAuth2 apps, active devices'**
  String get setBTokensSessionsSubtitle;

  /// No description provided for @setBBiometricLock.
  ///
  /// In en, this message translates to:
  /// **'Biometric App Lock'**
  String get setBBiometricLock;

  /// No description provided for @setBBiometricLockSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Require fingerprint or Face ID on launch'**
  String get setBBiometricLockSubtitle;

  /// No description provided for @setBPrivacyScreen.
  ///
  /// In en, this message translates to:
  /// **'App Switcher Privacy Screen'**
  String get setBPrivacyScreen;

  /// No description provided for @setBBlockScreenshots.
  ///
  /// In en, this message translates to:
  /// **'Block Screenshots'**
  String get setBBlockScreenshots;

  /// No description provided for @setBPrivacyScreenSubtitleIos.
  ///
  /// In en, this message translates to:
  /// **'Hide journal content in iOS app switcher'**
  String get setBPrivacyScreenSubtitleIos;

  /// No description provided for @setBBlockScreenshotsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Hide sensitive entries in Recents & screenshots'**
  String get setBBlockScreenshotsSubtitle;

  /// No description provided for @setBData.
  ///
  /// In en, this message translates to:
  /// **'Data'**
  String get setBData;

  /// No description provided for @setBImportHealthData.
  ///
  /// In en, this message translates to:
  /// **'Import health data'**
  String get setBImportHealthData;

  /// No description provided for @setBImportHealthDataSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Tap to choose 7, 30, or 90 days'**
  String get setBImportHealthDataSubtitle;

  /// No description provided for @setBSyncNow.
  ///
  /// In en, this message translates to:
  /// **'Sync now'**
  String get setBSyncNow;

  /// No description provided for @setBBackupRestore.
  ///
  /// In en, this message translates to:
  /// **'Backup & Restore'**
  String get setBBackupRestore;

  /// No description provided for @setBBackupRestoreSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Export encrypted or plaintext JSON archives'**
  String get setBBackupRestoreSubtitle;

  /// No description provided for @setBCheckingServer.
  ///
  /// In en, this message translates to:
  /// **'Checking server...'**
  String get setBCheckingServer;

  /// No description provided for @setBOfflineMode.
  ///
  /// In en, this message translates to:
  /// **'Offline / Standalone Mode'**
  String get setBOfflineMode;

  /// No description provided for @setBServerMatched.
  ///
  /// In en, this message translates to:
  /// **'Server v{version} · Matched'**
  String setBServerMatched(String version);

  /// No description provided for @setBServerCompatible.
  ///
  /// In en, this message translates to:
  /// **'Server v{version} · Compatible'**
  String setBServerCompatible(String version);

  /// No description provided for @setBServerMismatched.
  ///
  /// In en, this message translates to:
  /// **'Server v{version} · Update App'**
  String setBServerMismatched(String version);

  /// No description provided for @setBAppVersion.
  ///
  /// In en, this message translates to:
  /// **'App v{version} ({build})'**
  String setBAppVersion(String version, String build);

  /// No description provided for @setBProtocol.
  ///
  /// In en, this message translates to:
  /// **'Protocol v{protocol}'**
  String setBProtocol(String protocol);

  /// No description provided for @setBDaysDaily.
  ///
  /// In en, this message translates to:
  /// **'Daily'**
  String get setBDaysDaily;

  /// No description provided for @setBDaysWeekdays.
  ///
  /// In en, this message translates to:
  /// **'Weekdays'**
  String get setBDaysWeekdays;

  /// No description provided for @setBDaysWeekends.
  ///
  /// In en, this message translates to:
  /// **'Weekends'**
  String get setBDaysWeekends;

  /// No description provided for @setBWeekdayMon.
  ///
  /// In en, this message translates to:
  /// **'Mon'**
  String get setBWeekdayMon;

  /// No description provided for @setBWeekdayTue.
  ///
  /// In en, this message translates to:
  /// **'Tue'**
  String get setBWeekdayTue;

  /// No description provided for @setBWeekdayWed.
  ///
  /// In en, this message translates to:
  /// **'Wed'**
  String get setBWeekdayWed;

  /// No description provided for @setBWeekdayThu.
  ///
  /// In en, this message translates to:
  /// **'Thu'**
  String get setBWeekdayThu;

  /// No description provided for @setBWeekdayFri.
  ///
  /// In en, this message translates to:
  /// **'Fri'**
  String get setBWeekdayFri;

  /// No description provided for @setBWeekdaySat.
  ///
  /// In en, this message translates to:
  /// **'Sat'**
  String get setBWeekdaySat;

  /// No description provided for @setBWeekdaySun.
  ///
  /// In en, this message translates to:
  /// **'Sun'**
  String get setBWeekdaySun;

  /// No description provided for @setBWeekdayInitialMon.
  ///
  /// In en, this message translates to:
  /// **'M'**
  String get setBWeekdayInitialMon;

  /// No description provided for @setBWeekdayInitialTue.
  ///
  /// In en, this message translates to:
  /// **'T'**
  String get setBWeekdayInitialTue;

  /// No description provided for @setBWeekdayInitialWed.
  ///
  /// In en, this message translates to:
  /// **'W'**
  String get setBWeekdayInitialWed;

  /// No description provided for @setBWeekdayInitialThu.
  ///
  /// In en, this message translates to:
  /// **'T'**
  String get setBWeekdayInitialThu;

  /// No description provided for @setBWeekdayInitialFri.
  ///
  /// In en, this message translates to:
  /// **'F'**
  String get setBWeekdayInitialFri;

  /// No description provided for @setBWeekdayInitialSat.
  ///
  /// In en, this message translates to:
  /// **'S'**
  String get setBWeekdayInitialSat;

  /// No description provided for @setBWeekdayInitialSun.
  ///
  /// In en, this message translates to:
  /// **'S'**
  String get setBWeekdayInitialSun;

  /// No description provided for @setBExactAlarmsEnabled.
  ///
  /// In en, this message translates to:
  /// **'Exact alarms enabled — reminders will arrive right on time.'**
  String get setBExactAlarmsEnabled;

  /// No description provided for @setBReminderSetFor.
  ///
  /// In en, this message translates to:
  /// **'Reminder set for {time}'**
  String setBReminderSetFor(String time);

  /// No description provided for @setBReminderDisabled.
  ///
  /// In en, this message translates to:
  /// **'Reminder disabled'**
  String get setBReminderDisabled;

  /// No description provided for @setBDeleteReminderTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete Reminder?'**
  String get setBDeleteReminderTitle;

  /// No description provided for @setBDeleteReminderConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete reminder for {time}?'**
  String setBDeleteReminderConfirm(String time);

  /// No description provided for @setBReminderDeleted.
  ///
  /// In en, this message translates to:
  /// **'Reminder deleted'**
  String get setBReminderDeleted;

  /// No description provided for @setBReminderCreatedFor.
  ///
  /// In en, this message translates to:
  /// **'Reminder created for {time}'**
  String setBReminderCreatedFor(String time);

  /// No description provided for @setBReminderUpdated.
  ///
  /// In en, this message translates to:
  /// **'Reminder updated'**
  String get setBReminderUpdated;

  /// No description provided for @setBSendTestNotification.
  ///
  /// In en, this message translates to:
  /// **'Send Test Notification'**
  String get setBSendTestNotification;

  /// No description provided for @setBTestNotificationSent.
  ///
  /// In en, this message translates to:
  /// **'Test notification sent! Check your notification shade.'**
  String get setBTestNotificationSent;

  /// No description provided for @setBAddReminder.
  ///
  /// In en, this message translates to:
  /// **'Add Reminder'**
  String get setBAddReminder;

  /// No description provided for @setBNoActiveReminders.
  ///
  /// In en, this message translates to:
  /// **'No active reminders'**
  String get setBNoActiveReminders;

  /// No description provided for @setBRemindersInfoBody.
  ///
  /// In en, this message translates to:
  /// **'Reminders help keep your daily tracking streak alive. Tapping a reminder opens that exact day in Edit Mode — even after midnight.'**
  String get setBRemindersInfoBody;

  /// No description provided for @setBPreventDelayedReminders.
  ///
  /// In en, this message translates to:
  /// **'Prevent delayed reminders'**
  String get setBPreventDelayedReminders;

  /// No description provided for @setBExactAlarmsDesc.
  ///
  /// In en, this message translates to:
  /// **'Allow exact alarms so Android delivers reminders on time instead of batching them in Doze mode.'**
  String get setBExactAlarmsDesc;

  /// No description provided for @setBEnable.
  ///
  /// In en, this message translates to:
  /// **'Enable'**
  String get setBEnable;

  /// No description provided for @setBStreakNudgeTitle.
  ///
  /// In en, this message translates to:
  /// **'Evening Streak-at-Risk Nudge'**
  String get setBStreakNudgeTitle;

  /// No description provided for @setBStreakNudgeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Gentle 9:30 PM reminder if your active streak has no check-in yet'**
  String get setBStreakNudgeSubtitle;

  /// No description provided for @setBNoRemindersConfigured.
  ///
  /// In en, this message translates to:
  /// **'No reminders configured'**
  String get setBNoRemindersConfigured;

  /// No description provided for @setBNoRemindersHint.
  ///
  /// In en, this message translates to:
  /// **'Tap \"Add Reminder\" below to schedule your first reminder.'**
  String get setBNoRemindersHint;

  /// No description provided for @setBSmartSkip.
  ///
  /// In en, this message translates to:
  /// **'Smart Skip'**
  String get setBSmartSkip;

  /// No description provided for @setBReminderDefaultMsg.
  ///
  /// In en, this message translates to:
  /// **'How was your day today?'**
  String get setBReminderDefaultMsg;

  /// No description provided for @setBReminderPreset2.
  ///
  /// In en, this message translates to:
  /// **'Time to log your mood!'**
  String get setBReminderPreset2;

  /// No description provided for @setBReminderPreset3.
  ///
  /// In en, this message translates to:
  /// **'Take a moment to reflect on your day ✨'**
  String get setBReminderPreset3;

  /// No description provided for @setBReminderPreset4.
  ///
  /// In en, this message translates to:
  /// **'How are you feeling right now?'**
  String get setBReminderPreset4;

  /// No description provided for @setBEditDailyReminder.
  ///
  /// In en, this message translates to:
  /// **'Edit Daily Reminder'**
  String get setBEditDailyReminder;

  /// No description provided for @setBNewDailyReminder.
  ///
  /// In en, this message translates to:
  /// **'New Daily Reminder'**
  String get setBNewDailyReminder;

  /// No description provided for @setBReminderTime.
  ///
  /// In en, this message translates to:
  /// **'Reminder Time'**
  String get setBReminderTime;

  /// No description provided for @setBChange.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get setBChange;

  /// No description provided for @setBRepeatDays.
  ///
  /// In en, this message translates to:
  /// **'Repeat Days'**
  String get setBRepeatDays;

  /// No description provided for @setBSkipIfLoggedTitle.
  ///
  /// In en, this message translates to:
  /// **'Skip if already logged today'**
  String get setBSkipIfLoggedTitle;

  /// No description provided for @setBSkipIfLoggedSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Auto-dismisses today\'s reminder once you log a mood'**
  String get setBSkipIfLoggedSubtitle;

  /// No description provided for @setBNotificationMessage.
  ///
  /// In en, this message translates to:
  /// **'Notification Message'**
  String get setBNotificationMessage;

  /// No description provided for @setBSaveChanges.
  ///
  /// In en, this message translates to:
  /// **'Save Changes'**
  String get setBSaveChanges;

  /// No description provided for @setBAuthReasonAccess.
  ///
  /// In en, this message translates to:
  /// **'Authenticate to access Pawsitive'**
  String get setBAuthReasonAccess;

  /// No description provided for @setBCloudSyncComplete.
  ///
  /// In en, this message translates to:
  /// **'Cloud sync complete: Entries updated'**
  String get setBCloudSyncComplete;

  /// No description provided for @setBLoggedMoodToday.
  ///
  /// In en, this message translates to:
  /// **'Logged {moodLabel} ({score}/5) for today'**
  String setBLoggedMoodToday(String moodLabel, int score);

  /// No description provided for @setBMoodVeryBad.
  ///
  /// In en, this message translates to:
  /// **'Very Bad'**
  String get setBMoodVeryBad;

  /// No description provided for @setBMoodBad.
  ///
  /// In en, this message translates to:
  /// **'Bad'**
  String get setBMoodBad;

  /// No description provided for @setBMoodNeutral.
  ///
  /// In en, this message translates to:
  /// **'Neutral'**
  String get setBMoodNeutral;

  /// No description provided for @setBMoodGood.
  ///
  /// In en, this message translates to:
  /// **'Good'**
  String get setBMoodGood;

  /// No description provided for @setBMoodVeryGood.
  ///
  /// In en, this message translates to:
  /// **'Very Good'**
  String get setBMoodVeryGood;

  /// No description provided for @setBSyncStatusSyncing.
  ///
  /// In en, this message translates to:
  /// **'Syncing'**
  String get setBSyncStatusSyncing;

  /// No description provided for @setBSyncStatusSynced.
  ///
  /// In en, this message translates to:
  /// **'Synced'**
  String get setBSyncStatusSynced;

  /// No description provided for @setBSyncStatusOffline.
  ///
  /// In en, this message translates to:
  /// **'Offline'**
  String get setBSyncStatusOffline;

  /// No description provided for @setBSyncStatusRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get setBSyncStatusRetry;

  /// No description provided for @setBSyncStatusSemantics.
  ///
  /// In en, this message translates to:
  /// **'Sync status: {label}. Tap to sync now.'**
  String setBSyncStatusSemantics(String label);

  /// No description provided for @setBMonthView.
  ///
  /// In en, this message translates to:
  /// **'Month View'**
  String get setBMonthView;

  /// No description provided for @setBJumpToToday.
  ///
  /// In en, this message translates to:
  /// **'Jump to Today'**
  String get setBJumpToToday;

  /// No description provided for @setBSwitchToContinuous.
  ///
  /// In en, this message translates to:
  /// **'Switch to Continuous Calendar'**
  String get setBSwitchToContinuous;

  /// No description provided for @setBSwitchToSingleMonth.
  ///
  /// In en, this message translates to:
  /// **'Switch to Single Month'**
  String get setBSwitchToSingleMonth;

  /// No description provided for @setBReload.
  ///
  /// In en, this message translates to:
  /// **'Reload'**
  String get setBReload;

  /// No description provided for @setBDiaryTitle.
  ///
  /// In en, this message translates to:
  /// **'Diary & History'**
  String get setBDiaryTitle;

  /// No description provided for @setBHideFilters.
  ///
  /// In en, this message translates to:
  /// **'Hide filters'**
  String get setBHideFilters;

  /// No description provided for @setBFilterEntries.
  ///
  /// In en, this message translates to:
  /// **'Filter entries'**
  String get setBFilterEntries;

  /// No description provided for @setBSearchDiaryHint.
  ///
  /// In en, this message translates to:
  /// **'Search notes, tags, emotions, dates...'**
  String get setBSearchDiaryHint;

  /// No description provided for @setBClearSearch.
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get setBClearSearch;

  /// No description provided for @setBClear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get setBClear;

  /// No description provided for @setBTags.
  ///
  /// In en, this message translates to:
  /// **'Tags'**
  String get setBTags;

  /// No description provided for @setBShowingEntries.
  ///
  /// In en, this message translates to:
  /// **'Showing {filtered} of {total} entries'**
  String setBShowingEntries(int filtered, int total);

  /// No description provided for @setBNoDiaryMatchFilters.
  ///
  /// In en, this message translates to:
  /// **'No diary entries match your current filters.'**
  String get setBNoDiaryMatchFilters;

  /// No description provided for @setBNoDiaryEntries.
  ///
  /// In en, this message translates to:
  /// **'No diary entries logged yet.'**
  String get setBNoDiaryEntries;

  /// No description provided for @setBClearFilters.
  ///
  /// In en, this message translates to:
  /// **'Clear Filters'**
  String get setBClearFilters;

  /// No description provided for @statScreenTitle.
  ///
  /// In en, this message translates to:
  /// **'Statistics'**
  String get statScreenTitle;

  /// No description provided for @statExportAnalyticsTooltip.
  ///
  /// In en, this message translates to:
  /// **'Export analytics'**
  String get statExportAnalyticsTooltip;

  /// No description provided for @statExportCsv.
  ///
  /// In en, this message translates to:
  /// **'Export Analytics (CSV)'**
  String get statExportCsv;

  /// No description provided for @statExportJson.
  ///
  /// In en, this message translates to:
  /// **'Export Analytics (JSON)'**
  String get statExportJson;

  /// No description provided for @statRefreshBiometricsTooltip.
  ///
  /// In en, this message translates to:
  /// **'Refresh biometrics'**
  String get statRefreshBiometricsTooltip;

  /// No description provided for @statExportSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved {fileName}'**
  String statExportSaved(String fileName);

  /// No description provided for @statExportShareTitle.
  ///
  /// In en, this message translates to:
  /// **'Export Pawsitive Analytics'**
  String get statExportShareTitle;

  /// No description provided for @statExported.
  ///
  /// In en, this message translates to:
  /// **'Exported {fileName}'**
  String statExported(String fileName);

  /// No description provided for @statExportSavedLocal.
  ///
  /// In en, this message translates to:
  /// **'Saved analytics to exports/{fileName}'**
  String statExportSavedLocal(String fileName);

  /// No description provided for @statExportFailed.
  ///
  /// In en, this message translates to:
  /// **'Export failed: {error}'**
  String statExportFailed(String error);

  /// No description provided for @statEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Log some days to unlock insights!'**
  String get statEmptyTitle;

  /// No description provided for @statEmptySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Your mood trajectory, tag drivers, habit correlations, and heart rate stats will appear here.'**
  String get statEmptySubtitle;

  /// No description provided for @statRange30d.
  ///
  /// In en, this message translates to:
  /// **'30D'**
  String get statRange30d;

  /// No description provided for @statRange90d.
  ///
  /// In en, this message translates to:
  /// **'90D'**
  String get statRange90d;

  /// No description provided for @statRange1y.
  ///
  /// In en, this message translates to:
  /// **'1Y'**
  String get statRange1y;

  /// No description provided for @statRangeAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get statRangeAll;

  /// No description provided for @statTabOverview.
  ///
  /// In en, this message translates to:
  /// **'Overview'**
  String get statTabOverview;

  /// No description provided for @statTabDrivers.
  ///
  /// In en, this message translates to:
  /// **'Drivers'**
  String get statTabDrivers;

  /// No description provided for @statTabHabitsHr.
  ///
  /// In en, this message translates to:
  /// **'Habits & HR'**
  String get statTabHabitsHr;

  /// No description provided for @statCrossFilterActive.
  ///
  /// In en, this message translates to:
  /// **'Cross-filter active · {count} matching days'**
  String statCrossFilterActive(int count);

  /// No description provided for @statCrossFilterPrompt.
  ///
  /// In en, this message translates to:
  /// **'Cross-filter by tag or emotion'**
  String get statCrossFilterPrompt;

  /// No description provided for @statClear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get statClear;

  /// No description provided for @statReset.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get statReset;

  /// No description provided for @statEmptyFilterNotice.
  ///
  /// In en, this message translates to:
  /// **'No logged days match the active cross-filter in {range}.'**
  String statEmptyFilterNotice(String range);

  /// No description provided for @statAverageMood.
  ///
  /// In en, this message translates to:
  /// **'Average Mood'**
  String get statAverageMood;

  /// No description provided for @statVsPriorRange.
  ///
  /// In en, this message translates to:
  /// **'{delta} vs prior {range}'**
  String statVsPriorRange(String delta, String range);

  /// No description provided for @statLoggedDaysCount.
  ///
  /// In en, this message translates to:
  /// **'{count} logged days'**
  String statLoggedDaysCount(int count);

  /// No description provided for @statCurrentStreak.
  ///
  /// In en, this message translates to:
  /// **'Current Streak'**
  String get statCurrentStreak;

  /// No description provided for @statBestStreak.
  ///
  /// In en, this message translates to:
  /// **'Best streak: {days}d'**
  String statBestStreak(int days);

  /// No description provided for @statDayUnit.
  ///
  /// In en, this message translates to:
  /// **'d'**
  String get statDayUnit;

  /// No description provided for @statConsistency.
  ///
  /// In en, this message translates to:
  /// **'Consistency'**
  String get statConsistency;

  /// No description provided for @statOfSpanDays.
  ///
  /// In en, this message translates to:
  /// **'{logged} of {total} days'**
  String statOfSpanDays(int logged, int total);

  /// No description provided for @statVolatility.
  ///
  /// In en, this message translates to:
  /// **'Volatility'**
  String get statVolatility;

  /// No description provided for @statIntraDaySpread.
  ///
  /// In en, this message translates to:
  /// **'Intra-day spread {spread}'**
  String statIntraDaySpread(String spread);

  /// No description provided for @statLowerSteadier.
  ///
  /// In en, this message translates to:
  /// **'Lower = steadier'**
  String get statLowerSteadier;

  /// No description provided for @statTrajectoryTitle.
  ///
  /// In en, this message translates to:
  /// **'Mood Trajectory & 7d MA'**
  String get statTrajectoryTitle;

  /// No description provided for @statTrajectorySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Touch or drag to inspect exact days'**
  String get statTrajectorySubtitle;

  /// No description provided for @statLegend7dMa.
  ///
  /// In en, this message translates to:
  /// **'7d MA'**
  String get statLegend7dMa;

  /// No description provided for @statTrajectoryEmpty.
  ///
  /// In en, this message translates to:
  /// **'Log at least 2 days in this window to view trajectory.'**
  String get statTrajectoryEmpty;

  /// No description provided for @statWeekdayRhythmTitle.
  ///
  /// In en, this message translates to:
  /// **'Weekday Rhythm'**
  String get statWeekdayRhythmTitle;

  /// No description provided for @statWeekdayRhythmSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Average mood score from Monday to Sunday'**
  String get statWeekdayRhythmSubtitle;

  /// No description provided for @statMoodDistributionTitle.
  ///
  /// In en, this message translates to:
  /// **'Mood Distribution'**
  String get statMoodDistributionTitle;

  /// No description provided for @statMoodVeryBad.
  ///
  /// In en, this message translates to:
  /// **'Very Bad'**
  String get statMoodVeryBad;

  /// No description provided for @statMoodBad.
  ///
  /// In en, this message translates to:
  /// **'Bad'**
  String get statMoodBad;

  /// No description provided for @statMoodNeutral.
  ///
  /// In en, this message translates to:
  /// **'Neutral'**
  String get statMoodNeutral;

  /// No description provided for @statMoodGood.
  ///
  /// In en, this message translates to:
  /// **'Good'**
  String get statMoodGood;

  /// No description provided for @statMoodVeryGood.
  ///
  /// In en, this message translates to:
  /// **'Very Good'**
  String get statMoodVeryGood;

  /// No description provided for @statRecapWeekly.
  ///
  /// In en, this message translates to:
  /// **'Weekly'**
  String get statRecapWeekly;

  /// No description provided for @statRecapMonthly.
  ///
  /// In en, this message translates to:
  /// **'Monthly'**
  String get statRecapMonthly;

  /// No description provided for @statRecapDigestTitle.
  ///
  /// In en, this message translates to:
  /// **'{period} Recap Digest'**
  String statRecapDigestTitle(String period);

  /// No description provided for @statRecapLocalRange.
  ///
  /// In en, this message translates to:
  /// **'100% local · {start} → {end}'**
  String statRecapLocalRange(String start, String end);

  /// No description provided for @statRecap7d.
  ///
  /// In en, this message translates to:
  /// **'7D'**
  String get statRecap7d;

  /// No description provided for @statRecap30d.
  ///
  /// In en, this message translates to:
  /// **'30D'**
  String get statRecap30d;

  /// No description provided for @statRecapEmpty.
  ///
  /// In en, this message translates to:
  /// **'No entries logged in this {period} window yet.'**
  String statRecapEmpty(String period);

  /// No description provided for @statRecapAvg.
  ///
  /// In en, this message translates to:
  /// **'Avg {avg}'**
  String statRecapAvg(String avg);

  /// No description provided for @statRecapVsPrev.
  ///
  /// In en, this message translates to:
  /// **'{delta} vs prev'**
  String statRecapVsPrev(String delta);

  /// No description provided for @statRecapCheckIns.
  ///
  /// In en, this message translates to:
  /// **'{count} check-ins'**
  String statRecapCheckIns(int count);

  /// No description provided for @statRecapStreak.
  ///
  /// In en, this message translates to:
  /// **'Streak {days}d'**
  String statRecapStreak(int days);

  /// No description provided for @statRecapGoals.
  ///
  /// In en, this message translates to:
  /// **'{pct}% goals'**
  String statRecapGoals(int pct);

  /// No description provided for @statRecapHabitTargetHit.
  ///
  /// In en, this message translates to:
  /// **'Habit target hit'**
  String get statRecapHabitTargetHit;

  /// No description provided for @statRecapPeakDay.
  ///
  /// In en, this message translates to:
  /// **'Peak Day'**
  String get statRecapPeakDay;

  /// No description provided for @statRecapToughestDay.
  ///
  /// In en, this message translates to:
  /// **'Toughest Day'**
  String get statRecapToughestDay;

  /// No description provided for @statHeatmapTitle.
  ///
  /// In en, this message translates to:
  /// **'52-Week Mood Heatmap'**
  String get statHeatmapTitle;

  /// No description provided for @statHeatmapSubtitle.
  ///
  /// In en, this message translates to:
  /// **'{count} logged days over the past year'**
  String statHeatmapSubtitle(int count);

  /// No description provided for @statWeekdayInitialMon.
  ///
  /// In en, this message translates to:
  /// **'M'**
  String get statWeekdayInitialMon;

  /// No description provided for @statWeekdayInitialTue.
  ///
  /// In en, this message translates to:
  /// **'T'**
  String get statWeekdayInitialTue;

  /// No description provided for @statWeekdayInitialWed.
  ///
  /// In en, this message translates to:
  /// **'W'**
  String get statWeekdayInitialWed;

  /// No description provided for @statWeekdayInitialThu.
  ///
  /// In en, this message translates to:
  /// **'T'**
  String get statWeekdayInitialThu;

  /// No description provided for @statWeekdayInitialFri.
  ///
  /// In en, this message translates to:
  /// **'F'**
  String get statWeekdayInitialFri;

  /// No description provided for @statWeekdayInitialSat.
  ///
  /// In en, this message translates to:
  /// **'S'**
  String get statWeekdayInitialSat;

  /// No description provided for @statWeekdayInitialSun.
  ///
  /// In en, this message translates to:
  /// **'S'**
  String get statWeekdayInitialSun;

  /// No description provided for @statWeekdayShortMon.
  ///
  /// In en, this message translates to:
  /// **'Mon'**
  String get statWeekdayShortMon;

  /// No description provided for @statWeekdayShortTue.
  ///
  /// In en, this message translates to:
  /// **'Tue'**
  String get statWeekdayShortTue;

  /// No description provided for @statWeekdayShortWed.
  ///
  /// In en, this message translates to:
  /// **'Wed'**
  String get statWeekdayShortWed;

  /// No description provided for @statWeekdayShortThu.
  ///
  /// In en, this message translates to:
  /// **'Thu'**
  String get statWeekdayShortThu;

  /// No description provided for @statWeekdayShortFri.
  ///
  /// In en, this message translates to:
  /// **'Fri'**
  String get statWeekdayShortFri;

  /// No description provided for @statWeekdayShortSat.
  ///
  /// In en, this message translates to:
  /// **'Sat'**
  String get statWeekdayShortSat;

  /// No description provided for @statWeekdayShortSun.
  ///
  /// In en, this message translates to:
  /// **'Sun'**
  String get statWeekdayShortSun;

  /// No description provided for @statTimeOfDayTitle.
  ///
  /// In en, this message translates to:
  /// **'Time-of-Day Mood Curve'**
  String get statTimeOfDayTitle;

  /// No description provided for @statTimeOfDaySubtitleData.
  ///
  /// In en, this message translates to:
  /// **'From {count} timestamped check-ins'**
  String statTimeOfDaySubtitleData(int count);

  /// No description provided for @statTimeOfDaySubtitleEmpty.
  ///
  /// In en, this message translates to:
  /// **'Check-in timestamps unlock morning-to-night mood curves'**
  String get statTimeOfDaySubtitleEmpty;

  /// No description provided for @statTimeOfDayEmpty.
  ///
  /// In en, this message translates to:
  /// **'Log new mood check-ins to record time-of-day patterns across morning, midday, afternoon, evening, and night.'**
  String get statTimeOfDayEmpty;

  /// No description provided for @statPeriodMorning.
  ///
  /// In en, this message translates to:
  /// **'Morning'**
  String get statPeriodMorning;

  /// No description provided for @statPeriodMidday.
  ///
  /// In en, this message translates to:
  /// **'Midday'**
  String get statPeriodMidday;

  /// No description provided for @statPeriodAfternoon.
  ///
  /// In en, this message translates to:
  /// **'Afternoon'**
  String get statPeriodAfternoon;

  /// No description provided for @statPeriodEvening.
  ///
  /// In en, this message translates to:
  /// **'Evening'**
  String get statPeriodEvening;

  /// No description provided for @statPeriodNight.
  ///
  /// In en, this message translates to:
  /// **'Night'**
  String get statPeriodNight;

  /// No description provided for @statTooltipAvg.
  ///
  /// In en, this message translates to:
  /// **'Avg: {avg}'**
  String statTooltipAvg(String avg);

  /// No description provided for @statMoodRecoveryTitle.
  ///
  /// In en, this message translates to:
  /// **'Mood Recovery & Rebound'**
  String get statMoodRecoveryTitle;

  /// No description provided for @statMoodRecoverySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Rebound from low days (≤2) to good (≥4) within 1–2 days'**
  String get statMoodRecoverySubtitle;

  /// No description provided for @statMoodRecoveryNoLowDays.
  ///
  /// In en, this message translates to:
  /// **'No low mood days (score ≤ 2) in this period — steady sailing!'**
  String get statMoodRecoveryNoLowDays;

  /// No description provided for @statMoodRecoveryNeedFollowUp.
  ///
  /// In en, this message translates to:
  /// **'Log follow-up days after low mood days to model your rebound rate.'**
  String get statMoodRecoveryNeedFollowUp;

  /// No description provided for @statReboundRateTitle.
  ///
  /// In en, this message translates to:
  /// **'1–2d Rebound Rate'**
  String get statReboundRateTitle;

  /// No description provided for @statReboundOfLowDays.
  ///
  /// In en, this message translates to:
  /// **'{rebounded} of {total} low days'**
  String statReboundOfLowDays(int rebounded, int total);

  /// No description provided for @statAvgRecoveryTimeTitle.
  ///
  /// In en, this message translates to:
  /// **'Avg Recovery Time'**
  String get statAvgRecoveryTimeTitle;

  /// No description provided for @statDaysValue.
  ///
  /// In en, this message translates to:
  /// **'{days} days'**
  String statDaysValue(String days);

  /// No description provided for @statTotalLowDays.
  ///
  /// In en, this message translates to:
  /// **'{count} total low days'**
  String statTotalLowDays(int count);

  /// No description provided for @statTopReboundTags.
  ///
  /// In en, this message translates to:
  /// **'Top Rebound-Associated Tags'**
  String get statTopReboundTags;

  /// No description provided for @statTooltipMoodLine.
  ///
  /// In en, this message translates to:
  /// **'Mood: {score}/5 ({label})'**
  String statTooltipMoodLine(int score, String label);

  /// No description provided for @statSameDayImpact.
  ///
  /// In en, this message translates to:
  /// **'Same-Day Impact'**
  String get statSameDayImpact;

  /// No description provided for @statNextDayLag1.
  ///
  /// In en, this message translates to:
  /// **'Next-Day (Lag-1)'**
  String get statNextDayLag1;

  /// No description provided for @statMinSampleSize.
  ///
  /// In en, this message translates to:
  /// **'Min sample size'**
  String get statMinSampleSize;

  /// No description provided for @statNextDayCarryoverTitle.
  ///
  /// In en, this message translates to:
  /// **'Next-Day Carryover Impact'**
  String get statNextDayCarryoverTitle;

  /// No description provided for @statMoodBoostersDrainersTitle.
  ///
  /// In en, this message translates to:
  /// **'Mood Boosters & Drainers'**
  String get statMoodBoostersDrainersTitle;

  /// No description provided for @statDriversSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Delta from baseline ({baseline}) · two-tailed p-values · n < 7 muted'**
  String statDriversSubtitle(String baseline);

  /// No description provided for @statDriversEmpty.
  ///
  /// In en, this message translates to:
  /// **'Not enough repeated tags in this range yet. Lower min samples or log more days.'**
  String get statDriversEmpty;

  /// No description provided for @statTopBoosters.
  ///
  /// In en, this message translates to:
  /// **'Top Boosters'**
  String get statTopBoosters;

  /// No description provided for @statMoodDrainers.
  ///
  /// In en, this message translates to:
  /// **'Mood Drainers'**
  String get statMoodDrainers;

  /// No description provided for @statFrequentTagsTitle.
  ///
  /// In en, this message translates to:
  /// **'Frequent Tags & Emotions'**
  String get statFrequentTagsTitle;

  /// No description provided for @statFrequentTagsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Tap any chip to cross-filter all statistics'**
  String get statFrequentTagsSubtitle;

  /// No description provided for @statNoTagsLogged.
  ///
  /// In en, this message translates to:
  /// **'No tags logged in this period.'**
  String get statNoTagsLogged;

  /// No description provided for @statDriverAvgLabel.
  ///
  /// In en, this message translates to:
  /// **'{delta} (avg {avg}, n={count}{rText})'**
  String statDriverAvgLabel(String delta, String avg, int count, String rText);

  /// No description provided for @statCoOccurrenceTitle.
  ///
  /// In en, this message translates to:
  /// **'Tag Co-Occurrence Pairs'**
  String get statCoOccurrenceTitle;

  /// No description provided for @statCoOccurrenceSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Tags & emotions most frequently logged together'**
  String get statCoOccurrenceSubtitle;

  /// No description provided for @statCoOccurrenceEmpty.
  ///
  /// In en, this message translates to:
  /// **'Log days with multiple tags or emotions to reveal co-occurrence pairs.'**
  String get statCoOccurrenceEmpty;

  /// No description provided for @statHabitVolumeTitle.
  ///
  /// In en, this message translates to:
  /// **'Habit Volume & Mood Impact'**
  String get statHabitVolumeTitle;

  /// No description provided for @statHabitEmpty.
  ///
  /// In en, this message translates to:
  /// **'Create Counter or Duration habits in Settings → Tags & Categories and log days to view habit insights.'**
  String get statHabitEmpty;

  /// No description provided for @statTotalVolume.
  ///
  /// In en, this message translates to:
  /// **'Total Volume'**
  String get statTotalVolume;

  /// No description provided for @statActiveDaysCount.
  ///
  /// In en, this message translates to:
  /// **'{count} active days'**
  String statActiveDaysCount(int count);

  /// No description provided for @statGoalHitRate.
  ///
  /// In en, this message translates to:
  /// **'Goal Hit Rate'**
  String get statGoalHitRate;

  /// No description provided for @statCompletion.
  ///
  /// In en, this message translates to:
  /// **'Completion'**
  String get statCompletion;

  /// No description provided for @statTargetPerPeriod.
  ///
  /// In en, this message translates to:
  /// **'Target {value}/{period}'**
  String statTargetPerPeriod(String value, String period);

  /// No description provided for @statPeriodWk.
  ///
  /// In en, this message translates to:
  /// **'wk'**
  String get statPeriodWk;

  /// No description provided for @statPeriodDay.
  ///
  /// In en, this message translates to:
  /// **'d'**
  String get statPeriodDay;

  /// No description provided for @statStreakAndBest.
  ///
  /// In en, this message translates to:
  /// **'Streak {current}d (Best {best}d)'**
  String statStreakAndBest(int current, int best);

  /// No description provided for @statMoodDelta.
  ///
  /// In en, this message translates to:
  /// **'Mood Delta'**
  String get statMoodDelta;

  /// No description provided for @statNeedMoreLogsForR.
  ///
  /// In en, this message translates to:
  /// **'Need more logs for r'**
  String get statNeedMoreLogsForR;

  /// No description provided for @statAvgActiveDay.
  ///
  /// In en, this message translates to:
  /// **'Avg / Active Day'**
  String get statAvgActiveDay;

  /// No description provided for @statDailyHabitTimeline.
  ///
  /// In en, this message translates to:
  /// **'Daily Habit Timeline'**
  String get statDailyHabitTimeline;

  /// No description provided for @statDailyPaceTarget.
  ///
  /// In en, this message translates to:
  /// **'Daily Pace Target'**
  String get statDailyPaceTarget;

  /// No description provided for @statGoalTarget.
  ///
  /// In en, this message translates to:
  /// **'Goal Target'**
  String get statGoalTarget;

  /// No description provided for @statDosageTierTitle.
  ///
  /// In en, this message translates to:
  /// **'Dosage Tier vs. Average Mood'**
  String get statDosageTierTitle;

  /// No description provided for @statHeartRateMoodTitle.
  ///
  /// In en, this message translates to:
  /// **'Heart Rate & Mood'**
  String get statHeartRateMoodTitle;

  /// No description provided for @statLoadingHrHistory.
  ///
  /// In en, this message translates to:
  /// **'Loading daily heart rate history...'**
  String get statLoadingHrHistory;

  /// No description provided for @statNoHrHistory.
  ///
  /// In en, this message translates to:
  /// **'No daily heart rate history in this range yet. Pair your Wear OS watch or BLE monitor in the Heart Rate tab.'**
  String get statNoHrHistory;

  /// No description provided for @statAvgRestingP10.
  ///
  /// In en, this message translates to:
  /// **'Avg Resting (p10)'**
  String get statAvgRestingP10;

  /// No description provided for @statMatchedDays.
  ///
  /// In en, this message translates to:
  /// **'{count} matched days'**
  String statMatchedDays(int count);

  /// No description provided for @statAvgDailyBpm.
  ///
  /// In en, this message translates to:
  /// **'Avg Daily BPM'**
  String get statAvgDailyBpm;

  /// No description provided for @statHrDaysCount.
  ///
  /// In en, this message translates to:
  /// **'{count} HR days'**
  String statHrDaysCount(int count);

  /// No description provided for @statPeakRecorded.
  ///
  /// In en, this message translates to:
  /// **'Peak Recorded'**
  String get statPeakRecorded;

  /// No description provided for @statMaxInRange.
  ///
  /// In en, this message translates to:
  /// **'Max in {range}'**
  String statMaxInRange(String range);

  /// No description provided for @statCardioPlusPeak.
  ///
  /// In en, this message translates to:
  /// **'Cardio + Peak'**
  String get statCardioPlusPeak;

  /// No description provided for @statCardioThreshold.
  ///
  /// In en, this message translates to:
  /// **'≥120 BPM time'**
  String get statCardioThreshold;

  /// No description provided for @statDailyBpmChartTitle.
  ///
  /// In en, this message translates to:
  /// **'Daily Resting / Avg / Max BPM'**
  String get statDailyBpmChartTitle;

  /// No description provided for @statLegendRest.
  ///
  /// In en, this message translates to:
  /// **'Rest'**
  String get statLegendRest;

  /// No description provided for @statLegendAvg.
  ///
  /// In en, this message translates to:
  /// **'Avg'**
  String get statLegendAvg;

  /// No description provided for @statLegendMax.
  ///
  /// In en, this message translates to:
  /// **'Max'**
  String get statLegendMax;

  /// No description provided for @statHrZonesTitle.
  ///
  /// In en, this message translates to:
  /// **'HR Zones Breakdown (min/day)'**
  String get statHrZonesTitle;

  /// No description provided for @statZoneResting.
  ///
  /// In en, this message translates to:
  /// **'Resting'**
  String get statZoneResting;

  /// No description provided for @statZoneLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get statZoneLight;

  /// No description provided for @statZoneCardio.
  ///
  /// In en, this message translates to:
  /// **'Cardio'**
  String get statZoneCardio;

  /// No description provided for @statZonePeak.
  ///
  /// In en, this message translates to:
  /// **'Peak'**
  String get statZonePeak;

  /// No description provided for @statZoneIdle.
  ///
  /// In en, this message translates to:
  /// **'Idle'**
  String get statZoneIdle;

  /// No description provided for @statBpmMoodScatterTitle.
  ///
  /// In en, this message translates to:
  /// **'BPM × Mood Scatter & Trend'**
  String get statBpmMoodScatterTitle;

  /// No description provided for @statGoalLabel.
  ///
  /// In en, this message translates to:
  /// **'Goal'**
  String get statGoalLabel;

  /// No description provided for @statGoalWithVal.
  ///
  /// In en, this message translates to:
  /// **'Goal {val}'**
  String statGoalWithVal(String val);

  /// No description provided for @statPaceWithVal.
  ///
  /// In en, this message translates to:
  /// **'Pace {val}/d'**
  String statPaceWithVal(String val);

  /// No description provided for @statMoodScoreInline.
  ///
  /// In en, this message translates to:
  /// **'Mood {score}/5'**
  String statMoodScoreInline(int score);

  /// No description provided for @statHabitMatrixTitle.
  ///
  /// In en, this message translates to:
  /// **'Habit × Habit Correlation Matrix'**
  String get statHabitMatrixTitle;

  /// No description provided for @statHabitMatrixSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Pairwise Pearson r with two-tailed p-values'**
  String get statHabitMatrixSubtitle;

  /// No description provided for @statZoneTooltip.
  ///
  /// In en, this message translates to:
  /// **'Rest {rest}m · Light {light}m\nCardio {cardio}m · Peak {peak}m'**
  String statZoneTooltip(int rest, int light, int cardio, int peak);

  /// No description provided for @statScatterNeedOverlap.
  ///
  /// In en, this message translates to:
  /// **'Need at least 2 overlapping HR + mood days.'**
  String get statScatterNeedOverlap;

  /// No description provided for @statHealthCorrTitle.
  ///
  /// In en, this message translates to:
  /// **'Sleep, Steps & HRV (RMSSD) × Mood'**
  String get statHealthCorrTitle;

  /// No description provided for @statHealthCorrSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Daily health telemetry correlations with two-tailed p-values'**
  String get statHealthCorrSubtitle;

  /// No description provided for @statHealthCorrEmpty.
  ///
  /// In en, this message translates to:
  /// **'Sync Health Connect (sleep & steps) or stream HRV (RMSSD) from a BLE/Wear OS monitor to unlock wellness correlations.'**
  String get statHealthCorrEmpty;

  /// No description provided for @statNoDataInRange.
  ///
  /// In en, this message translates to:
  /// **'No data in this range'**
  String get statNoDataInRange;

  /// No description provided for @statNeed3Days.
  ///
  /// In en, this message translates to:
  /// **'Need ≥3d'**
  String get statNeed3Days;

  /// No description provided for @statAvgDaysLabel.
  ///
  /// In en, this message translates to:
  /// **'Avg {avg} · n={count} days'**
  String statAvgDaysLabel(String avg, int count);

  /// No description provided for @statBpmTooltip.
  ///
  /// In en, this message translates to:
  /// **'{bpm} bpm · Mood {mood}/5'**
  String statBpmTooltip(int bpm, int mood);

  /// No description provided for @statBiometricsTooltip.
  ///
  /// In en, this message translates to:
  /// **'Rest: {rest} · Avg: {avg} · Max: {max}'**
  String statBiometricsTooltip(int rest, int avg, int max);

  /// No description provided for @statSmallSampleTooltip.
  ///
  /// In en, this message translates to:
  /// **'Small sample size (n={n} < {threshold})'**
  String statSmallSampleTooltip(int n, int threshold);

  /// No description provided for @statLowSampleBadge.
  ///
  /// In en, this message translates to:
  /// **'Low n ({n})'**
  String statLowSampleBadge(int n);

  /// No description provided for @statMetricSleepDuration.
  ///
  /// In en, this message translates to:
  /// **'Sleep Duration'**
  String get statMetricSleepDuration;

  /// No description provided for @statMetricDailySteps.
  ///
  /// In en, this message translates to:
  /// **'Daily Steps'**
  String get statMetricDailySteps;

  /// No description provided for @statMetricHrvRmssd.
  ///
  /// In en, this message translates to:
  /// **'HRV (RMSSD)'**
  String get statMetricHrvRmssd;

  /// No description provided for @statRecapAvgSleep.
  ///
  /// In en, this message translates to:
  /// **'Avg sleep {sleep}{r}'**
  String statRecapAvgSleep(String sleep, String r);

  /// No description provided for @statRecapHrvNote.
  ///
  /// In en, this message translates to:
  /// **'HRV {hrv} ms{r}'**
  String statRecapHrvNote(int hrv, String r);

  /// No description provided for @statHrTitle.
  ///
  /// In en, this message translates to:
  /// **'Heart Rate'**
  String get statHrTitle;

  /// No description provided for @statHrRefreshTooltip.
  ///
  /// In en, this message translates to:
  /// **'Refresh telemetry statistics'**
  String get statHrRefreshTooltip;

  /// No description provided for @statHrBleSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth LE Heart Rate Monitors'**
  String get statHrBleSheetTitle;

  /// No description provided for @statHrBleSheetSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Select your Heart Rate strap, armband, or sensor (0x180D GATT):'**
  String get statHrBleSheetSubtitle;

  /// No description provided for @statHrBleScanning.
  ///
  /// In en, this message translates to:
  /// **'Scanning for nearby BLE devices...'**
  String get statHrBleScanning;

  /// No description provided for @statHrBleConnect.
  ///
  /// In en, this message translates to:
  /// **'Connect'**
  String get statHrBleConnect;

  /// No description provided for @statHrBleConnectedSnack.
  ///
  /// In en, this message translates to:
  /// **'Connected to {name}! Streaming live telemetry.'**
  String statHrBleConnectedSnack(String name);

  /// No description provided for @statHrBleFailedSnack.
  ///
  /// In en, this message translates to:
  /// **'Failed to connect to {name}.'**
  String statHrBleFailedSnack(String name);

  /// No description provided for @statHrStatusPaused.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get statHrStatusPaused;

  /// No description provided for @statHrStatusLive.
  ///
  /// In en, this message translates to:
  /// **'Live · {source}'**
  String statHrStatusLive(String source);

  /// No description provided for @statHrStatusOffline.
  ///
  /// In en, this message translates to:
  /// **'Offline'**
  String get statHrStatusOffline;

  /// No description provided for @statHrSessionMin.
  ///
  /// In en, this message translates to:
  /// **'Session Min'**
  String get statHrSessionMin;

  /// No description provided for @statHrSessionAvg.
  ///
  /// In en, this message translates to:
  /// **'Session Avg'**
  String get statHrSessionAvg;

  /// No description provided for @statHrSessionMax.
  ///
  /// In en, this message translates to:
  /// **'Session Max'**
  String get statHrSessionMax;

  /// No description provided for @statHrLiveStreamBtn.
  ///
  /// In en, this message translates to:
  /// **'Live Stream'**
  String get statHrLiveStreamBtn;

  /// No description provided for @statHrDisconnectWsBtn.
  ///
  /// In en, this message translates to:
  /// **'Disconnect WS'**
  String get statHrDisconnectWsBtn;

  /// No description provided for @statHrPairBleBtn.
  ///
  /// In en, this message translates to:
  /// **'Pair BLE'**
  String get statHrPairBleBtn;

  /// No description provided for @statHrDisconnectBleBtn.
  ///
  /// In en, this message translates to:
  /// **'Disconnect {device}'**
  String statHrDisconnectBleBtn(String device);

  /// No description provided for @statHrResumeBtn.
  ///
  /// In en, this message translates to:
  /// **'Resume'**
  String get statHrResumeBtn;

  /// No description provided for @statHrPauseBtn.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get statHrPauseBtn;

  /// No description provided for @statHrIngestionPausedSnack.
  ///
  /// In en, this message translates to:
  /// **'Telemetry ingestion paused'**
  String get statHrIngestionPausedSnack;

  /// No description provided for @statHrIngestionResumedSnack.
  ///
  /// In en, this message translates to:
  /// **'Telemetry ingestion resumed'**
  String get statHrIngestionResumedSnack;

  /// No description provided for @statHrIngestionToggleFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to toggle pause (check server sync settings)'**
  String get statHrIngestionToggleFailed;

  /// No description provided for @statHrRecoveryHigh.
  ///
  /// In en, this message translates to:
  /// **'High Recovery'**
  String get statHrRecoveryHigh;

  /// No description provided for @statHrRecoveryBalanced.
  ///
  /// In en, this message translates to:
  /// **'Balanced'**
  String get statHrRecoveryBalanced;

  /// No description provided for @statHrRecoveryLow.
  ///
  /// In en, this message translates to:
  /// **'Low / Strained'**
  String get statHrRecoveryLow;

  /// No description provided for @statHrRecoveryAwaiting.
  ///
  /// In en, this message translates to:
  /// **'Awaiting RR Data'**
  String get statHrRecoveryAwaiting;

  /// No description provided for @statHrHrvTitle.
  ///
  /// In en, this message translates to:
  /// **'HRV & Recovery'**
  String get statHrHrvTitle;

  /// No description provided for @statHrRrBeats.
  ///
  /// In en, this message translates to:
  /// **'RR Beats'**
  String get statHrRrBeats;

  /// No description provided for @statHrHrvActiveHint.
  ///
  /// In en, this message translates to:
  /// **'Live beat-to-beat variability computed on-device and auto-saved to daily health metrics.'**
  String get statHrHrvActiveHint;

  /// No description provided for @statHrHrvEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Pair a Bluetooth LE heart rate strap that transmits RR-intervals (0x2A37) for live HRV & recovery insights.'**
  String get statHrHrvEmptyHint;

  /// No description provided for @statHrWaveformTitle.
  ///
  /// In en, this message translates to:
  /// **'Real-Time Telemetry Stream'**
  String get statHrWaveformTitle;

  /// No description provided for @statHrSamplesCount.
  ///
  /// In en, this message translates to:
  /// **'{count} samples'**
  String statHrSamplesCount(int count);

  /// No description provided for @statHr60sWindow.
  ///
  /// In en, this message translates to:
  /// **'60s window'**
  String get statHr60sWindow;

  /// No description provided for @statHrWaveformEmpty.
  ///
  /// In en, this message translates to:
  /// **'Connect Live Stream or Pair BLE to view waveform'**
  String get statHrWaveformEmpty;

  /// No description provided for @statHrWaveformSemantics.
  ///
  /// In en, this message translates to:
  /// **'Real-time heart rate waveform: {count} samples, latest {latest} BPM, session min {min}, average {avg}, max {max} BPM'**
  String statHrWaveformSemantics(
      int count, int latest, int min, int avg, int max);

  /// No description provided for @statHrWindowStatsTitle.
  ///
  /// In en, this message translates to:
  /// **'Window Statistics'**
  String get statHrWindowStatsTitle;

  /// No description provided for @statHr24h.
  ///
  /// In en, this message translates to:
  /// **'24H'**
  String get statHr24h;

  /// No description provided for @statHr7d.
  ///
  /// In en, this message translates to:
  /// **'7D'**
  String get statHr7d;

  /// No description provided for @statHr30d.
  ///
  /// In en, this message translates to:
  /// **'30D'**
  String get statHr30d;

  /// No description provided for @statHrStatMin.
  ///
  /// In en, this message translates to:
  /// **'Min'**
  String get statHrStatMin;

  /// No description provided for @statHrStatAvg.
  ///
  /// In en, this message translates to:
  /// **'Avg'**
  String get statHrStatAvg;

  /// No description provided for @statHrStatMax.
  ///
  /// In en, this message translates to:
  /// **'Max'**
  String get statHrStatMax;

  /// No description provided for @statHrStatActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get statHrStatActive;

  /// No description provided for @statHrStatBurn.
  ///
  /// In en, this message translates to:
  /// **'Burn'**
  String get statHrStatBurn;

  /// No description provided for @statHrPairWatchTitle.
  ///
  /// In en, this message translates to:
  /// **'Pair Wear OS Watch'**
  String get statHrPairWatchTitle;

  /// No description provided for @statHrPairWatchSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Open Pawsitive WatchApp, tap Link to get a 6-digit code, and approve it below.'**
  String get statHrPairWatchSubtitle;

  /// No description provided for @statHrApproveBtn.
  ///
  /// In en, this message translates to:
  /// **'Approve'**
  String get statHrApproveBtn;

  /// No description provided for @statHrAutoPairBtn.
  ///
  /// In en, this message translates to:
  /// **'Auto-Pair Connected Watch (Bluetooth)'**
  String get statHrAutoPairBtn;

  /// No description provided for @statHrIdleStatus.
  ///
  /// In en, this message translates to:
  /// **'Idle — Ready to stream or monitor live heart rate'**
  String get statHrIdleStatus;

  /// No description provided for @statCoreWearUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Wear companion unavailable'**
  String get statCoreWearUnavailable;

  /// No description provided for @statCoreWearPlayUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Wear OS Play Services unavailable'**
  String get statCoreWearPlayUnavailable;

  /// No description provided for @statCoreWearPushFailed.
  ///
  /// In en, this message translates to:
  /// **'Wear push failed'**
  String get statCoreWearPushFailed;

  /// No description provided for @statCoreWearConfigureUrlFirst.
  ///
  /// In en, this message translates to:
  /// **'Configure Server URL in Cloud Sync first.'**
  String get statCoreWearConfigureUrlFirst;

  /// No description provided for @statCoreWearHttpsRequired.
  ///
  /// In en, this message translates to:
  /// **'Server URL requires HTTPS (or enable insecure LAN HTTP opt-in).'**
  String get statCoreWearHttpsRequired;

  /// No description provided for @statCoreWearUnreachable.
  ///
  /// In en, this message translates to:
  /// **'Could not reach Wear OS Data Layer.'**
  String get statCoreWearUnreachable;

  /// No description provided for @statCoreWearSyncedCount.
  ///
  /// In en, this message translates to:
  /// **'Synced server URL to {count} connected watch(es).'**
  String statCoreWearSyncedCount(int count);

  /// No description provided for @statCoreWearQueued.
  ///
  /// In en, this message translates to:
  /// **'Server URL queued in Wear OS Data Layer for watch.'**
  String get statCoreWearQueued;

  /// No description provided for @statCoreWearSignInFirst.
  ///
  /// In en, this message translates to:
  /// **'Sign in and configure Server URL in Cloud Sync first.'**
  String get statCoreWearSignInFirst;

  /// No description provided for @statCoreWearUrlSentGetCode.
  ///
  /// In en, this message translates to:
  /// **'Server URL sent to watch! Tap \"Get code\" on your watch to finish pairing.'**
  String get statCoreWearUrlSentGetCode;

  /// No description provided for @statCoreWearUrlQueuedOpenPair.
  ///
  /// In en, this message translates to:
  /// **'Server URL queued for watch! Open watch Pair screen when connected to finish pairing.'**
  String get statCoreWearUrlQueuedOpenPair;

  /// No description provided for @statCoreWearAutoPairedCount.
  ///
  /// In en, this message translates to:
  /// **'Auto-paired {count} connected watch(es) with scoped telemetry token!'**
  String statCoreWearAutoPairedCount(int count);

  /// No description provided for @statCoreWearAutoPairQueued.
  ///
  /// In en, this message translates to:
  /// **'Config synced to Wear OS Data Layer — watch will auto-pair when in Bluetooth range.'**
  String get statCoreWearAutoPairQueued;

  /// No description provided for @statCoreTelConfigureSync.
  ///
  /// In en, this message translates to:
  /// **'Configure Server URL & Token in Settings → Cloud Sync first'**
  String get statCoreTelConfigureSync;

  /// No description provided for @statCoreTelHttpsRequired.
  ///
  /// In en, this message translates to:
  /// **'HTTPS/WSS is required unless insecure LAN HTTP is enabled in Cloud Sync'**
  String get statCoreTelHttpsRequired;

  /// No description provided for @statCoreTelConnectingWs.
  ///
  /// In en, this message translates to:
  /// **'Connecting to live server stream...'**
  String get statCoreTelConnectingWs;

  /// No description provided for @statCoreTelConnectedWs.
  ///
  /// In en, this message translates to:
  /// **'Connected to live telemetry stream'**
  String get statCoreTelConnectedWs;

  /// No description provided for @statCoreTelWsError.
  ///
  /// In en, this message translates to:
  /// **'Live WebSocket error — check server connection'**
  String get statCoreTelWsError;

  /// No description provided for @statCoreTelWsDisconnected.
  ///
  /// In en, this message translates to:
  /// **'Live telemetry stream disconnected'**
  String get statCoreTelWsDisconnected;

  /// No description provided for @statCoreTelWsFailed.
  ///
  /// In en, this message translates to:
  /// **'WebSocket connection failed: {error}'**
  String statCoreTelWsFailed(String error);

  /// No description provided for @statCoreTelDisconnectedStream.
  ///
  /// In en, this message translates to:
  /// **'Disconnected from live stream'**
  String get statCoreTelDisconnectedStream;

  /// No description provided for @statCoreTelPushedBpm.
  ///
  /// In en, this message translates to:
  /// **'Pushed {bpm} BPM to server'**
  String statCoreTelPushedBpm(int bpm);

  /// No description provided for @statCoreTelServerPaused423.
  ///
  /// In en, this message translates to:
  /// **'Server telemetry ingestion is paused (HTTP 423)'**
  String get statCoreTelServerPaused423;

  /// No description provided for @statCoreTelEnter6Digit.
  ///
  /// In en, this message translates to:
  /// **'Enter the 6-digit pairing code shown on your watch.'**
  String get statCoreTelEnter6Digit;

  /// No description provided for @statCoreTelConfigureSyncPeriod.
  ///
  /// In en, this message translates to:
  /// **'Configure Server URL & Token in Settings → Cloud Sync first.'**
  String get statCoreTelConfigureSyncPeriod;

  /// No description provided for @statCoreTelWatchPaired.
  ///
  /// In en, this message translates to:
  /// **'Watch paired! A scoped telemetry token was sent to your watch.'**
  String get statCoreTelWatchPaired;

  /// No description provided for @statCoreTelPairingFailedHttp.
  ///
  /// In en, this message translates to:
  /// **'Pairing failed (HTTP {code}). Check the code or token.'**
  String statCoreTelPairingFailedHttp(int code);

  /// No description provided for @statCoreTelApproveFailed.
  ///
  /// In en, this message translates to:
  /// **'Unable to approve watch code: {error}'**
  String statCoreTelApproveFailed(String error);

  /// No description provided for @statCoreTelBlePermDenied.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth permission denied. Grant Nearby Devices permission in Settings.'**
  String get statCoreTelBlePermDenied;

  /// No description provided for @statCoreTelBleUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth LE is not supported on this device'**
  String get statCoreTelBleUnsupported;

  /// No description provided for @statCoreTelBleScanning.
  ///
  /// In en, this message translates to:
  /// **'Scanning for Heart Rate monitors...'**
  String get statCoreTelBleScanning;

  /// No description provided for @statCoreTelBleScanFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to start BLE scan: {error}'**
  String statCoreTelBleScanFailed(String error);

  /// No description provided for @statCoreTelBleConnecting.
  ///
  /// In en, this message translates to:
  /// **'Connecting to {name}...'**
  String statCoreTelBleConnecting(String name);

  /// No description provided for @statCoreTelBleDisconnectedFrom.
  ///
  /// In en, this message translates to:
  /// **'Disconnected from {name}'**
  String statCoreTelBleDisconnectedFrom(String name);

  /// No description provided for @statCoreTelBleNoHrService.
  ///
  /// In en, this message translates to:
  /// **'{name} does not expose Heart Rate Service (0x180D)'**
  String statCoreTelBleNoHrService(String name);

  /// No description provided for @statCoreTelBleStreaming.
  ///
  /// In en, this message translates to:
  /// **'Streaming {bpm} BPM from {name}'**
  String statCoreTelBleStreaming(int bpm, String name);

  /// No description provided for @statCoreTelBleConnected.
  ///
  /// In en, this message translates to:
  /// **'Connected to {name} — Streaming 0x180D GATT'**
  String statCoreTelBleConnected(String name);

  /// No description provided for @statCoreTelBleConnFailed.
  ///
  /// In en, this message translates to:
  /// **'Connection failed: {error}'**
  String statCoreTelBleConnFailed(String error);

  /// No description provided for @statCoreTelBleMonitorDisconnected.
  ///
  /// In en, this message translates to:
  /// **'BLE Heart Rate monitor disconnected'**
  String get statCoreTelBleMonitorDisconnected;

  /// No description provided for @statCoreTelBleDefaultName.
  ///
  /// In en, this message translates to:
  /// **'Heart Rate Monitor'**
  String get statCoreTelBleDefaultName;

  /// No description provided for @statCoreSyncOffline.
  ///
  /// In en, this message translates to:
  /// **'Offline'**
  String get statCoreSyncOffline;

  /// No description provided for @statCoreSyncSyncing.
  ///
  /// In en, this message translates to:
  /// **'Syncing...'**
  String get statCoreSyncSyncing;

  /// No description provided for @statCoreSyncVaultLocked.
  ///
  /// In en, this message translates to:
  /// **'Vault locked'**
  String get statCoreSyncVaultLocked;

  /// No description provided for @statCoreSyncSynced.
  ///
  /// In en, this message translates to:
  /// **'Synced'**
  String get statCoreSyncSynced;

  /// No description provided for @statCoreSyncNoServer.
  ///
  /// In en, this message translates to:
  /// **'No sync server configured'**
  String get statCoreSyncNoServer;

  /// No description provided for @statCoreSyncHttpsRequired.
  ///
  /// In en, this message translates to:
  /// **'HTTPS required (enable insecure HTTP opt-in for LAN servers)'**
  String get statCoreSyncHttpsRequired;

  /// No description provided for @statCoreSyncHttpStatus.
  ///
  /// In en, this message translates to:
  /// **'Server returned HTTP {code}'**
  String statCoreSyncHttpStatus(int code);

  /// No description provided for @statCoreSyncCompatible.
  ///
  /// In en, this message translates to:
  /// **'Compatible with server'**
  String get statCoreSyncCompatible;

  /// No description provided for @statCoreSyncProtocolUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Protocol v{server} unsupported (Client expects v{client})'**
  String statCoreSyncProtocolUnsupported(int server, int client);

  /// No description provided for @statCoreSyncUpdateRequired.
  ///
  /// In en, this message translates to:
  /// **'Update required: server requires v{minVersion}+ (installed v{clientVersion})'**
  String statCoreSyncUpdateRequired(String minVersion, String clientVersion);

  /// No description provided for @statCoreSyncExactMatch.
  ///
  /// In en, this message translates to:
  /// **'Exact version match'**
  String get statCoreSyncExactMatch;

  /// No description provided for @statCoreSyncMajorMismatch.
  ///
  /// In en, this message translates to:
  /// **'Major version mismatch (Client v{clientVersion} vs Server v{serverVersion})'**
  String statCoreSyncMajorMismatch(String clientVersion, String serverVersion);

  /// No description provided for @statCoreSyncMinorDiff.
  ///
  /// In en, this message translates to:
  /// **'Minor/patch difference (Client v{clientVersion} vs Server v{serverVersion})'**
  String statCoreSyncMinorDiff(String clientVersion, String serverVersion);

  /// No description provided for @statCoreSyncUnreachable.
  ///
  /// In en, this message translates to:
  /// **'Unable to reach server'**
  String get statCoreSyncUnreachable;

  /// No description provided for @statCoreWidgetTapToLog.
  ///
  /// In en, this message translates to:
  /// **'Tap to log'**
  String get statCoreWidgetTapToLog;

  /// No description provided for @statCoreReminderChannelName.
  ///
  /// In en, this message translates to:
  /// **'Daily Reminders'**
  String get statCoreReminderChannelName;

  /// No description provided for @statCoreReminderChannelDesc.
  ///
  /// In en, this message translates to:
  /// **'Reminders to log your daily mood and habits'**
  String get statCoreReminderChannelDesc;

  /// No description provided for @statCoreBiometricReason.
  ///
  /// In en, this message translates to:
  /// **'Authenticate to access Pawsitive'**
  String get statCoreBiometricReason;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'fr'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'fr':
      return AppLocalizationsFr();
  }

  throw FlutterError(
      'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
      'an issue with the localizations generation tool. Please file an issue '
      'on GitHub with a reproducible sample app and the gen-l10n configuration '
      'that was used.');
}
