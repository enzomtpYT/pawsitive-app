import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import 'package:uuid/uuid.dart';

import '../../features/reminders/domain/models/reminder.dart';
import '../security/biometric_service.dart';

class ReminderService {
  static final ReminderService instance = ReminderService._internal();

  ReminderService._internal();

  static const String _prefsKey = 'pawsitive_daily_reminders';
  static const String _initializedKey = 'pawsitive_reminders_initialized';
  static const String _lastRescheduleDateKey = 'pawsitive_reminders_last_reschedule_date';
  static const String _channelId = 'pawsitive_daily_reminders';
  static const String _channelName = 'Daily Reminders';
  static const String _channelDescription =
      'Reminders to log your daily mood and habits';
  static const String payloadOpenToday = 'open_today';
  static const String payloadDatePrefix = 'open_date:';
  static const String payloadTimePrefix = 'open_time:';

  /// Maximum number of individual per-date notifications scheduled ahead per reminder.
  /// Each carries its exact assigned `open_date:YYYY-MM-DD` payload so tapping
  /// after midnight (e.g. a 23:55 reminder tapped at 00:15) opens the exact day.
  static const int rollingHorizonDays = 30;
  static const int _maxTotalScheduledAlarms = 240;

  final FlutterLocalNotificationsPlugin _notificationsPlugin =
      FlutterLocalNotificationsPlugin();

  VoidCallback? onOpenTodayRequested;
  ValueChanged<DateTime>? onOpenDateRequested;
  bool _isInitialized = false;

  /// Formats a local calendar date as `YYYY-MM-DD`.
  static String formatDateKey(DateTime dt) =>
      '${dt.year.toString().padLeft(4, '0')}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';

  /// Encodes an exact calendar date into a notification payload.
  static String buildDatePayload(DateTime dt) => '$payloadDatePrefix${formatDateKey(dt)}';

  /// Encodes a repeating fallback time (`HH:mm`) into a notification payload.
  static String buildFallbackTimePayload(int hour, int minute) =>
      '$payloadTimePrefix${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

  /// Deterministic, collision-free 31-bit notification ID for a reminder's slot.
  static int occurrenceNotificationId(Reminder reminder, int slotIndex) {
    return (((reminder.notificationId & 0x03FFFFFF) << 5) | (slotIndex & 0x1F)) & 0x7FFFFFFF;
  }

  /// Resolves which calendar day a tapped notification belongs to:
  /// - `open_date:YYYY-MM-DD` -> exact assigned date (works even days later).
  /// - `open_time:HH:mm` -> if tapped earlier in the day than the scheduled
  ///   time (e.g., 23:55 reminder tapped at 00:15), resolves to yesterday.
  /// - `open_today` -> today (backward compatibility).
  static DateTime? resolveTargetDateFromPayload(String? payload, {DateTime? now}) {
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
  }) async {
    if (onOpenToday != null) {
      onOpenTodayRequested = onOpenToday;
    }
    if (onOpenDate != null) {
      onOpenDateRequested = onOpenDate;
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

    const InitializationSettings initializationSettings =
        InitializationSettings(android: initializationSettingsAndroid);

    await _notificationsPlugin.initialize(
      initializationSettings,
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        _dispatchNotificationTap(response.payload);
      },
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

    // Re-schedule all active reminders on app startup to refresh the rolling 14-day window
    await rescheduleAllActive();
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
    return true;
  }

  /// Checks whether Android exact alarms (`SCHEDULE_EXACT_ALARM`) are allowed.
  Future<bool> canScheduleExactAlarms() async {
    final androidImplementation =
        _notificationsPlugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    if (androidImplementation == null) return true;
    try {
      return await androidImplementation.canScheduleExactNotifications() ?? false;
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

  Future<List<Reminder>> getReminders() async {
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

  Future<void> saveReminder(Reminder reminder) async {
    final reminders = await getReminders();
    final index = reminders.indexWhere((r) => r.id == reminder.id);

    if (index >= 0) {
      reminders[index] = reminder;
    } else {
      reminders.add(reminder);
    }

    await _persistReminders(reminders);

    if (reminder.isEnabled) {
      await _scheduleNotification(reminder);
    } else {
      await _cancelReminderSlots(reminder);
    }
  }

  Future<void> toggleReminder(String id, bool enabled) async {
    final reminders = await getReminders();
    final index = reminders.indexWhere((r) => r.id == id);
    if (index >= 0) {
      final updated = reminders[index].copyWith(isEnabled: enabled);
      reminders[index] = updated;
      await _persistReminders(reminders);

      if (enabled) {
        await _scheduleNotification(updated);
      } else {
        await _cancelReminderSlots(updated);
      }
    }
  }

  Future<void> deleteReminder(String id) async {
    final reminders = await getReminders();
    final index = reminders.indexWhere((r) => r.id == id);
    if (index >= 0) {
      final toDelete = reminders.removeAt(index);
      await _persistReminders(reminders);
      await _cancelReminderSlots(toDelete);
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
    await prefs.setString(_lastRescheduleDateKey, formatDateKey(DateTime.now()));
  }

  Future<void> _persistReminders(List<Reminder> reminders) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _prefsKey,
      jsonEncode(reminders.map((r) => r.toJson()).toList()),
    );
  }

  tz.TZDateTime _nextInstanceOfTime(int hour, int minute) {
    tz.Location location;
    try {
      location = tz.local;
    } catch (_) {
      tz.initializeTimeZones();
      location = tz.local;
    }
    final tz.TZDateTime now = tz.TZDateTime.now(location);
    tz.TZDateTime scheduledDate = tz.TZDateTime(
      location,
      now.year,
      now.month,
      now.day,
      hour,
      minute,
    );

    if (scheduledDate.isBefore(now)) {
      scheduledDate = scheduledDate.add(const Duration(days: 1));
    }
    return scheduledDate;
  }

  Future<void> _scheduleNotification(
    Reminder reminder, {
    bool? exactAllowedOverride,
    int? horizonDays,
  }) async {
    try {
      await _cancelReminderSlots(reminder);

      final exactAllowed = exactAllowedOverride ?? await canScheduleExactAlarms();
      final scheduleMode = exactAllowed
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle;
      final daysToSchedule = (horizonDays ?? rollingHorizonDays).clamp(1, rollingHorizonDays);

      final firstOccurrence = _nextInstanceOfTime(reminder.hour, reminder.minute);

      const androidDetails = AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription: _channelDescription,
        importance: Importance.high,
        priority: Priority.high,
        icon: '@mipmap/ic_launcher',
      );
      const notificationDetails = NotificationDetails(android: androidDetails);

      // Schedule rolling per-date exact alarms with `open_date:YYYY-MM-DD` payloads.
      // Refreshing on app launch & daily resume keeps the window topped up with zero duplicates.
      for (int offset = 0; offset < daysToSchedule; offset++) {
        final scheduledDate = tz.TZDateTime(
          firstOccurrence.location,
          firstOccurrence.year,
          firstOccurrence.month,
          firstOccurrence.day + offset,
          reminder.hour,
          reminder.minute,
        );
        final assignedDay = DateTime(
          scheduledDate.year,
          scheduledDate.month,
          scheduledDate.day,
        );

        await _notificationsPlugin.zonedSchedule(
          occurrenceNotificationId(reminder, offset),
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
        await _notificationsPlugin.cancel(occurrenceNotificationId(reminder, slot));
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error cancelling notification slots: $e');
      }
    }
  }

  /// Sends an immediate test notification assigned to [assignedDate] (default today).
  Future<void> showTestNotification({String? message, DateTime? assignedDate}) async {
    const androidDetails = AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: _channelDescription,
      importance: Importance.high,
      priority: Priority.high,
      icon: '@mipmap/ic_launcher',
    );

    const notificationDetails = NotificationDetails(android: androidDetails);

    await _notificationsPlugin.show(
      999999,
      'Pawsitive',
      message ?? Reminder.defaultMessage,
      notificationDetails,
      payload: buildDatePayload(assignedDate ?? DateTime.now()),
    );
  }

  Future<void> applyRemoteReminders(List<Map<String, dynamic>> remoteReminders) async {
    if (remoteReminders.isEmpty) return;
    final current = await getReminders();
    final Map<String, Reminder> reminderMap = {for (final r in current) r.id: r};

    for (final raw in remoteReminders) {
      final id = raw['id']?.toString() ?? '';
      if (id.isEmpty) continue;
      final isDeleted = raw['is_deleted'] == true || raw['is_deleted'] == 1;
      if (isDeleted) {
        final removed = reminderMap.remove(id);
        if (removed != null) {
          await _cancelReminderSlots(removed);
        }
      } else {
        final rawMsg = raw['message']?.toString() ?? '';
        if (rawMsg.startsWith('pawenc1:')) {
          continue; // Refuse to overwrite local reminder with ciphertext envelope
        }
        final reminder = Reminder.fromJson(raw);
        reminderMap[id] = reminder;
        if (reminder.isEnabled) {
          await _scheduleNotification(reminder);
        } else {
          await _cancelReminderSlots(reminder);
        }
      }
    }

    await _persistReminders(reminderMap.values.toList());
  }
}
