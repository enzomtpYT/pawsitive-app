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
  static const String _channelId = 'pawsitive_daily_reminders';
  static const String _channelName = 'Daily Reminders';
  static const String _channelDescription =
      'Reminders to log your daily mood and habits';
  static const String payloadOpenToday = 'open_today';

  final FlutterLocalNotificationsPlugin _notificationsPlugin =
      FlutterLocalNotificationsPlugin();

  VoidCallback? onOpenTodayRequested;
  bool _isInitialized = false;

  Future<void> initialize({VoidCallback? onOpenToday}) async {
    if (_isInitialized) return;

    if (onOpenToday != null) {
      onOpenTodayRequested = onOpenToday;
    }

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
        if (response.payload == payloadOpenToday) {
          onOpenTodayRequested?.call();
        }
      },
    );

    // Check if app was launched by tapping a notification
    final NotificationAppLaunchDetails? launchDetails =
        await _notificationsPlugin.getNotificationAppLaunchDetails();
    if (launchDetails != null &&
        launchDetails.didNotificationLaunchApp &&
        launchDetails.notificationResponse?.payload == payloadOpenToday) {
      onOpenTodayRequested?.call();
    }

    _isInitialized = true;

    // Seed default reminder on initial run if not yet initialized
    await _seedDefaultReminderIfNeeded();

    // Re-schedule all active reminders on app startup to re-arm alarms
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

      // Schedule the default reminder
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
      await _cancelNotification(reminder.notificationId);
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
        await _cancelNotification(updated.notificationId);
      }
    }
  }

  Future<void> deleteReminder(String id) async {
    final reminders = await getReminders();
    final index = reminders.indexWhere((r) => r.id == id);
    if (index >= 0) {
      final toDelete = reminders.removeAt(index);
      await _persistReminders(reminders);
      await _cancelNotification(toDelete.notificationId);
    }
  }

  Future<void> rescheduleAllActive() async {
    final reminders = await getReminders();
    for (final reminder in reminders) {
      if (reminder.isEnabled) {
        await _scheduleNotification(reminder);
      } else {
        await _cancelNotification(reminder.notificationId);
      }
    }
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

  Future<void> _scheduleNotification(Reminder reminder) async {
    try {
      final scheduledDate = _nextInstanceOfTime(reminder.hour, reminder.minute);

      const androidDetails = AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription: _channelDescription,
        importance: Importance.high,
        priority: Priority.high,
        icon: '@mipmap/ic_launcher',
      );

      const notificationDetails = NotificationDetails(android: androidDetails);

      await _notificationsPlugin.zonedSchedule(
        reminder.notificationId,
        'Pawsitive',
        reminder.effectiveMessage,
        scheduledDate,
        notificationDetails,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        payload: payloadOpenToday,
      );
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error scheduling reminder: $e');
      }
    }
  }

  Future<void> _cancelNotification(int notificationId) async {
    try {
      await _notificationsPlugin.cancel(notificationId);
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error cancelling notification: $e');
      }
    }
  }

  /// Sends an immediate test notification for manual testing and verification.
  Future<void> showTestNotification({String? message}) async {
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
      payload: payloadOpenToday,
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
          await _cancelNotification(removed.notificationId);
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
          await _cancelNotification(reminder.notificationId);
        }
      }
    }

    await _persistReminders(reminderMap.values.toList());
  }
}
