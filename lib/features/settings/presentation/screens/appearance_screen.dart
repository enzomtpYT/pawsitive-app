import 'package:flutter/material.dart';
import '../../../../core/localization/l10n_context.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../entry/domain/models/mood_score.dart';
import '../../../entry/presentation/extensions/mood_palette_ui.dart';
import '../../../entry/data/datasources/custom_palette_service.dart';
import '../widgets/palette_creator_dialog.dart';

class AppearanceScreen extends StatefulWidget {
  final AppThemeMode currentThemeMode;
  final ValueChanged<AppThemeMode> onThemeModeChanged;
  final MoodPalette currentPalette;
  final ValueChanged<MoodPalette> onPaletteChanged;

  const AppearanceScreen({
    super.key,
    required this.currentThemeMode,
    required this.onThemeModeChanged,
    required this.currentPalette,
    required this.onPaletteChanged,
  });

  @override
  State<AppearanceScreen> createState() => _AppearanceScreenState();
}

class _AppearanceScreenState extends State<AppearanceScreen> {
  final CustomPaletteService _customPaletteService = CustomPaletteService();
  List<MoodPalette> _customPalettes = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadCustomPalettes();
  }

  Future<void> _loadCustomPalettes() async {
    final list = await _customPaletteService.loadCustomPalettes();
    if (mounted) {
      setState(() {
        _customPalettes = list;
        _isLoading = false;
      });
    }
  }

  void _openPaletteCreator() {
    showDialog(
      context: context,
      builder: (_) => PaletteCreatorDialog(
        onSave: (newPalette) async {
          await _customPaletteService.saveCustomPalette(newPalette);
          await _loadCustomPalettes();
          widget.onPaletteChanged(newPalette);
        },
      ),
    );
  }

  void _deleteCustomPalette(MoodPalette palette) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(ctx.l10n.setAAppearanceDeletePaletteTitle(palette.name)),
        content: Text(ctx.l10n.setAAppearanceDeletePaletteDesc),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(ctx.l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(ctx.l10n.delete),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await _customPaletteService.deleteCustomPalette(palette.id);
      await _loadCustomPalettes();
      if (widget.currentPalette.id == palette.id) {
        widget.onPaletteChanged(MoodPalette.classic);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.settingsAppearance),
      ),
      body: ListView(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 16,
          bottom: 32 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          // Theme Mode Section
          Text(
            context.l10n.setAAppearanceThemeMode,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
              color: theme.colorScheme.primary,
            ),
          ),
          const SizedBox(height: 12),
          Card(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: RadioGroup<AppThemeMode>(
                groupValue: widget.currentThemeMode,
                onChanged: (val) {
                  if (val != null) widget.onThemeModeChanged(val);
                },
                child: Column(
                  children: [
                    _buildThemeTile(
                      title: context.l10n.setAAppearanceThemeSystem,
                      subtitle: context.l10n.setAAppearanceThemeSystemDesc,
                      mode: AppThemeMode.system,
                      icon: Icons.brightness_auto_rounded,
                    ),
                    const Divider(height: 1, indent: 56),
                    _buildThemeTile(
                      title: context.l10n.setAAppearanceThemeLight,
                      subtitle: context.l10n.setAAppearanceThemeLightDesc,
                      mode: AppThemeMode.light,
                      icon: Icons.light_mode_rounded,
                    ),
                    const Divider(height: 1, indent: 56),
                    _buildThemeTile(
                      title: context.l10n.setAAppearanceThemeDark,
                      subtitle: context.l10n.setAAppearanceThemeDarkDesc,
                      mode: AppThemeMode.dark,
                      icon: Icons.dark_mode_rounded,
                    ),
                    const Divider(height: 1, indent: 56),
                    _buildThemeTile(
                      title: context.l10n.setAAppearanceThemeAmoled,
                      subtitle: context.l10n.setAAppearanceThemeAmoledDesc,
                      mode: AppThemeMode.amoled,
                      icon: Icons.nightlight_round,
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 24),

          // Mood Color Palettes Section
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                context.l10n.setAAppearancePalettesTitle,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: theme.colorScheme.primary,
                ),
              ),
              TextButton.icon(
                onPressed: _openPaletteCreator,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: Text(context.l10n.setAAppearanceNewPalette),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Card(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: _isLoading
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: CircularProgressIndicator(),
                      ),
                    )
                  : RadioGroup<String>(
                      groupValue: widget.currentPalette.id,
                      onChanged: (val) {
                        if (val != null) {
                          final pal = MoodPalette.getById(val, _customPalettes);
                          widget.onPaletteChanged(pal);
                        }
                      },
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Custom Palettes (if any)
                          if (_customPalettes.isNotEmpty) ...[
                            Text(
                              context.l10n.setAAppearanceCustomPalettes,
                              style: theme.textTheme.labelMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                                color: theme.colorScheme.primary,
                              ),
                            ),
                            const SizedBox(height: 8),
                            ..._customPalettes.map(
                              (palette) =>
                                  _buildPaletteTile(palette, isCustom: true),
                            ),
                            const Divider(height: 24),
                          ],

                          // Built-in Presets
                          Text(
                            context.l10n.setAAppearanceBuiltinPalettes,
                            style: theme.textTheme.labelMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: theme.colorScheme.primary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          ...MoodPalette.defaultPalettes.map(
                            (palette) =>
                                _buildPaletteTile(palette, isCustom: false),
                          ),
                        ],
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildThemeTile({
    required String title,
    required String subtitle,
    required AppThemeMode mode,
    required IconData icon,
  }) {
    final theme = Theme.of(context);
    final isSelected = widget.currentThemeMode == mode;

    return ListTile(
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: isSelected
              ? theme.colorScheme.primaryContainer
              : theme.colorScheme.surfaceContainerHighest,
          shape: BoxShape.circle,
        ),
        child: Icon(
          icon,
          size: 20,
          color: isSelected
              ? theme.colorScheme.onPrimaryContainer
              : theme.colorScheme.onSurfaceVariant,
        ),
      ),
      title: Text(
        title,
        style: TextStyle(
          fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
        ),
      ),
      subtitle: Text(
        subtitle,
        style:
            TextStyle(fontSize: 12, color: theme.colorScheme.onSurfaceVariant),
      ),
      trailing: Radio<AppThemeMode>(
        value: mode,
      ),
      onTap: () => widget.onThemeModeChanged(mode),
    );
  }

  Widget _buildPaletteTile(MoodPalette palette, {required bool isCustom}) {
    final isSelected = widget.currentPalette.id == palette.id;

    return InkWell(
      onTap: () => widget.onPaletteChanged(palette),
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Radio<String>(
              value: palette.id,
            ),
            Expanded(
              child: Text(
                palette.name,
                style: TextStyle(
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                ),
              ),
            ),
            Row(
              children: palette.colors.map((c) {
                return Container(
                  width: 16,
                  height: 16,
                  margin: const EdgeInsets.only(left: 4),
                  decoration: BoxDecoration(
                    color: c,
                    borderRadius: BorderRadius.circular(4),
                  ),
                );
              }).toList(),
            ),
            if (isCustom) ...[
              const SizedBox(width: 8),
              IconButton(
                icon: const Icon(Icons.delete_outline_rounded, size: 18),
                onPressed: () => _deleteCustomPalette(palette),
                tooltip: context.l10n.setAAppearanceDeletePaletteTooltip,
                visualDensity: VisualDensity.compact,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
