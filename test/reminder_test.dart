import 'package:flutter_test/flutter_test.dart';
import 'package:pawsitive/core/notifications/reminder_service.dart';
import 'package:pawsitive/features/reminders/domain/models/reminder.dart';

void main() {
  group('Reminder Domain Model Tests', () {
    test('Default reminder has correct defaults and effectiveMessage', () {
      const reminder = Reminder(
        id: 'test-reminder-1',
        hour: 20,
        minute: 0,
      );

      expect(reminder.hour, 20);
      expect(reminder.minute, 0);
      expect(reminder.message, 'How was your day today?');
      expect(reminder.isEnabled, isTrue);
      expect(reminder.effectiveMessage, 'How was your day today?');
    });

    test('Effective message falls back to default if message is whitespace', () {
      const reminder = Reminder(
        id: 'test-reminder-2',
        hour: 8,
        minute: 30,
        message: '   ',
      );

      expect(reminder.effectiveMessage, Reminder.defaultMessage);
    });

    test('Custom message is preserved and trimmed', () {
      const reminder = Reminder(
        id: 'test-reminder-3',
        hour: 14,
        minute: 15,
        message: '  Time for lunch mood check!  ',
      );

      expect(reminder.effectiveMessage, 'Time for lunch mood check!');
    });

    test('Serialization and deserialization roundtrip preserves all fields', () {
      const original = Reminder(
        id: 'uuid-1234-abcd',
        hour: 21,
        minute: 45,
        message: 'Evening reflection time',
        isEnabled: false,
      );

      final json = original.toJson();
      final reconstructed = Reminder.fromJson(json);

      expect(reconstructed.id, original.id);
      expect(reconstructed.hour, original.hour);
      expect(reconstructed.minute, original.minute);
      expect(reconstructed.message, original.message);
      expect(reconstructed.isEnabled, original.isEnabled);
      expect(reconstructed, equals(original));
    });

    test('Stable notificationId is always non-negative 31-bit integer', () {
      const r1 = Reminder(id: 'uuid-alpha', hour: 10, minute: 0);
      const r2 = Reminder(id: 'uuid-alpha', hour: 11, minute: 30);
      const r3 = Reminder(id: 'uuid-beta', hour: 10, minute: 0);

      expect(r1.notificationId, greaterThanOrEqualTo(0));
      expect(r1.notificationId, equals(r2.notificationId));
      expect(r1.notificationId, isNot(equals(r3.notificationId)));
    });

    test('copyWith properly updates specific properties', () {
      const initial = Reminder(
        id: 'test-id',
        hour: 9,
        minute: 0,
        message: 'Morning',
        isEnabled: true,
      );

      final updated = initial.copyWith(
        hour: 10,
        minute: 15,
        isEnabled: false,
      );

      expect(updated.id, 'test-id');
      expect(updated.hour, 10);
      expect(updated.minute, 15);
      expect(updated.message, 'Morning');
      expect(updated.isEnabled, isFalse);
    });
  });

  group('ReminderService Payload & Slot Resolution Tests', () {
    test('open_date payload opens exact assigned day even after midnight', () {
      final assignedDay = DateTime(2026, 11, 22);
      final payload = ReminderService.buildDatePayload(assignedDay);
      expect(payload, 'open_date:2026-11-22');

      // User taps 23:55 reminder at 00:15 the next day (Nov 23)
      final resolved = ReminderService.resolveTargetDateFromPayload(
        payload,
        now: DateTime(2026, 11, 23, 0, 15),
      );
      expect(resolved, DateTime(2026, 11, 22));
    });

    test('open_date payload opens exact assigned day even days later', () {
      final resolved = ReminderService.resolveTargetDateFromPayload(
        'open_date:2026-11-20',
        now: DateTime(2026, 11, 23, 18, 0),
      );
      expect(resolved, DateTime(2026, 11, 20));
    });

    test('open_time payload resolves to yesterday when tapped after midnight', () {
      final payload = ReminderService.buildFallbackTimePayload(23, 55);
      expect(payload, 'open_time:23:55');

      // Tapped at 00:15 on the 23rd -> resolves to the 22nd
      final afterMidnight = ReminderService.resolveTargetDateFromPayload(
        payload,
        now: DateTime(2026, 11, 23, 0, 15),
      );
      expect(afterMidnight, DateTime(2026, 11, 22));

      // Tapped at 23:58 on the 22nd -> resolves to the 22nd
      final sameNight = ReminderService.resolveTargetDateFromPayload(
        payload,
        now: DateTime(2026, 11, 22, 23, 58),
      );
      expect(sameNight, DateTime(2026, 11, 22));
    });

    test('legacy open_today payload still resolves to current date', () {
      final resolved = ReminderService.resolveTargetDateFromPayload(
        ReminderService.payloadOpenToday,
        now: DateTime(2026, 11, 23, 10, 30),
      );
      expect(resolved, DateTime(2026, 11, 23));
    });

    test('occurrenceNotificationId produces unique non-negative 31-bit IDs per slot', () {
      const r1 = Reminder(id: 'uuid-alpha', hour: 23, minute: 55);
      const r2 = Reminder(id: 'uuid-beta', hour: 23, minute: 55);

      final ids = <int>{};
      for (int slot = 0; slot < ReminderService.rollingHorizonDays; slot++) {
        final id1 = ReminderService.occurrenceNotificationId(r1, slot);
        final id2 = ReminderService.occurrenceNotificationId(r2, slot);
        expect(id1, greaterThanOrEqualTo(0));
        expect(id2, greaterThanOrEqualTo(0));
        ids.add(id1);
        ids.add(id2);
      }

      expect(ids.length, ReminderService.rollingHorizonDays * 2);
    });
  });
}
