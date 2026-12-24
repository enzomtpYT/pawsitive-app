// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Pawsitive';

  @override
  String get navCalendar => 'Calendar';

  @override
  String get navDiary => 'Diary';

  @override
  String get navStats => 'Stats';

  @override
  String get navHeartRate => 'Heart Rate';

  @override
  String get navSettings => 'Settings';

  @override
  String get navToday => 'Today';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get settingsLanguage => 'Language';

  @override
  String get settingsLanguageSystem => 'System Default';

  @override
  String get settingsLanguageEn => 'English';

  @override
  String get settingsLanguageFr => 'Français';

  @override
  String get settingsAppearance => 'Appearance';

  @override
  String get settingsTagsCategories => 'Tags & Categories';

  @override
  String get settingsTagsCategoriesSubtitle =>
      'Activities, emotions, counter & duration habits';

  @override
  String get settingsCloudSync => 'Cloud Sync';

  @override
  String get settingsSecurity => 'Security & App Lock';

  @override
  String get settingsReminders => 'Reminders';

  @override
  String get settingsBackup => 'Backup & Export';

  @override
  String get categoryTypeTags => 'Tags (Chips)';

  @override
  String get categoryTypeCounter => 'Numeric Counter (+/-)';

  @override
  String get categoryTypeDuration => 'Time / Duration (Hours & Minutes)';

  @override
  String get defaultCategoryEmotions => 'Emotions';

  @override
  String get defaultCategoryActivities => 'Activities';

  @override
  String get defaultCategorySelfCare => 'Self-Care';

  @override
  String get defaultCategoryMeditation => 'Meditation';

  @override
  String get defaultCategoryWorkouts => 'Workouts';

  @override
  String get defaultCategoryWaterIntake => 'Water Intake';

  @override
  String get defaultCategoryExercise => 'Exercise';

  @override
  String get defaultCategorySleep => 'Sleep';

  @override
  String get save => 'Save';

  @override
  String get cancel => 'Cancel';

  @override
  String get delete => 'Delete';

  @override
  String get edit => 'Edit';

  @override
  String get close => 'Close';

  @override
  String get confirm => 'Confirm';

  @override
  String get entryMoodVeryBad => 'Very Bad';

  @override
  String get entryMoodBad => 'Bad';

  @override
  String get entryMoodNeutral => 'Neutral';

  @override
  String get entryMoodGood => 'Good';

  @override
  String get entryMoodVeryGood => 'Very Good';

  @override
  String get entryTagsCategoriesTitle => 'Tags & Categories';

  @override
  String get entryImportTemplatesTooltip => 'Import Templates';

  @override
  String get entryNewCategory => 'New Category';

  @override
  String get entryCategoryNameLabel => 'Category Name';

  @override
  String get entryCategoryNameHint => 'e.g. Symptoms, Drinks, Meditation';

  @override
  String get entryCategoryTypeLabel => 'Category Type';

  @override
  String get entryUnitLabel => 'Unit (e.g. glasses, km, times)';

  @override
  String get entryGoalTargetMinutesLabel => 'Goal Target in minutes (optional)';

  @override
  String get entryGoalTargetLabel => 'Goal Target (optional)';

  @override
  String get entryGoalTargetDurationHint => 'e.g. 30';

  @override
  String get entryGoalTargetCounterHint => 'e.g. 8';

  @override
  String get entryPeriodDaily => 'Daily';

  @override
  String get entryPeriodWeekly => 'Weekly';

  @override
  String get entryCreate => 'Create';

  @override
  String get entryEditCategoryTitle => 'Edit Category';

  @override
  String get entryGoalTargetMinutesEditLabel =>
      'Goal Target in minutes (leave blank to clear)';

  @override
  String get entryGoalTargetEditLabel => 'Goal Target (leave blank to clear)';

  @override
  String entryDeleteCategoryTitle(String name) {
    return 'Delete \"$name\"?';
  }

  @override
  String get entryDeleteCategoryBody =>
      'This removes the category and its tag list from future logging. Existing journal entries keep their logged history.';

  @override
  String entryNewCategoryTagTitle(String category) {
    return 'New $category Tag';
  }

  @override
  String get entryTagHint => 'e.g. Walking, Reading, Chill';

  @override
  String get entryAddTag => 'Add Tag';

  @override
  String get entryRenameTagTitle => 'Rename Tag';

  @override
  String get entryTagNameLabel => 'Tag Name';

  @override
  String get entryTemplateCategoriesTitle => 'Template Categories';

  @override
  String entryImportedCategorySnack(String category) {
    return 'Imported \"$category\" category!';
  }

  @override
  String get entryImportButton => 'Import';

  @override
  String get entryCategoryBadgeTags => 'TAGS';

  @override
  String get entryCategoryBadgeCounter => 'COUNTER';

  @override
  String get entryCategoryBadgeDuration => 'DURATION';

  @override
  String entryUnitBadge(String unit) {
    return 'Unit: $unit';
  }

  @override
  String entryGoalBadge(String value, String unitSuffix, String period) {
    return 'Goal: $value$unitSuffix/$period';
  }

  @override
  String get entryGoalPeriodDayShort => 'day';

  @override
  String get entryGoalPeriodWeekShort => 'wk';

  @override
  String get entryMinuteShort => 'm';

  @override
  String get entryHourShort => 'h';

  @override
  String get entryMoveUpTooltip => 'Move Up';

  @override
  String get entryMoveDownTooltip => 'Move Down';

  @override
  String get entryAddTagTooltip => 'Add tag';

  @override
  String get entryCategoryOptionsTooltip => 'Category options';

  @override
  String get entryEditCategoryMenu => 'Edit category';

  @override
  String get entryDeleteCategoryMenu => 'Delete category';

  @override
  String get entryNoTagsYet => 'No tags yet. Tap + to add one.';

  @override
  String entryCounterDescription(String unit) {
    return 'Numeric counter (unit: $unit). Shown as [- count +] on daily logs.';
  }

  @override
  String get entryDefaultUnitCount => 'count';

  @override
  String entryDurationDescription(String unit) {
    return 'Duration tracker (unit: $unit). Logs time spent on daily logs.';
  }

  @override
  String get entryDefaultUnitMin => 'min';

  @override
  String get entrySpeechUnavailable =>
      'Speech recognition unavailable or microphone permission denied.';

  @override
  String get entrySelectMoodBeforeSaving =>
      'Please select at least one mood for today before saving.';

  @override
  String get entryDeleteEntryTitle => 'Delete Entry?';

  @override
  String entryDeleteEntryBody(String date) {
    return 'Are you sure you want to delete the entry for $date? This action cannot be undone.';
  }

  @override
  String entryCustomTimeTitle(String category) {
    return 'Custom Time: $category';
  }

  @override
  String get entryHoursLabel => 'Hours';

  @override
  String get entryMinutesLabel => 'Minutes';

  @override
  String get entrySetButton => 'Set';

  @override
  String get entryPreviousDayTooltip => 'Previous Day';

  @override
  String get entryNextDayTooltip => 'Next Day';

  @override
  String get entryEditEntryTooltip => 'Edit Entry';

  @override
  String get entryDoneEditingTooltip => 'Done Editing';

  @override
  String get entryDeleteEntryTooltip => 'Delete Entry';

  @override
  String get entrySaveEntryTooltip => 'Save Entry';

  @override
  String entryCheckInsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count check-ins',
      one: '1 check-in',
    );
    return '$_temp0';
  }

  @override
  String get entryHabitsTitle => 'Habits';

  @override
  String get entryNotesTitle => 'Notes';

  @override
  String get entryResetButton => 'Reset';

  @override
  String get entryNoCategoriesTitle => 'No categories set up yet';

  @override
  String get entryNoCategoriesSubtitle =>
      'Go to Settings > Tags & Categories to import minimal templates or create your own custom categories.';

  @override
  String get entryListening => 'Listening...';

  @override
  String get entryDictate => 'Dictate';

  @override
  String get entryWrite => 'Write';

  @override
  String get entryPreview => 'Preview';

  @override
  String get entryNoNotesPreview =>
      'No notes entered yet. Tap Write above to add Markdown notes.';

  @override
  String get entryNotesHint =>
      'Add reflections or details...\nUse the toolbar above for formatting!';

  @override
  String get entryWeeklyGoal => 'Weekly Goal';

  @override
  String get entryDailyGoal => 'Daily Goal';

  @override
  String get entryHealthSleep => 'Sleep';

  @override
  String get entryHealthDeepPrefix => 'D';

  @override
  String get entryHealthRemPrefix => 'R';

  @override
  String get entryHealthSteps => 'Steps';

  @override
  String get entryHealthActive => 'Active';

  @override
  String get entryHealthRestingHr => 'Resting HR';

  @override
  String get entryHealthHrvRmssd => 'HRV RMSSD';

  @override
  String get entryHealthSummaryTitle => 'Health Summary';

  @override
  String get entryNoTagsSelected => 'No tags selected. Tap + to pick.';

  @override
  String get entryKcalUnit => 'kcal';

  @override
  String get entryBpmUnit => 'bpm';

  @override
  String get entryMsUnit => 'ms';

  @override
  String get entryImportFileTooLarge =>
      'Selected backup file is too large (maximum allowed size is 25 MB).';

  @override
  String get entryImportCompleteTitle => 'Import Complete';

  @override
  String entryImportSuccessCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Successfully imported $count entries!',
      one: 'Successfully imported 1 entry!',
    );
    return '$_temp0';
  }

  @override
  String get entryOkButton => 'OK';

  @override
  String get entryImportDataTitle => 'Import data';

  @override
  String get entryImportFailedTitle => 'Import Failed';

  @override
  String get entryBackToSettings => 'Back to Settings';

  @override
  String get entryReadingFile => 'Reading file...';

  @override
  String get entryFinished => 'Finished!';

  @override
  String get entryImportingData => 'Importing data';

  @override
  String get entryTodayLabel => 'today';

  @override
  String get entryHasNotesLabel => 'has notes';

  @override
  String get entryNotLoggedLabel => 'not logged';

  @override
  String entryDayCellLoggedSemantics(String date, String todayPart, String mood,
      String scores, String notesPart) {
    return '$date$todayPart, mood $mood ($scores)$notesPart';
  }

  @override
  String entryDayCellEmptySemantics(String date, String todayPart) {
    return '$date$todayPart, not logged';
  }

  @override
  String entryMoodEvolutionSemantics(String items) {
    return 'Mood evolution timeline: $items';
  }

  @override
  String entryMoodEvolutionItem(String mood, int score) {
    return '$mood ($score of 5)';
  }

  @override
  String entryReleaseToLog(String mood) {
    return 'Release to log: $mood';
  }

  @override
  String get entryTapOrDragMood => 'Tap or drag to log your first mood';

  @override
  String get entryTimeLabel => 'Time';

  @override
  String get entryLowerMoodTooltip => 'Lower mood';

  @override
  String get entryHigherMoodTooltip => 'Higher mood';

  @override
  String get entryRemoveCheckInTooltip => 'Remove check-in';

  @override
  String get entryMarkdownBoldTooltip => 'Bold (**text**)';

  @override
  String get entryMarkdownBoldPlaceholder => 'bold';

  @override
  String get entryMarkdownItalicTooltip => 'Italic (*text*)';

  @override
  String get entryMarkdownItalicPlaceholder => 'italic';

  @override
  String get entryMarkdownStrikeTooltip => 'Strikethrough (~~text~~)';

  @override
  String get entryMarkdownStrikePlaceholder => 'strikethrough';

  @override
  String get entryMarkdownBulletTooltip => 'Bullet List (- item)';

  @override
  String get entryMarkdownNumberedTooltip => 'Numbered List (1. item)';

  @override
  String get entryPreviousMonthTooltip => 'Previous Month';

  @override
  String get entryNextMonthTooltip => 'Next Month';

  @override
  String entryMonthLoggedCount(int logged, int total) {
    return '$logged/$total logged';
  }

  @override
  String get entryAddMoodCheckIn => 'Add Mood Check-In';

  @override
  String get entryHowAreYouFeeling => 'How are you feeling?';

  @override
  String get entryFullEditor => 'Full Editor';

  @override
  String entryLogMoodSemantics(String mood, int value) {
    return 'Log mood $mood, $value out of 5';
  }

  @override
  String get entryQuickNoteHint =>
      'Optional quick note (then tap a mood above)...';

  @override
  String get entryOnThisDayTitle => 'On This Day';

  @override
  String entryMemoriesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count memories from previous years',
      one: '1 memory from a previous year',
    );
    return '$_temp0';
  }

  @override
  String entryYearsAgo(int years) {
    String _temp0 = intl.Intl.pluralLogic(
      years,
      locale: localeName,
      other: '$years years ago',
      one: '1 year ago',
    );
    return '$_temp0';
  }

  @override
  String get entrySelectingBackupFile => 'Selecting backup file...';

  @override
  String entryImportError(String error) {
    return 'Import error: $error';
  }

  @override
  String get entryLoadingStarterTemplates => 'Loading starter templates...';

  @override
  String entryLoadedStarterTags(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Loaded $count starter tags & categories!',
      one: 'Loaded 1 starter tag & category!',
    );
    return '$_temp0';
  }

  @override
  String entryErrorLoadingTemplates(String error) {
    return 'Error loading templates: $error';
  }

  @override
  String get entryWelcomeTitle => 'Welcome to Pawsitive';

  @override
  String get entryOnboardingSubtitle =>
      'How would you like to set up your tracker?';

  @override
  String get entryProcessing => 'Processing...';

  @override
  String get entryImportBackupTitle => 'Import Backup File';

  @override
  String get entryImportBackupSubtitle =>
      'Restore a JSON backup from other apps or previous history.';

  @override
  String get entryLoadStarterTitle => 'Load Starter Templates';

  @override
  String get entryLoadStarterSubtitle =>
      'Start with minimal emotions, daily routines & self-care tags.';

  @override
  String get entryStartBlankTitle => 'Start Blank';

  @override
  String get entryStartBlankSubtitle =>
      'Clean slate. Create custom categories and tags on the fly.';

  @override
  String entryFailedAddPhoto(String error) {
    return 'Failed to add photo: $error';
  }

  @override
  String get entryAddMemoryPhoto => 'Add Memory Photo';

  @override
  String get entryTakePhotoCamera => 'Take Photo (Camera)';

  @override
  String get entryChooseFromGallery => 'Choose from Gallery';

  @override
  String get entryPhotosMemoriesTitle => 'Photos & Memories';

  @override
  String get entryAddUpTo4Photos => 'Add up to 4 photos to this day';

  @override
  String get entryDeletePhotoTooltip => 'Delete Photo';

  @override
  String get entryAddButton => 'Add';

  @override
  String get entryAddNewTagTooltip => 'Add new tag';

  @override
  String get entryDoneButton => 'Done';

  @override
  String entrySearchTagsHint(int count) {
    return 'Search $count tags...';
  }

  @override
  String entryNoTagsMatching(String query) {
    return 'No tags matching \"$query\".\nTap + to create it!';
  }

  @override
  String get entryNoTagsCreatedYet => 'No tags created yet.\nTap + to add one!';

  @override
  String get entryMicUnavailable =>
      'Microphone permission or recording unavailable on this device.';

  @override
  String get entryAudioPlayError =>
      'Unable to play audio memo (unlock E2EE vault or check connection).';

  @override
  String get entryMemoTranscriptTitle => 'Memo Transcript';

  @override
  String get entryMemoTranscriptHint => 'Add a short note or transcript...';

  @override
  String get entryVoiceMemosTitle => 'Voice Memos';

  @override
  String entryStopWithDuration(String duration) {
    return 'Stop ($duration)';
  }

  @override
  String get entryRecordButton => 'Record';

  @override
  String get entryRecordingMemo => 'Recording audio memo...';

  @override
  String get entryNoVoiceMemos =>
      'No voice memos yet. Tap Record to capture a quick reflection.';

  @override
  String get entryStopPlaybackTooltip => 'Stop playback';

  @override
  String get entryPlayMemoTooltip => 'Play memo';

  @override
  String entryAudioMemoWithDuration(String duration) {
    return 'Audio memo · $duration';
  }

  @override
  String get entryEditTranscriptTooltip => 'Edit transcript';

  @override
  String get entryDeleteMemoTooltip => 'Delete memo';

  @override
  String get setAAppLockTitle => 'Pawsitive is Locked';

  @override
  String get setAAppLockSubtitle =>
      'Biometric security is enabled to keep your personal journal and memories safe.';

  @override
  String get setAAppLockUnlockButton => 'Unlock Now';

  @override
  String get setAPaletteCreateTitle => 'Create Custom Palette';

  @override
  String get setAPaletteNameLabel => 'Palette Name';

  @override
  String get setAPaletteNameHint => 'e.g. Dreamy Twilight, Matcha Glow';

  @override
  String get setAPaletteSelectMood => 'Select a mood to change its color:';

  @override
  String get setAPaletteLivePreview => 'Live Preview';

  @override
  String setAPalettePickColor(String mood, int index) {
    return 'Pick color for $mood (#$index):';
  }

  @override
  String get setAPaletteSaveButton => 'Save Palette';

  @override
  String get setAMoodVeryBad => 'Very Bad';

  @override
  String get setAMoodBad => 'Bad';

  @override
  String get setAMoodNeutral => 'Neutral';

  @override
  String get setAMoodGood => 'Good';

  @override
  String get setAMoodVeryGood => 'Very Good';

  @override
  String get setAMoodShortVeryBad => 'Bad';

  @override
  String get setAMoodShortBad => 'Bad';

  @override
  String get setAMoodShortNeutral => 'Neutral';

  @override
  String get setAMoodShortGood => 'Good';

  @override
  String get setAMoodShortVeryGood => 'Good';

  @override
  String get setAE2eeEnableTitle => 'Enable E2EE Vault';

  @override
  String get setAE2eeEnableDesc =>
      'Choose a strong passphrase (minimum 8 characters). Save this passphrase securely — the server cannot recover your journal without it or your recovery kit.';

  @override
  String get setAE2eePassphraseLabel => 'Passphrase';

  @override
  String get setAE2eeConfirmPassphraseLabel => 'Confirm Passphrase';

  @override
  String get setAE2eePassphraseTooShort =>
      'Passphrase must be at least 8 characters';

  @override
  String get setAE2eePassphraseMismatch => 'Passphrases do not match';

  @override
  String get setAE2eeCreatedSynced => 'E2EE Vault created and synced!';

  @override
  String setAE2eeEnableFailed(String error) {
    return 'Failed to enable vault: $error';
  }

  @override
  String get setAE2eeEnableButton => 'Enable';

  @override
  String get setAE2eeUnlockTitle => 'Unlock E2EE Vault';

  @override
  String get setAE2eeUnlockDesc =>
      'Enter your vault passphrase to unlock your journal on this device:';

  @override
  String get setAE2eeUnlockedSyncing => 'Vault unlocked! Synchronizing...';

  @override
  String get setAE2eeUnlockFailed =>
      'Incorrect passphrase or unable to reach server';

  @override
  String get setAE2eeUnlockButton => 'Unlock';

  @override
  String get setAE2eeLinkTitle => 'Link Vault with Recovery Kit';

  @override
  String get setAE2eeLinkDesc =>
      'Paste your Recovery Kit JSON downloaded from the Web Dashboard or another device, and enter the vault passphrase:';

  @override
  String get setAE2eeRecoveryKitJsonLabel => 'Recovery Kit JSON';

  @override
  String get setAE2eeLinkedSyncing => 'Vault linked and unlocked! Syncing...';

  @override
  String get setAE2eeLinkFailed =>
      'Failed to unlock with provided kit/passphrase';

  @override
  String get setAE2eeLinkButton => 'Link & Unlock';

  @override
  String get setAE2eeRecoveryKitTitle => 'Recovery Kit';

  @override
  String get setAE2eeRecoveryKitDesc =>
      'Save this JSON snippet in a password manager or secure notes:';

  @override
  String get setAE2eeCopyJson => 'Copy JSON';

  @override
  String get setAE2eeRecoveryKitCopied => 'Recovery kit copied to clipboard';

  @override
  String get setAE2eeRecoveryKitLoadFailed =>
      'Unable to load recovery kit from server';

  @override
  String get setAE2eeScreenTitle => 'End-to-End Encryption';

  @override
  String get setAE2eeStatusUnlockedTitle => 'Vault Unlocked & Active';

  @override
  String get setAE2eeStatusLockedTitle => 'Vault Locked';

  @override
  String get setAE2eeStatusInactiveTitle => 'Vault Inactive';

  @override
  String get setAE2eeStatusUnlockedDesc =>
      'Zero-knowledge encryption (AES-256-GCM). Your journal notes, moods, photos, tags, categories, and reminders are encrypted on-device before syncing.';

  @override
  String get setAE2eeStatusLockedDesc =>
      'An E2EE vault exists on the server for your account, but is locked on this phone. Unlock with your passphrase to resume cloud sync.';

  @override
  String get setAE2eeStatusInactiveDesc =>
      'End-to-End Encryption is not enabled yet. Enable it to wrap all synced journal data with a passphrase only you know.';

  @override
  String get setAE2eeBadgeActive => 'AES-256-GCM Active';

  @override
  String get setAE2eeBadgeLocked => 'Requires Passphrase / Kit';

  @override
  String get setAE2eeBadgePlaintext => 'Plaintext Sync';

  @override
  String get setAE2eeLinkExistingButton => 'Link Existing Vault';

  @override
  String get setAE2eeUnlockVaultButton => 'Unlock Vault';

  @override
  String get setAE2eeUnlockWithKitButton => 'Unlock with Recovery Kit';

  @override
  String get setAE2eeExportKitButton => 'Export / View Recovery Kit';

  @override
  String get setAE2eeLockDeviceButton => 'Lock Vault on this Device';

  @override
  String get setAE2eeLockedSnackbar => 'Vault locked on this device.';

  @override
  String get setASyncStatusReady => 'Ready';

  @override
  String get setASyncStatusFull => 'Running full sync...';

  @override
  String get setASyncStatusDelta => 'Syncing delta...';

  @override
  String get setASyncStatusComplete => 'Sync complete';

  @override
  String get setASyncStatusFailed => 'Sync failed';

  @override
  String get setASyncStatusError =>
      'Sync error — check connection and settings';

  @override
  String get setASyncInvalidUrl =>
      'Server URL must start with https:// (or http:// for local LAN).';

  @override
  String get setASyncHttpsEnforced =>
      'HTTPS is enforced by default. Enable \"Allow insecure HTTP (LAN)\" below to connect over cleartext http://.';

  @override
  String get setASyncCredentialsSaved => 'Cloud Sync credentials saved';

  @override
  String get setASyncEnterUrlFirst => 'Please enter your Server URL first.';

  @override
  String get setASyncEnterTokenFirst =>
      'Please enter your Auth Token / API Key.';

  @override
  String get setASyncFullComplete =>
      'Full sync complete! All entries and settings synchronized.';

  @override
  String get setASyncDeltaComplete => 'Sync successful! Entries updated.';

  @override
  String get setASyncEnterUrlBeforeOAuth =>
      'Enter your Server URL before starting OAuth sign-in.';

  @override
  String get setASyncOAuthTitle => 'OAuth2 PKCE Sign-In';

  @override
  String get setASyncIdentityProvider => 'Identity Provider';

  @override
  String get setASyncLaunchBrowser => 'Launch Browser Sign-In';

  @override
  String get setASyncOAuthPasteDesc =>
      'Complete sign-in in your browser, then paste the callback URL or authorization code below:';

  @override
  String get setASyncCallbackLabel => 'Callback URL or Code';

  @override
  String get setASyncOAuthSuccess => 'Signed in via OAuth2 PKCE!';

  @override
  String get setASyncOAuthFailed =>
      'Code exchange failed. Check code and try again.';

  @override
  String get setASyncCompleteSignIn => 'Complete Sign-In';

  @override
  String get setASyncQuickLoginTitle => 'QR / Quick-Login Payload';

  @override
  String get setASyncQuickLoginDesc =>
      'Scan a Pawsitive Quick-Login QR code or paste its pawsitive://login URI or JSON payload below:';

  @override
  String get setASyncQuickLoginLabel => 'Quick-Login URI or JSON';

  @override
  String get setASyncQuickLoginInvalid =>
      'Unrecognized QR / quick-login payload.';

  @override
  String get setASyncQuickLoginInsecure =>
      'Payload uses cleartext http://. Enable \"Allow insecure HTTP (LAN)\" first.';

  @override
  String get setASyncApply => 'Apply';

  @override
  String get setASyncNeverSynced => 'Never synced';

  @override
  String setASyncConnectedServer(String version) {
    return 'Connected · Server v$version';
  }

  @override
  String get setASyncLocalOffline => 'Local / Offline';

  @override
  String setASyncLastSync(String time) {
    return 'Last sync: $time';
  }

  @override
  String get setASyncTestHealthTooltip => 'Test server health';

  @override
  String get setASyncCleartextWarning =>
      'Cleartext HTTP / WS detected. Tokens and metadata are only protected by TLS when using https://. Only use http:// on a trusted private LAN.';

  @override
  String get setASyncInsecureOptInInfo =>
      'Insecure HTTP / WS opt-in is enabled for private LAN servers. Prefer https:// whenever available.';

  @override
  String get setASyncServerConfig => 'Server Configuration';

  @override
  String get setASyncServerUrlLabel => 'Server URL';

  @override
  String get setASyncPatLabel => 'Personal Access Token (paw_pat_...)';

  @override
  String get setASyncAllowInsecureTitle =>
      'Allow insecure HTTP / WS (LAN only)';

  @override
  String get setASyncAllowInsecureSubtitle =>
      'Required only for self-hosted local network servers without TLS';

  @override
  String get setASyncNowButton => 'Sync Now';

  @override
  String get setASyncForceFullButton => 'Force Full Re-Sync';

  @override
  String get setASyncQrQuickLoginButton => 'QR Quick-Login';

  @override
  String get setASyncPatsSessionsTitle => 'PATs & Active Sessions';

  @override
  String get setASyncPatsSessionsSubtitle =>
      'Create/revoke scoped API tokens and sign out other sessions';

  @override
  String get setASecNever => 'Never';

  @override
  String get setASecNewPatTitle => 'New Personal Access Token';

  @override
  String get setASecTokenLabel => 'Token Label';

  @override
  String get setASecTokenHint => 'e.g. Pixel 9 Sync or Backup Script';

  @override
  String get setASecPermissionsScopes => 'Permissions (Scopes)';

  @override
  String get setAScopeDiarySyncLabel => 'Diary Sync';

  @override
  String get setAScopeDiarySyncDesc =>
      'Full two-way sync for entries, photos, tags, settings & E2EE slots';

  @override
  String get setAScopeDiaryReadLabel => 'Diary Read-Only';

  @override
  String get setAScopeDiaryReadDesc =>
      'Read-only access to entries, tags, photos & E2EE slots';

  @override
  String get setAScopeTelemetryWriteLabel => 'Telemetry Write';

  @override
  String get setAScopeTelemetryWriteDesc =>
      'Ingest live wearable heart rate & sensor telemetry';

  @override
  String get setAScopeTelemetryReadLabel => 'Telemetry Read';

  @override
  String get setAScopeTelemetryReadDesc =>
      'Read live & historical heart rate data';

  @override
  String get setAScopeBackupExportLabel => 'Backup Export';

  @override
  String get setAScopeBackupExportDesc =>
      'Export encrypted account backup snapshots';

  @override
  String get setAScopeFullAccessLabel => 'Full Access (*)';

  @override
  String get setAScopeFullAccessDesc =>
      'Full administrative account access including token management';

  @override
  String get setASecExpiration => 'Expiration';

  @override
  String get setASecExpiry30Days => '30 days';

  @override
  String get setASecExpiry90Days => '90 days';

  @override
  String get setASecExpiry1Year => '1 year';

  @override
  String get setASecExpiryNever => 'Never expires';

  @override
  String get setASecEnterLabelAndScope =>
      'Enter a label and choose at least one scope.';

  @override
  String setASecTokenCreateFailed(String error) {
    return 'Token creation failed: $error';
  }

  @override
  String get setASecCreate => 'Create';

  @override
  String get setASecTokenCreatedTitle => 'Token Created';

  @override
  String get setASecTokenCreatedDesc =>
      'Copy this token now — for your security it will never be shown again:';

  @override
  String get setASecCopyToken => 'Copy Token';

  @override
  String get setASecTokenCopied => 'Token copied to clipboard';

  @override
  String get setASecDone => 'Done';

  @override
  String setASecRevokeTokenTitle(String name) {
    return 'Revoke \"$name\"?';
  }

  @override
  String get setASecRevokeTokenDesc =>
      'Any device or script using this Personal Access Token will immediately lose access.';

  @override
  String get setASecRevoke => 'Revoke';

  @override
  String setASecTokenRevoked(String name) {
    return 'Revoked token \"$name\"';
  }

  @override
  String get setASecRevokeAllTitle => 'Revoke All Active Sessions?';

  @override
  String get setASecRevokeAllDesc =>
      'This signs out all browser and mobile OAuth sessions immediately. Scoped Personal Access Tokens remain active until individually revoked.';

  @override
  String get setASecRevokeAll => 'Revoke All';

  @override
  String setASecRevokedSessionsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Revoked $count active sessions.',
      one: 'Revoked 1 active session.',
    );
    return '$_temp0';
  }

  @override
  String setASecRevokeSessionsFailed(String error) {
    return 'Failed to revoke sessions: $error';
  }

  @override
  String get setASecScreenTitle => 'Tokens & Sessions';

  @override
  String get setASecRefreshTooltip => 'Refresh tokens and sessions';

  @override
  String get setASecPatsTitle => 'Personal Access Tokens';

  @override
  String get setASecNewTokenButton => 'New Token';

  @override
  String get setASecNoTokens => 'No Personal Access Tokens created yet.';

  @override
  String setASecTokenSubtitle(String prefix, String scopes, String lastUsed) {
    return '$prefix… · $scopes\nLast used: $lastUsed';
  }

  @override
  String get setASecRevokedChip => 'Revoked';

  @override
  String get setASecRevokeTokenTooltip => 'Revoke token';

  @override
  String get setASecActiveSessionsTitle => 'Active Sessions';

  @override
  String get setASecNoSessions => 'No active refresh sessions reported.';

  @override
  String setASecSessionSubtitle(String created, String expires) {
    return 'Created: $created\nExpires: $expires';
  }

  @override
  String get setABackupExportedTitle => 'Backup Exported';

  @override
  String setABackupSavedSize(String sizeKb) {
    return 'Your Pawsitive backup file has been saved ($sizeKb KB):';
  }

  @override
  String get setABackupShareHint =>
      'You can share this backup or save a copy to your device storage.';

  @override
  String get setABackupShare => 'Share';

  @override
  String get setABackupShareUnavailable =>
      'Share sheet unavailable; copy file path instead';

  @override
  String get setABackupCopyPath => 'Copy Path';

  @override
  String get setABackupPathCopied => 'File path copied to clipboard';

  @override
  String get setABackupOk => 'OK';

  @override
  String get setABackupSavedV2 => 'Full V2 backup saved to chosen location!';

  @override
  String get setABackupSavedV1 => 'Legacy V1 JSON backup saved!';

  @override
  String setABackupExportError(String error) {
    return 'Export error: $error';
  }

  @override
  String get setABackupTitle => 'Backup & Restore';

  @override
  String get setABackupPortableTitle => 'Portable JSON Backups';

  @override
  String get setABackupPortableDesc =>
      'Import or export your complete journal, moods, tags, habits, and categories as standard JSON files.';

  @override
  String get setABackupImportButton => 'Pick & Import Backup File';

  @override
  String setABackupImportError(String error) {
    return 'Import error: $error';
  }

  @override
  String get setABackupExportV2Button => 'Export Full Backup (V2)';

  @override
  String get setABackupExportV1Button => 'Export Standard JSON (Legacy V1)';

  @override
  String get setABackupSetupWizardTitle => 'Initial Setup Wizard';

  @override
  String get setABackupSetupWizardSubtitle =>
      'Re-import starter categories and mood templates';

  @override
  String setAAppearanceDeletePaletteTitle(String name) {
    return 'Delete \"$name\"?';
  }

  @override
  String get setAAppearanceDeletePaletteDesc =>
      'Are you sure you want to delete this custom palette?';

  @override
  String get setAAppearanceThemeMode => 'Theme Mode';

  @override
  String get setAAppearanceThemeSystem => 'System default';

  @override
  String get setAAppearanceThemeSystemDesc => 'Follow device settings';

  @override
  String get setAAppearanceThemeLight => 'Light';

  @override
  String get setAAppearanceThemeLightDesc => 'Clean bright layout';

  @override
  String get setAAppearanceThemeDark => 'Dark';

  @override
  String get setAAppearanceThemeDarkDesc => 'Material dark theme';

  @override
  String get setAAppearanceThemeAmoled => 'AMOLED';

  @override
  String get setAAppearanceThemeAmoledDesc =>
      'Pure black (#000000) for OLED battery saving';

  @override
  String get setAAppearancePalettesTitle => 'Mood Color Palettes';

  @override
  String get setAAppearanceNewPalette => 'New Palette';

  @override
  String get setAAppearanceCustomPalettes => 'Your Custom Palettes';

  @override
  String get setAAppearanceBuiltinPalettes => 'Built-in Palettes';

  @override
  String get setAAppearanceDeletePaletteTooltip => 'Delete custom palette';

  @override
  String get setBBiometricsUnavailable =>
      'Biometrics unavailable on this device.';

  @override
  String get setBAuthReasonEnable =>
      'Authenticate to enable Pawsitive app lock';

  @override
  String get setBAuthFailedNotEnabled =>
      'Authentication failed. App lock was not enabled.';

  @override
  String get setBAuthReasonDisable =>
      'Authenticate to disable Pawsitive app lock';

  @override
  String get setBAuthFailedRemainsEnabled =>
      'Authentication failed. App lock remains enabled.';

  @override
  String get setBLockEnabled => 'Biometric App Lock enabled';

  @override
  String get setBLockDisabled => 'Biometric App Lock disabled';

  @override
  String get setBPrivacyEnabledIos => 'App Switcher privacy screen enabled';

  @override
  String get setBScreenshotsBlocked => 'Screenshots & Recents preview blocked';

  @override
  String get setBPrivacyDisabledIos => 'App Switcher privacy screen disabled';

  @override
  String get setBScreenshotsAllowed => 'Screenshots & Recents preview allowed';

  @override
  String get setBHealthInstallUpdate =>
      'Please install or update Health Connect from the Play Store';

  @override
  String setBHealthNotAvailable(String platform) {
    return '$platform is not available on this device';
  }

  @override
  String setBHealthPermissionsDenied(String platform) {
    return '$platform permissions were not granted';
  }

  @override
  String setBHealthAutoImportDisabled(String platform) {
    return '$platform auto-import disabled';
  }

  @override
  String setBHealthImported(
      int daysWithData, String platform, int entriesUpdated) {
    return 'Imported ${daysWithData}d from $platform ($entriesUpdated updated)';
  }

  @override
  String setBHealthNoRecords(String platform, int days) {
    return 'No $platform records found in last $days days';
  }

  @override
  String setBHealthReadFailed(String platform) {
    return 'Failed to read $platform data';
  }

  @override
  String get setBImportHistoryTitle => 'Import health history';

  @override
  String get setBLast7Days => 'Last 7 days';

  @override
  String get setBLast30Days => 'Last 30 days';

  @override
  String get setBLast30DaysHint => 'Recommended for first sync';

  @override
  String get setBLast90Days => 'Last 90 days';

  @override
  String get setBLast90DaysHint => 'Backfill 3 months of sleep, steps & HR';

  @override
  String get setBHealthUpdateRequired => 'Health Connect app update required';

  @override
  String get setBHealthDescIos =>
      'Apple Health syncs steps, sleep & heart rate on iPhone';

  @override
  String get setBHealthDescAndroid =>
      'Health Connect is not installed on this Android device';

  @override
  String get setBHealthOptIn =>
      'Opt in to import sleep, steps & resting heart rate';

  @override
  String get setBHealthReady => 'Enabled · Tap Sync now to import';

  @override
  String setBHealthLastImport(String dateTime) {
    return 'Last import $dateTime';
  }

  @override
  String get setBThemeSystem => 'System';

  @override
  String get setBThemeLight => 'Light';

  @override
  String get setBThemeDark => 'Dark';

  @override
  String get setBThemeAmoled => 'AMOLED';

  @override
  String get setBNotConfigured => 'Not configured';

  @override
  String get setBConfiguredNeverSynced => 'Configured · Never synced';

  @override
  String setBSyncedAt(String dateTime) {
    return 'Synced $dateTime';
  }

  @override
  String get setBPersonalization => 'Personalization';

  @override
  String get setBDailyReminders => 'Daily Reminders';

  @override
  String setBActiveReminders(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count active reminders',
      one: '1 active reminder',
    );
    return '$_temp0';
  }

  @override
  String get setBOff => 'Off';

  @override
  String get setBSyncSecurity => 'Sync & Security';

  @override
  String get setBVaultUnlocked => 'Unlocked';

  @override
  String get setBVaultLocked => 'Locked · Tap to unlock';

  @override
  String get setBVaultOff => 'Off · Tap to encrypt sync';

  @override
  String get setBE2ee => 'End-to-End Encryption';

  @override
  String get setBTokensSessions => 'Tokens & Sessions';

  @override
  String get setBTokensSessionsSubtitle =>
      'API keys, OAuth2 apps, active devices';

  @override
  String get setBBiometricLock => 'Biometric App Lock';

  @override
  String get setBBiometricLockSubtitle =>
      'Require fingerprint or Face ID on launch';

  @override
  String get setBPrivacyScreen => 'App Switcher Privacy Screen';

  @override
  String get setBBlockScreenshots => 'Block Screenshots';

  @override
  String get setBPrivacyScreenSubtitleIos =>
      'Hide journal content in iOS app switcher';

  @override
  String get setBBlockScreenshotsSubtitle =>
      'Hide sensitive entries in Recents & screenshots';

  @override
  String get setBData => 'Data';

  @override
  String get setBImportHealthData => 'Import health data';

  @override
  String get setBImportHealthDataSubtitle => 'Tap to choose 7, 30, or 90 days';

  @override
  String get setBSyncNow => 'Sync now';

  @override
  String get setBBackupRestore => 'Backup & Restore';

  @override
  String get setBBackupRestoreSubtitle =>
      'Export encrypted or plaintext JSON archives';

  @override
  String get setBCheckingServer => 'Checking server...';

  @override
  String get setBOfflineMode => 'Offline / Standalone Mode';

  @override
  String setBServerMatched(String version) {
    return 'Server v$version · Matched';
  }

  @override
  String setBServerCompatible(String version) {
    return 'Server v$version · Compatible';
  }

  @override
  String setBServerMismatched(String version) {
    return 'Server v$version · Update App';
  }

  @override
  String setBAppVersion(String version, String build) {
    return 'App v$version ($build)';
  }

  @override
  String setBProtocol(String protocol) {
    return 'Protocol v$protocol';
  }

  @override
  String get setBDaysDaily => 'Daily';

  @override
  String get setBDaysWeekdays => 'Weekdays';

  @override
  String get setBDaysWeekends => 'Weekends';

  @override
  String get setBWeekdayMon => 'Mon';

  @override
  String get setBWeekdayTue => 'Tue';

  @override
  String get setBWeekdayWed => 'Wed';

  @override
  String get setBWeekdayThu => 'Thu';

  @override
  String get setBWeekdayFri => 'Fri';

  @override
  String get setBWeekdaySat => 'Sat';

  @override
  String get setBWeekdaySun => 'Sun';

  @override
  String get setBWeekdayInitialMon => 'M';

  @override
  String get setBWeekdayInitialTue => 'T';

  @override
  String get setBWeekdayInitialWed => 'W';

  @override
  String get setBWeekdayInitialThu => 'T';

  @override
  String get setBWeekdayInitialFri => 'F';

  @override
  String get setBWeekdayInitialSat => 'S';

  @override
  String get setBWeekdayInitialSun => 'S';

  @override
  String get setBExactAlarmsEnabled =>
      'Exact alarms enabled — reminders will arrive right on time.';

  @override
  String setBReminderSetFor(String time) {
    return 'Reminder set for $time';
  }

  @override
  String get setBReminderDisabled => 'Reminder disabled';

  @override
  String get setBDeleteReminderTitle => 'Delete Reminder?';

  @override
  String setBDeleteReminderConfirm(String time) {
    return 'Delete reminder for $time?';
  }

  @override
  String get setBReminderDeleted => 'Reminder deleted';

  @override
  String setBReminderCreatedFor(String time) {
    return 'Reminder created for $time';
  }

  @override
  String get setBReminderUpdated => 'Reminder updated';

  @override
  String get setBSendTestNotification => 'Send Test Notification';

  @override
  String get setBTestNotificationSent =>
      'Test notification sent! Check your notification shade.';

  @override
  String get setBAddReminder => 'Add Reminder';

  @override
  String get setBNoActiveReminders => 'No active reminders';

  @override
  String get setBRemindersInfoBody =>
      'Reminders help keep your daily tracking streak alive. Tapping a reminder opens that exact day in Edit Mode — even after midnight.';

  @override
  String get setBPreventDelayedReminders => 'Prevent delayed reminders';

  @override
  String get setBExactAlarmsDesc =>
      'Allow exact alarms so Android delivers reminders on time instead of batching them in Doze mode.';

  @override
  String get setBEnable => 'Enable';

  @override
  String get setBStreakNudgeTitle => 'Evening Streak-at-Risk Nudge';

  @override
  String get setBStreakNudgeSubtitle =>
      'Gentle 9:30 PM reminder if your active streak has no check-in yet';

  @override
  String get setBNoRemindersConfigured => 'No reminders configured';

  @override
  String get setBNoRemindersHint =>
      'Tap \"Add Reminder\" below to schedule your first reminder.';

  @override
  String get setBSmartSkip => 'Smart Skip';

  @override
  String get setBReminderDefaultMsg => 'How was your day today?';

  @override
  String get setBReminderPreset2 => 'Time to log your mood!';

  @override
  String get setBReminderPreset3 => 'Take a moment to reflect on your day ✨';

  @override
  String get setBReminderPreset4 => 'How are you feeling right now?';

  @override
  String get setBEditDailyReminder => 'Edit Daily Reminder';

  @override
  String get setBNewDailyReminder => 'New Daily Reminder';

  @override
  String get setBReminderTime => 'Reminder Time';

  @override
  String get setBChange => 'Change';

  @override
  String get setBRepeatDays => 'Repeat Days';

  @override
  String get setBSkipIfLoggedTitle => 'Skip if already logged today';

  @override
  String get setBSkipIfLoggedSubtitle =>
      'Auto-dismisses today\'s reminder once you log a mood';

  @override
  String get setBNotificationMessage => 'Notification Message';

  @override
  String get setBSaveChanges => 'Save Changes';

  @override
  String get setBAuthReasonAccess => 'Authenticate to access Pawsitive';

  @override
  String get setBCloudSyncComplete => 'Cloud sync complete: Entries updated';

  @override
  String setBLoggedMoodToday(String moodLabel, int score) {
    return 'Logged $moodLabel ($score/5) for today';
  }

  @override
  String get setBMoodVeryBad => 'Very Bad';

  @override
  String get setBMoodBad => 'Bad';

  @override
  String get setBMoodNeutral => 'Neutral';

  @override
  String get setBMoodGood => 'Good';

  @override
  String get setBMoodVeryGood => 'Very Good';

  @override
  String get setBSyncStatusSyncing => 'Syncing';

  @override
  String get setBSyncStatusSynced => 'Synced';

  @override
  String get setBSyncStatusOffline => 'Offline';

  @override
  String get setBSyncStatusRetry => 'Retry';

  @override
  String setBSyncStatusSemantics(String label) {
    return 'Sync status: $label. Tap to sync now.';
  }

  @override
  String get setBMonthView => 'Month View';

  @override
  String get setBJumpToToday => 'Jump to Today';

  @override
  String get setBSwitchToContinuous => 'Switch to Continuous Calendar';

  @override
  String get setBSwitchToSingleMonth => 'Switch to Single Month';

  @override
  String get setBReload => 'Reload';

  @override
  String get setBDiaryTitle => 'Diary & History';

  @override
  String get setBHideFilters => 'Hide filters';

  @override
  String get setBFilterEntries => 'Filter entries';

  @override
  String get setBSearchDiaryHint => 'Search notes, tags, emotions, dates...';

  @override
  String get setBClearSearch => 'Clear search';

  @override
  String get setBClear => 'Clear';

  @override
  String get setBTags => 'Tags';

  @override
  String setBShowingEntries(int filtered, int total) {
    return 'Showing $filtered of $total entries';
  }

  @override
  String get setBNoDiaryMatchFilters =>
      'No diary entries match your current filters.';

  @override
  String get setBNoDiaryEntries => 'No diary entries logged yet.';

  @override
  String get setBClearFilters => 'Clear Filters';

  @override
  String get statScreenTitle => 'Statistics';

  @override
  String get statExportAnalyticsTooltip => 'Export analytics';

  @override
  String get statExportCsv => 'Export Analytics (CSV)';

  @override
  String get statExportJson => 'Export Analytics (JSON)';

  @override
  String get statRefreshBiometricsTooltip => 'Refresh biometrics';

  @override
  String statExportSaved(String fileName) {
    return 'Saved $fileName';
  }

  @override
  String get statExportShareTitle => 'Export Pawsitive Analytics';

  @override
  String statExported(String fileName) {
    return 'Exported $fileName';
  }

  @override
  String statExportSavedLocal(String fileName) {
    return 'Saved analytics to exports/$fileName';
  }

  @override
  String statExportFailed(String error) {
    return 'Export failed: $error';
  }

  @override
  String get statEmptyTitle => 'Log some days to unlock insights!';

  @override
  String get statEmptySubtitle =>
      'Your mood trajectory, tag drivers, habit correlations, and heart rate stats will appear here.';

  @override
  String get statRange30d => '30D';

  @override
  String get statRange90d => '90D';

  @override
  String get statRange1y => '1Y';

  @override
  String get statRangeAll => 'All';

  @override
  String get statTabOverview => 'Overview';

  @override
  String get statTabDrivers => 'Drivers';

  @override
  String get statTabHabitsHr => 'Habits & HR';

  @override
  String statCrossFilterActive(int count) {
    return 'Cross-filter active · $count matching days';
  }

  @override
  String get statCrossFilterPrompt => 'Cross-filter by tag or emotion';

  @override
  String get statClear => 'Clear';

  @override
  String get statReset => 'Reset';

  @override
  String statEmptyFilterNotice(String range) {
    return 'No logged days match the active cross-filter in $range.';
  }

  @override
  String get statAverageMood => 'Average Mood';

  @override
  String statVsPriorRange(String delta, String range) {
    return '$delta vs prior $range';
  }

  @override
  String statLoggedDaysCount(int count) {
    return '$count logged days';
  }

  @override
  String get statCurrentStreak => 'Current Streak';

  @override
  String statBestStreak(int days) {
    return 'Best streak: ${days}d';
  }

  @override
  String get statDayUnit => 'd';

  @override
  String get statConsistency => 'Consistency';

  @override
  String statOfSpanDays(int logged, int total) {
    return '$logged of $total days';
  }

  @override
  String get statVolatility => 'Volatility';

  @override
  String statIntraDaySpread(String spread) {
    return 'Intra-day spread $spread';
  }

  @override
  String get statLowerSteadier => 'Lower = steadier';

  @override
  String get statTrajectoryTitle => 'Mood Trajectory & 7d MA';

  @override
  String get statTrajectorySubtitle => 'Touch or drag to inspect exact days';

  @override
  String get statLegend7dMa => '7d MA';

  @override
  String get statTrajectoryEmpty =>
      'Log at least 2 days in this window to view trajectory.';

  @override
  String get statWeekdayRhythmTitle => 'Weekday Rhythm';

  @override
  String get statWeekdayRhythmSubtitle =>
      'Average mood score from Monday to Sunday';

  @override
  String get statMoodDistributionTitle => 'Mood Distribution';

  @override
  String get statMoodVeryBad => 'Very Bad';

  @override
  String get statMoodBad => 'Bad';

  @override
  String get statMoodNeutral => 'Neutral';

  @override
  String get statMoodGood => 'Good';

  @override
  String get statMoodVeryGood => 'Very Good';

  @override
  String get statRecapWeekly => 'Weekly';

  @override
  String get statRecapMonthly => 'Monthly';

  @override
  String statRecapDigestTitle(String period) {
    return '$period Recap Digest';
  }

  @override
  String statRecapLocalRange(String start, String end) {
    return '100% local · $start → $end';
  }

  @override
  String get statRecap7d => '7D';

  @override
  String get statRecap30d => '30D';

  @override
  String statRecapEmpty(String period) {
    return 'No entries logged in this $period window yet.';
  }

  @override
  String statRecapAvg(String avg) {
    return 'Avg $avg';
  }

  @override
  String statRecapVsPrev(String delta) {
    return '$delta vs prev';
  }

  @override
  String statRecapCheckIns(int count) {
    return '$count check-ins';
  }

  @override
  String statRecapStreak(int days) {
    return 'Streak ${days}d';
  }

  @override
  String statRecapGoals(int pct) {
    return '$pct% goals';
  }

  @override
  String get statRecapHabitTargetHit => 'Habit target hit';

  @override
  String get statRecapPeakDay => 'Peak Day';

  @override
  String get statRecapToughestDay => 'Toughest Day';

  @override
  String get statHeatmapTitle => '52-Week Mood Heatmap';

  @override
  String statHeatmapSubtitle(int count) {
    return '$count logged days over the past year';
  }

  @override
  String get statWeekdayInitialMon => 'M';

  @override
  String get statWeekdayInitialTue => 'T';

  @override
  String get statWeekdayInitialWed => 'W';

  @override
  String get statWeekdayInitialThu => 'T';

  @override
  String get statWeekdayInitialFri => 'F';

  @override
  String get statWeekdayInitialSat => 'S';

  @override
  String get statWeekdayInitialSun => 'S';

  @override
  String get statWeekdayShortMon => 'Mon';

  @override
  String get statWeekdayShortTue => 'Tue';

  @override
  String get statWeekdayShortWed => 'Wed';

  @override
  String get statWeekdayShortThu => 'Thu';

  @override
  String get statWeekdayShortFri => 'Fri';

  @override
  String get statWeekdayShortSat => 'Sat';

  @override
  String get statWeekdayShortSun => 'Sun';

  @override
  String get statTimeOfDayTitle => 'Time-of-Day Mood Curve';

  @override
  String statTimeOfDaySubtitleData(int count) {
    return 'From $count timestamped check-ins';
  }

  @override
  String get statTimeOfDaySubtitleEmpty =>
      'Check-in timestamps unlock morning-to-night mood curves';

  @override
  String get statTimeOfDayEmpty =>
      'Log new mood check-ins to record time-of-day patterns across morning, midday, afternoon, evening, and night.';

  @override
  String get statPeriodMorning => 'Morning';

  @override
  String get statPeriodMidday => 'Midday';

  @override
  String get statPeriodAfternoon => 'Afternoon';

  @override
  String get statPeriodEvening => 'Evening';

  @override
  String get statPeriodNight => 'Night';

  @override
  String statTooltipAvg(String avg) {
    return 'Avg: $avg';
  }

  @override
  String get statMoodRecoveryTitle => 'Mood Recovery & Rebound';

  @override
  String get statMoodRecoverySubtitle =>
      'Rebound from low days (≤2) to good (≥4) within 1–2 days';

  @override
  String get statMoodRecoveryNoLowDays =>
      'No low mood days (score ≤ 2) in this period — steady sailing!';

  @override
  String get statMoodRecoveryNeedFollowUp =>
      'Log follow-up days after low mood days to model your rebound rate.';

  @override
  String get statReboundRateTitle => '1–2d Rebound Rate';

  @override
  String statReboundOfLowDays(int rebounded, int total) {
    return '$rebounded of $total low days';
  }

  @override
  String get statAvgRecoveryTimeTitle => 'Avg Recovery Time';

  @override
  String statDaysValue(String days) {
    return '$days days';
  }

  @override
  String statTotalLowDays(int count) {
    return '$count total low days';
  }

  @override
  String get statTopReboundTags => 'Top Rebound-Associated Tags';

  @override
  String statTooltipMoodLine(int score, String label) {
    return 'Mood: $score/5 ($label)';
  }

  @override
  String get statSameDayImpact => 'Same-Day Impact';

  @override
  String get statNextDayLag1 => 'Next-Day (Lag-1)';

  @override
  String get statMinSampleSize => 'Min sample size';

  @override
  String get statNextDayCarryoverTitle => 'Next-Day Carryover Impact';

  @override
  String get statMoodBoostersDrainersTitle => 'Mood Boosters & Drainers';

  @override
  String statDriversSubtitle(String baseline) {
    return 'Delta from baseline ($baseline) · two-tailed p-values · n < 7 muted';
  }

  @override
  String get statDriversEmpty =>
      'Not enough repeated tags in this range yet. Lower min samples or log more days.';

  @override
  String get statTopBoosters => 'Top Boosters';

  @override
  String get statMoodDrainers => 'Mood Drainers';

  @override
  String get statFrequentTagsTitle => 'Frequent Tags & Emotions';

  @override
  String get statFrequentTagsSubtitle =>
      'Tap any chip to cross-filter all statistics';

  @override
  String get statNoTagsLogged => 'No tags logged in this period.';

  @override
  String statDriverAvgLabel(String delta, String avg, int count, String rText) {
    return '$delta (avg $avg, n=$count$rText)';
  }

  @override
  String get statCoOccurrenceTitle => 'Tag Co-Occurrence Pairs';

  @override
  String get statCoOccurrenceSubtitle =>
      'Tags & emotions most frequently logged together';

  @override
  String get statCoOccurrenceEmpty =>
      'Log days with multiple tags or emotions to reveal co-occurrence pairs.';

  @override
  String get statHabitVolumeTitle => 'Habit Volume & Mood Impact';

  @override
  String get statHabitEmpty =>
      'Create Counter or Duration habits in Settings → Tags & Categories and log days to view habit insights.';

  @override
  String get statTotalVolume => 'Total Volume';

  @override
  String statActiveDaysCount(int count) {
    return '$count active days';
  }

  @override
  String get statGoalHitRate => 'Goal Hit Rate';

  @override
  String get statCompletion => 'Completion';

  @override
  String statTargetPerPeriod(String value, String period) {
    return 'Target $value/$period';
  }

  @override
  String get statPeriodWk => 'wk';

  @override
  String get statPeriodDay => 'd';

  @override
  String statStreakAndBest(int current, int best) {
    return 'Streak ${current}d (Best ${best}d)';
  }

  @override
  String get statMoodDelta => 'Mood Delta';

  @override
  String get statNeedMoreLogsForR => 'Need more logs for r';

  @override
  String get statAvgActiveDay => 'Avg / Active Day';

  @override
  String get statDailyHabitTimeline => 'Daily Habit Timeline';

  @override
  String get statDailyPaceTarget => 'Daily Pace Target';

  @override
  String get statGoalTarget => 'Goal Target';

  @override
  String get statDosageTierTitle => 'Dosage Tier vs. Average Mood';

  @override
  String get statHeartRateMoodTitle => 'Heart Rate & Mood';

  @override
  String get statLoadingHrHistory => 'Loading daily heart rate history...';

  @override
  String get statNoHrHistory =>
      'No daily heart rate history in this range yet. Pair your Wear OS watch or BLE monitor in the Heart Rate tab.';

  @override
  String get statAvgRestingP10 => 'Avg Resting (p10)';

  @override
  String statMatchedDays(int count) {
    return '$count matched days';
  }

  @override
  String get statAvgDailyBpm => 'Avg Daily BPM';

  @override
  String statHrDaysCount(int count) {
    return '$count HR days';
  }

  @override
  String get statPeakRecorded => 'Peak Recorded';

  @override
  String statMaxInRange(String range) {
    return 'Max in $range';
  }

  @override
  String get statCardioPlusPeak => 'Cardio + Peak';

  @override
  String get statCardioThreshold => '≥120 BPM time';

  @override
  String get statDailyBpmChartTitle => 'Daily Resting / Avg / Max BPM';

  @override
  String get statLegendRest => 'Rest';

  @override
  String get statLegendAvg => 'Avg';

  @override
  String get statLegendMax => 'Max';

  @override
  String get statHrZonesTitle => 'HR Zones Breakdown (min/day)';

  @override
  String get statZoneResting => 'Resting';

  @override
  String get statZoneLight => 'Light';

  @override
  String get statZoneCardio => 'Cardio';

  @override
  String get statZonePeak => 'Peak';

  @override
  String get statZoneIdle => 'Idle';

  @override
  String get statBpmMoodScatterTitle => 'BPM × Mood Scatter & Trend';

  @override
  String get statGoalLabel => 'Goal';

  @override
  String statGoalWithVal(String val) {
    return 'Goal $val';
  }

  @override
  String statPaceWithVal(String val) {
    return 'Pace $val/d';
  }

  @override
  String statMoodScoreInline(int score) {
    return 'Mood $score/5';
  }

  @override
  String get statHabitMatrixTitle => 'Habit × Habit Correlation Matrix';

  @override
  String get statHabitMatrixSubtitle =>
      'Pairwise Pearson r with two-tailed p-values';

  @override
  String statZoneTooltip(int rest, int light, int cardio, int peak) {
    return 'Rest ${rest}m · Light ${light}m\nCardio ${cardio}m · Peak ${peak}m';
  }

  @override
  String get statScatterNeedOverlap =>
      'Need at least 2 overlapping HR + mood days.';

  @override
  String get statHealthCorrTitle => 'Sleep, Steps & HRV (RMSSD) × Mood';

  @override
  String get statHealthCorrSubtitle =>
      'Daily health telemetry correlations with two-tailed p-values';

  @override
  String get statHealthCorrEmpty =>
      'Sync Health Connect (sleep & steps) or stream HRV (RMSSD) from a BLE/Wear OS monitor to unlock wellness correlations.';

  @override
  String get statNoDataInRange => 'No data in this range';

  @override
  String get statNeed3Days => 'Need ≥3d';

  @override
  String statAvgDaysLabel(String avg, int count) {
    return 'Avg $avg · n=$count days';
  }

  @override
  String statBpmTooltip(int bpm, int mood) {
    return '$bpm bpm · Mood $mood/5';
  }

  @override
  String statBiometricsTooltip(int rest, int avg, int max) {
    return 'Rest: $rest · Avg: $avg · Max: $max';
  }

  @override
  String statSmallSampleTooltip(int n, int threshold) {
    return 'Small sample size (n=$n < $threshold)';
  }

  @override
  String statLowSampleBadge(int n) {
    return 'Low n ($n)';
  }

  @override
  String get statMetricSleepDuration => 'Sleep Duration';

  @override
  String get statMetricDailySteps => 'Daily Steps';

  @override
  String get statMetricHrvRmssd => 'HRV (RMSSD)';

  @override
  String statRecapAvgSleep(String sleep, String r) {
    return 'Avg sleep $sleep$r';
  }

  @override
  String statRecapHrvNote(int hrv, String r) {
    return 'HRV $hrv ms$r';
  }

  @override
  String get statHrTitle => 'Heart Rate';

  @override
  String get statHrRefreshTooltip => 'Refresh telemetry statistics';

  @override
  String get statHrBleSheetTitle => 'Bluetooth LE Heart Rate Monitors';

  @override
  String get statHrBleSheetSubtitle =>
      'Select your Heart Rate strap, armband, or sensor (0x180D GATT):';

  @override
  String get statHrBleScanning => 'Scanning for nearby BLE devices...';

  @override
  String get statHrBleConnect => 'Connect';

  @override
  String statHrBleConnectedSnack(String name) {
    return 'Connected to $name! Streaming live telemetry.';
  }

  @override
  String statHrBleFailedSnack(String name) {
    return 'Failed to connect to $name.';
  }

  @override
  String get statHrStatusPaused => 'Paused';

  @override
  String statHrStatusLive(String source) {
    return 'Live · $source';
  }

  @override
  String get statHrStatusOffline => 'Offline';

  @override
  String get statHrSessionMin => 'Session Min';

  @override
  String get statHrSessionAvg => 'Session Avg';

  @override
  String get statHrSessionMax => 'Session Max';

  @override
  String get statHrLiveStreamBtn => 'Live Stream';

  @override
  String get statHrDisconnectWsBtn => 'Disconnect WS';

  @override
  String get statHrPairBleBtn => 'Pair BLE';

  @override
  String statHrDisconnectBleBtn(String device) {
    return 'Disconnect $device';
  }

  @override
  String get statHrResumeBtn => 'Resume';

  @override
  String get statHrPauseBtn => 'Pause';

  @override
  String get statHrIngestionPausedSnack => 'Telemetry ingestion paused';

  @override
  String get statHrIngestionResumedSnack => 'Telemetry ingestion resumed';

  @override
  String get statHrIngestionToggleFailed =>
      'Failed to toggle pause (check server sync settings)';

  @override
  String get statHrRecoveryHigh => 'High Recovery';

  @override
  String get statHrRecoveryBalanced => 'Balanced';

  @override
  String get statHrRecoveryLow => 'Low / Strained';

  @override
  String get statHrRecoveryAwaiting => 'Awaiting RR Data';

  @override
  String get statHrHrvTitle => 'HRV & Recovery';

  @override
  String get statHrRrBeats => 'RR Beats';

  @override
  String get statHrHrvActiveHint =>
      'Live beat-to-beat variability computed on-device and auto-saved to daily health metrics.';

  @override
  String get statHrHrvEmptyHint =>
      'Pair a Bluetooth LE heart rate strap that transmits RR-intervals (0x2A37) for live HRV & recovery insights.';

  @override
  String get statHrWaveformTitle => 'Real-Time Telemetry Stream';

  @override
  String statHrSamplesCount(int count) {
    return '$count samples';
  }

  @override
  String get statHr60sWindow => '60s window';

  @override
  String get statHrWaveformEmpty =>
      'Connect Live Stream or Pair BLE to view waveform';

  @override
  String statHrWaveformSemantics(
      int count, int latest, int min, int avg, int max) {
    return 'Real-time heart rate waveform: $count samples, latest $latest BPM, session min $min, average $avg, max $max BPM';
  }

  @override
  String get statHrWindowStatsTitle => 'Window Statistics';

  @override
  String get statHr24h => '24H';

  @override
  String get statHr7d => '7D';

  @override
  String get statHr30d => '30D';

  @override
  String get statHrStatMin => 'Min';

  @override
  String get statHrStatAvg => 'Avg';

  @override
  String get statHrStatMax => 'Max';

  @override
  String get statHrStatActive => 'Active';

  @override
  String get statHrStatBurn => 'Burn';

  @override
  String get statHrPairWatchTitle => 'Pair Wear OS Watch';

  @override
  String get statHrPairWatchSubtitle =>
      'Open Pawsitive WatchApp, tap Link to get a 6-digit code, and approve it below.';

  @override
  String get statHrApproveBtn => 'Approve';

  @override
  String get statHrAutoPairBtn => 'Auto-Pair Connected Watch (Bluetooth)';

  @override
  String get statHrIdleStatus =>
      'Idle — Ready to stream or monitor live heart rate';

  @override
  String get statCoreWearUnavailable => 'Wear companion unavailable';

  @override
  String get statCoreWearPlayUnavailable => 'Wear OS Play Services unavailable';

  @override
  String get statCoreWearPushFailed => 'Wear push failed';

  @override
  String get statCoreWearConfigureUrlFirst =>
      'Configure Server URL in Cloud Sync first.';

  @override
  String get statCoreWearHttpsRequired =>
      'Server URL requires HTTPS (or enable insecure LAN HTTP opt-in).';

  @override
  String get statCoreWearUnreachable => 'Could not reach Wear OS Data Layer.';

  @override
  String statCoreWearSyncedCount(int count) {
    return 'Synced server URL to $count connected watch(es).';
  }

  @override
  String get statCoreWearQueued =>
      'Server URL queued in Wear OS Data Layer for watch.';

  @override
  String get statCoreWearSignInFirst =>
      'Sign in and configure Server URL in Cloud Sync first.';

  @override
  String get statCoreWearUrlSentGetCode =>
      'Server URL sent to watch! Tap \"Get code\" on your watch to finish pairing.';

  @override
  String get statCoreWearUrlQueuedOpenPair =>
      'Server URL queued for watch! Open watch Pair screen when connected to finish pairing.';

  @override
  String statCoreWearAutoPairedCount(int count) {
    return 'Auto-paired $count connected watch(es) with scoped telemetry token!';
  }

  @override
  String get statCoreWearAutoPairQueued =>
      'Config synced to Wear OS Data Layer — watch will auto-pair when in Bluetooth range.';

  @override
  String get statCoreTelConfigureSync =>
      'Configure Server URL & Token in Settings → Cloud Sync first';

  @override
  String get statCoreTelHttpsRequired =>
      'HTTPS/WSS is required unless insecure LAN HTTP is enabled in Cloud Sync';

  @override
  String get statCoreTelConnectingWs => 'Connecting to live server stream...';

  @override
  String get statCoreTelConnectedWs => 'Connected to live telemetry stream';

  @override
  String get statCoreTelWsError =>
      'Live WebSocket error — check server connection';

  @override
  String get statCoreTelWsDisconnected => 'Live telemetry stream disconnected';

  @override
  String statCoreTelWsFailed(String error) {
    return 'WebSocket connection failed: $error';
  }

  @override
  String get statCoreTelDisconnectedStream => 'Disconnected from live stream';

  @override
  String statCoreTelPushedBpm(int bpm) {
    return 'Pushed $bpm BPM to server';
  }

  @override
  String get statCoreTelServerPaused423 =>
      'Server telemetry ingestion is paused (HTTP 423)';

  @override
  String get statCoreTelEnter6Digit =>
      'Enter the 6-digit pairing code shown on your watch.';

  @override
  String get statCoreTelConfigureSyncPeriod =>
      'Configure Server URL & Token in Settings → Cloud Sync first.';

  @override
  String get statCoreTelWatchPaired =>
      'Watch paired! A scoped telemetry token was sent to your watch.';

  @override
  String statCoreTelPairingFailedHttp(int code) {
    return 'Pairing failed (HTTP $code). Check the code or token.';
  }

  @override
  String statCoreTelApproveFailed(String error) {
    return 'Unable to approve watch code: $error';
  }

  @override
  String get statCoreTelBlePermDenied =>
      'Bluetooth permission denied. Grant Nearby Devices permission in Settings.';

  @override
  String get statCoreTelBleUnsupported =>
      'Bluetooth LE is not supported on this device';

  @override
  String get statCoreTelBleScanning => 'Scanning for Heart Rate monitors...';

  @override
  String statCoreTelBleScanFailed(String error) {
    return 'Failed to start BLE scan: $error';
  }

  @override
  String statCoreTelBleConnecting(String name) {
    return 'Connecting to $name...';
  }

  @override
  String statCoreTelBleDisconnectedFrom(String name) {
    return 'Disconnected from $name';
  }

  @override
  String statCoreTelBleNoHrService(String name) {
    return '$name does not expose Heart Rate Service (0x180D)';
  }

  @override
  String statCoreTelBleStreaming(int bpm, String name) {
    return 'Streaming $bpm BPM from $name';
  }

  @override
  String statCoreTelBleConnected(String name) {
    return 'Connected to $name — Streaming 0x180D GATT';
  }

  @override
  String statCoreTelBleConnFailed(String error) {
    return 'Connection failed: $error';
  }

  @override
  String get statCoreTelBleMonitorDisconnected =>
      'BLE Heart Rate monitor disconnected';

  @override
  String get statCoreTelBleDefaultName => 'Heart Rate Monitor';

  @override
  String get statCoreSyncOffline => 'Offline';

  @override
  String get statCoreSyncSyncing => 'Syncing...';

  @override
  String get statCoreSyncVaultLocked => 'Vault locked';

  @override
  String get statCoreSyncSynced => 'Synced';

  @override
  String get statCoreSyncNoServer => 'No sync server configured';

  @override
  String get statCoreSyncHttpsRequired =>
      'HTTPS required (enable insecure HTTP opt-in for LAN servers)';

  @override
  String statCoreSyncHttpStatus(int code) {
    return 'Server returned HTTP $code';
  }

  @override
  String get statCoreSyncCompatible => 'Compatible with server';

  @override
  String statCoreSyncProtocolUnsupported(int server, int client) {
    return 'Protocol v$server unsupported (Client expects v$client)';
  }

  @override
  String statCoreSyncUpdateRequired(String minVersion, String clientVersion) {
    return 'Update required: server requires v$minVersion+ (installed v$clientVersion)';
  }

  @override
  String get statCoreSyncExactMatch => 'Exact version match';

  @override
  String statCoreSyncMajorMismatch(String clientVersion, String serverVersion) {
    return 'Major version mismatch (Client v$clientVersion vs Server v$serverVersion)';
  }

  @override
  String statCoreSyncMinorDiff(String clientVersion, String serverVersion) {
    return 'Minor/patch difference (Client v$clientVersion vs Server v$serverVersion)';
  }

  @override
  String get statCoreSyncUnreachable => 'Unable to reach server';

  @override
  String get statCoreWidgetTapToLog => 'Tap to log';

  @override
  String get statCoreReminderChannelName => 'Daily Reminders';

  @override
  String get statCoreReminderChannelDesc =>
      'Reminders to log your daily mood and habits';

  @override
  String get statCoreBiometricReason => 'Authenticate to access Pawsitive';
}
