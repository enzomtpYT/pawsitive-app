import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../../domain/models/mood_score.dart';

class CustomPaletteService {
  static const String _key = 'user_custom_palettes';

  Future<List<MoodPalette>> loadCustomPalettes() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) return [];

    try {
      final List<dynamic> list = jsonDecode(raw);
      return list.map((item) => MoodPalette.fromMap(item as Map<String, dynamic>)).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveCustomPalette(MoodPalette palette) async {
    final prefs = await SharedPreferences.getInstance();
    final current = await loadCustomPalettes();
    final updated = current.where((p) => p.id != palette.id).toList();
    updated.add(palette);

    final raw = jsonEncode(updated.map((p) => p.toMap()).toList());
    await prefs.setString(_key, raw);
  }

  Future<void> deleteCustomPalette(String id) async {
    final prefs = await SharedPreferences.getInstance();
    final current = await loadCustomPalettes();
    final updated = current.where((p) => p.id != id).toList();

    final raw = jsonEncode(updated.map((p) => p.toMap()).toList());
    await prefs.setString(_key, raw);
  }

  Future<void> applyRemotePalettes(List<Map<String, dynamic>> remotePalettes) async {
    if (remotePalettes.isEmpty) return;
    final current = await loadCustomPalettes();
    final Map<String, MoodPalette> paletteMap = {for (final p in current) p.id: p};

    for (final raw in remotePalettes) {
      final id = raw['id']?.toString() ?? '';
      if (id.isEmpty) continue;
      final isDeleted = raw['is_deleted'] == true || raw['is_deleted'] == 1;
      if (isDeleted) {
        paletteMap.remove(id);
      } else {
        paletteMap[id] = MoodPalette.fromMap(raw);
      }
    }

    final prefs = await SharedPreferences.getInstance();
    final rawList = jsonEncode(paletteMap.values.map((p) => p.toMap()).toList());
    await prefs.setString(_key, rawList);
  }
}
