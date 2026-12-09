import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:little_sips/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('adjusts and saves a feed from the bottle editor',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(375, 667));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const LittleSips());
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Log a feed'));
    await tester.pumpAndSettle();

    final bottle = find.bySemanticsLabel('Bottle volume');
    expect(find.text('90 ml'), findsOneWidget);
    await tester.dragFrom(tester.getCenter(bottle), const Offset(0, -100));
    await tester.pumpAndSettle();
    expect(find.text('90 ml'), findsNothing);

    await tester.ensureVisible(find.byIcon(CupertinoIcons.clock));
    await tester.tap(find.byIcon(CupertinoIcons.clock));
    await tester.pumpAndSettle();
    final picker = find.byType(CupertinoDatePicker);
    expect(tester.getSize(picker).height, greaterThan(250));
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text('No feeds logged yet'), findsNothing);
    expect((await SharedPreferences.getInstance()).getString('feeds'),
        contains('amount'));
  });
  testWidgets('changes the goal period with the settings wheel',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const LittleSips());
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(CupertinoIcons.slider_horizontal_3));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(CupertinoIcons.chevron_up_chevron_down).at(1));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(CupertinoPicker), const Offset(0, -43));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect((await SharedPreferences.getInstance()).getDouble('hours'), 3);
  });
  testWidgets('reveals Delete on swipe and confirms before removing a feed',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'feeds': '[{"time":"2025-01-01T12:00:00","amount":90}]',
    });
    await tester.pumpWidget(const LittleSips());
    await tester.pumpAndSettle();
    final row = find.text('90 ml');
    await tester.drag(row, const Offset(-100, 0));
    await tester.pumpAndSettle();
    expect(find.text('Delete feeding?'), findsNothing);
    expect(row, findsOneWidget);
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(row, findsOneWidget);

    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(CupertinoDialogAction, 'Delete'));
    await tester.pumpAndSettle();
    expect(row, findsNothing);
    expect((await SharedPreferences.getInstance()).getString('feeds'), '[]');
  });
  testWidgets('swipes down to close editors without saving', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const LittleSips());
    await tester.pumpAndSettle();

    for (final (entry, content) in [
      (find.bySemanticsLabel('Log a feed'), find.text('Milk volume')),
      (
        find.byIcon(CupertinoIcons.slider_horizontal_3),
        find.text('Bottle freshness')
      ),
    ]) {
      await tester.tap(entry);
      await tester.pumpAndSettle();
      await tester.drag(content, const Offset(0, 160));
      await tester.pumpAndSettle();
      expect(find.text('Save'), findsNothing);
      expect(find.text('Feeding history'), findsOneWidget);
    }
  });
}
