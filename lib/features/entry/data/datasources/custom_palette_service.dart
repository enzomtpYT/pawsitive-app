import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../../core/database/local_database.dart';
import '../../domain/models/mood_score.dart';

class CustomPaletteService {
  static const String _key = 'user_custom_palettes';

  Future<List<MoodPalette>> loadCustomPalettesIncludingDeleted() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) return [];

    try {
      final List<dynamic> list = jsonDecode(raw);
      return list
          .map((item) => MoodPalette.fromMap(item as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<List<MoodPalette>> loadCustomPalettes() async {
    final all = await loadCustomPalettesIncludingDeleted();
    return all.where((p) => !p.isDeleted).toList();
  }

  Future<void> saveCustomPalette(MoodPalette palette) async {
    final prefs = await SharedPreferences.getInstance();
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    final current = await loadCustomPalettesIncludingDeleted();
    final updated = current.where((p) => p.id != palette.id).toList();
    updated.add(palette.copyWith(updatedAt: now, isDeleted: false));

    final raw = jsonEncode(updated.map((p) => p.toMap()).toList());
    await prefs.setString(_key, raw);
    await LocalDatabase.markTaxonomyDirty();
  }

  Future<void> deleteCustomPalette(String id) async {
    final prefs = await SharedPreferences.getInstance();
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    final current = await loadCustomPalettesIncludingDeleted();
    final updated = <MoodPalette>[];
    bool found = false;
    for (final p in current) {
      if (p.id == id) {
        found = true;
        updated.add(p.copyWith(isDeleted: true, updatedAt: now));
      } else {
        updated.add(p);
      }
    }
    if (!found) return;

    final raw = jsonEncode(updated.map((p) => p.toMap()).toList());
    await prefs.setString(_key, raw);
    await LocalDatabase.markTaxonomyDirty();
  }

  Future<void> applyRemotePalettes(List<Map<String, dynamic>> remotePalettes) async {
    if (remotePalettes.isEmpty) return;
    final current = await loadCustomPalettesIncludingDeleted();
    final Map<String, MoodPalette> paletteMap = {for (final p in current) p.id: p};

    for (final raw in remotePalettes) {
      final id = raw['id']?.toString() ?? '';
      if (id.isEmpty) continue;
      final incoming = MoodPalette.fromMap(raw);
      final existing = paletteMap[id];
      if (existing == null || incoming.updatedAt >= existing.updatedAt) {
        paletteMap[id] = incoming;
      }
    }

    final prefs = await SharedPreferences.getInstance();
    final rawList = jsonEncode(paletteMap.values.map((p) => p.toMap()).toList());
    await prefs.setString(_key, rawList);
  }
}
