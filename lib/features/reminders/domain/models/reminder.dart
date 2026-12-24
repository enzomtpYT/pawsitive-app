import '../../../../l10n/app_localizations.dart';

class Reminder {
  static const List<int> allDays = [1, 2, 3, 4, 5, 6, 7];

  final String id;
  final int hour;
  final int minute;
  final String message;
  final bool isEnabled;
  final List<int> days; // ISO weekdays 1=Mon..7=Sun
  final bool skipIfLogged;
  final int updatedAt;
  final bool isDeleted;

  const Reminder({
    required this.id,
    required this.hour,
    required this.minute,
    this.message = 'How was your day today?',
    this.isEnabled = true,
    this.days = allDays,
    this.skipIfLogged = false,
    this.updatedAt = 0,
    this.isDeleted = false,
  });

  /// Canonicalizes ISO weekday list (unique sorted 1..7, falling back to all 7 days if empty).
  static List<int> normalizeDays(List<int>? raw) {
    if (raw == null || raw.isEmpty) return List<int>.unmodifiable(allDays);
    final valid = raw.where((d) => d >= 1 && d <= 7).toSet().toList()..sort();
    if (valid.isEmpty) return List<int>.unmodifiable(allDays);
    return List<int>.unmodifiable(valid);
  }

  /// Stable 31-bit positive integer ID for local notification scheduling.
  int get notificationId => id.hashCode & 0x7FFFFFFF;

  /// Default notification message if user provided string is empty or whitespace.
  static const String defaultMessage = 'How was your day today?';

  String get effectiveMessage {
    final trimmed = message.trim();
    if (trimmed.isEmpty || trimmed.startsWith('pawenc1:')) {
      return defaultMessage;
    }
    return trimmed;
  }

  bool isScheduledForWeekday(int isoWeekday) => days.contains(isoWeekday);

  String get daysLabel {
    if (days.length == 7) return 'Daily';
    if (days.length == 5 &&
        days[0] == 1 &&
        days[1] == 2 &&
        days[2] == 3 &&
        days[3] == 4 &&
        days[4] == 5) {
      return 'Weekdays';
    }
    if (days.length == 2 && days[0] == 6 && days[1] == 7) {
      return 'Weekends';
    }
    const shortNames = {
      1: 'Mon',
      2: 'Tue',
      3: 'Wed',
      4: 'Thu',
      5: 'Fri',
      6: 'Sat',
      7: 'Sun',
    };
    return days
        .map((d) => shortNames[d] ?? '')
        .where((s) => s.isNotEmpty)
        .join(', ');
  }

  String localizedDaysLabel(AppLocalizations l10n) {
    if (days.length == 7) return l10n.setBDaysDaily;
    if (days.length == 5 &&
        days[0] == 1 &&
        days[1] == 2 &&
        days[2] == 3 &&
        days[3] == 4 &&
        days[4] == 5) {
      return l10n.setBDaysWeekdays;
    }
    if (days.length == 2 && days[0] == 6 && days[1] == 7) {
      return l10n.setBDaysWeekends;
    }
    final shortNames = {
      1: l10n.setBWeekdayMon,
      2: l10n.setBWeekdayTue,
      3: l10n.setBWeekdayWed,
      4: l10n.setBWeekdayThu,
      5: l10n.setBWeekdayFri,
      6: l10n.setBWeekdaySat,
      7: l10n.setBWeekdaySun,
    };
    return days
        .map((d) => shortNames[d] ?? '')
        .where((s) => s.isNotEmpty)
        .join(', ');
  }

  Reminder copyWith({
    String? id,
    int? hour,
    int? minute,
    String? message,
    bool? isEnabled,
    List<int>? days,
    bool? skipIfLogged,
    int? updatedAt,
    bool? isDeleted,
  }) {
    return Reminder(
      id: id ?? this.id,
      hour: hour ?? this.hour,
      minute: minute ?? this.minute,
      message: message ?? this.message,
      isEnabled: isEnabled ?? this.isEnabled,
      days: days != null ? normalizeDays(days) : this.days,
      skipIfLogged: skipIfLogged ?? this.skipIfLogged,
      updatedAt: updatedAt ?? this.updatedAt,
      isDeleted: isDeleted ?? this.isDeleted,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'hour': hour,
      'minute': minute,
      'message': message,
      'isEnabled': isEnabled,
      'days': days,
      'skip_if_logged': skipIfLogged,
      'updated_at': updatedAt,
      'is_deleted': isDeleted,
    };
  }

  factory Reminder.fromJson(Map<String, dynamic> json) {
    var rawMsg = (json['message'] as String?) ?? defaultMessage;
    if (rawMsg.startsWith('pawenc1:')) {
      rawMsg = defaultMessage;
    }
    List<int>? parsedDays;
    final rawDays = json['days'];
    if (rawDays is List) {
      parsedDays = rawDays
          .map((e) => e is num ? e.toInt() : int.tryParse(e.toString()))
          .whereType<int>()
          .toList();
    }
    final rawSkip = json['skip_if_logged'] ?? json['skipIfLogged'];
    final skip = rawSkip == true || rawSkip == 1;
    return Reminder(
      id: json['id'] as String,
      hour: (json['hour'] as num).toInt(),
      minute: (json['minute'] as num).toInt(),
      message: rawMsg,
      isEnabled:
          (json['isEnabled'] as bool?) ?? (json['is_enabled'] as bool?) ?? true,
      days: normalizeDays(parsedDays),
      skipIfLogged: skip,
      updatedAt: (json['updated_at'] as num?)?.toInt() ??
          (json['updatedAt'] as num?)?.toInt() ??
          0,
      isDeleted: json['is_deleted'] == true ||
          json['is_deleted'] == 1 ||
          json['isDeleted'] == true,
    );
  }

  static bool _listEquals(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Reminder &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          hour == other.hour &&
          minute == other.minute &&
          message == other.message &&
          isEnabled == other.isEnabled &&
          _listEquals(days, other.days) &&
          skipIfLogged == other.skipIfLogged &&
          updatedAt == other.updatedAt &&
          isDeleted == other.isDeleted;

  @override
  int get hashCode =>
      id.hashCode ^
      hour.hashCode ^
      minute.hashCode ^
      message.hashCode ^
      isEnabled.hashCode ^
      Object.hashAll(days) ^
      skipIfLogged.hashCode ^
      updatedAt.hashCode ^
      isDeleted.hashCode;
}
