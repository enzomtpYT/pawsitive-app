import 'package:flutter_test/flutter_test.dart';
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
}
