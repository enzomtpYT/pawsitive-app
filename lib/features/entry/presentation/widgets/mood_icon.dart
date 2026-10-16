import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../domain/models/mood_score.dart';
import '../extensions/mood_palette_ui.dart';

class MoodIcon extends StatelessWidget {
  final MoodScore mood;
  final double size;
  final Color? color;

  const MoodIcon({
    super.key,
    required this.mood,
    this.size = 28,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final assetPath = 'assets/${mood.svgAsset}';

    return SvgPicture.asset(
      assetPath,
      width: size,
      height: size,
      colorFilter: color != null ? ColorFilter.mode(color!, BlendMode.srcIn) : null,
      placeholderBuilder: (context) => Icon(
        Icons.sentiment_satisfied,
        size: size,
        color: mood.defaultColor,
      ),
    );
  }
}
