import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import '../../features/entry/domain/models/day_entry.dart';
import '../../features/entry/domain/models/mood_score.dart';
import '../../l10n/app_localizations.dart';
import '../database/local_database.dart';
import '../localization/locale_controller.dart';
import '../notifications/reminder_service.dart';

class HomeWidgetPayload {
  final int? todayScore;
  final String todayLabel;
  final String todayDate;
  final int streakDays;
  final String weekSummary;
  final int? latestBpm;
  final double? latestHrv;

  const HomeWidgetPayload({
    this.todayScore,
    required this.todayLabel,
    required this.todayDate,
    required this.streakDays,
    required this.weekSummary,
    this.latestBpm,
    this.latestHrv,
  });

  Map<String, dynamic> toMap() => {
        'todayScore': todayScore,
        'todayLabel': todayLabel,
        'todayDate': todayDate,
        'streakDays': streakDays,
        'weekSummary': weekSummary,
        'latestBpm': latestBpm,
        'latestHrv': latestHrv,
      };
}

abstract class HomeWidgetAdapter {
  Future<bool> updateWidgetState(HomeWidgetPayload payload);
  Future<List<Map<String, dynamic>>> drainPendingWidgetMoods();
  Future<String?> consumeInitialShortcut();
  void setCallbacks({
    ValueChanged<String>? onShortcutLaunched,
    VoidCallback? onWidgetMoodLogged,
  });
}

class MethodChannelHomeWidgetAdapter implements HomeWidgetAdapter {
  static const MethodChannel _channel =
      MethodChannel('com.enzomtp.pawsitive/widgets');

  ValueChanged<String>? _onShortcut;
  VoidCallback? _onWidgetMood;
  bool _installed = false;

  void _ensureHandler() {
    if (_installed) return;
    _installed = true;
    _channel.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'onShortcutLaunched':
          final action = call.arguments as String?;
          if (action != null && action.isNotEmpty) {
            _onShortcut?.call(action);
          }
          break;
        case 'onWidgetMoodLogged':
          _onWidgetMood?.call();
          break;
      }
    });
  }

  @override
  void setCallbacks({
    ValueChanged<String>? onShortcutLaunched,
    VoidCallback? onWidgetMoodLogged,
  }) {
    _ensureHandler();
    _onShortcut = onShortcutLaunched;
    _onWidgetMood = onWidgetMoodLogged;
  }

  @override
  Future<bool> updateWidgetState(HomeWidgetPayload payload) async {
    _ensureHandler();
    try {
      return (await _channel.invokeMethod<bool>(
            'updateWidgetState',
            payload.toMap(),
          )) ??
          false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<List<Map<String, dynamic>>> drainPendingWidgetMoods() async {
    _ensureHandler();
    try {
      final raw =
          await _channel.invokeMethod<List<dynamic>>('drainPendingWidgetMoods');
      if (raw == null) return const [];
      return raw
          .whereType<Map>()
          .map((m) => Map<String, dynamic>.from(m))
          .toList();
    } on MissingPluginException {
      return const [];
    } on PlatformException {
      return const [];
    }
  }

  @override
  Future<String?> consumeInitialShortcut() async {
    _ensureHandler();
    try {
      return await _channel.invokeMethod<String>('consumeInitialShortcut');
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }
}

class HomeWidgetService {
  static final HomeWidgetService instance = HomeWidgetService();

  HomeWidgetAdapter adapter;

  HomeWidgetService({HomeWidgetAdapter? adapter})
      : adapter = adapter ?? MethodChannelHomeWidgetAdapter();

  /// Computes a complete Android Home Widget state payload from local entries and telemetry.
  static HomeWidgetPayload buildPayload({
    required List<DayEntry> entries,
    int? latestBpm,
    double? latestHrv,
    DateTime? now,
  }) {
    final ref = now ?? DateTime.now();
    final today = DateTime(ref.year, ref.month, ref.day);
    final todayKey = ReminderService.formatDateKey(today);
    final byDate = <String, DayEntry>{
      for (final e in entries)
        if (!e.isDeleted) e.date: e,
    };

    final todayEntry = byDate[todayKey];
    final todayScore = todayEntry?.score;
    final l10n = _resolveL10n();
    final todayLabel = todayScore != null
        ? '${_moodLabel(l10n, MoodScore.fromValue(todayScore))} ($todayScore/5)'
        : l10n.statCoreWidgetTapToLog;

    // Consecutive streak ending today (or yesterday if today not logged yet)
    int streak = 0;
    DateTime cursor = byDate.containsKey(todayKey)
        ? today
        : today.subtract(const Duration(days: 1));
    while (byDate.containsKey(ReminderService.formatDateKey(cursor))) {
      streak++;
      cursor = cursor.subtract(const Duration(days: 1));
    }

    // Last 7 days compact summary (oldest -> today)
    final scores7d = <String>[];
    double sum7d = 0;
    int count7d = 0;
    for (int i = 6; i >= 0; i--) {
      final d = today.subtract(Duration(days: i));
      final entry = byDate[ReminderService.formatDateKey(d)];
      if (entry != null) {
        scores7d.add('${entry.score}');
        sum7d += entry.score;
        count7d++;
      } else {
        scores7d.add('·');
      }
    }
    final avgSuffix =
        count7d > 0 ? ' (avg ${(sum7d / count7d).toStringAsFixed(1)})' : '';
    final weekSummary = '7d: ${scores7d.join(' ')}$avgSuffix';

    return HomeWidgetPayload(
      todayScore: todayScore,
      todayLabel: todayLabel,
      todayDate: todayKey,
      streakDays: streak,
      weekSummary: weekSummary,
      latestBpm: latestBpm,
      latestHrv: latestHrv,
    );
  }

  Future<bool> syncWidgets({
    required List<DayEntry> entries,
    int? latestBpm,
    double? latestHrv,
    DateTime? now,
  }) {
    final payload = buildPayload(
      entries: entries,
      latestBpm: latestBpm,
      latestHrv: latestHrv,
      now: now,
    );
    return adapter.updateWidgetState(payload);
  }

  /// Drains any 1-tap mood clicks performed on `TodayMoodWidgetProvider` and saves them to SQLite.
  Future<int> drainPendingWidgetMoods({LocalDatabase? db}) async {
    final pending = await adapter.drainPendingWidgetMoods();
    if (pending.isEmpty) return 0;

    final database = db ?? LocalDatabase.instance;
    int imported = 0;
    for (final item in pending) {
      final score = (item['score'] as num?)?.toInt();
      if (score == null || score < 1 || score > 5) continue;
      final tsMs = (item['timestamp_ms'] as num?)?.toInt() ??
          DateTime.now().toUtc().millisecondsSinceEpoch;
      final localDt = DateTime.fromMillisecondsSinceEpoch(tsMs).toLocal();
      final dateKey = ReminderService.formatDateKey(localDt);

      final existing = await database.getEntryByDate(dateKey);
      final DayEntry updated;
      if (existing != null && !existing.isDeleted) {
        final paddedTs = [
          ...existing.scoreTimestamps,
          if (existing.scoreTimestamps.length < existing.scores.length)
            ...List<int>.filled(
              existing.scores.length - existing.scoreTimestamps.length,
              0,
            ),
          tsMs,
        ];
        updated = existing.copyWith(
          score: score,
          scores: [...existing.scores, score],
          scoreTimestamps: paddedTs,
          isSynced: false,
          updatedAt: tsMs,
        );
      } else {
        updated = DayEntry(
          date: dateKey,
          score: score,
          scores: [score],
          scoreTimestamps: [tsMs],
          paletteId: 'classic',
          isSynced: false,
          createdAt: tsMs,
          updatedAt: tsMs,
        );
      }
      await database.upsertEntry(updated);
      await ReminderService.instance.onEntryLoggedForDate(dateKey);
      imported++;
    }
    return imported;
  }

  Future<String?> consumeInitialShortcut() => adapter.consumeInitialShortcut();

  void setCallbacks({
    ValueChanged<String>? onShortcutLaunched,
    VoidCallback? onWidgetMoodLogged,
  }) {
    adapter.setCallbacks(
      onShortcutLaunched: onShortcutLaunched,
      onWidgetMoodLogged: onWidgetMoodLogged,
    );
  }

  static AppLocalizations _resolveL10n() {
    final code = LocaleController.instance.locale?.languageCode;
    if (code != null) {
      return lookupAppLocalizations(Locale(code == 'fr' ? 'fr' : 'en'));
    }
    try {
      final sys =
          WidgetsBinding.instance.platformDispatcher.locale.languageCode;
      return lookupAppLocalizations(Locale(sys == 'fr' ? 'fr' : 'en'));
    } catch (_) {
      return lookupAppLocalizations(const Locale('en'));
    }
  }

  static String _moodLabel(AppLocalizations l10n, MoodScore mood) =>
      switch (mood) {
        MoodScore.veryBad => l10n.statMoodVeryBad,
        MoodScore.bad => l10n.statMoodBad,
        MoodScore.neutral => l10n.statMoodNeutral,
        MoodScore.good => l10n.statMoodGood,
        MoodScore.veryGood => l10n.statMoodVeryGood,
      };
}
