import 'dart:convert';
import 'package:uuid/uuid.dart';

class DayEntry {
  final String id;
  final String? userId;
  final String date; // YYYY-MM-DD
  final int score; // 1 to 5 (primary or latest score)
  final List<int> scores; // Complete history of scores for this day
  final String paletteId;
  final String? notes;
  final List<String> tags;
  final List<String> emotions;
  final List<String> images; // up to 4 image file paths/URIs
  final Map<String, double> habits; // category_id -> numeric count or duration in minutes
  final int createdAt; // Unix timestamp ms
  final int updatedAt; // Unix timestamp ms for LWW
  final bool isSynced;
  final bool isDeleted;

  DayEntry({
    String? id,
    this.userId,
    required this.date,
    required this.score,
    List<int>? scores,
    this.paletteId = 'classic',
    this.notes,
    this.tags = const [],
    this.emotions = const [],
    this.images = const [],
    this.habits = const {},
    int? createdAt,
    int? updatedAt,
    this.isSynced = false,
    this.isDeleted = false,
  })  : id = id ?? const Uuid().v4(),
        scores = scores ?? [score],
        createdAt = createdAt ?? DateTime.now().toUtc().millisecondsSinceEpoch,
        updatedAt = updatedAt ?? DateTime.now().toUtc().millisecondsSinceEpoch;

  DayEntry copyWith({
    String? id,
    String? userId,
    String? date,
    int? score,
    List<int>? scores,
    String? paletteId,
    String? notes,
    List<String>? tags,
    List<String>? emotions,
    List<String>? images,
    Map<String, double>? habits,
    int? createdAt,
    int? updatedAt,
    bool? isSynced,
    bool? isDeleted,
  }) {
    final newScore = score ?? this.score;
    return DayEntry(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      date: date ?? this.date,
      score: newScore,
      scores: scores ?? (score != null ? [...this.scores, score] : this.scores),
      paletteId: paletteId ?? this.paletteId,
      notes: notes ?? this.notes,
      tags: tags ?? this.tags,
      emotions: emotions ?? this.emotions,
      images: images ?? this.images,
      habits: habits ?? this.habits,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? DateTime.now().toUtc().millisecondsSinceEpoch,
      isSynced: isSynced ?? this.isSynced,
      isDeleted: isDeleted ?? this.isDeleted,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'user_id': userId,
      'date': date,
      'score': score,
      'scores': jsonEncode(scores),
      'palette_id': paletteId,
      'notes': notes,
      'tags': jsonEncode(tags),
      'emotions': jsonEncode(emotions),
      'images': jsonEncode(images),
      'habits': jsonEncode(habits),
      'created_at': createdAt,
      'updated_at': updatedAt,
      'is_synced': isSynced ? 1 : 0,
      'is_deleted': isDeleted ? 1 : 0,
    };
  }

  factory DayEntry.fromMap(Map<String, dynamic> map) {
    List<String> parseList(dynamic val) {
      if (val == null) return [];
      if (val is List) return val.map((e) => e.toString()).toList();
      try {
        final decoded = jsonDecode(val.toString());
        if (decoded is List) return decoded.map((e) => e.toString()).toList();
      } catch (_) {}
      return [];
    }

    List<int> parseScores(dynamic val, int fallbackScore) {
      if (val == null) return [fallbackScore];
      if (val is List) return val.map((e) => (e as num).toInt()).toList();
      try {
        final decoded = jsonDecode(val.toString());
        if (decoded is List) return decoded.map((e) => (e as num).toInt()).toList();
      } catch (_) {}
      return [fallbackScore];
    }

    Map<String, double> parseHabits(dynamic val) {
      if (val == null) return {};
      try {
        final decoded = val is Map ? val : jsonDecode(val.toString());
        if (decoded is Map) {
          return decoded.map((k, v) => MapEntry(k.toString(), (v as num).toDouble()));
        }
      } catch (_) {}
      return {};
    }

    final scoreVal = (map['score'] as num).toInt();

    return DayEntry(
      id: map['id'] as String,
      userId: map['user_id'] as String?,
      date: map['date'] as String,
      score: scoreVal,
      scores: parseScores(map['scores'], scoreVal),
      paletteId: (map['palette_id'] as String?) ?? 'classic',
      notes: map['notes'] as String?,
      tags: parseList(map['tags']),
      emotions: parseList(map['emotions']),
      images: parseList(map['images']),
      habits: parseHabits(map['habits']),
      createdAt: (map['created_at'] as num).toInt(),
      updatedAt: (map['updated_at'] as num).toInt(),
      isSynced: (map['is_synced'] == 1 || map['is_synced'] == true),
      isDeleted: (map['is_deleted'] == 1 || map['is_deleted'] == true),
    );
  }

  Map<String, dynamic> toJson() => toMap();
  factory DayEntry.fromJson(Map<String, dynamic> json) => DayEntry.fromMap(json);
}
