import 'package:flutter/material.dart';
import '../../domain/models/mood_score.dart';

extension MoodScoreUiX on MoodScore {
  Color get defaultColor => Color(colorValue);
}

extension MoodPaletteUiX on MoodPalette {
  List<Color> get colors => colorValues.map((v) => Color(v)).toList();

  Color getColorForScore(int score) {
    if (score < 1 || score > 5) return Colors.grey.shade300;
    return Color(colorValues[score - 1]);
  }
}
