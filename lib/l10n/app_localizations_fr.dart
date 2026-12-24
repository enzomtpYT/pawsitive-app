// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for French (`fr`).
class AppLocalizationsFr extends AppLocalizations {
  AppLocalizationsFr([String locale = 'fr']) : super(locale);

  @override
  String get appTitle => 'Pawsitive';

  @override
  String get navCalendar => 'Calendrier';

  @override
  String get navDiary => 'Journal';

  @override
  String get navStats => 'Statistiques';

  @override
  String get navHeartRate => 'Cardio';

  @override
  String get navSettings => 'Paramètres';

  @override
  String get navToday => 'Aujourd\'hui';

  @override
  String get settingsTitle => 'Paramètres';

  @override
  String get settingsLanguage => 'Langue';

  @override
  String get settingsLanguageSystem => 'Système par défaut';

  @override
  String get settingsLanguageEn => 'English';

  @override
  String get settingsLanguageFr => 'Français';

  @override
  String get settingsAppearance => 'Apparence';

  @override
  String get settingsTagsCategories => 'Étiquettes & Catégories';

  @override
  String get settingsTagsCategoriesSubtitle =>
      'Activités, émotions, compteurs & durées';

  @override
  String get settingsCloudSync => 'Synchronisation Cloud';

  @override
  String get settingsSecurity => 'Sécurité & Verrouillage';

  @override
  String get settingsReminders => 'Rappels';

  @override
  String get settingsBackup => 'Sauvegarde & Export';

  @override
  String get categoryTypeTags => 'Étiquettes (Tags)';

  @override
  String get categoryTypeCounter => 'Compteur numérique (+/-)';

  @override
  String get categoryTypeDuration => 'Temps / Durée (Heures & Minutes)';

  @override
  String get defaultCategoryEmotions => 'Émotions';

  @override
  String get defaultCategoryActivities => 'Activités';

  @override
  String get defaultCategorySelfCare => 'Bien-être';

  @override
  String get defaultCategoryMeditation => 'Méditation';

  @override
  String get defaultCategoryWorkouts => 'Entraînements';

  @override
  String get defaultCategoryWaterIntake => 'Hydratation';

  @override
  String get defaultCategoryExercise => 'Exercice';

  @override
  String get defaultCategorySleep => 'Sommeil';

  @override
  String get save => 'Enregistrer';

  @override
  String get cancel => 'Annuler';

  @override
  String get delete => 'Supprimer';

  @override
  String get edit => 'Modifier';

  @override
  String get close => 'Fermer';

  @override
  String get confirm => 'Confirmer';

  @override
  String get entryMoodVeryBad => 'Très mauvais';

  @override
  String get entryMoodBad => 'Mauvais';

  @override
  String get entryMoodNeutral => 'Neutre';

  @override
  String get entryMoodGood => 'Bien';

  @override
  String get entryMoodVeryGood => 'Très bien';

  @override
  String get entryTagsCategoriesTitle => 'Étiquettes et catégories';

  @override
  String get entryImportTemplatesTooltip => 'Importer des modèles';

  @override
  String get entryNewCategory => 'Nouvelle catégorie';

  @override
  String get entryCategoryNameLabel => 'Nom de la catégorie';

  @override
  String get entryCategoryNameHint => 'ex. Symptômes, Boissons, Méditation';

  @override
  String get entryCategoryTypeLabel => 'Type de catégorie';

  @override
  String get entryUnitLabel => 'Unité (ex. verres, km, fois)';

  @override
  String get entryGoalTargetMinutesLabel => 'Objectif en minutes (optionnel)';

  @override
  String get entryGoalTargetLabel => 'Objectif cible (optionnel)';

  @override
  String get entryGoalTargetDurationHint => 'ex. 30';

  @override
  String get entryGoalTargetCounterHint => 'ex. 8';

  @override
  String get entryPeriodDaily => 'Quotidien';

  @override
  String get entryPeriodWeekly => 'Hebdomadaire';

  @override
  String get entryCreate => 'Créer';

  @override
  String get entryEditCategoryTitle => 'Modifier la catégorie';

  @override
  String get entryGoalTargetMinutesEditLabel =>
      'Objectif en minutes (vide pour effacer)';

  @override
  String get entryGoalTargetEditLabel => 'Objectif cible (vide pour effacer)';

  @override
  String entryDeleteCategoryTitle(String name) {
    return 'Supprimer « $name » ?';
  }

  @override
  String get entryDeleteCategoryBody =>
      'Cela supprime la catégorie et ses étiquettes des prochains journaux. Les entrées existantes conservent leur historique.';

  @override
  String entryNewCategoryTagTitle(String category) {
    return 'Nouvelle étiquette ($category)';
  }

  @override
  String get entryTagHint => 'ex. Marche, Lecture, Détente';

  @override
  String get entryAddTag => 'Ajouter';

  @override
  String get entryRenameTagTitle => 'Renommer l\'étiquette';

  @override
  String get entryTagNameLabel => 'Nom de l\'étiquette';

  @override
  String get entryTemplateCategoriesTitle => 'Modèles de catégories';

  @override
  String entryImportedCategorySnack(String category) {
    return 'Catégorie « $category » importée !';
  }

  @override
  String get entryImportButton => 'Importer';

  @override
  String get entryCategoryBadgeTags => 'ÉTIQUETTES';

  @override
  String get entryCategoryBadgeCounter => 'COMPTEUR';

  @override
  String get entryCategoryBadgeDuration => 'DURÉE';

  @override
  String entryUnitBadge(String unit) {
    return 'Unité : $unit';
  }

  @override
  String entryGoalBadge(String value, String unitSuffix, String period) {
    return 'Objectif : $value$unitSuffix/$period';
  }

  @override
  String get entryGoalPeriodDayShort => 'jour';

  @override
  String get entryGoalPeriodWeekShort => 'sem.';

  @override
  String get entryMinuteShort => 'min';

  @override
  String get entryHourShort => 'h';

  @override
  String get entryMoveUpTooltip => 'Monter';

  @override
  String get entryMoveDownTooltip => 'Descendre';

  @override
  String get entryAddTagTooltip => 'Ajouter une étiquette';

  @override
  String get entryCategoryOptionsTooltip => 'Options de catégorie';

  @override
  String get entryEditCategoryMenu => 'Modifier la catégorie';

  @override
  String get entryDeleteCategoryMenu => 'Supprimer la catégorie';

  @override
  String get entryNoTagsYet =>
      'Aucune étiquette. Appuyez sur + pour en ajouter.';

  @override
  String entryCounterDescription(String unit) {
    return 'Compteur numérique (unité : $unit). Affiché [- valeur +] dans le journal.';
  }

  @override
  String get entryDefaultUnitCount => 'unité';

  @override
  String entryDurationDescription(String unit) {
    return 'Suivi de durée (unité : $unit). Enregistre le temps passé chaque jour.';
  }

  @override
  String get entryDefaultUnitMin => 'min';

  @override
  String get entrySpeechUnavailable =>
      'Reconnaissance vocale indisponible ou permission microphone refusée.';

  @override
  String get entrySelectMoodBeforeSaving =>
      'Veuillez sélectionner au moins une humeur avant d\'enregistrer.';

  @override
  String get entryDeleteEntryTitle => 'Supprimer l\'entrée ?';

  @override
  String entryDeleteEntryBody(String date) {
    return 'Voulez-vous vraiment supprimer l\'entrée du $date ? Cette action est irréversible.';
  }

  @override
  String entryCustomTimeTitle(String category) {
    return 'Durée personnalisée : $category';
  }

  @override
  String get entryHoursLabel => 'Heures';

  @override
  String get entryMinutesLabel => 'Minutes';

  @override
  String get entrySetButton => 'Valider';

  @override
  String get entryPreviousDayTooltip => 'Jour précédent';

  @override
  String get entryNextDayTooltip => 'Jour suivant';

  @override
  String get entryEditEntryTooltip => 'Modifier l\'entrée';

  @override
  String get entryDoneEditingTooltip => 'Terminer l\'édition';

  @override
  String get entryDeleteEntryTooltip => 'Supprimer l\'entrée';

  @override
  String get entrySaveEntryTooltip => 'Enregistrer l\'entrée';

  @override
  String entryCheckInsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count bilans',
      one: '1 bilan',
    );
    return '$_temp0';
  }

  @override
  String get entryHabitsTitle => 'Habitudes';

  @override
  String get entryNotesTitle => 'Notes';

  @override
  String get entryResetButton => 'Réinit.';

  @override
  String get entryNoCategoriesTitle => 'Aucune catégorie configurée';

  @override
  String get entryNoCategoriesSubtitle =>
      'Allez dans Paramètres > Étiquettes et catégories pour importer des modèles ou créer vos catégories.';

  @override
  String get entryListening => 'Écoute...';

  @override
  String get entryDictate => 'Dicter';

  @override
  String get entryWrite => 'Écrire';

  @override
  String get entryPreview => 'Aperçu';

  @override
  String get entryNoNotesPreview =>
      'Aucune note pour l\'instant. Appuyez sur Écrire ci-dessus pour ajouter des notes Markdown.';

  @override
  String get entryNotesHint =>
      'Ajoutez vos réflexions ou détails...\nUtilisez la barre ci-dessus pour la mise en forme !';

  @override
  String get entryWeeklyGoal => 'Objectif hebdo';

  @override
  String get entryDailyGoal => 'Objectif quotidien';

  @override
  String get entryHealthSleep => 'Sommeil';

  @override
  String get entryHealthDeepPrefix => 'P';

  @override
  String get entryHealthRemPrefix => 'R';

  @override
  String get entryHealthSteps => 'Pas';

  @override
  String get entryHealthActive => 'Actif';

  @override
  String get entryHealthRestingHr => 'FC repos';

  @override
  String get entryHealthHrvRmssd => 'VFC RMSSD';

  @override
  String get entryHealthSummaryTitle => 'Résumé santé';

  @override
  String get entryNoTagsSelected =>
      'Aucune étiquette sélectionnée. Appuyez sur + pour choisir.';

  @override
  String get entryKcalUnit => 'kcal';

  @override
  String get entryBpmUnit => 'bpm';

  @override
  String get entryMsUnit => 'ms';

  @override
  String get entryImportFileTooLarge =>
      'Le fichier de sauvegarde est trop volumineux (maximum 25 Mo).';

  @override
  String get entryImportCompleteTitle => 'Importation terminée';

  @override
  String entryImportSuccessCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count entrées importées avec succès !',
      one: '1 entrée importée avec succès !',
    );
    return '$_temp0';
  }

  @override
  String get entryOkButton => 'OK';

  @override
  String get entryImportDataTitle => 'Importer des données';

  @override
  String get entryImportFailedTitle => 'Échec de l\'importation';

  @override
  String get entryBackToSettings => 'Retour aux paramètres';

  @override
  String get entryReadingFile => 'Lecture du fichier...';

  @override
  String get entryFinished => 'Terminé !';

  @override
  String get entryImportingData => 'Importation en cours';

  @override
  String get entryTodayLabel => 'aujourd\'hui';

  @override
  String get entryHasNotesLabel => 'contient des notes';

  @override
  String get entryNotLoggedLabel => 'non renseigné';

  @override
  String entryDayCellLoggedSemantics(String date, String todayPart, String mood,
      String scores, String notesPart) {
    return '$date$todayPart, humeur $mood ($scores)$notesPart';
  }

  @override
  String entryDayCellEmptySemantics(String date, String todayPart) {
    return '$date$todayPart, non renseigné';
  }

  @override
  String entryMoodEvolutionSemantics(String items) {
    return 'Chronologie de l\'humeur : $items';
  }

  @override
  String entryMoodEvolutionItem(String mood, int score) {
    return '$mood ($score sur 5)';
  }

  @override
  String entryReleaseToLog(String mood) {
    return 'Relâcher pour noter : $mood';
  }

  @override
  String get entryTapOrDragMood => 'Appuyez ou glissez pour noter votre humeur';

  @override
  String get entryTimeLabel => 'Heure';

  @override
  String get entryLowerMoodTooltip => 'Baisser l\'humeur';

  @override
  String get entryHigherMoodTooltip => 'Monter l\'humeur';

  @override
  String get entryRemoveCheckInTooltip => 'Supprimer le bilan';

  @override
  String get entryMarkdownBoldTooltip => 'Gras (**texte**)';

  @override
  String get entryMarkdownBoldPlaceholder => 'gras';

  @override
  String get entryMarkdownItalicTooltip => 'Italique (*texte*)';

  @override
  String get entryMarkdownItalicPlaceholder => 'italique';

  @override
  String get entryMarkdownStrikeTooltip => 'Barré (~~texte~~)';

  @override
  String get entryMarkdownStrikePlaceholder => 'barré';

  @override
  String get entryMarkdownBulletTooltip => 'Liste à puces (- élément)';

  @override
  String get entryMarkdownNumberedTooltip => 'Liste numérotée (1. élément)';

  @override
  String get entryPreviousMonthTooltip => 'Mois précédent';

  @override
  String get entryNextMonthTooltip => 'Mois suivant';

  @override
  String entryMonthLoggedCount(int logged, int total) {
    return '$logged/$total notés';
  }

  @override
  String get entryAddMoodCheckIn => 'Ajouter un bilan d\'humeur';

  @override
  String get entryHowAreYouFeeling => 'Comment vous sentez-vous ?';

  @override
  String get entryFullEditor => 'Éditeur complet';

  @override
  String entryLogMoodSemantics(String mood, int value) {
    return 'Noter l\'humeur $mood, $value sur 5';
  }

  @override
  String get entryQuickNoteHint =>
      'Note rapide optionnelle (puis touchez une humeur)...';

  @override
  String get entryOnThisDayTitle => 'Ce jour-là';

  @override
  String entryMemoriesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count souvenirs d\'années précédentes',
      one: '1 souvenir d\'une année précédente',
    );
    return '$_temp0';
  }

  @override
  String entryYearsAgo(int years) {
    String _temp0 = intl.Intl.pluralLogic(
      years,
      locale: localeName,
      other: 'il y a $years ans',
      one: 'il y a 1 an',
    );
    return '$_temp0';
  }

  @override
  String get entrySelectingBackupFile =>
      'Sélection du fichier de sauvegarde...';

  @override
  String entryImportError(String error) {
    return 'Erreur d\'importation : $error';
  }

  @override
  String get entryLoadingStarterTemplates =>
      'Chargement des modèles de départ...';

  @override
  String entryLoadedStarterTags(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count étiquettes et catégories de départ chargées !',
      one: '1 étiquette et catégorie de départ chargée !',
    );
    return '$_temp0';
  }

  @override
  String entryErrorLoadingTemplates(String error) {
    return 'Erreur de chargement des modèles : $error';
  }

  @override
  String get entryWelcomeTitle => 'Bienvenue sur Pawsitive';

  @override
  String get entryOnboardingSubtitle =>
      'Comment souhaitez-vous configurer votre suivi ?';

  @override
  String get entryProcessing => 'Traitement en cours...';

  @override
  String get entryImportBackupTitle => 'Importer une sauvegarde';

  @override
  String get entryImportBackupSubtitle =>
      'Restaurer une sauvegarde JSON depuis d\'autres apps ou un historique.';

  @override
  String get entryLoadStarterTitle => 'Charger les modèles de départ';

  @override
  String get entryLoadStarterSubtitle =>
      'Commencer avec des étiquettes d\'émotions, routines et bien-être.';

  @override
  String get entryStartBlankTitle => 'Partir de zéro';

  @override
  String get entryStartBlankSubtitle =>
      'Page blanche. Créez vos catégories et étiquettes sur mesure.';

  @override
  String entryFailedAddPhoto(String error) {
    return 'Impossible d\'ajouter la photo : $error';
  }

  @override
  String get entryAddMemoryPhoto => 'Ajouter une photo souvenir';

  @override
  String get entryTakePhotoCamera => 'Prendre une photo (Appareil)';

  @override
  String get entryChooseFromGallery => 'Choisir dans la galerie';

  @override
  String get entryPhotosMemoriesTitle => 'Photos et souvenirs';

  @override
  String get entryAddUpTo4Photos => 'Ajouter jusqu\'à 4 photos à cette journée';

  @override
  String get entryDeletePhotoTooltip => 'Supprimer la photo';

  @override
  String get entryAddButton => 'Ajouter';

  @override
  String get entryAddNewTagTooltip => 'Nouvelle étiquette';

  @override
  String get entryDoneButton => 'Terminé';

  @override
  String entrySearchTagsHint(int count) {
    return 'Rechercher parmi $count étiquettes...';
  }

  @override
  String entryNoTagsMatching(String query) {
    return 'Aucune étiquette pour « $query ».\nAppuyez sur + pour la créer !';
  }

  @override
  String get entryNoTagsCreatedYet =>
      'Aucune étiquette créée.\nAppuyez sur + pour en ajouter !';

  @override
  String get entryMicUnavailable =>
      'Permission microphone ou enregistrement indisponible sur cet appareil.';

  @override
  String get entryAudioPlayError =>
      'Impossible de lire le mémo audio (déverrouillez le coffre ou vérifiez la connexion).';

  @override
  String get entryMemoTranscriptTitle => 'Transcription du mémo';

  @override
  String get entryMemoTranscriptHint =>
      'Ajouter une courte note ou transcription...';

  @override
  String get entryVoiceMemosTitle => 'Mémos vocaux';

  @override
  String entryStopWithDuration(String duration) {
    return 'Arrêter ($duration)';
  }

  @override
  String get entryRecordButton => 'Enregistrer';

  @override
  String get entryRecordingMemo => 'Enregistrement du mémo...';

  @override
  String get entryNoVoiceMemos =>
      'Aucun mémo vocal. Appuyez sur Enregistrer pour capturer une pensée.';

  @override
  String get entryStopPlaybackTooltip => 'Arrêter la lecture';

  @override
  String get entryPlayMemoTooltip => 'Lire le mémo';

  @override
  String entryAudioMemoWithDuration(String duration) {
    return 'Mémo audio · $duration';
  }

  @override
  String get entryEditTranscriptTooltip => 'Modifier la transcription';

  @override
  String get entryDeleteMemoTooltip => 'Supprimer le mémo';

  @override
  String get setAAppLockTitle => 'Pawsitive est verrouillé';

  @override
  String get setAAppLockSubtitle =>
      'La sécurité biométrique est activée pour protéger votre journal et vos souvenirs.';

  @override
  String get setAAppLockUnlockButton => 'Déverrouiller';

  @override
  String get setAPaletteCreateTitle => 'Créer une palette';

  @override
  String get setAPaletteNameLabel => 'Nom de la palette';

  @override
  String get setAPaletteNameHint => 'ex. Crépuscule, Vert Matcha';

  @override
  String get setAPaletteSelectMood => 'Choisissez une humeur à modifier :';

  @override
  String get setAPaletteLivePreview => 'Aperçu en direct';

  @override
  String setAPalettePickColor(String mood, int index) {
    return 'Couleur pour $mood (#$index) :';
  }

  @override
  String get setAPaletteSaveButton => 'Enregistrer';

  @override
  String get setAMoodVeryBad => 'Très mauvais';

  @override
  String get setAMoodBad => 'Mauvais';

  @override
  String get setAMoodNeutral => 'Neutre';

  @override
  String get setAMoodGood => 'Bon';

  @override
  String get setAMoodVeryGood => 'Très bon';

  @override
  String get setAMoodShortVeryBad => 'Mauvais';

  @override
  String get setAMoodShortBad => 'Mauvais';

  @override
  String get setAMoodShortNeutral => 'Neutre';

  @override
  String get setAMoodShortGood => 'Bon';

  @override
  String get setAMoodShortVeryGood => 'Bon';

  @override
  String get setAE2eeEnableTitle => 'Activer le coffre chiffré';

  @override
  String get setAE2eeEnableDesc =>
      'Choisissez une phrase secrète forte (8 caractères minimum). Conservez-la précieusement : le serveur ne peut pas récupérer votre journal sans elle ou votre kit de récupération.';

  @override
  String get setAE2eePassphraseLabel => 'Phrase secrète';

  @override
  String get setAE2eeConfirmPassphraseLabel => 'Confirmer la phrase secrète';

  @override
  String get setAE2eePassphraseTooShort =>
      'La phrase secrète doit contenir au moins 8 caractères';

  @override
  String get setAE2eePassphraseMismatch =>
      'Les phrases secrètes ne correspondent pas';

  @override
  String get setAE2eeCreatedSynced => 'Coffre chiffré créé et synchronisé !';

  @override
  String setAE2eeEnableFailed(String error) {
    return 'Échec de l\'activation du coffre : $error';
  }

  @override
  String get setAE2eeEnableButton => 'Activer';

  @override
  String get setAE2eeUnlockTitle => 'Déverrouiller le coffre';

  @override
  String get setAE2eeUnlockDesc =>
      'Saisissez votre phrase secrète pour déverrouiller votre journal sur cet appareil :';

  @override
  String get setAE2eeUnlockedSyncing =>
      'Coffre déverrouillé ! Synchronisation...';

  @override
  String get setAE2eeUnlockFailed =>
      'Phrase secrète incorrecte ou serveur inaccessible';

  @override
  String get setAE2eeUnlockButton => 'Déverrouiller';

  @override
  String get setAE2eeLinkTitle => 'Lier avec un kit de récupération';

  @override
  String get setAE2eeLinkDesc =>
      'Collez le JSON du kit de récupération téléchargé depuis le tableau de bord web ou un autre appareil, puis saisissez la phrase secrète :';

  @override
  String get setAE2eeRecoveryKitJsonLabel => 'JSON du kit de récupération';

  @override
  String get setAE2eeLinkedSyncing =>
      'Coffre lié et déverrouillé ! Synchronisation...';

  @override
  String get setAE2eeLinkFailed =>
      'Échec du déverrouillage avec ce kit ou cette phrase';

  @override
  String get setAE2eeLinkButton => 'Lier et déverrouiller';

  @override
  String get setAE2eeRecoveryKitTitle => 'Kit de récupération';

  @override
  String get setAE2eeRecoveryKitDesc =>
      'Enregistrez cet extrait JSON dans un gestionnaire de mots de passe ou des notes sécurisées :';

  @override
  String get setAE2eeCopyJson => 'Copier le JSON';

  @override
  String get setAE2eeRecoveryKitCopied =>
      'Kit de récupération copié dans le presse-papiers';

  @override
  String get setAE2eeRecoveryKitLoadFailed =>
      'Impossible de charger le kit de récupération depuis le serveur';

  @override
  String get setAE2eeScreenTitle => 'Chiffrement de bout en bout';

  @override
  String get setAE2eeStatusUnlockedTitle => 'Coffre déverrouillé et actif';

  @override
  String get setAE2eeStatusLockedTitle => 'Coffre verrouillé';

  @override
  String get setAE2eeStatusInactiveTitle => 'Coffre inactif';

  @override
  String get setAE2eeStatusUnlockedDesc =>
      'Chiffrement zéro-connaissance (AES-256-GCM). Vos notes, humeurs, photos, étiquettes, catégories et rappels sont chiffrés sur l\'appareil avant la synchronisation.';

  @override
  String get setAE2eeStatusLockedDesc =>
      'Un coffre chiffré existe sur le serveur pour votre compte, mais il est verrouillé sur cet appareil. Déverrouillez-le pour reprendre la synchronisation.';

  @override
  String get setAE2eeStatusInactiveDesc =>
      'Le chiffrement de bout en bout n\'est pas encore activé. Activez-le pour protéger vos données synchronisées avec une phrase secrète connue de vous seul.';

  @override
  String get setAE2eeBadgeActive => 'AES-256-GCM actif';

  @override
  String get setAE2eeBadgeLocked => 'Phrase secrète / kit requis';

  @override
  String get setAE2eeBadgePlaintext => 'Synchronisation en clair';

  @override
  String get setAE2eeLinkExistingButton => 'Lier un coffre existant';

  @override
  String get setAE2eeUnlockVaultButton => 'Déverrouiller le coffre';

  @override
  String get setAE2eeUnlockWithKitButton => 'Déverrouiller avec un kit';

  @override
  String get setAE2eeExportKitButton => 'Exporter / voir le kit';

  @override
  String get setAE2eeLockDeviceButton => 'Verrouiller sur cet appareil';

  @override
  String get setAE2eeLockedSnackbar => 'Coffre verrouillé sur cet appareil.';

  @override
  String get setASyncStatusReady => 'Prêt';

  @override
  String get setASyncStatusFull => 'Synchronisation complète...';

  @override
  String get setASyncStatusDelta => 'Synchronisation...';

  @override
  String get setASyncStatusComplete => 'Synchronisation terminée';

  @override
  String get setASyncStatusFailed => 'Échec de la synchronisation';

  @override
  String get setASyncStatusError =>
      'Erreur de synchronisation — vérifiez la connexion et les paramètres';

  @override
  String get setASyncInvalidUrl =>
      'L\'URL du serveur doit commencer par https:// (ou http:// sur réseau local).';

  @override
  String get setASyncHttpsEnforced =>
      'HTTPS est requis par défaut. Activez « Autoriser HTTP non sécurisé (LAN) » ci-dessous pour utiliser http://.';

  @override
  String get setASyncCredentialsSaved =>
      'Identifiants de synchronisation enregistrés';

  @override
  String get setASyncEnterUrlFirst =>
      'Veuillez d\'abord saisir l\'URL du serveur.';

  @override
  String get setASyncEnterTokenFirst =>
      'Veuillez saisir votre jeton d\'authentification / clé API.';

  @override
  String get setASyncFullComplete =>
      'Synchronisation complète ! Entrées et paramètres à jour.';

  @override
  String get setASyncDeltaComplete =>
      'Synchronisation réussie ! Entrées mises à jour.';

  @override
  String get setASyncEnterUrlBeforeOAuth =>
      'Saisissez l\'URL du serveur avant la connexion OAuth.';

  @override
  String get setASyncOAuthTitle => 'Connexion OAuth2 PKCE';

  @override
  String get setASyncIdentityProvider => 'Fournisseur d\'identité';

  @override
  String get setASyncLaunchBrowser => 'Ouvrir dans le navigateur';

  @override
  String get setASyncOAuthPasteDesc =>
      'Terminez la connexion dans votre navigateur, puis collez l\'URL de rappel ou le code d\'autorisation ci-dessous :';

  @override
  String get setASyncCallbackLabel => 'URL de rappel ou code';

  @override
  String get setASyncOAuthSuccess => 'Connecté via OAuth2 PKCE !';

  @override
  String get setASyncOAuthFailed =>
      'Échec de l\'échange du code. Vérifiez-le et réessayez.';

  @override
  String get setASyncCompleteSignIn => 'Terminer la connexion';

  @override
  String get setASyncQuickLoginTitle => 'Connexion rapide / QR';

  @override
  String get setASyncQuickLoginDesc =>
      'Scannez un QR code de connexion rapide Pawsitive ou collez son URI pawsitive://login ou JSON ci-dessous :';

  @override
  String get setASyncQuickLoginLabel => 'URI de connexion rapide ou JSON';

  @override
  String get setASyncQuickLoginInvalid =>
      'QR code ou contenu de connexion rapide non reconnu.';

  @override
  String get setASyncQuickLoginInsecure =>
      'Ce lien utilise http:// en clair. Activez d\'abord « Autoriser HTTP non sécurisé (LAN) ».';

  @override
  String get setASyncApply => 'Appliquer';

  @override
  String get setASyncNeverSynced => 'Jamais synchronisé';

  @override
  String setASyncConnectedServer(String version) {
    return 'Connecté · Serveur v$version';
  }

  @override
  String get setASyncLocalOffline => 'Local / Hors ligne';

  @override
  String setASyncLastSync(String time) {
    return 'Dernière synchro : $time';
  }

  @override
  String get setASyncTestHealthTooltip => 'Tester le serveur';

  @override
  String get setASyncCleartextWarning =>
      'HTTP / WS en clair détecté. Les jetons ne sont protégés par TLS qu\'en https://. N\'utilisez http:// que sur un réseau local de confiance.';

  @override
  String get setASyncInsecureOptInInfo =>
      'HTTP / WS non sécurisé activé pour les serveurs LAN privés. Préférez https:// dès que possible.';

  @override
  String get setASyncServerConfig => 'Configuration du serveur';

  @override
  String get setASyncServerUrlLabel => 'URL du serveur';

  @override
  String get setASyncPatLabel => 'Jeton d\'accès personnel (paw_pat_...)';

  @override
  String get setASyncAllowInsecureTitle =>
      'Autoriser HTTP / WS non sécurisé (LAN)';

  @override
  String get setASyncAllowInsecureSubtitle =>
      'Uniquement pour les serveurs auto-hébergés locaux sans TLS';

  @override
  String get setASyncNowButton => 'Synchroniser';

  @override
  String get setASyncForceFullButton => 'Forcer une synchro complète';

  @override
  String get setASyncQrQuickLoginButton => 'Connexion QR';

  @override
  String get setASyncPatsSessionsTitle => 'Jetons & sessions actives';

  @override
  String get setASyncPatsSessionsSubtitle =>
      'Créer/révoquer des jetons API et déconnecter d\'autres sessions';

  @override
  String get setASecNever => 'Jamais';

  @override
  String get setASecNewPatTitle => 'Nouveau jeton d\'accès';

  @override
  String get setASecTokenLabel => 'Nom du jeton';

  @override
  String get setASecTokenHint => 'ex. Synchro Pixel 9 ou script de sauvegarde';

  @override
  String get setASecPermissionsScopes => 'Permissions (portées)';

  @override
  String get setAScopeDiarySyncLabel => 'Synchro du journal';

  @override
  String get setAScopeDiarySyncDesc =>
      'Synchronisation bidirectionnelle complète (entrées, photos, étiquettes, paramètres & E2EE)';

  @override
  String get setAScopeDiaryReadLabel => 'Journal (lecture seule)';

  @override
  String get setAScopeDiaryReadDesc =>
      'Accès en lecture seule aux entrées, étiquettes, photos & E2EE';

  @override
  String get setAScopeTelemetryWriteLabel => 'Télémétrie (écriture)';

  @override
  String get setAScopeTelemetryWriteDesc =>
      'Envoyer la fréquence cardiaque et les capteurs en direct';

  @override
  String get setAScopeTelemetryReadLabel => 'Télémétrie (lecture)';

  @override
  String get setAScopeTelemetryReadDesc =>
      'Lire la fréquence cardiaque en direct et l\'historique';

  @override
  String get setAScopeBackupExportLabel => 'Export de sauvegarde';

  @override
  String get setAScopeBackupExportDesc =>
      'Exporter des instantanés chiffrés du compte';

  @override
  String get setAScopeFullAccessLabel => 'Accès complet (*)';

  @override
  String get setAScopeFullAccessDesc =>
      'Accès administratif complet incluant la gestion des jetons';

  @override
  String get setASecExpiration => 'Expiration';

  @override
  String get setASecExpiry30Days => '30 jours';

  @override
  String get setASecExpiry90Days => '90 jours';

  @override
  String get setASecExpiry1Year => '1 an';

  @override
  String get setASecExpiryNever => 'N\'expire jamais';

  @override
  String get setASecEnterLabelAndScope =>
      'Saisissez un nom et choisissez au moins une permission.';

  @override
  String setASecTokenCreateFailed(String error) {
    return 'Échec de création du jeton : $error';
  }

  @override
  String get setASecCreate => 'Créer';

  @override
  String get setASecTokenCreatedTitle => 'Jeton créé';

  @override
  String get setASecTokenCreatedDesc =>
      'Copiez ce jeton maintenant — par sécurité, il ne sera plus jamais affiché :';

  @override
  String get setASecCopyToken => 'Copier le jeton';

  @override
  String get setASecTokenCopied => 'Jeton copié dans le presse-papiers';

  @override
  String get setASecDone => 'Terminé';

  @override
  String setASecRevokeTokenTitle(String name) {
    return 'Révoquer « $name » ?';
  }

  @override
  String get setASecRevokeTokenDesc =>
      'Tout appareil ou script utilisant ce jeton perdra immédiatement l\'accès.';

  @override
  String get setASecRevoke => 'Révoquer';

  @override
  String setASecTokenRevoked(String name) {
    return 'Jeton « $name » révoqué';
  }

  @override
  String get setASecRevokeAllTitle => 'Révoquer toutes les sessions ?';

  @override
  String get setASecRevokeAllDesc =>
      'Cela déconnecte immédiatement toutes les sessions OAuth navigateur et mobile. Les jetons personnels restent actifs jusqu\'à leur révocation.';

  @override
  String get setASecRevokeAll => 'Tout révoquer';

  @override
  String setASecRevokedSessionsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count sessions actives révoquées.',
      one: '1 session active révoquée.',
      zero: 'Aucune session active révoquée.',
    );
    return '$_temp0';
  }

  @override
  String setASecRevokeSessionsFailed(String error) {
    return 'Échec de révocation des sessions : $error';
  }

  @override
  String get setASecScreenTitle => 'Jetons & sessions';

  @override
  String get setASecRefreshTooltip => 'Actualiser jetons et sessions';

  @override
  String get setASecPatsTitle => 'Jetons d\'accès personnels';

  @override
  String get setASecNewTokenButton => 'Nouveau jeton';

  @override
  String get setASecNoTokens => 'Aucun jeton d\'accès personnel créé.';

  @override
  String setASecTokenSubtitle(String prefix, String scopes, String lastUsed) {
    return '$prefix… · $scopes\nDernière utilisation : $lastUsed';
  }

  @override
  String get setASecRevokedChip => 'Révoqué';

  @override
  String get setASecRevokeTokenTooltip => 'Révoquer le jeton';

  @override
  String get setASecActiveSessionsTitle => 'Sessions actives';

  @override
  String get setASecNoSessions => 'Aucune session active signalée.';

  @override
  String setASecSessionSubtitle(String created, String expires) {
    return 'Créée : $created\nExpire : $expires';
  }

  @override
  String get setABackupExportedTitle => 'Sauvegarde exportée';

  @override
  String setABackupSavedSize(String sizeKb) {
    return 'Votre sauvegarde Pawsitive a été enregistrée ($sizeKb Ko) :';
  }

  @override
  String get setABackupShareHint =>
      'Vous pouvez partager cette sauvegarde ou l\'enregistrer sur votre appareil.';

  @override
  String get setABackupShare => 'Partager';

  @override
  String get setABackupShareUnavailable =>
      'Partage indisponible ; copiez le chemin du fichier';

  @override
  String get setABackupCopyPath => 'Copier le chemin';

  @override
  String get setABackupPathCopied =>
      'Chemin du fichier copié dans le presse-papiers';

  @override
  String get setABackupOk => 'OK';

  @override
  String get setABackupSavedV2 => 'Sauvegarde complète V2 enregistrée !';

  @override
  String get setABackupSavedV1 => 'Sauvegarde JSON V1 enregistrée !';

  @override
  String setABackupExportError(String error) {
    return 'Erreur d\'export : $error';
  }

  @override
  String get setABackupTitle => 'Sauvegarde & restauration';

  @override
  String get setABackupPortableTitle => 'Sauvegardes JSON portables';

  @override
  String get setABackupPortableDesc =>
      'Importez ou exportez votre journal complet, vos humeurs, étiquettes, habitudes et catégories au format JSON.';

  @override
  String get setABackupImportButton => 'Importer un fichier de sauvegarde';

  @override
  String setABackupImportError(String error) {
    return 'Erreur d\'import : $error';
  }

  @override
  String get setABackupExportV2Button => 'Exporter la sauvegarde complète (V2)';

  @override
  String get setABackupExportV1Button => 'Exporter en JSON standard (V1)';

  @override
  String get setABackupSetupWizardTitle => 'Assistant de configuration';

  @override
  String get setABackupSetupWizardSubtitle =>
      'Réimporter les catégories et modèles d\'humeur de départ';

  @override
  String setAAppearanceDeletePaletteTitle(String name) {
    return 'Supprimer « $name » ?';
  }

  @override
  String get setAAppearanceDeletePaletteDesc =>
      'Voulez-vous vraiment supprimer cette palette personnalisée ?';

  @override
  String get setAAppearanceThemeMode => 'Thème';

  @override
  String get setAAppearanceThemeSystem => 'Système par défaut';

  @override
  String get setAAppearanceThemeSystemDesc =>
      'Suivre les réglages de l\'appareil';

  @override
  String get setAAppearanceThemeLight => 'Clair';

  @override
  String get setAAppearanceThemeLightDesc => 'Interface claire et lumineuse';

  @override
  String get setAAppearanceThemeDark => 'Sombre';

  @override
  String get setAAppearanceThemeDarkDesc => 'Thème sombre Material';

  @override
  String get setAAppearanceThemeAmoled => 'AMOLED';

  @override
  String get setAAppearanceThemeAmoledDesc =>
      'Noir pur (#000000) pour économiser la batterie OLED';

  @override
  String get setAAppearancePalettesTitle => 'Palettes d\'humeur';

  @override
  String get setAAppearanceNewPalette => 'Nouvelle palette';

  @override
  String get setAAppearanceCustomPalettes => 'Vos palettes personnalisées';

  @override
  String get setAAppearanceBuiltinPalettes => 'Palettes intégrées';

  @override
  String get setAAppearanceDeletePaletteTooltip => 'Supprimer la palette';

  @override
  String get setBBiometricsUnavailable =>
      'Biométrie indisponible sur cet appareil.';

  @override
  String get setBAuthReasonEnable =>
      'Authentifiez-vous pour activer le verrouillage de Pawsitive';

  @override
  String get setBAuthFailedNotEnabled =>
      'Échec de l\'authentification. Le verrouillage n\'a pas été activé.';

  @override
  String get setBAuthReasonDisable =>
      'Authentifiez-vous pour désactiver le verrouillage de Pawsitive';

  @override
  String get setBAuthFailedRemainsEnabled =>
      'Échec de l\'authentification. Le verrouillage reste activé.';

  @override
  String get setBLockEnabled => 'Verrouillage biométrique activé';

  @override
  String get setBLockDisabled => 'Verrouillage biométrique désactivé';

  @override
  String get setBPrivacyEnabledIos =>
      'Écran de confidentialité activé dans le sélecteur d\'apps';

  @override
  String get setBScreenshotsBlocked =>
      'Captures d\'écran et aperçu récent bloqués';

  @override
  String get setBPrivacyDisabledIos => 'Écran de confidentialité désactivé';

  @override
  String get setBScreenshotsAllowed =>
      'Captures d\'écran et aperçu récent autorisés';

  @override
  String get setBHealthInstallUpdate =>
      'Veuillez installer ou mettre à jour Health Connect depuis le Play Store';

  @override
  String setBHealthNotAvailable(String platform) {
    return '$platform n\'est pas disponible sur cet appareil';
  }

  @override
  String setBHealthPermissionsDenied(String platform) {
    return 'Les autorisations $platform n\'ont pas été accordées';
  }

  @override
  String setBHealthAutoImportDisabled(String platform) {
    return 'Importation automatique $platform désactivée';
  }

  @override
  String setBHealthImported(
      int daysWithData, String platform, int entriesUpdated) {
    return 'Importé $daysWithData j depuis $platform ($entriesUpdated mis à jour)';
  }

  @override
  String setBHealthNoRecords(String platform, int days) {
    return 'Aucune donnée $platform trouvée ces $days derniers jours';
  }

  @override
  String setBHealthReadFailed(String platform) {
    return 'Échec de la lecture des données $platform';
  }

  @override
  String get setBImportHistoryTitle => 'Importer l\'historique de santé';

  @override
  String get setBLast7Days => '7 derniers jours';

  @override
  String get setBLast30Days => '30 derniers jours';

  @override
  String get setBLast30DaysHint =>
      'Recommandé pour la première synchronisation';

  @override
  String get setBLast90Days => '90 derniers jours';

  @override
  String get setBLast90DaysHint => 'Récupérer 3 mois de sommeil, pas et FC';

  @override
  String get setBHealthUpdateRequired =>
      'Mise à jour de Health Connect requise';

  @override
  String get setBHealthDescIos =>
      'Apple Health synchronise pas, sommeil et FC sur iPhone';

  @override
  String get setBHealthDescAndroid =>
      'Health Connect n\'est pas installé sur cet appareil Android';

  @override
  String get setBHealthOptIn =>
      'Activer l\'importation du sommeil, des pas et de la FC au repos';

  @override
  String get setBHealthReady => 'Activé · Appuyez sur Synchroniser';

  @override
  String setBHealthLastImport(String dateTime) {
    return 'Dernier import : $dateTime';
  }

  @override
  String get setBThemeSystem => 'Système';

  @override
  String get setBThemeLight => 'Clair';

  @override
  String get setBThemeDark => 'Sombre';

  @override
  String get setBThemeAmoled => 'AMOLED';

  @override
  String get setBNotConfigured => 'Non configuré';

  @override
  String get setBConfiguredNeverSynced => 'Configuré · Jamais synchronisé';

  @override
  String setBSyncedAt(String dateTime) {
    return 'Synchronisé le $dateTime';
  }

  @override
  String get setBPersonalization => 'Personnalisation';

  @override
  String get setBDailyReminders => 'Rappels quotidiens';

  @override
  String setBActiveReminders(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count rappels actifs',
      one: '1 rappel actif',
    );
    return '$_temp0';
  }

  @override
  String get setBOff => 'Désactivé';

  @override
  String get setBSyncSecurity => 'Synchronisation et sécurité';

  @override
  String get setBVaultUnlocked => 'Déverrouillé';

  @override
  String get setBVaultLocked => 'Verrouillé · Appuyez pour déverrouiller';

  @override
  String get setBVaultOff => 'Désactivé · Appuyez pour chiffrer';

  @override
  String get setBE2ee => 'Chiffrement de bout en bout';

  @override
  String get setBTokensSessions => 'Jetons et sessions';

  @override
  String get setBTokensSessionsSubtitle =>
      'Clés API, apps OAuth2, appareils actifs';

  @override
  String get setBBiometricLock => 'Verrouillage biométrique';

  @override
  String get setBBiometricLockSubtitle =>
      'Exiger empreinte ou Face ID au lancement';

  @override
  String get setBPrivacyScreen => 'Écran de confidentialité';

  @override
  String get setBBlockScreenshots => 'Bloquer les captures d\'écran';

  @override
  String get setBPrivacyScreenSubtitleIos =>
      'Masquer le journal dans le sélecteur d\'apps iOS';

  @override
  String get setBBlockScreenshotsSubtitle =>
      'Masquer les entrées dans les apps récentes et captures';

  @override
  String get setBData => 'Données';

  @override
  String get setBImportHealthData => 'Importer les données de santé';

  @override
  String get setBImportHealthDataSubtitle =>
      'Appuyez pour choisir 7, 30 ou 90 jours';

  @override
  String get setBSyncNow => 'Synchroniser';

  @override
  String get setBBackupRestore => 'Sauvegarde et restauration';

  @override
  String get setBBackupRestoreSubtitle =>
      'Exporter des archives JSON chiffrées ou en clair';

  @override
  String get setBCheckingServer => 'Vérification du serveur...';

  @override
  String get setBOfflineMode => 'Mode hors ligne / autonome';

  @override
  String setBServerMatched(String version) {
    return 'Serveur v$version · Compatible';
  }

  @override
  String setBServerCompatible(String version) {
    return 'Serveur v$version · Compatible';
  }

  @override
  String setBServerMismatched(String version) {
    return 'Serveur v$version · Mettre à jour l\'app';
  }

  @override
  String setBAppVersion(String version, String build) {
    return 'App v$version ($build)';
  }

  @override
  String setBProtocol(String protocol) {
    return 'Protocole v$protocol';
  }

  @override
  String get setBDaysDaily => 'Tous les jours';

  @override
  String get setBDaysWeekdays => 'En semaine';

  @override
  String get setBDaysWeekends => 'Week-end';

  @override
  String get setBWeekdayMon => 'Lun';

  @override
  String get setBWeekdayTue => 'Mar';

  @override
  String get setBWeekdayWed => 'Mer';

  @override
  String get setBWeekdayThu => 'Jeu';

  @override
  String get setBWeekdayFri => 'Ven';

  @override
  String get setBWeekdaySat => 'Sam';

  @override
  String get setBWeekdaySun => 'Dim';

  @override
  String get setBWeekdayInitialMon => 'L';

  @override
  String get setBWeekdayInitialTue => 'M';

  @override
  String get setBWeekdayInitialWed => 'M';

  @override
  String get setBWeekdayInitialThu => 'J';

  @override
  String get setBWeekdayInitialFri => 'V';

  @override
  String get setBWeekdayInitialSat => 'S';

  @override
  String get setBWeekdayInitialSun => 'D';

  @override
  String get setBExactAlarmsEnabled =>
      'Alarmes exactes activées — les rappels arriveront à l\'heure.';

  @override
  String setBReminderSetFor(String time) {
    return 'Rappel réglé pour $time';
  }

  @override
  String get setBReminderDisabled => 'Rappel désactivé';

  @override
  String get setBDeleteReminderTitle => 'Supprimer le rappel ?';

  @override
  String setBDeleteReminderConfirm(String time) {
    return 'Supprimer le rappel de $time ?';
  }

  @override
  String get setBReminderDeleted => 'Rappel supprimé';

  @override
  String setBReminderCreatedFor(String time) {
    return 'Rappel créé pour $time';
  }

  @override
  String get setBReminderUpdated => 'Rappel mis à jour';

  @override
  String get setBSendTestNotification => 'Envoyer une notification test';

  @override
  String get setBTestNotificationSent =>
      'Notification test envoyée ! Vérifiez vos notifications.';

  @override
  String get setBAddReminder => 'Ajouter un rappel';

  @override
  String get setBNoActiveReminders => 'Aucun rappel actif';

  @override
  String get setBRemindersInfoBody =>
      'Les rappels maintiennent votre série quotidienne. Toucher un rappel ouvre ce jour en mode édition, même après minuit.';

  @override
  String get setBPreventDelayedReminders => 'Éviter les rappels retardés';

  @override
  String get setBExactAlarmsDesc =>
      'Autorisez les alarmes exactes pour qu\'Android livre les rappels à l\'heure au lieu de les grouper en veille.';

  @override
  String get setBEnable => 'Activer';

  @override
  String get setBStreakNudgeTitle => 'Rappel de série en soirée';

  @override
  String get setBStreakNudgeSubtitle =>
      'Rappel doux à 21h30 si votre série active n\'a pas encore d\'entrée';

  @override
  String get setBNoRemindersConfigured => 'Aucun rappel configuré';

  @override
  String get setBNoRemindersHint =>
      'Appuyez sur « Ajouter un rappel » ci-dessous pour planifier votre premier rappel.';

  @override
  String get setBSmartSkip => 'Saut intelligent';

  @override
  String get setBReminderDefaultMsg => 'Comment s\'est passée votre journée ?';

  @override
  String get setBReminderPreset2 => 'Il est temps de noter votre humeur !';

  @override
  String get setBReminderPreset3 =>
      'Prenez un moment pour réfléchir à votre journée ✨';

  @override
  String get setBReminderPreset4 => 'Comment vous sentez-vous en ce moment ?';

  @override
  String get setBEditDailyReminder => 'Modifier le rappel';

  @override
  String get setBNewDailyReminder => 'Nouveau rappel';

  @override
  String get setBReminderTime => 'Heure du rappel';

  @override
  String get setBChange => 'Modifier';

  @override
  String get setBRepeatDays => 'Jours de répétition';

  @override
  String get setBSkipIfLoggedTitle => 'Ignorer si déjà noté aujourd\'hui';

  @override
  String get setBSkipIfLoggedSubtitle =>
      'Annule automatiquement le rappel du jour dès qu\'une humeur est enregistrée';

  @override
  String get setBNotificationMessage => 'Message de notification';

  @override
  String get setBSaveChanges => 'Enregistrer';

  @override
  String get setBAuthReasonAccess =>
      'Authentifiez-vous pour accéder à Pawsitive';

  @override
  String get setBCloudSyncComplete =>
      'Synchronisation terminée : entrées mises à jour';

  @override
  String setBLoggedMoodToday(String moodLabel, int score) {
    return 'Humeur enregistrée : $moodLabel ($score/5)';
  }

  @override
  String get setBMoodVeryBad => 'Très mauvaise';

  @override
  String get setBMoodBad => 'Mauvaise';

  @override
  String get setBMoodNeutral => 'Neutre';

  @override
  String get setBMoodGood => 'Bonne';

  @override
  String get setBMoodVeryGood => 'Très bonne';

  @override
  String get setBSyncStatusSyncing => 'Synchro...';

  @override
  String get setBSyncStatusSynced => 'Synchronisé';

  @override
  String get setBSyncStatusOffline => 'Hors ligne';

  @override
  String get setBSyncStatusRetry => 'Réessayer';

  @override
  String setBSyncStatusSemantics(String label) {
    return 'État de la synchronisation : $label. Appuyez pour synchroniser.';
  }

  @override
  String get setBMonthView => 'Vue mensuelle';

  @override
  String get setBJumpToToday => 'Aller à aujourd\'hui';

  @override
  String get setBSwitchToContinuous => 'Passer au calendrier continu';

  @override
  String get setBSwitchToSingleMonth => 'Passer à la vue mensuelle';

  @override
  String get setBReload => 'Recharger';

  @override
  String get setBDiaryTitle => 'Journal et historique';

  @override
  String get setBHideFilters => 'Masquer les filtres';

  @override
  String get setBFilterEntries => 'Filtrer les entrées';

  @override
  String get setBSearchDiaryHint =>
      'Rechercher notes, étiquettes, émotions, dates...';

  @override
  String get setBClearSearch => 'Effacer la recherche';

  @override
  String get setBClear => 'Effacer';

  @override
  String get setBTags => 'Étiquettes';

  @override
  String setBShowingEntries(int filtered, int total) {
    return 'Affichage de $filtered sur $total entrées';
  }

  @override
  String get setBNoDiaryMatchFilters =>
      'Aucune entrée ne correspond à vos filtres.';

  @override
  String get setBNoDiaryEntries => 'Aucune entrée de journal pour le moment.';

  @override
  String get setBClearFilters => 'Effacer les filtres';

  @override
  String get statScreenTitle => 'Statistiques';

  @override
  String get statExportAnalyticsTooltip => 'Exporter les statistiques';

  @override
  String get statExportCsv => 'Exporter les statistiques (CSV)';

  @override
  String get statExportJson => 'Exporter les statistiques (JSON)';

  @override
  String get statRefreshBiometricsTooltip => 'Actualiser la biométrie';

  @override
  String statExportSaved(String fileName) {
    return 'Enregistré : $fileName';
  }

  @override
  String get statExportShareTitle => 'Exporter les statistiques Pawsitive';

  @override
  String statExported(String fileName) {
    return 'Exporté : $fileName';
  }

  @override
  String statExportSavedLocal(String fileName) {
    return 'Statistiques enregistrées dans exports/$fileName';
  }

  @override
  String statExportFailed(String error) {
    return 'Échec de l\'exportation : $error';
  }

  @override
  String get statEmptyTitle =>
      'Enregistrez quelques jours pour débloquer les analyses !';

  @override
  String get statEmptySubtitle =>
      'Votre trajectoire d\'humeur, vos facteurs d\'étiquettes, vos corrélations d\'habitudes et votre fréquence cardiaque apparaîtront ici.';

  @override
  String get statRange30d => '30J';

  @override
  String get statRange90d => '90J';

  @override
  String get statRange1y => '1A';

  @override
  String get statRangeAll => 'Tout';

  @override
  String get statTabOverview => 'Aperçu';

  @override
  String get statTabDrivers => 'Facteurs';

  @override
  String get statTabHabitsHr => 'Habitudes & FC';

  @override
  String statCrossFilterActive(int count) {
    return 'Filtre croisé actif · $count jours correspondants';
  }

  @override
  String get statCrossFilterPrompt => 'Filtrer par étiquette ou émotion';

  @override
  String get statClear => 'Effacer';

  @override
  String get statReset => 'Réinitialiser';

  @override
  String statEmptyFilterNotice(String range) {
    return 'Aucun jour enregistré ne correspond au filtre actif sur $range.';
  }

  @override
  String get statAverageMood => 'Humeur moyenne';

  @override
  String statVsPriorRange(String delta, String range) {
    return '$delta vs $range préc.';
  }

  @override
  String statLoggedDaysCount(int count) {
    return '$count jours enregistrés';
  }

  @override
  String get statCurrentStreak => 'Série actuelle';

  @override
  String statBestStreak(int days) {
    return 'Meilleure série : ${days}j';
  }

  @override
  String get statDayUnit => 'j';

  @override
  String get statConsistency => 'Régularité';

  @override
  String statOfSpanDays(int logged, int total) {
    return '$logged sur $total jours';
  }

  @override
  String get statVolatility => 'Volatilité';

  @override
  String statIntraDaySpread(String spread) {
    return 'Écart intra-jour $spread';
  }

  @override
  String get statLowerSteadier => 'Plus bas = plus stable';

  @override
  String get statTrajectoryTitle => 'Trajectoire & Moy. mobile 7j';

  @override
  String get statTrajectorySubtitle =>
      'Touchez ou glissez pour inspecter chaque jour';

  @override
  String get statLegend7dMa => 'MM 7j';

  @override
  String get statTrajectoryEmpty =>
      'Enregistrez au moins 2 jours sur cette période pour voir la trajectoire.';

  @override
  String get statWeekdayRhythmTitle => 'Rythme hebdomadaire';

  @override
  String get statWeekdayRhythmSubtitle =>
      'Score d\'humeur moyen du lundi au dimanche';

  @override
  String get statMoodDistributionTitle => 'Répartition de l\'humeur';

  @override
  String get statMoodVeryBad => 'Très mauvais';

  @override
  String get statMoodBad => 'Mauvais';

  @override
  String get statMoodNeutral => 'Neutre';

  @override
  String get statMoodGood => 'Bien';

  @override
  String get statMoodVeryGood => 'Très bien';

  @override
  String get statRecapWeekly => 'Hebdomadaire';

  @override
  String get statRecapMonthly => 'Mensuel';

  @override
  String statRecapDigestTitle(String period) {
    return 'Bilan $period';
  }

  @override
  String statRecapLocalRange(String start, String end) {
    return '100 % local · $start → $end';
  }

  @override
  String get statRecap7d => '7J';

  @override
  String get statRecap30d => '30J';

  @override
  String statRecapEmpty(String period) {
    return 'Aucune entrée enregistrée sur cette période $period.';
  }

  @override
  String statRecapAvg(String avg) {
    return 'Moy. $avg';
  }

  @override
  String statRecapVsPrev(String delta) {
    return '$delta vs préc.';
  }

  @override
  String statRecapCheckIns(int count) {
    return '$count bilans';
  }

  @override
  String statRecapStreak(int days) {
    return 'Série ${days}j';
  }

  @override
  String statRecapGoals(int pct) {
    return '$pct % objectifs';
  }

  @override
  String get statRecapHabitTargetHit => 'Objectif d\'habitude atteint';

  @override
  String get statRecapPeakDay => 'Meilleur jour';

  @override
  String get statRecapToughestDay => 'Jour le plus difficile';

  @override
  String get statHeatmapTitle => 'Carte thermique sur 52 semaines';

  @override
  String statHeatmapSubtitle(int count) {
    return '$count jours enregistrés sur l\'année écoulée';
  }

  @override
  String get statWeekdayInitialMon => 'L';

  @override
  String get statWeekdayInitialTue => 'M';

  @override
  String get statWeekdayInitialWed => 'M';

  @override
  String get statWeekdayInitialThu => 'J';

  @override
  String get statWeekdayInitialFri => 'V';

  @override
  String get statWeekdayInitialSat => 'S';

  @override
  String get statWeekdayInitialSun => 'D';

  @override
  String get statWeekdayShortMon => 'Lun';

  @override
  String get statWeekdayShortTue => 'Mar';

  @override
  String get statWeekdayShortWed => 'Mer';

  @override
  String get statWeekdayShortThu => 'Jeu';

  @override
  String get statWeekdayShortFri => 'Ven';

  @override
  String get statWeekdayShortSat => 'Sam';

  @override
  String get statWeekdayShortSun => 'Dim';

  @override
  String get statTimeOfDayTitle => 'Courbe d\'humeur selon l\'heure';

  @override
  String statTimeOfDaySubtitleData(int count) {
    return 'D\'après $count bilans horodatés';
  }

  @override
  String get statTimeOfDaySubtitleEmpty =>
      'L\'horodatage débloque la courbe du matin au soir';

  @override
  String get statTimeOfDayEmpty =>
      'Enregistrez de nouveaux bilans pour observer vos tendances du matin, midi, après-midi, soir et nuit.';

  @override
  String get statPeriodMorning => 'Matin';

  @override
  String get statPeriodMidday => 'Midi';

  @override
  String get statPeriodAfternoon => 'Après-midi';

  @override
  String get statPeriodEvening => 'Soir';

  @override
  String get statPeriodNight => 'Nuit';

  @override
  String statTooltipAvg(String avg) {
    return 'Moy. : $avg';
  }

  @override
  String get statMoodRecoveryTitle => 'Récupération & rebond';

  @override
  String get statMoodRecoverySubtitle =>
      'Rebond des jours bas (≤2) vers bien (≥4) en 1 à 2 jours';

  @override
  String get statMoodRecoveryNoLowDays =>
      'Aucun jour d\'humeur basse (≤ 2) sur cette période — cap stable !';

  @override
  String get statMoodRecoveryNeedFollowUp =>
      'Enregistrez les jours suivants pour modéliser votre taux de rebond.';

  @override
  String get statReboundRateTitle => 'Taux de rebond 1–2j';

  @override
  String statReboundOfLowDays(int rebounded, int total) {
    return '$rebounded sur $total jours bas';
  }

  @override
  String get statAvgRecoveryTimeTitle => 'Temps de récupération moy.';

  @override
  String statDaysValue(String days) {
    return '$days jours';
  }

  @override
  String statTotalLowDays(int count) {
    return '$count jours bas au total';
  }

  @override
  String get statTopReboundTags => 'Étiquettes liées au rebond';

  @override
  String statTooltipMoodLine(int score, String label) {
    return 'Humeur : $score/5 ($label)';
  }

  @override
  String get statSameDayImpact => 'Impact le jour même';

  @override
  String get statNextDayLag1 => 'Lendemain (J+1)';

  @override
  String get statMinSampleSize => 'Échantillon min.';

  @override
  String get statNextDayCarryoverTitle => 'Impact reporté au lendemain';

  @override
  String get statMoodBoostersDrainersTitle => 'Boosters & freins d\'humeur';

  @override
  String statDriversSubtitle(String baseline) {
    return 'Écart à la moyenne ($baseline) · p-values bilatérales · n < 7 atténué';
  }

  @override
  String get statDriversEmpty =>
      'Pas assez d\'étiquettes répétées sur cette période. Réduisez le seuil ou ajoutez des jours.';

  @override
  String get statTopBoosters => 'Principaux boosters';

  @override
  String get statMoodDrainers => 'Freins d\'humeur';

  @override
  String get statFrequentTagsTitle => 'Étiquettes & émotions fréquentes';

  @override
  String get statFrequentTagsSubtitle =>
      'Touchez une pastille pour filtrer toutes les statistiques';

  @override
  String get statNoTagsLogged =>
      'Aucune étiquette enregistrée sur cette période.';

  @override
  String statDriverAvgLabel(String delta, String avg, int count, String rText) {
    return '$delta (moy. $avg, n=$count$rText)';
  }

  @override
  String get statCoOccurrenceTitle => 'Paires d\'étiquettes fréquentes';

  @override
  String get statCoOccurrenceSubtitle =>
      'Étiquettes & émotions les plus souvent associées';

  @override
  String get statCoOccurrenceEmpty =>
      'Enregistrez plusieurs étiquettes ou émotions par jour pour révéler les paires.';

  @override
  String get statHabitVolumeTitle => 'Volume d\'habitudes & impact';

  @override
  String get statHabitEmpty =>
      'Créez des habitudes Compteur ou Durée dans Paramètres → Étiquettes & Catégories.';

  @override
  String get statTotalVolume => 'Volume total';

  @override
  String statActiveDaysCount(int count) {
    return '$count jours actifs';
  }

  @override
  String get statGoalHitRate => 'Taux d\'objectif';

  @override
  String get statCompletion => 'Réussite';

  @override
  String statTargetPerPeriod(String value, String period) {
    return 'Cible $value/$period';
  }

  @override
  String get statPeriodWk => 'sem';

  @override
  String get statPeriodDay => 'j';

  @override
  String statStreakAndBest(int current, int best) {
    return 'Série ${current}j (Record ${best}j)';
  }

  @override
  String get statMoodDelta => 'Écart d\'humeur';

  @override
  String get statNeedMoreLogsForR => 'Plus de jours requis pour r';

  @override
  String get statAvgActiveDay => 'Moy. / jour actif';

  @override
  String get statDailyHabitTimeline => 'Chronologie quotidienne';

  @override
  String get statDailyPaceTarget => 'Rythme quotidien cible';

  @override
  String get statGoalTarget => 'Objectif';

  @override
  String get statDosageTierTitle => 'Palier de dose vs humeur moyenne';

  @override
  String get statHeartRateMoodTitle => 'Fréquence cardiaque & humeur';

  @override
  String get statLoadingHrHistory => 'Chargement de l\'historique cardiaque...';

  @override
  String get statNoHrHistory =>
      'Aucun historique cardiaque sur cette période. Associez votre montre Wear OS ou capteur BLE dans l\'onglet Fréquence cardiaque.';

  @override
  String get statAvgRestingP10 => 'Repos moy. (p10)';

  @override
  String statMatchedDays(int count) {
    return '$count jours appariés';
  }

  @override
  String get statAvgDailyBpm => 'BPM moyen / jour';

  @override
  String statHrDaysCount(int count) {
    return '$count jours FC';
  }

  @override
  String get statPeakRecorded => 'Pic enregistré';

  @override
  String statMaxInRange(String range) {
    return 'Max sur $range';
  }

  @override
  String get statCardioPlusPeak => 'Cardio + Pic';

  @override
  String get statCardioThreshold => 'Temps ≥120 BPM';

  @override
  String get statDailyBpmChartTitle => 'BPM quotidien Repos / Moy. / Max';

  @override
  String get statLegendRest => 'Repos';

  @override
  String get statLegendAvg => 'Moy.';

  @override
  String get statLegendMax => 'Max';

  @override
  String get statHrZonesTitle => 'Zones de FC (min/jour)';

  @override
  String get statZoneResting => 'Repos';

  @override
  String get statZoneLight => 'Léger';

  @override
  String get statZoneCardio => 'Cardio';

  @override
  String get statZonePeak => 'Pic';

  @override
  String get statZoneIdle => 'Inactif';

  @override
  String get statBpmMoodScatterTitle => 'Nuage BPM × Humeur & tendance';

  @override
  String get statGoalLabel => 'Objectif';

  @override
  String statGoalWithVal(String val) {
    return 'Objectif $val';
  }

  @override
  String statPaceWithVal(String val) {
    return 'Rythme $val/j';
  }

  @override
  String statMoodScoreInline(int score) {
    return 'Humeur $score/5';
  }

  @override
  String get statHabitMatrixTitle =>
      'Matrice de corrélation Habitude × Habitude';

  @override
  String get statHabitMatrixSubtitle =>
      'Corrélation de Pearson r par paire avec p-values bilatérales';

  @override
  String statZoneTooltip(int rest, int light, int cardio, int peak) {
    return 'Repos ${rest}m · Léger ${light}m\nCardio ${cardio}m · Pic ${peak}m';
  }

  @override
  String get statScatterNeedOverlap =>
      'Au moins 2 jours communs FC + humeur requis.';

  @override
  String get statHealthCorrTitle => 'Sommeil, pas & VFC (RMSSD) × Humeur';

  @override
  String get statHealthCorrSubtitle =>
      'Corrélations biométriques quotidiennes avec p-values bilatérales';

  @override
  String get statHealthCorrEmpty =>
      'Synchronisez Health Connect (sommeil & pas) ou diffusez la VFC (RMSSD) depuis un capteur BLE/Wear OS.';

  @override
  String get statNoDataInRange => 'Aucune donnée sur cette période';

  @override
  String get statNeed3Days => 'Min. 3j';

  @override
  String statAvgDaysLabel(String avg, int count) {
    return 'Moy. $avg · n=$count jours';
  }

  @override
  String statBpmTooltip(int bpm, int mood) {
    return '$bpm bpm · Humeur $mood/5';
  }

  @override
  String statBiometricsTooltip(int rest, int avg, int max) {
    return 'Repos : $rest · Moy. : $avg · Max : $max';
  }

  @override
  String statSmallSampleTooltip(int n, int threshold) {
    return 'Petit échantillon (n=$n < $threshold)';
  }

  @override
  String statLowSampleBadge(int n) {
    return 'n faible ($n)';
  }

  @override
  String get statMetricSleepDuration => 'Durée de sommeil';

  @override
  String get statMetricDailySteps => 'Pas quotidiens';

  @override
  String get statMetricHrvRmssd => 'VFC (RMSSD)';

  @override
  String statRecapAvgSleep(String sleep, String r) {
    return 'Sommeil moy. $sleep$r';
  }

  @override
  String statRecapHrvNote(int hrv, String r) {
    return 'VFC $hrv ms$r';
  }

  @override
  String get statHrTitle => 'Fréquence cardiaque';

  @override
  String get statHrRefreshTooltip =>
      'Actualiser les statistiques de télémétrie';

  @override
  String get statHrBleSheetTitle => 'Capteurs cardiaques Bluetooth LE';

  @override
  String get statHrBleSheetSubtitle =>
      'Sélectionnez votre ceinture ou capteur cardiaque (0x180D GATT) :';

  @override
  String get statHrBleScanning => 'Recherche d\'appareils BLE à proximité...';

  @override
  String get statHrBleConnect => 'Connecter';

  @override
  String statHrBleConnectedSnack(String name) {
    return 'Connecté à $name ! Diffusion en direct active.';
  }

  @override
  String statHrBleFailedSnack(String name) {
    return 'Échec de connexion à $name.';
  }

  @override
  String get statHrStatusPaused => 'En pause';

  @override
  String statHrStatusLive(String source) {
    return 'Direct · $source';
  }

  @override
  String get statHrStatusOffline => 'Hors ligne';

  @override
  String get statHrSessionMin => 'Min. session';

  @override
  String get statHrSessionAvg => 'Moy. session';

  @override
  String get statHrSessionMax => 'Max. session';

  @override
  String get statHrLiveStreamBtn => 'Flux en direct';

  @override
  String get statHrDisconnectWsBtn => 'Déconnecter WS';

  @override
  String get statHrPairBleBtn => 'Associer BLE';

  @override
  String statHrDisconnectBleBtn(String device) {
    return 'Déconnecter $device';
  }

  @override
  String get statHrResumeBtn => 'Reprendre';

  @override
  String get statHrPauseBtn => 'Pause';

  @override
  String get statHrIngestionPausedSnack => 'Collecte de télémétrie en pause';

  @override
  String get statHrIngestionResumedSnack => 'Collecte de télémétrie reprise';

  @override
  String get statHrIngestionToggleFailed =>
      'Échec du changement de pause (vérifiez la synchronisation)';

  @override
  String get statHrRecoveryHigh => 'Récupération élevée';

  @override
  String get statHrRecoveryBalanced => 'Équilibrée';

  @override
  String get statHrRecoveryLow => 'Faible / Sollicitée';

  @override
  String get statHrRecoveryAwaiting => 'En attente de données RR';

  @override
  String get statHrHrvTitle => 'VFC & Récupération';

  @override
  String get statHrRrBeats => 'Battements RR';

  @override
  String get statHrHrvActiveHint =>
      'Variabilité battement par battement calculée localement et enregistrée dans les métriques du jour.';

  @override
  String get statHrHrvEmptyHint =>
      'Associez un capteur BLE transmettant les intervalles RR (0x2A37) pour obtenir la VFC et la récupération.';

  @override
  String get statHrWaveformTitle => 'Flux de télémétrie en temps réel';

  @override
  String statHrSamplesCount(int count) {
    return '$count mesures';
  }

  @override
  String get statHr60sWindow => 'Fenêtre 60s';

  @override
  String get statHrWaveformEmpty =>
      'Connectez le flux en direct ou associez un capteur BLE pour voir la courbe';

  @override
  String statHrWaveformSemantics(
      int count, int latest, int min, int avg, int max) {
    return 'Courbe cardiaque en temps réel : $count mesures, dernier $latest BPM, min $min, moyenne $avg, max $max BPM';
  }

  @override
  String get statHrWindowStatsTitle => 'Statistiques sur la fenêtre';

  @override
  String get statHr24h => '24H';

  @override
  String get statHr7d => '7J';

  @override
  String get statHr30d => '30J';

  @override
  String get statHrStatMin => 'Min';

  @override
  String get statHrStatAvg => 'Moy';

  @override
  String get statHrStatMax => 'Max';

  @override
  String get statHrStatActive => 'Actif';

  @override
  String get statHrStatBurn => 'Dépense';

  @override
  String get statHrPairWatchTitle => 'Associer une montre Wear OS';

  @override
  String get statHrPairWatchSubtitle =>
      'Ouvrez Pawsitive WatchApp, touchez Lier pour obtenir un code à 6 chiffres et validez-le ci-dessous.';

  @override
  String get statHrApproveBtn => 'Valider';

  @override
  String get statHrAutoPairBtn => 'Association auto de la montre (Bluetooth)';

  @override
  String get statHrIdleStatus =>
      'Inactif — Prêt à diffuser ou suivre la fréquence cardiaque';

  @override
  String get statCoreWearUnavailable => 'Compagnon Wear indisponible';

  @override
  String get statCoreWearPlayUnavailable =>
      'Services Google Play Wear OS indisponibles';

  @override
  String get statCoreWearPushFailed => 'Échec de l\'envoi Wear';

  @override
  String get statCoreWearConfigureUrlFirst =>
      'Configurez d\'abord l\'URL du serveur dans Synchronisation cloud.';

  @override
  String get statCoreWearHttpsRequired =>
      'L\'URL du serveur nécessite HTTPS (ou activez HTTP sur LAN).';

  @override
  String get statCoreWearUnreachable =>
      'Impossible de joindre la couche de données Wear OS.';

  @override
  String statCoreWearSyncedCount(int count) {
    return 'URL du serveur synchronisée avec $count montre(s) connectée(s).';
  }

  @override
  String get statCoreWearQueued =>
      'URL du serveur mise en file d\'attente pour la montre Wear OS.';

  @override
  String get statCoreWearSignInFirst =>
      'Connectez-vous et configurez l\'URL du serveur dans Synchronisation cloud.';

  @override
  String get statCoreWearUrlSentGetCode =>
      'URL envoyée à la montre ! Touchez « Obtenir un code » sur votre montre.';

  @override
  String get statCoreWearUrlQueuedOpenPair =>
      'URL mise en file d\'attente ! Ouvrez l\'écran d\'association sur la montre.';

  @override
  String statCoreWearAutoPairedCount(int count) {
    return '$count montre(s) associée(s) automatiquement avec un jeton de télémétrie !';
  }

  @override
  String get statCoreWearAutoPairQueued =>
      'Configuration synchronisée — la montre s\'associera dès qu\'elle sera à portée Bluetooth.';

  @override
  String get statCoreTelConfigureSync =>
      'Configurez l\'URL du serveur et le jeton dans Paramètres → Synchronisation';

  @override
  String get statCoreTelHttpsRequired =>
      'HTTPS/WSS requis sauf si HTTP sur LAN est activé dans Synchronisation';

  @override
  String get statCoreTelConnectingWs =>
      'Connexion au flux serveur en direct...';

  @override
  String get statCoreTelConnectedWs =>
      'Connecté au flux de télémétrie en direct';

  @override
  String get statCoreTelWsError =>
      'Erreur WebSocket — vérifiez la connexion serveur';

  @override
  String get statCoreTelWsDisconnected =>
      'Flux de télémétrie en direct déconnecté';

  @override
  String statCoreTelWsFailed(String error) {
    return 'Échec de connexion WebSocket : $error';
  }

  @override
  String get statCoreTelDisconnectedStream => 'Déconnecté du flux en direct';

  @override
  String statCoreTelPushedBpm(int bpm) {
    return '$bpm BPM envoyé au serveur';
  }

  @override
  String get statCoreTelServerPaused423 =>
      'Collecte serveur en pause (HTTP 423)';

  @override
  String get statCoreTelEnter6Digit =>
      'Saisissez le code à 6 chiffres affiché sur votre montre.';

  @override
  String get statCoreTelConfigureSyncPeriod =>
      'Configurez l\'URL du serveur et le jeton dans Paramètres → Synchronisation.';

  @override
  String get statCoreTelWatchPaired =>
      'Montre associée ! Un jeton de télémétrie dédié lui a été envoyé.';

  @override
  String statCoreTelPairingFailedHttp(int code) {
    return 'Échec de l\'association (HTTP $code). Vérifiez le code ou le jeton.';
  }

  @override
  String statCoreTelApproveFailed(String error) {
    return 'Impossible de valider le code de la montre : $error';
  }

  @override
  String get statCoreTelBlePermDenied =>
      'Permission Bluetooth refusée. Autorisez Appareils à proximité dans les paramètres.';

  @override
  String get statCoreTelBleUnsupported =>
      'Bluetooth LE n\'est pas pris en charge sur cet appareil';

  @override
  String get statCoreTelBleScanning => 'Recherche de capteurs cardiaques...';

  @override
  String statCoreTelBleScanFailed(String error) {
    return 'Échec de la recherche BLE : $error';
  }

  @override
  String statCoreTelBleConnecting(String name) {
    return 'Connexion à $name...';
  }

  @override
  String statCoreTelBleDisconnectedFrom(String name) {
    return 'Déconnecté de $name';
  }

  @override
  String statCoreTelBleNoHrService(String name) {
    return '$name n\'expose pas le service cardiaque (0x180D)';
  }

  @override
  String statCoreTelBleStreaming(int bpm, String name) {
    return 'Diffusion $bpm BPM depuis $name';
  }

  @override
  String statCoreTelBleConnected(String name) {
    return 'Connecté à $name — Diffusion 0x180D GATT';
  }

  @override
  String statCoreTelBleConnFailed(String error) {
    return 'Échec de connexion : $error';
  }

  @override
  String get statCoreTelBleMonitorDisconnected =>
      'Capteur cardiaque BLE déconnecté';

  @override
  String get statCoreTelBleDefaultName => 'Capteur cardiaque';

  @override
  String get statCoreSyncOffline => 'Hors ligne';

  @override
  String get statCoreSyncSyncing => 'Synchronisation...';

  @override
  String get statCoreSyncVaultLocked => 'Coffre verrouillé';

  @override
  String get statCoreSyncSynced => 'Synchronisé';

  @override
  String get statCoreSyncNoServer =>
      'Aucun serveur de synchronisation configuré';

  @override
  String get statCoreSyncHttpsRequired =>
      'HTTPS requis (activez HTTP sur LAN pour les serveurs locaux)';

  @override
  String statCoreSyncHttpStatus(int code) {
    return 'Le serveur a renvoyé HTTP $code';
  }

  @override
  String get statCoreSyncCompatible => 'Compatible avec le serveur';

  @override
  String statCoreSyncProtocolUnsupported(int server, int client) {
    return 'Protocole v$server non pris en charge (attendu v$client)';
  }

  @override
  String statCoreSyncUpdateRequired(String minVersion, String clientVersion) {
    return 'Mise à jour requise : le serveur exige v$minVersion+ (installée v$clientVersion)';
  }

  @override
  String get statCoreSyncExactMatch => 'Version exacte correspondante';

  @override
  String statCoreSyncMajorMismatch(String clientVersion, String serverVersion) {
    return 'Incompatibilité majeure (Client v$clientVersion vs Serveur v$serverVersion)';
  }

  @override
  String statCoreSyncMinorDiff(String clientVersion, String serverVersion) {
    return 'Différence mineure/correctif (Client v$clientVersion vs Serveur v$serverVersion)';
  }

  @override
  String get statCoreSyncUnreachable => 'Impossible de joindre le serveur';

  @override
  String get statCoreWidgetTapToLog => 'Appuyer pour noter';

  @override
  String get statCoreReminderChannelName => 'Rappels quotidiens';

  @override
  String get statCoreReminderChannelDesc =>
      'Rappels pour noter votre humeur et vos habitudes';

  @override
  String get statCoreBiometricReason =>
      'Authentifiez-vous pour accéder à Pawsitive';
}
