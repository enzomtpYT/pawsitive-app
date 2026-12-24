import '../../../../l10n/app_localizations.dart';

enum MoodScore {
  veryBad(1, 'Very Bad', 0xFF7E57C2),
  bad(2, 'Bad', 0xFF5C6BC0),
  neutral(3, 'Neutral', 0xFF00BCD4),
  good(4, 'Good', 0xFF9CCC65),
  veryGood(5, 'Very Good', 0xFF4CAF50);

  final int value;
  final String label;
  final int colorValue;

  const MoodScore(
    this.value,
    this.label,
    this.colorValue,
  );

  String get svgAsset => 'emojis/mood$value.svg';

  String localizedLabel(AppLocalizations l10n) {
    switch (this) {
      case MoodScore.veryBad:
        return l10n.entryMoodVeryBad;
      case MoodScore.bad:
        return l10n.entryMoodBad;
      case MoodScore.neutral:
        return l10n.entryMoodNeutral;
      case MoodScore.good:
        return l10n.entryMoodGood;
      case MoodScore.veryGood:
        return l10n.entryMoodVeryGood;
    }
  }

  static MoodScore fromValue(int val) {
    return MoodScore.values.firstWhere(
      (m) => m.value == val,
      orElse: () => MoodScore.neutral,
    );
  }
}

class MoodPalette {
  final String id;
  final String name;
  final List<int>
      colorValues; // 5 ARGB color ints indexed 0 to 4 (scores 1 to 5)
  final bool isCustom;
  final int updatedAt;
  final bool isDeleted;

  const MoodPalette({
    required this.id,
    required this.name,
    required this.colorValues,
    this.isCustom = false,
    this.updatedAt = 0,
    this.isDeleted = false,
  });

  MoodPalette copyWith({
    String? id,
    String? name,
    List<int>? colorValues,
    bool? isCustom,
    int? updatedAt,
    bool? isDeleted,
  }) {
    return MoodPalette(
      id: id ?? this.id,
      name: name ?? this.name,
      colorValues: colorValues ?? this.colorValues,
      isCustom: isCustom ?? this.isCustom,
      updatedAt: updatedAt ?? this.updatedAt,
      isDeleted: isDeleted ?? this.isDeleted,
    );
  }

  int getColorValueForScore(int score) {
    if (score < 1 || score > 5) return 0xFFE0E0E0;
    return colorValues[score - 1];
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'colors': colorValues,
      'isCustom': isCustom,
      'updated_at': updatedAt,
      'is_deleted': isDeleted,
    };
  }

  factory MoodPalette.fromMap(Map<String, dynamic> map) {
    final rawColors = (map['colors'] as List<dynamic>?) ?? [];
    return MoodPalette(
      id: map['id'] as String,
      name: map['name'] as String,
      colorValues: rawColors.map((c) => (c as num).toInt()).toList(),
      isCustom:
          (map['isCustom'] as bool?) ?? (map['is_custom'] as bool?) ?? true,
      updatedAt: (map['updated_at'] as num?)?.toInt() ??
          (map['updatedAt'] as num?)?.toInt() ??
          0,
      isDeleted: map['is_deleted'] == true ||
          map['is_deleted'] == 1 ||
          map['isDeleted'] == true,
    );
  }

  // Built-in presets (pure Dart ARGB integers)
  static const MoodPalette classic = MoodPalette(
    id: 'classic',
    name: 'Classic',
    colorValues: [
      0xFF7E57C2, // 1 - Very Bad (Purple)
      0xFF5C6BC0, // 2 - Bad (Indigo)
      0xFF00BCD4, // 3 - Neutral (Teal/Cyan)
      0xFF9CCC65, // 4 - Good (Light Green)
      0xFF4CAF50, // 5 - Very Good (Green)
    ],
  );

  static const MoodPalette pastel = MoodPalette(
    id: 'pastel',
    name: 'Pastel Dreams',
    colorValues: [
      0xFFB0BEC5, // 1
      0xFF90CAF9, // 2
      0xFFA5D6A7, // 3
      0xFFFFF59D, // 4
      0xFFFFAB91, // 5
    ],
  );

  static const MoodPalette neon = MoodPalette(
    id: 'neon',
    name: 'Cyber Neon',
    colorValues: [
      0xFF4A4E69, // 1
      0xFF00B4D8, // 2
      0xFF06D6A0, // 3
      0xFFFFD166, // 4
      0xFFEF476F, // 5
    ],
  );

  static const MoodPalette earth = MoodPalette(
    id: 'earth',
    name: 'Earth & Clay',
    colorValues: [
      0xFF583101, // 1
      0xFF8C5831, // 2
      0xFFA47E3B, // 3
      0xFFC6AC8F, // 4
      0xFFE0A96D, // 5
    ],
  );

  static const MoodPalette sunset = MoodPalette(
    id: 'sunset',
    name: 'Sunset Vibes',
    colorValues: [
      0xFF4A154B, // 1 - Deep Plum
      0xFFC2185B, // 2 - Magenta
      0xFFFF7043, // 3 - Coral
      0xFFFFB74D, // 4 - Warm Peach
      0xFFFFEE58, // 5 - Sun Gold
    ],
  );

  static const MoodPalette forest = MoodPalette(
    id: 'forest',
    name: 'Forest Mist',
    colorValues: [
      0xFF1B3B2B, // 1 - Dark Pine
      0xFF386641, // 2 - Hunter Green
      0xFF6A994E, // 3 - Moss Green
      0xFFA7C957, // 4 - Sage
      0xFFBCED09, // 5 - Fresh Sprout
    ],
  );

  static const MoodPalette ocean = MoodPalette(
    id: 'ocean',
    name: 'Ocean Breeze',
    colorValues: [
      0xFF0A192F, // 1 - Deep Abyss
      0xFF1E3A8A, // 2 - Royal Navy
      0xFF0284C7, // 3 - Azure Sea
      0xFF38BDF8, // 4 - Sky Water
      0xFF2DD4BF, // 5 - Aquamarine
    ],
  );

  static const MoodPalette lavender = MoodPalette(
    id: 'lavender',
    name: 'Lavender Dream',
    colorValues: [
      0xFF311B92, // 1 - Midnight Violet
      0xFF673AB7, // 2 - Purple
      0xFF9575CD, // 3 - Soft Lavender
      0xFFB39DDB, // 4 - Pale Lilac
      0xFFF48FB1, // 5 - Blush Rose
    ],
  );

  static const MoodPalette autumn = MoodPalette(
    id: 'autumn',
    name: 'Warm Autumn',
    colorValues: [
      0xFF4A0E17, // 1 - Deep Wine
      0xFF8B263E, // 2 - Crimson
      0xFFD97706, // 3 - Burnt Amber
      0xFFF59E0B, // 4 - Honey Gold
      0xFFFCD34D, // 5 - Autumn Leaf
    ],
  );

  static const MoodPalette slate = MoodPalette(
    id: 'slate',
    name: 'Slate Minimal',
    colorValues: [
      0xFF1E293B, // 1 - Dark Slate
      0xFF475569, // 2 - Blue Grey
      0xFF64748B, // 3 - Steel
      0xFF94A3B8, // 4 - Mist Grey
      0xFFE2E8F0, // 5 - Clean White-Grey
    ],
  );

  static const List<MoodPalette> defaultPalettes = [
    classic,
    sunset,
    ocean,
    forest,
    lavender,
    autumn,
    slate,
    pastel,
    neon,
    earth,
  ];

  static MoodPalette getById(String id, [List<MoodPalette>? customPalettes]) {
    if (customPalettes != null) {
      for (final p in customPalettes) {
        if (p.id == id) return p;
      }
    }
    return defaultPalettes.firstWhere((p) => p.id == id, orElse: () => classic);
  }
}
