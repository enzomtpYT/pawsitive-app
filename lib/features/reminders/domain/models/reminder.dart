class Reminder {
  final String id;
  final int hour;
  final int minute;
  final String message;
  final bool isEnabled;

  const Reminder({
    required this.id,
    required this.hour,
    required this.minute,
    this.message = 'How was your day today?',
    this.isEnabled = true,
  });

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

  Reminder copyWith({
    String? id,
    int? hour,
    int? minute,
    String? message,
    bool? isEnabled,
  }) {
    return Reminder(
      id: id ?? this.id,
      hour: hour ?? this.hour,
      minute: minute ?? this.minute,
      message: message ?? this.message,
      isEnabled: isEnabled ?? this.isEnabled,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'hour': hour,
      'minute': minute,
      'message': message,
      'isEnabled': isEnabled,
    };
  }

  factory Reminder.fromJson(Map<String, dynamic> json) {
    var rawMsg = (json['message'] as String?) ?? defaultMessage;
    if (rawMsg.startsWith('pawenc1:')) {
      rawMsg = defaultMessage;
    }
    return Reminder(
      id: json['id'] as String,
      hour: (json['hour'] as num).toInt(),
      minute: (json['minute'] as num).toInt(),
      message: rawMsg,
      isEnabled: (json['isEnabled'] as bool?) ?? (json['is_enabled'] as bool?) ?? true,
    );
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
          isEnabled == other.isEnabled;

  @override
  int get hashCode =>
      id.hashCode ^
      hour.hashCode ^
      minute.hashCode ^
      message.hashCode ^
      isEnabled.hashCode;
}
