import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../../l10n/app_localizations.dart';
import '../localization/locale_controller.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import 'package:uuid/uuid.dart';

import '../../features/entry/domain/models/day_entry.dart';
import '../../features/reminders/domain/models/reminder.dart';
import '../database/local_database.dart';
import '../security/biometric_service.dart';

/// Top-level background entry point for inline notification mood quick-log actions.
@pragma('vm:entry-point')
Future<void> pawsitiveNotificationBackgroundHandler(
  NotificationResponse response,
) async {
  await ReminderService.handleQuickMoodActionResponse(response);
}

class ReminderService {
  static final ReminderService instance = ReminderService._internal();

  ReminderService._internal();

  static const String _prefsKey = 'pawsitive_daily_reminders';
  static const String _initializedKey = 'pawsitive_reminders_initialized';
  static const String _lastRescheduleDateKey =
      'pawsitive_reminders_last_reschedule_date';
  static const String _streakNudgePrefKey = 'pawsitive_streak_nudge_enabled';
  static const int _streakNudgeNotificationId = 999888;
  static const String _channelId = 'pawsitive_daily_reminders';
  static const String _iosCategoryId = 'pawsitive_mood_reminder';

  static AppLocalizations _l10n() {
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

  static const String payloadOpenToday = 'open_today';
  static const String payloadDatePrefix = 'open_date:';
  static const String payloadTimePrefix = 'open_time:';
  static const String quickMoodActionPrefix = 'quick_mood_';

  static const List<AndroidNotificationAction> quickMoodActions = [
    AndroidNotificationAction('quick_mood_1', '1',
        showsUserInterface: false, cancelNotification: true),
    AndroidNotificationAction('quick_mood_2', '2',
        showsUserInterface: false, cancelNotification: true),
    AndroidNotificationAction('quick_mood_3', '3',
        showsUserInterface: false, cancelNotification: true),
    AndroidNotificationAction('quick_mood_4', '4',
        showsUserInterface: false, cancelNotification: true),
    AndroidNotificationAction('quick_mood_5', '5',
        showsUserInterface: false, cancelNotification: true),
  ];

  static final List<DarwinNotificationCategory> _iosNotificationCategories = [
    DarwinNotificationCategory(
      _iosCategoryId,
      actions: <DarwinNotificationAction>[
        DarwinNotificationAction.plain('quick_mood_1', '1 · Awful'),
        DarwinNotificationAction.plain('quick_mood_2', '2 · Bad'),
        DarwinNotificationAction.plain('quick_mood_3', '3 · Meh'),
        DarwinNotificationAction.plain('quick_mood_4', '4 · Good'),
        DarwinNotificationAction.plain('quick_mood_5', '5 · Rad'),
      ],
    ),
  ];

  /// Maximum number of individual per-date notifications scheduled ahead per reminder.
  /// Each carries its exact assigned `open_date:YYYY-MM-DD` payload so tapping
  /// after midnight (e.g. a 23:55 reminder tapped at 00:15) opens the exact day.
  static const int rollingHorizonDays = 30;
  static const int _maxTotalScheduledAlarmsAndroid = 240;
  static const int _maxTotalScheduledAlarmsIos =
      60; // iOS UNUserNotificationCenter caps at 64

  static int get _maxTotalScheduledAlarms =>
      defaultTargetPlatform == TargetPlatform.iOS
          ? _maxTotalScheduledAlarmsIos
          : _maxTotalScheduledAlarmsAndroid;

  final FlutterLocalNotificationsPlugin _notificationsPlugin =
      FlutterLocalNotificationsPlugin();

  VoidCallback? onOpenTodayRequested;
  ValueChanged<DateTime>? onOpenDateRequested;
  VoidCallback? onQuickMoodLogged;
  bool _isInitialized = false;

  /// Parses an inline notification action ID (`quick_mood_1`..`quick_mood_5`) into score 1..5.
  static int? parseQuickMoodActionId(String? actionId) {
    if (actionId == null || !actionId.startsWith(quickMoodActionPrefix))
      return null;
    final parsed =
        int.tryParse(actionId.substring(quickMoodActionPrefix.length));
    if (parsed == null || parsed < 1 || parsed > 5) return null;
    return parsed;
  }

  /// Logs a mood check-in directly from a notification action button into SQLite.
  static Future<DayEntry?> handleQuickMoodActionResponse(
    NotificationResponse response, {
    LocalDatabase? db,
    DateTime? now,
  }) async {
    final score = parseQuickMoodActionId(response.actionId);
    if (score == null) return null;

    final refNow = now ?? DateTime.now();
    final targetDate =
        resolveTargetDateFromPayload(response.payload, now: refNow) ??
            DateTime(refNow.year, refNow.month, refNow.day);
    final dateKey = formatDateKey(targetDate);
    final nowMs = refNow.toUtc().millisecondsSinceEpoch;
    final database = db ?? LocalDatabase.instance;

    final existing = await database.getEntryByDate(dateKey);
    final DayEntry updated;
    if (existing != null && !existing.isDeleted) {
      final paddedTs = [
        ...existing.scoreTimestamps,
        if (existing.scoreTimestamps.length < existing.scores.length)
          ...List<int>.filled(
            existing.scores.length - existing.scoreTimestamps.length,
            0,
          ),
        nowMs,
      ];
      updated = existing.copyWith(
        score: score,
        scores: [...existing.scores, score],
        scoreTimestamps: paddedTs,
        isSynced: false,
        updatedAt: nowMs,
      );
    } else {
      updated = DayEntry(
        date: dateKey,
        score: score,
        scores: [score],
        scoreTimestamps: [nowMs],
        paletteId: 'classic',
        isSynced: false,
        createdAt: nowMs,
        updatedAt: nowMs,
      );
    }
    await database.upsertEntry(updated);
    await instance.onEntryLoggedForDate(dateKey);
    instance.onQuickMoodLogged?.call();
    return updated;
  }

  /// Pure helper computing which calendar dates should be scheduled for [reminder]
  /// over [horizonDays], enforcing `reminder.days` (ISO 1..7) and `reminder.skipIfLogged`.
  static List<DateTime> computeScheduledDates(
    Reminder reminder, {
    required DateTime now,
    int horizonDays = rollingHorizonDays,
    bool todayAlreadyLogged = false,
  }) {
    if (!reminder.isEnabled || reminder.isDeleted) return const [];
    final today = DateTime(now.year, now.month, now.day);
    DateTime start =
        DateTime(now.year, now.month, now.day, reminder.hour, reminder.minute);
    if (start.isBefore(now)) {
      start = start.add(const Duration(days: 1));
    }

    final result = <DateTime>[];
    final clamped = horizonDays.clamp(1, rollingHorizonDays);
    for (int offset = 0; offset < clamped; offset++) {
      final candidate = DateTime(
        start.year,
        start.month,
        start.day + offset,
        reminder.hour,
        reminder.minute,
      );
      if (!reminder.isScheduledForWeekday(candidate.weekday)) {
        continue;
      }
      final isToday = candidate.year == today.year &&
          candidate.month == today.month &&
          candidate.day == today.day;
      if (isToday && reminder.skipIfLogged && todayAlreadyLogged) {
        continue;
      }
      result.add(candidate);
    }
    return result;
  }

  /// Formats a local calendar date as `YYYY-MM-DD`.
  static String formatDateKey(DateTime dt) =>
      '${dt.year.toString().padLeft(4, '0')}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';

  /// Encodes an exact calendar date into a notification payload.
  static String buildDatePayload(DateTime dt) =>
      '$payloadDatePrefix${formatDateKey(dt)}';

  /// Encodes a repeating fallback time (`HH:mm`) into a notification payload.
  static String buildFallbackTimePayload(int hour, int minute) =>
      '$payloadTimePrefix${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

  /// Deterministic, collision-free 31-bit notification ID for a reminder's slot.
  static int occurrenceNotificationId(Reminder reminder, int slotIndex) {
    return (((reminder.notificationId & 0x03FFFFFF) << 5) |
            (slotIndex & 0x1F)) &
        0x7FFFFFFF;
  }

  /// Resolves which calendar day a tapped notification belongs to:
  /// - `open_date:YYYY-MM-DD` -> exact assigned date (works even days later).
  /// - `open_time:HH:mm` -> if tapped earlier in the day than the scheduled
  ///   time (e.g., 23:55 reminder tapped at 00:15), resolves to yesterday.
  /// - `open_today` -> today (backward compatibility).
  static DateTime? resolveTargetDateFromPayload(String? payload,
      {DateTime? now}) {
    if (payload == null || payload.isEmpty) return null;
    final ref = now ?? DateTime.now();
    final today = DateTime(ref.year, ref.month, ref.day);

    if (payload.startsWith(payloadDatePrefix)) {
      final raw = payload.substring(payloadDatePrefix.length).trim();
      final parts = raw.split('-');
      if (parts.length == 3) {
        final y = int.tryParse(parts[0]);
        final m = int.tryParse(parts[1]);
        final d = int.tryParse(parts[2]);
        if (y != null && m != null && d != null) {
          return DateTime(y, m, d);
        }
      }
      return today;
    }

    if (payload.startsWith(payloadTimePrefix)) {
      final raw = payload.substring(payloadTimePrefix.length).trim();
      final parts = raw.split(':');
      if (parts.length == 2) {
        final h = int.tryParse(parts[0]);
        final m = int.tryParse(parts[1]);
        if (h != null && m != null) {
          final nowMinutes = ref.hour * 60 + ref.minute;
          final scheduledMinutes = h * 60 + m;
          // Tapped after midnight before the next day's scheduled time -> belongs to yesterday
          if (nowMinutes < scheduledMinutes) {
            return today.subtract(const Duration(days: 1));
          }
          return today;
        }
      }
      return today;
    }

    if (payload == payloadOpenToday) {
      return today;
    }

    return null;
  }

  void _dispatchNotificationTap(String? payload) {
    final targetDate = resolveTargetDateFromPayload(payload);
    if (targetDate == null) return;
    if (onOpenDateRequested != null) {
      onOpenDateRequested!(targetDate);
    } else {
      onOpenTodayRequested?.call();
    }
  }

  Future<void> initialize({
    VoidCallback? onOpenToday,
    ValueChanged<DateTime>? onOpenDate,
    VoidCallback? onQuickMoodLoggedCallback,
  }) async {
    if (onOpenToday != null) {
      onOpenTodayRequested = onOpenToday;
    }
    if (onOpenDate != null) {
      onOpenDateRequested = onOpenDate;
    }
    if (onQuickMoodLoggedCallback != null) {
      onQuickMoodLogged = onQuickMoodLoggedCallback;
    }

    if (_isInitialized) return;

    // Initialize time zone database and set device local timezone
    tz.initializeTimeZones();
    try {
      final tzInfo = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(tzInfo.identifier));
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error setting local timezone: $e');
      }
    }

    const AndroidInitializationSettings initializationSettingsAndroid =
        AndroidInitializationSettings('@mipmap/ic_launcher');

    final DarwinInitializationSettings initializationSettingsDarwin =
        DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
      notificationCategories: _iosNotificationCategories,
    );

    final InitializationSettings initializationSettings =
        InitializationSettings(
      android: initializationSettingsAndroid,
      iOS: initializationSettingsDarwin,
    );

    await _notificationsPlugin.initialize(
      initializationSettings,
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        if (parseQuickMoodActionId(response.actionId) != null) {
          handleQuickMoodActionResponse(response);
        } else {
          _dispatchNotificationTap(response.payload);
        }
      },
      onDidReceiveBackgroundNotificationResponse:
          pawsitiveNotificationBackgroundHandler,
    );

    // Check if app was launched by tapping a notification
    final NotificationAppLaunchDetails? launchDetails =
        await _notificationsPlugin.getNotificationAppLaunchDetails();
    if (launchDetails != null && launchDetails.didNotificationLaunchApp) {
      _dispatchNotificationTap(launchDetails.notificationResponse?.payload);
    }

    _isInitialized = true;

    // Seed default reminder on initial run if not yet initialized
    await _seedDefaultReminderIfNeeded();

    // Refresh the rolling per-date window at most once per calendar day on startup
    await rescheduleAllActiveIfStale();
  }

  Future<bool> requestPermissions() async {
    final androidImplementation =
        _notificationsPlugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();

    if (androidImplementation != null) {
      final granted = await BiometricService.instance.runWithLockSuppressed(
        () => androidImplementation.requestNotificationsPermission(),
      );
      return granted ?? false;
    }

    final iosImplementation =
        _notificationsPlugin.resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin>();

    if (iosImplementation != null) {
      final granted = await BiometricService.instance.runWithLockSuppressed(
        () => iosImplementation.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        ),
      );
      return granted ?? false;
    }
    return true;
  }

  /// Checks whether Android exact alarms (`SCHEDULE_EXACT_ALARM`) are allowed.
  Future<bool> canScheduleExactAlarms() async {
    final androidImplementation =
        _notificationsPlugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    if (androidImplementation == null) return true;
    try {
      return await androidImplementation.canScheduleExactNotifications() ??
          false;
    } catch (_) {
      return false;
    }
  }

  /// Prompts the user to grant Android's "Alarms & reminders" permission and re-arms schedules.
  Future<bool> requestExactAlarmPermission() async {
    final androidImplementation =
        _notificationsPlugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    if (androidImplementation == null) return true;
    try {
      final granted = await BiometricService.instance.runWithLockSuppressed(
        () => androidImplementation.requestExactAlarmsPermission(),
      );
      await rescheduleAllActive();
      return granted ?? await canScheduleExactAlarms();
    } catch (_) {
      return false;
    }
  }

  Future<void> _seedDefaultReminderIfNeeded() async {
    final prefs = await SharedPreferences.getInstance();
    final bool alreadySeeded = prefs.getBool(_initializedKey) ?? false;

    if (!alreadySeeded) {
      final defaultReminder = Reminder(
        id: const Uuid().v4(),
        hour: 20, // 8:00 PM
        minute: 0,
        message: Reminder.defaultMessage,
        isEnabled: true,
      );

      final reminders = [defaultReminder];
      await prefs.setString(
        _prefsKey,
        jsonEncode(reminders.map((r) => r.toJson()).toList()),
      );
      await prefs.setBool(_initializedKey, true);

      await _scheduleNotification(defaultReminder);
    }
  }

  Future<List<Reminder>> getRemindersIncludingDeleted() async {
    final prefs = await SharedPreferences.getInstance();
    final String? rawJson = prefs.getString(_prefsKey);
    if (rawJson == null || rawJson.isEmpty) {
      return [];
    }

    try {
      final List<dynamic> decoded = jsonDecode(rawJson) as List<dynamic>;
      bool hadCorrupted = false;
      final reminders = decoded.map((item) {
        final r = Reminder.fromJson(item as Map<String, dynamic>);
        if (r.message.startsWith('pawenc1:')) {
          hadCorrupted = true;
          return r.copyWith(message: Reminder.defaultMessage);
        }
        return r;
      }).toList();

      if (hadCorrupted) {
        await prefs.setString(
          _prefsKey,
          jsonEncode(reminders.map((r) => r.toJson()).toList()),
        );
      }
      return reminders;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error decoding reminders: $e');
      }
      return [];
    }
  }

  Future<List<Reminder>> getReminders() async {
    final all = await getRemindersIncludingDeleted();
    return all.where((r) => !r.isDeleted).toList();
  }

  Future<void> saveReminder(Reminder reminder) async {
    final nowUtc = DateTime.now().toUtc().millisecondsSinceEpoch;
    final stamped = reminder.copyWith(updatedAt: nowUtc, isDeleted: false);
    final reminders = await getRemindersIncludingDeleted();
    final index = reminders.indexWhere((r) => r.id == stamped.id);

    if (index >= 0) {
      reminders[index] = stamped;
    } else {
      reminders.add(stamped);
    }

    await _persistReminders(reminders);
    await LocalDatabase.markTaxonomyDirty();

    if (stamped.isEnabled) {
      await _scheduleNotification(stamped);
    } else {
      await _cancelReminderSlots(stamped);
    }
  }

  Future<void> toggleReminder(String id, bool enabled) async {
    final nowUtc = DateTime.now().toUtc().millisecondsSinceEpoch;
    final reminders = await getRemindersIncludingDeleted();
    final index = reminders.indexWhere((r) => r.id == id && !r.isDeleted);
    if (index >= 0) {
      final updated = reminders[index].copyWith(
        isEnabled: enabled,
        updatedAt: nowUtc,
      );
      reminders[index] = updated;
      await _persistReminders(reminders);
      await LocalDatabase.markTaxonomyDirty();

      if (enabled) {
        await _scheduleNotification(updated);
      } else {
        await _cancelReminderSlots(updated);
      }
    }
  }

  Future<void> deleteReminder(String id) async {
    final nowUtc = DateTime.now().toUtc().millisecondsSinceEpoch;
    final reminders = await getRemindersIncludingDeleted();
    final index = reminders.indexWhere((r) => r.id == id);
    if (index >= 0) {
      final existing = reminders[index];
      reminders[index] = existing.copyWith(
        isEnabled: false,
        isDeleted: true,
        updatedAt: nowUtc,
      );
      await _persistReminders(reminders);
      await LocalDatabase.markTaxonomyDirty();
      await _cancelReminderSlots(existing);
    }
  }

  /// Refreshes the rolling 14-day schedules once per calendar day on app resume.
  Future<void> rescheduleAllActiveIfStale() async {
    final prefs = await SharedPreferences.getInstance();
    final todayKey = formatDateKey(DateTime.now());
    if (prefs.getString(_lastRescheduleDateKey) == todayKey) return;
    await rescheduleAllActive();
  }

  Future<void> rescheduleAllActive() async {
    final reminders = await getReminders();
    final exactAllowed = await canScheduleExactAlarms();
    final activeCount = reminders.where((r) => r.isEnabled).length;
    final horizonDays = activeCount > 0
        ? (_maxTotalScheduledAlarms ~/ activeCount).clamp(7, rollingHorizonDays)
        : rollingHorizonDays;

    for (final reminder in reminders) {
      if (reminder.isEnabled) {
        await _scheduleNotification(
          reminder,
          exactAllowedOverride: exactAllowed,
          horizonDays: horizonDays,
        );
      } else {
        await _cancelReminderSlots(reminder);
      }
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _lastRescheduleDateKey, formatDateKey(DateTime.now()));
  }

  Future<void> _persistReminders(List<Reminder> reminders) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _prefsKey,
      jsonEncode(reminders.map((r) => r.toJson()).toList()),
    );
  }

  Future<bool> isStreakNudgeEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_streakNudgePrefKey) ?? false;
  }

  Future<void> setStreakNudgeEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_streakNudgePrefKey, enabled);
    if (!enabled) {
      try {
        await _notificationsPlugin.cancel(_streakNudgeNotificationId);
      } catch (_) {
        // Ignored on unsupported platforms
      }
    }
  }

  /// Schedules a gentle 21:30 streak-at-risk nudge if enabled, user has an active streak >= 2,
  /// and today has not been logged yet. Cancels the nudge immediately if today is already logged.
  Future<void> syncStreakAtRiskNudge({
    required int currentStreak,
    required bool todayLogged,
    DateTime? now,
  }) async {
    try {
      await _notificationsPlugin.cancel(_streakNudgeNotificationId);
    } catch (_) {
      // Ignored in tests
    }
    if (todayLogged || currentStreak < 2) return;
    if (!(await isStreakNudgeEnabled())) return;

    try {
      tz.Location location;
      try {
        location = tz.local;
      } catch (_) {
        tz.initializeTimeZones();
        location = tz.local;
      }
      final ref = now ?? DateTime.now();
      final nudgeTime =
          tz.TZDateTime(location, ref.year, ref.month, ref.day, 21, 30);
      if (nudgeTime.isBefore(tz.TZDateTime.now(location))) return;

      final exactAllowed = await canScheduleExactAlarms();
      final l10n = _l10n();
      final androidDetails = AndroidNotificationDetails(
        _channelId,
        l10n.statCoreReminderChannelName,
        channelDescription: l10n.statCoreReminderChannelDesc,
        importance: Importance.high,
        priority: Priority.high,
        icon: '@mipmap/ic_launcher',
        actions: quickMoodActions,
      );
      const iosDetails = DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
        categoryIdentifier: _iosCategoryId,
      );
      await _notificationsPlugin.zonedSchedule(
        _streakNudgeNotificationId,
        'Protect your $currentStreak-day streak',
        'Take 5 seconds to log today\'s mood before midnight.',
        nudgeTime,
        NotificationDetails(android: androidDetails, iOS: iosDetails),
        androidScheduleMode: exactAllowed
            ? AndroidScheduleMode.exactAllowWhileIdle
            : AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        payload: buildDatePayload(DateTime(ref.year, ref.month, ref.day)),
      );
    } catch (_) {
      // Best-effort scheduling
    }
  }

  /// Called whenever an entry is saved for [isoDate]: cancels today's pending
  /// notifications for any `skipIfLogged` reminders (and cancels today's streak nudge).
  Future<void> onEntryLoggedForDate(String isoDate) async {
    final todayKey = formatDateKey(DateTime.now());
    if (isoDate != todayKey) return;

    try {
      await _notificationsPlugin.cancel(_streakNudgeNotificationId);
    } catch (_) {
      // Ignored in tests
    }

    final reminders = await getReminders();
    for (final r in reminders) {
      if (r.isEnabled && r.skipIfLogged) {
        await _scheduleNotification(r, todayLoggedOverride: true);
      }
    }
  }

  Future<bool> _isTodayLogged() async {
    try {
      final todayKey = formatDateKey(DateTime.now());
      final existing = await LocalDatabase.instance.getEntryByDate(todayKey);
      return existing != null && !existing.isDeleted;
    } catch (_) {
      return false;
    }
  }

  Future<void> _scheduleNotification(
    Reminder reminder, {
    bool? exactAllowedOverride,
    int? horizonDays,
    bool? todayLoggedOverride,
  }) async {
    try {
      await _cancelReminderSlots(reminder);

      final exactAllowed =
          exactAllowedOverride ?? await canScheduleExactAlarms();
      final scheduleMode = exactAllowed
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle;
      final daysToSchedule =
          (horizonDays ?? rollingHorizonDays).clamp(1, rollingHorizonDays);
      final todayLogged = todayLoggedOverride ??
          (reminder.skipIfLogged ? await _isTodayLogged() : false);

      tz.Location location;
      try {
        location = tz.local;
      } catch (_) {
        tz.initializeTimeZones();
        location = tz.local;
      }
      final nowLocal = DateTime.now();
      final scheduledOccurrences = computeScheduledDates(
        reminder,
        now: nowLocal,
        horizonDays: daysToSchedule,
        todayAlreadyLogged: todayLogged,
      );

      final l10n = _l10n();
      final androidDetails = AndroidNotificationDetails(
        _channelId,
        l10n.statCoreReminderChannelName,
        channelDescription: l10n.statCoreReminderChannelDesc,
        importance: Importance.high,
        priority: Priority.high,
        icon: '@mipmap/ic_launcher',
        actions: quickMoodActions,
      );
      const iosDetails = DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
        categoryIdentifier: _iosCategoryId,
      );
      final notificationDetails = NotificationDetails(
        android: androidDetails,
        iOS: iosDetails,
      );

      for (int slot = 0; slot < scheduledOccurrences.length; slot++) {
        final dt = scheduledOccurrences[slot];
        final scheduledDate = tz.TZDateTime(
          location,
          dt.year,
          dt.month,
          dt.day,
          dt.hour,
          dt.minute,
        );
        final assignedDay = DateTime(dt.year, dt.month, dt.day);

        await _notificationsPlugin.zonedSchedule(
          occurrenceNotificationId(reminder, slot),
          'Pawsitive',
          reminder.effectiveMessage,
          scheduledDate,
          notificationDetails,
          androidScheduleMode: scheduleMode,
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
          payload: buildDatePayload(assignedDay),
        );
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error scheduling reminder: $e');
      }
    }
  }

  Future<void> _cancelReminderSlots(Reminder reminder) async {
    try {
      // Cancel legacy single ID + all rolling horizon slots
      await _notificationsPlugin.cancel(reminder.notificationId);
      for (int slot = 0; slot < rollingHorizonDays; slot++) {
        await _notificationsPlugin
            .cancel(occurrenceNotificationId(reminder, slot));
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error cancelling notification slots: $e');
      }
    }
  }

  /// Sends an immediate test notification assigned to [assignedDate] (default today).
  Future<void> showTestNotification(
      {String? message, DateTime? assignedDate}) async {
    final l10n = _l10n();
    final androidDetails = AndroidNotificationDetails(
      _channelId,
      l10n.statCoreReminderChannelName,
      channelDescription: l10n.statCoreReminderChannelDesc,
      importance: Importance.high,
      priority: Priority.high,
      icon: '@mipmap/ic_launcher',
    );

    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
      categoryIdentifier: _iosCategoryId,
    );

    final notificationDetails = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    await _notificationsPlugin.show(
      999999,
      'Pawsitive',
      message ?? Reminder.defaultMessage,
      notificationDetails,
      payload: buildDatePayload(assignedDate ?? DateTime.now()),
    );
  }

  Future<void> applyRemoteReminders(
      List<Map<String, dynamic>> remoteReminders) async {
    if (remoteReminders.isEmpty) return;
    final current = await getRemindersIncludingDeleted();
    final Map<String, Reminder> reminderMap = {
      for (final r in current) r.id: r
    };

    for (final raw in remoteReminders) {
      final id = raw['id']?.toString() ?? '';
      if (id.isEmpty) continue;
      final rawMsg = raw['message']?.toString() ?? '';
      if (rawMsg.startsWith('pawenc1:')) {
        continue; // Refuse to overwrite local reminder with ciphertext envelope
      }
      final incoming = Reminder.fromJson(raw);
      final existing = reminderMap[id];
      if (existing != null && incoming.updatedAt < existing.updatedAt) {
        continue; // Preserve newer local mutation or tombstone (LWW)
      }

      reminderMap[id] = incoming;
      if (incoming.isDeleted || !incoming.isEnabled) {
        await _cancelReminderSlots(incoming);
      } else {
        await _scheduleNotification(incoming);
      }
    }

    await _persistReminders(reminderMap.values.toList());
  }
}
