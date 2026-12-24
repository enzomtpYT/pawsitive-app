import 'package:flutter/material.dart';
import '../../../../core/localization/l10n_context.dart';
import '../../../entry/domain/models/mood_score.dart';

class PaletteCreatorDialog extends StatefulWidget {
  final Function(MoodPalette) onSave;

  const PaletteCreatorDialog({super.key, required this.onSave});

  @override
  State<PaletteCreatorDialog> createState() => _PaletteCreatorDialogState();
}

class _PaletteCreatorDialogState extends State<PaletteCreatorDialog> {
  final _nameController = TextEditingController();
  int _selectedMoodIndex = 0; // 0..4

  // Initial default colors (can be modified by user)
  late List<Color> _colors;

  List<String> _localizedMoodLabels(BuildContext context) => [
        context.l10n.setAMoodVeryBad,
        context.l10n.setAMoodBad,
        context.l10n.setAMoodNeutral,
        context.l10n.setAMoodGood,
        context.l10n.setAMoodVeryGood,
      ];

  List<String> _localizedShortMoodLabels(BuildContext context) => [
        context.l10n.setAMoodShortVeryBad,
        context.l10n.setAMoodShortBad,
        context.l10n.setAMoodShortNeutral,
        context.l10n.setAMoodShortGood,
        context.l10n.setAMoodShortVeryGood,
      ];

  // Material 3 Palette color options
  static const List<Color> _colorPresets = [
    // Purples & Violets
    Color(0xFF311B92), Color(0xFF4A154B), Color(0xFF673AB7), Color(0xFF7E57C2),
    Color(0xFF9575CD), Color(0xFFB39DDB),
    // Indigos & Blues
    Color(0xFF1A237E), Color(0xFF1E3A8A), Color(0xFF303F9F), Color(0xFF3F51B5),
    Color(0xFF5C6BC0), Color(0xFF90CAF9),
    // Cyans & Teals
    Color(0xFF006064), Color(0xFF00838F), Color(0xFF00BCD4), Color(0xFF26C6DA),
    Color(0xFF06D6A0), Color(0xFF2DD4BF),
    // Greens
    Color(0xFF1B3B2B), Color(0xFF2E7D32), Color(0xFF388E3C), Color(0xFF4CAF50),
    Color(0xFF66BB6A), Color(0xFF9CCC65), Color(0xFFA5D6A7),
    // Ambers, Yellows & Oranges
    Color(0xFFF57F17), Color(0xFFFBC02D), Color(0xFFFFD54F), Color(0xFFFFEE58),
    Color(0xFFE65100), Color(0xFFFF7043), Color(0xFFFFAB91),
    // Pinks, Reds & Roses
    Color(0xFF880E4F), Color(0xFFC2185B), Color(0xFFE91E63), Color(0xFFEF5350),
    Color(0xFFEF476F), Color(0xFFF48FB1),
    // Neutrals & Slates
    Color(0xFF212121), Color(0xFF424242), Color(0xFF616161), Color(0xFF757575),
    Color(0xFF9E9E9E), Color(0xFFCFD8DC),
  ];

  @override
  void initState() {
    super.initState();
    _colors = [
      const Color(0xFF7E57C2),
      const Color(0xFF5C6BC0),
      const Color(0xFF00BCD4),
      const Color(0xFF9CCC65),
      const Color(0xFF4CAF50),
    ];
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final moodLabels = _localizedMoodLabels(context);
    final shortMoodLabels = _localizedShortMoodLabels(context);

    return AlertDialog(
      scrollable: true,
      title: Text(context.l10n.setAPaletteCreateTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _nameController,
            autofocus: true,
            decoration: InputDecoration(
              labelText: context.l10n.setAPaletteNameLabel,
              hintText: context.l10n.setAPaletteNameHint,
              border:
                  OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            context.l10n.setAPaletteSelectMood,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
          ),
          const SizedBox(height: 8),

          // 5 Mood Swatches row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: List.generate(5, (index) {
              final isSelected = _selectedMoodIndex == index;
              final color = _colors[index];

              return GestureDetector(
                onTap: () => setState(() => _selectedMoodIndex = index),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isSelected
                          ? theme.colorScheme.primary
                          : Colors.transparent,
                      width: 2.5,
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircleAvatar(
                        radius: 18,
                        backgroundColor: color,
                        child: Text(
                          '${index + 1}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        shortMoodLabels[index],
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight:
                              isSelected ? FontWeight.bold : FontWeight.normal,
                          color: isSelected
                              ? theme.colorScheme.primary
                              : theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
          const SizedBox(height: 14),

          // Live preview gradient bar
          Container(
            height: 24,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              gradient: LinearGradient(colors: _colors),
              boxShadow: [
                BoxShadow(
                  color: _colors.last.withValues(alpha: 0.3),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Center(
              child: Text(
                context.l10n.setAPaletteLivePreview,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 11,
                  shadows: [Shadow(blurRadius: 3, color: Colors.black45)],
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),

          Text(
            context.l10n.setAPalettePickColor(
              moodLabels[_selectedMoodIndex],
              _selectedMoodIndex + 1,
            ),
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
          ),
          const SizedBox(height: 8),

          // Color Grid
          Container(
            height: 160,
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest
                  .withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(12),
            ),
            child: GridView.builder(
              shrinkWrap: true,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 7,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
              ),
              itemCount: _colorPresets.length,
              itemBuilder: (context, idx) {
                final preset = _colorPresets[idx];
                final isCurrentColor =
                    _colors[_selectedMoodIndex].toARGB32() == preset.toARGB32();

                return GestureDetector(
                  onTap: () {
                    setState(() {
                      _colors[_selectedMoodIndex] = preset;
                    });
                  },
                  child: Container(
                    decoration: BoxDecoration(
                      color: preset,
                      shape: BoxShape.circle,
                      border: isCurrentColor
                          ? Border.all(color: Colors.white, width: 2.5)
                          : null,
                    ),
                    child: isCurrentColor
                        ? const Icon(Icons.check, size: 14, color: Colors.white)
                        : null,
                  ),
                );
              },
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(context.l10n.cancel)),
        FilledButton(
          onPressed: () {
            final name = _nameController.text.trim();
            if (name.isEmpty) return;

            final newPalette = MoodPalette(
              id: 'custom_${DateTime.now().toUtc().millisecondsSinceEpoch}',
              name: name,
              colorValues: _colors.map((c) => c.toARGB32()).toList(),
              isCustom: true,
            );
            widget.onSave(newPalette);
            Navigator.pop(context);
          },
          child: Text(context.l10n.setAPaletteSaveButton),
        ),
      ],
    );
  }
}
