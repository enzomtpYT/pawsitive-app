import 'dart:convert';
import 'package:uuid/uuid.dart';

class AudioAttachment {
  final String id;
  final int durationMs;
  final String? transcript;
  final String? mimeType;
  final String? url;
  final String? localPath;
  final int createdAt;

  AudioAttachment({
    String? id,
    required this.durationMs,
    this.transcript,
    this.mimeType,
    this.url,
    this.localPath,
    int? createdAt,
  })  : id = id ?? const Uuid().v4(),
        createdAt = createdAt ?? DateTime.now().toUtc().millisecondsSinceEpoch;

  AudioAttachment copyWith({
    String? id,
    int? durationMs,
    String? transcript,
    String? mimeType,
    String? url,
    String? localPath,
    bool clearLocalPath = false,
    int? createdAt,
  }) {
    return AudioAttachment(
      id: id ?? this.id,
      durationMs: durationMs ?? this.durationMs,
      transcript: transcript ?? this.transcript,
      mimeType: mimeType ?? this.mimeType,
      url: url ?? this.url,
      localPath: clearLocalPath ? null : (localPath ?? this.localPath),
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'duration_ms': durationMs,
      if (transcript != null && transcript!.isNotEmpty) 'transcript': transcript,
      if (mimeType != null && mimeType!.isNotEmpty) 'mime_type': mimeType,
      if (url != null && url!.isNotEmpty) 'url': url,
      if (localPath != null && localPath!.isNotEmpty) 'local_path': localPath,
      'created_at': createdAt,
    };
  }

  factory AudioAttachment.fromMap(Map<String, dynamic> map) {
    return AudioAttachment(
      id: (map['id'] as String?) ?? const Uuid().v4(),
      durationMs: (map['duration_ms'] as num?)?.toInt() ??
          (map['durationMs'] as num?)?.toInt() ??
          0,
      transcript: map['transcript'] as String?,
      mimeType: (map['mime_type'] as String?) ?? (map['mimeType'] as String?),
      url: map['url'] as String?,
      localPath: (map['local_path'] as String?) ?? (map['localPath'] as String?),
      createdAt: (map['created_at'] as num?)?.toInt() ??
          (map['createdAt'] as num?)?.toInt() ??
          DateTime.now().toUtc().millisecondsSinceEpoch,
    );
  }
}

class DayEntry {
  final String id;
  final String? userId;
  final String date; // YYYY-MM-DD
  final int score; // 1 to 5 (primary or latest score)
  final List<int> scores; // Complete history of scores for this day
  final List<int> scoreTimestamps; // Optional epoch ms matching scores index
  final String paletteId;
  final String? notes;
  final List<String> tags;
  final List<String> emotions;
  final List<String> images; // up to 4 image file paths/URIs
  final List<AudioAttachment> audioNotes; // Encrypted voice journal memos
  final Map<String, double> habits; // category_name -> numeric count or duration in minutes
  final Map<String, double> healthMetrics; // sleep_minutes, deep_sleep_min, rem_sleep_min, steps, active_kcal, hrv_rmssd_ms, resting_hr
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
    this.scoreTimestamps = const [],
    this.paletteId = 'classic',
    this.notes,
    this.tags = const [],
    this.emotions = const [],
    this.images = const [],
    this.audioNotes = const [],
    this.habits = const {},
    this.healthMetrics = const {},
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
    List<int>? scoreTimestamps,
    String? paletteId,
    String? notes,
    List<String>? tags,
    List<String>? emotions,
    List<String>? images,
    List<AudioAttachment>? audioNotes,
    Map<String, double>? habits,
    Map<String, double>? healthMetrics,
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
      scoreTimestamps: scoreTimestamps ?? this.scoreTimestamps,
      paletteId: paletteId ?? this.paletteId,
      notes: notes ?? this.notes,
      tags: tags ?? this.tags,
      emotions: emotions ?? this.emotions,
      images: images ?? this.images,
      audioNotes: audioNotes ?? this.audioNotes,
      habits: habits ?? this.habits,
      healthMetrics: healthMetrics ?? this.healthMetrics,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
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
      'score_timestamps': jsonEncode(scoreTimestamps),
      'palette_id': paletteId,
      'notes': notes,
      'tags': jsonEncode(tags),
      'emotions': jsonEncode(emotions),
      'images': jsonEncode(images),
      'audio_notes': jsonEncode(audioNotes.map((a) => a.toMap()).toList()),
      'habits': jsonEncode(habits),
      'health_metrics': jsonEncode(healthMetrics),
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

    List<int> parseIntList(dynamic val) {
      if (val == null) return [];
      if (val is List) {
        return val
            .map((e) => e is num ? e.toInt() : int.tryParse(e.toString()))
            .whereType<int>()
            .toList();
      }
      try {
        final decoded = jsonDecode(val.toString());
        if (decoded is List) {
          return decoded
              .map((e) => e is num ? e.toInt() : int.tryParse(e.toString()))
              .whereType<int>()
              .toList();
        }
      } catch (_) {}
      return [];
    }

    List<int> parseScores(dynamic val, int fallbackScore) {
      final parsed = parseIntList(val);
      return parsed.isNotEmpty ? parsed : [fallbackScore];
    }

    Map<String, double> parseDoubleMap(dynamic val) {
      if (val == null) return {};
      try {
        final decoded = val is Map ? val : jsonDecode(val.toString());
        if (decoded is Map) {
          final out = <String, double>{};
          decoded.forEach((k, v) {
            if (v is num) {
              out[k.toString()] = v.toDouble();
            } else if (v != null) {
              final parsed = double.tryParse(v.toString());
              if (parsed != null) out[k.toString()] = parsed;
            }
          });
          return out;
        }
      } catch (_) {}
      return {};
    }

    List<AudioAttachment> parseAudioNotes(dynamic val) {
      if (val == null) return [];
      try {
        final decoded = val is List ? val : jsonDecode(val.toString());
        if (decoded is List) {
          return decoded
              .whereType<Map>()
              .map((m) => AudioAttachment.fromMap(Map<String, dynamic>.from(m)))
              .toList();
        }
      } catch (_) {}
      return [];
    }

    final scoreVal = (map['score'] as num).toInt();

    return DayEntry(
      id: map['id'] as String,
      userId: map['user_id'] as String?,
      date: map['date'] as String,
      score: scoreVal,
      scores: parseScores(map['scores'], scoreVal),
      scoreTimestamps: parseIntList(map['score_timestamps']),
      paletteId: (map['palette_id'] as String?) ?? 'classic',
      notes: map['notes'] as String?,
      tags: parseList(map['tags']),
      emotions: parseList(map['emotions']),
      images: parseList(map['images']),
      audioNotes: parseAudioNotes(map['audio_notes']),
      habits: parseDoubleMap(map['habits']),
      healthMetrics: parseDoubleMap(map['health_metrics']),
      createdAt: (map['created_at'] as num).toInt(),
      updatedAt: (map['updated_at'] as num).toInt(),
      isSynced: (map['is_synced'] == 1 || map['is_synced'] == true),
      isDeleted: (map['is_deleted'] == 1 || map['is_deleted'] == true),
    );
  }

  Map<String, dynamic> toJson() => toMap();
  factory DayEntry.fromJson(Map<String, dynamic> json) => DayEntry.fromMap(json);
}
