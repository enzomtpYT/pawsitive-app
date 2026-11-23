import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:pawsitive/main.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  testWidgets(
      'App boots with 5-tab NavigationBar, switches to Heart Rate & Settings, and respects back history',
      (WidgetTester tester) async {
    await tester.pumpWidget(const PawsitiveApp());
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));

    // Verify all 5 NavigationBar destinations exist
    expect(find.text('Calendar'), findsWidgets);
    expect(find.text('Diary'), findsWidgets);
    expect(find.text('Stats'), findsWidgets);
    expect(find.text('Heart Rate'), findsWidgets);
    expect(find.text('Settings'), findsWidgets);

    // Switch to Heart Rate tab
    await tester.tap(find.text('Heart Rate').last);
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Live Stream'), findsOneWidget);

    // Switch to Settings tab
    await tester.tap(find.text('Settings').last);
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pump(const Duration(milliseconds: 200));

    // Verify reorganized Settings screen is rendered
    expect(find.text('Tags & Categories'), findsWidgets);
    expect(find.text('Cloud Sync'), findsWidgets);
    expect(find.text('End-to-End Encryption'), findsWidgets);

    // Back pops Settings -> Heart Rate -> Calendar
    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Pawsitive'), findsWidgets);
  });
}
