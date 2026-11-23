import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:pawsitive/core/database/local_database.dart';
import 'package:pawsitive/features/entry/domain/models/day_entry.dart';
import 'package:pawsitive/features/entry/domain/models/mood_score.dart';
import 'package:pawsitive/features/entry/presentation/screens/day_detail_screen.dart';
import 'package:pawsitive/features/entry/presentation/widgets/emotion_timeline_card.dart';

void main() {
  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    await LocalDatabase.instance.database;
  });

  testWidgets(
      'Filled day opens in Preview Mode with Notes above Photos and Edit button toggles Edit Mode',
      (WidgetTester tester) async {
    final filledEntry = DayEntry(
      id: 'entry_preview_1',
      date: '2026-05-10',
      score: 4,
      scores: const [3, 4],
      notes: 'Reflected on a calm evening walk.',
      tags: const ['Walking'],
      emotions: const ['Calm'],
      images: const ['/nonexistent/sample_photo.jpg'],
      habits: const {'Water': 6},
    );

    await tester.pumpWidget(
      MaterialApp(
        home: DayDetailScreen(
          date: DateTime(2026, 5, 10),
          initialEntry: filledEntry,
          palette: MoodPalette.classic,
          onSave: (_) {},
        ),
      ),
    );
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    // Preview Mode: no EmotionTimelineCard editor, Edit icon is shown, no Save FAB
    expect(find.byType(EmotionTimelineCard), findsNothing);
    expect(find.byTooltip('Edit Entry'), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsNothing);

    // Notes must appear ABOVE Photos & Memories
    final notesFinder = find.text('Notes');
    final photosFinder = find.text('Photos & Memories');
    expect(notesFinder, findsOneWidget);
    expect(photosFinder, findsOneWidget);
    expect(tester.getTopLeft(notesFinder).dy, lessThan(tester.getTopLeft(photosFinder).dy));

    // Tap Edit Entry icon -> enters Edit Mode
    await tester.tap(find.byTooltip('Edit Entry'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));

    expect(find.byType(EmotionTimelineCard), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsOneWidget);

    // In Edit Mode, Notes must STILL be above Photos & Memories
    final editNotesY = tester.getTopLeft(find.text('Notes')).dy;
    final editPhotosY = tester.getTopLeft(find.text('Photos & Memories')).dy;
    expect(editNotesY, lessThan(editPhotosY));
  });

  testWidgets('Empty day opens directly in Edit Mode', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: DayDetailScreen(
          date: DateTime(2026, 5, 11),
          initialEntry: null,
          palette: MoodPalette.classic,
          onSave: (_) {},
        ),
      ),
    );
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(EmotionTimelineCard), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsOneWidget);
    expect(find.byTooltip('Edit Entry'), findsNothing);
  });

  testWidgets('Swiping horizontally on blank space below Preview content switches days',
      (WidgetTester tester) async {
    final filledEntry = DayEntry(
      id: 'entry_swipe_1',
      date: '2026-05-10',
      score: 5,
      scores: const [5],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: DayDetailScreen(
          date: DateTime(2026, 5, 10),
          initialEntry: filledEntry,
          palette: MoodPalette.classic,
          onSave: (_) {},
        ),
      ),
    );
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.textContaining('May 10, 2026'), findsOneWidget);

    // Drag left across the blank area near the bottom of the screen (y = 520)
    await tester.dragFrom(const Offset(350, 520), const Offset(-200, 0));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.textContaining('May 11, 2026'), findsOneWidget);
  });
}
