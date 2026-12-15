import 'dart:convert';

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart'
    show debugDefaultTargetPlatformOverride, kIsWeb;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:melk/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('iOS web dashboard reserves the bottom edge with zero insets',
      (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(375, 500);
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const Melk());
    await tester.pumpAndSettle();

    final position =
        tester.state<ScrollableState>(find.byType(Scrollable)).position;
    await tester.dragFrom(const Offset(187, 486), const Offset(0, -160));
    expect(position.pixels, 0);
    await tester.dragFrom(const Offset(187, 440), const Offset(0, -160));
    expect(position.pixels, greaterThan(0));
  }, skip: !kIsWeb);

  testWidgets('dashboard scrolls the final feed above the bottom inset',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(375, 500);
    tester.view.padding = const FakeViewPadding(bottom: 34);
    addTearDown(tester.view.reset);

    final now = DateTime.now();
    SharedPreferences.setMockInitialValues({
      'feeds': jsonEncode([
        for (var i = 1; i <= 10; i++)
          {
            'time': now.subtract(Duration(minutes: i)).toIso8601String(),
            'amount': 100 + i,
          },
      ]),
    });
    await tester.pumpWidget(const Melk());
    await tester.pumpAndSettle();

    final scrollView = find.byType(SingleChildScrollView);
    expect(tester.getRect(scrollView).bottom, 500 - 34);
    final position =
        tester.state<ScrollableState>(find.byType(Scrollable)).position;

    await tester.dragFrom(const Offset(187, 486), const Offset(0, -200));
    expect(position.pixels, 0);
    await tester.dragFrom(const Offset(187, 440), const Offset(0, -160));
    expect(position.pixels, greaterThan(0));

    position.jumpTo(position.maxScrollExtent);
    await tester.pumpAndSettle();

    final lastFeed = _feedButton(110);
    expect(tester.getRect(lastFeed).bottom, lessThan(500 - 34));
    expect(lastFeed.hitTestable(), findsOneWidget);
  });

  testWidgets('editors and picker footers fit a short landscape viewport',
      (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(667, 320);
    tester.view.padding =
        const FakeViewPadding(left: 24, right: 24, bottom: 21);
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const Melk());
    await tester.pumpAndSettle();

    final logFeed = find.bySemanticsLabel('Log a feed');
    await tester.ensureVisible(logFeed);
    await tester.tap(logFeed);
    await tester.pumpAndSettle();
    final clock = find.byIcon(CupertinoIcons.clock);
    final editor = tester.getRect(find.byType(ListView));
    await tester.dragFrom(
        Offset(editor.left + 24, editor.center.dy), const Offset(0, -260));
    await tester.pumpAndSettle();
    await Scrollable.ensureVisible(tester.element(clock), alignment: 0.5);
    await tester.pumpAndSettle();
    expect(clock.hitTestable(), findsOneWidget);
    await tester.tap(clock);
    await tester.pumpAndSettle();
    expect(find.byType(CupertinoDatePicker).hitTestable(), findsOneWidget);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    final reuse = find.text('Reuse bottle');
    await tester.scrollUntilVisible(reuse, 60);
    await tester.pumpAndSettle();
    expect(reuse.hitTestable(), findsOneWidget);
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    final settings = find.text('Feed goal');
    await tester.ensureVisible(settings);
    await tester.tap(settings);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(CupertinoTextField).first, '90');
    final hours = find.byIcon(CupertinoIcons.chevron_up_chevron_down).last;
    final settingsScroll = find
        .descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        )
        .first;
    final position = tester.state<ScrollableState>(settingsScroll).position;
    position.jumpTo(position.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(hours.hitTestable(), findsOneWidget);
    await tester.tap(hours);
    await tester.pumpAndSettle();
    expect(find.byType(CupertinoPicker).hitTestable(), findsOneWidget);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(settings, findsOneWidget);
  });

  testWidgets('adjusts and saves a feed from the bottle editor',
      (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.binding.setSurfaceSize(const Size(375, 667));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const Melk());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Daily stats'));
    await tester.pumpAndSettle();
    expect(find.text('No feeds in the previous 7 days'), findsOneWidget);
    await tester.tap(find.byIcon(CupertinoIcons.xmark));
    await tester.pumpAndSettle();
    final logFeed = find.bySemanticsLabel('Log a feed');
    await tester.ensureVisible(logFeed);
    await tester.tap(logFeed);
    await tester.pumpAndSettle();

    final bottle = find.bySemanticsLabel('Bottle volume');
    expect(find.text('0 ml'), findsOneWidget);
    expect(find.text('180 ml'), findsOneWidget);
    expect(tester.getSemantics(bottle).value, '0 millilitres');
    final increase = find.bySemanticsLabel('Increase by 10 ml');
    final decrease = find.bySemanticsLabel('Decrease by 10 ml');
    expect(tester.getCenter(increase).dx,
        greaterThan(tester.getRect(bottle).right));
    await tester.tap(increase);
    await tester.pumpAndSettle();
    expect(tester.getSemantics(bottle).value, '10 millilitres');
    await tester.tap(decrease);
    await tester.pumpAndSettle();
    expect(tester.getSemantics(bottle).value, '0 millilitres');
    final drag = await tester.startGesture(tester.getCenter(bottle));
    await drag.moveBy(const Offset(0, -25));
    await tester.pump();
    expect(tester.getSemantics(bottle).value, '20 millilitres');
    await drag.moveBy(const Offset(0, -75));
    await drag.up();
    await tester.pumpAndSettle();
    expect(tester.getSemantics(bottle).value, isNot('20 millilitres'));

    await tester.ensureVisible(find.byIcon(CupertinoIcons.clock));
    await tester.tap(find.byIcon(CupertinoIcons.clock));
    await tester.pumpAndSettle();
    final picker = find.byType(CupertinoDatePicker);
    expect(tester.getSize(picker).height, greaterThan(250));
    final timePicker = tester.widget<CupertinoDatePicker>(picker);
    final now = DateTime.now();
    expect(timePicker.mode, CupertinoDatePickerMode.time);
    expect(timePicker.minimumDate, DateTime(now.year, now.month, now.day));
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text('No feeds logged in the last 24 hours'), findsNothing);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('feeds'), contains('amount'));
    expect(prefs.containsKey('goal'), isFalse);
    expect(prefs.containsKey('hours'), isFalse);
  });
  testWidgets('saves zero volume and reuses the prepared bottle',
      (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    SharedPreferences.setMockInitialValues({'goal': 10});
    await tester.pumpWidget(const Melk());
    await tester.pumpAndSettle();

    final logFeed = find.bySemanticsLabel('Log a feed');
    await tester.tap(logFeed);
    await tester.pumpAndSettle();
    tester.semantics.decrease(find.semantics.byLabel('Bottle volume'));
    await tester.pumpAndSettle();
    expect(tester.getSemantics(find.bySemanticsLabel('Bottle volume')).value,
        '0 millilitres');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(_feedButton(0), findsOneWidget);

    await tester.tap(logFeed);
    await tester.pumpAndSettle();
    final reuse = find.byType(CupertinoSwitch);
    await tester.ensureVisible(reuse);
    await tester.pumpAndSettle();
    await tester.tap(reuse);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    final prefs = await SharedPreferences.getInstance();
    final feeds = jsonDecode(prefs.getString('feeds')!) as List;
    expect(feeds.map((feed) => feed['amount']), [10, 0]);
    expect(feeds.first['bottleTime'], feeds.last['time']);
  });

  testWidgets('reused bottles keep their first feeding time after reload',
      (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    const firstFeed = '2025-01-01T12:00:00.000';
    SharedPreferences.setMockInitialValues({
      'feeds': '[{"time":"$firstFeed","amount":45}]',
    });

    await tester.pumpWidget(const Melk());
    await tester.pumpAndSettle();
    expect(find.text('No feeds logged in the last 24 hours'), findsOneWidget);
    expect(find.text('45 ml'), findsNothing);
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.bySemanticsLabel('Log a feed'));
      await tester.pumpAndSettle();
      final reuse = find.byType(CupertinoSwitch);
      await tester.ensureVisible(reuse);
      await tester.pumpAndSettle();
      await tester.tap(reuse);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
    }

    final prefs = await SharedPreferences.getInstance();
    final feeds = jsonDecode(prefs.getString('feeds')!) as List;
    expect(feeds.take(2).map((feed) => feed['bottleTime']),
        [firstFeed, firstFeed]);
    expect(feeds.first['time'], isNot(firstFeed));

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(const Melk());
    await tester.pumpAndSettle();
    expect(
        find.textContaining('Elapsed since first recorded use:'), findsNothing);
    final ages = tester
        .widgetList<Text>(find.byWidgetPredicate(
          (widget) =>
              widget is Text &&
              (widget.semanticsLabel
                      ?.startsWith('Elapsed since first recorded use:') ??
                  false),
        ))
        .map((text) => text.data);
    expect(ages, hasLength(2));
    expect(ages.toSet(), hasLength(1));
    expect(find.byIcon(CupertinoIcons.timer), findsNWidgets(2));
    expect(find.bySemanticsLabel(RegExp('Reused bottle')), findsNWidgets(2));

    await tester.tap(find.byIcon(CupertinoIcons.timer).first);
    await tester.pumpAndSettle();
    expect(find.text('Bottle age'), findsOneWidget);
    expect(find.text('First recorded use: Jan 1, 2025 at 12:00 PM'),
        findsOneWidget);
    expect(find.text('Edit feed'), findsNothing);
    expect(find.text('Cancel'), findsNothing);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(find.text('Bottle age'), findsNothing);

    await tester.tap(find.byIcon(CupertinoIcons.timer).first);
    await tester.pumpAndSettle();
    await tester.dragFrom(const Offset(20, 24), const Offset(0, 120));
    await tester.pumpAndSettle();
    expect(find.text('Bottle age'), findsNothing);
  });

  testWidgets('First use opens an explanation and the row still opens editing',
      (tester) async {
    final now = DateTime.now();
    final oldUse = now.subtract(const Duration(hours: 24)).toIso8601String();
    final recentFeed =
        now.subtract(const Duration(minutes: 5)).toIso8601String();
    SharedPreferences.setMockInitialValues({
      'feeds': jsonEncode([
        {'time': now.toIso8601String(), 'amount': 60},
        {'time': recentFeed, 'amount': 45, 'bottleTime': oldUse},
        {'time': oldUse, 'amount': 30},
      ]),
    });

    await tester.pumpWidget(const Melk());
    await tester.pumpAndSettle();

    final timer = find.byIcon(CupertinoIcons.timer);
    expect(timer, findsNothing);
    expect(
      find.descendant(
        of: _feedButton(60),
        matching: find.text('<1 min ago'),
      ),
      findsOneWidget,
    );
    final freshIndicator = find.text('First use');
    expect(freshIndicator, findsOneWidget);
    expect(
      find.descendant(
        of: _feedButton(60),
        matching: freshIndicator,
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: _feedButton(45),
        matching: find.text('5 min ago'),
      ),
      findsOneWidget,
    );
    await tester.ensureVisible(freshIndicator);
    await tester.tap(freshIndicator);
    await tester.pumpAndSettle();
    expect(
      find.text(
        'This is the first recorded feeding with this bottle. If you reuse it, the timer counts from this feeding.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('60 ml'));
    await tester.pumpAndSettle();
    expect(find.text('Edit feed'), findsOneWidget);
  });

  testWidgets('editing first use updates the bottle age of later feeds',
      (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final now = DateTime.now();
    final original = now.subtract(const Duration(hours: 2));
    final firstUse = original.toIso8601String();
    final laterFeed = now.subtract(const Duration(hours: 1)).toIso8601String();
    SharedPreferences.setMockInitialValues({
      'feeds': '[{"time":"$laterFeed","amount":45,"bottleTime":"$firstUse"},'
          '{"time":"$firstUse","amount":90}]',
    });
    await tester.pumpWidget(const Melk());
    await tester.pumpAndSettle();

    final entry = _feedButton(90);
    await tester.ensureVisible(entry);
    await tester.tap(entry);
    await tester.pumpAndSettle();
    expect(find.text('Edit feed'), findsOneWidget);
    final bottle = find.bySemanticsLabel('Bottle volume');
    expect(tester.getSemantics(bottle).value, '90 millilitres');
    Focus.of(tester.element(find.text('180 ml'))).requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pump();
    expect(tester.getSemantics(bottle).value, '100 millilitres');
    final clock = find.byIcon(CupertinoIcons.clock);
    await tester.ensureVisible(clock);
    await tester.tap(clock);
    await tester.pumpAndSettle();
    final corrected = original.subtract(const Duration(minutes: 30));
    tester
        .widget<CupertinoDatePicker>(find.byType(CupertinoDatePicker))
        .onDateTimeChanged(corrected);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    final prefs = await SharedPreferences.getInstance();
    final feeds = jsonDecode(prefs.getString('feeds')!) as List;
    expect(feeds, [
      {
        'time': laterFeed,
        'amount': 45,
        'bottleTime': corrected.toIso8601String()
      },
      {'time': corrected.toIso8601String(), 'amount': 100},
    ]);
  });

  testWidgets('summarizes today, yesterday, and the previous week',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(450, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final now = DateTime.now();
    final midnight = DateTime(now.year, now.month, now.day);
    final yesterday = midnight.subtract(const Duration(minutes: 1));
    final weekStart = DateTime(now.year, now.month, now.day - 7);
    SharedPreferences.setMockInitialValues({
      'feeds': jsonEncode([
        Feed(now.add(const Duration(minutes: 1)), 100).toJson(),
        Feed(midnight, 60).toJson(),
        Feed(midnight, 0).toJson(),
        Feed(weekStart.add(const Duration(hours: 36)), 0).toJson(),
        Feed(now, 45, bottleTime: yesterday).toJson(),
        Feed(yesterday, 80).toJson(),
        Feed(yesterday.subtract(const Duration(hours: 1)), 35).toJson(),
        Feed(weekStart, 100).toJson(),
        Feed(weekStart.subtract(const Duration(minutes: 1)), 500).toJson(),
      ]),
    });

    await tester.pumpWidget(const Melk());
    await tester.pumpAndSettle();

    final heading = find.text('Daily stats');
    expect(heading, findsOneWidget);
    expect(tester.getTopLeft(heading).dy,
        greaterThan(tester.getBottomLeft(find.text('Feed goal')).dy));
    expect(find.text('105 ml'), findsNothing);
    expect(find.text('115 ml'), findsNothing);
    expect(find.text('7-day average'), findsNothing);
    await tester.tap(heading);
    await tester.pumpAndSettle();

    expect(heading, findsOneWidget);
    final today = find.text('105 ml');
    final yesterdayTotal = find.text('115 ml');
    final average = find.text('7-day average');
    final averageValue = find.text('108 ml/day');
    expect(tester.getTopLeft(today).dy,
        greaterThan(tester.getBottomLeft(average).dy));
    expect(tester.getTopLeft(yesterdayTotal).dy,
        greaterThan(tester.getBottomLeft(today).dy));
    expect(find.text('Last feed'), findsNothing);
    expect(find.text('0 ml'), findsNothing);
    expect(find.bySemanticsLabel('Today\n2 feeds\n105 millilitres logged'),
        findsOneWidget);
    expect(
        find.bySemanticsLabel(
            '7-day average\n108 millilitres per day\nBased on 2 of the previous 7 days'),
        findsOneWidget);

    await tester.tap(today);
    await tester.pumpAndSettle();
    expect(find.text(clock(now)), findsWidgets);
    expect(find.text('45 ml'), findsOneWidget);
    expect(find.text('60 ml'), findsOneWidget);
    expect(find.text('0 ml'), findsNothing);
    expect(find.text('80 ml'), findsNothing);
    expect(find.text('100 ml'), findsNothing);
    await tester.tap(find.byIcon(CupertinoIcons.xmark));
    await tester.pumpAndSettle();
    expect(today, findsOneWidget);

    await tester.binding.setSurfaceSize(const Size(320, 640));
    tester.platformDispatcher.textScaleFactorTestValue = 1.8;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await tester.pumpAndSettle();

    expect(tester.getTopLeft(today).dy,
        greaterThan(tester.getBottomLeft(average).dy));
    expect(tester.getTopLeft(find.text('Based on 2 of the previous 7 days')).dy,
        greaterThan(tester.getBottomLeft(averageValue).dy));
    expect(tester.takeException(), isNull);

    final olderDay =
        find.bySemanticsLabel(RegExp(r'\n1 feed\n500 millilitres logged$'));
    await tester.scrollUntilVisible(olderDay, 100);
    await tester.pumpAndSettle();
    expect(tester.getBottomLeft(olderDay).dy, lessThan(640));
    expect(olderDay, findsOneWidget);
    expect(find.text('500 ml'), findsOneWidget);
    final close = find.byIcon(CupertinoIcons.xmark);
    expect(tester.widget<Icon>(close).semanticLabel, 'Close');
    await tester.tap(close);
    await tester.pumpAndSettle();
    expect(heading, findsOneWidget);
  });

  testWidgets(
      'shows the amount left to reach the feed goal separately from logged milk',
      (tester) async {
    final time = DateTime.now().subtract(const Duration(hours: 1));
    SharedPreferences.setMockInitialValues({
      'goal': 150,
      'hours': 2.0,
      'feeds': jsonEncode([Feed(time, 120).toJson()]),
    });

    await tester.pumpWidget(const Melk());
    await tester.pump();
    await tester.pump(const Duration(seconds: 12));
    expect(tester.binding.hasScheduledFrame, isFalse);

    expect(find.text('80%'), findsOneWidget);
    expect(find.text('of a usual feed'), findsNothing);
    expect(find.text('Last feed 1h 0m ago'), findsNothing);
    expect(find.text('Usual feed amount'), findsNothing);
    expect(find.text('150 ml'), findsNothing);
    expect(find.text('120 ml'), findsNWidgets(2));
    expect(find.text('30 ml'), findsOneWidget);
    expect(find.text('Remaining'), findsOneWidget);
    expect(find.text('Logged in the last 2 hours'), findsOneWidget);
  });

  for (final amount in [399, 400, 410]) {
    testWidgets('shows the stomach page at the goal threshold for $amount ml',
        (tester) async {
      final now = DateTime.now();
      SharedPreferences.setMockInitialValues({
        'goal': 400,
        'hours': 2.0,
        'feeds': jsonEncode([
          Feed(now.subtract(const Duration(minutes: 10)), amount).toJson(),
        ]),
      });
      await tester.pumpWidget(const Melk());
      await tester.pumpAndSettle();

      final open = find.text('Baby still hungry?');
      if (amount < 400) {
        expect(open, findsNothing);
        expect(find.text('99%'), findsOneWidget);
        return;
      }

      expect(open, findsOneWidget);
      await tester.tap(open);
      await tester.pumpAndSettle();
      expect(find.text('Baby still hungry?').hitTestable(), findsOneWidget);

      await tester.tap(find.byIcon(CupertinoIcons.xmark));
      await tester.pumpAndSettle();
      expect(open, findsOneWidget);
    });
  }

  testWidgets(
      'uses median feed volume and time to estimate the remaining amount',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    tester.platformDispatcher.textScaleFactorTestValue = 1.8;
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);

    final now = DateTime.now();
    SharedPreferences.setMockInitialValues({
      'goal': 80,
      'hours': 2.0,
      'feeds': jsonEncode([
        Feed(now.subtract(const Duration(hours: 1)), 80).toJson(),
        Feed(DateTime(now.year, now.month, now.day - 2), 100).toJson(),
        Feed(DateTime(now.year, now.month, now.day - 3), 100).toJson(),
        Feed(DateTime(now.year, now.month, now.day - 4), 100).toJson(),
        Feed(DateTime(now.year, now.month, now.day - 6), 180).toJson(),
      ]),
    });

    await tester.pumpWidget(const Melk());
    await tester.pumpAndSettle();
    final open = find.text('Baby still hungry?');
    await tester.ensureVisible(open);
    await tester.tap(open);
    await tester.pumpAndSettle();

    expect(find.text('Current estimate'), findsOneWidget);
    expect(find.text('76%'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('77 mL'), 100);
    expect(find.text('Estimated milk'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('24 mL'), 100);
    expect(find.text('To reach one typical feed'), findsOneWidget);
    expect(find.text('Logged milk'), findsNothing);
    await tester.scrollUntilVisible(find.text('1440 min'), 120);
    expect(find.text('Feeding patterns'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('sums only feeds in the configured time window', (tester) async {
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    final now = DateTime.now();
    SharedPreferences.setMockInitialValues({
      'goal': 100,
      'hours': 2.0,
      'feeds': jsonEncode([
        Feed(now.subtract(const Duration(minutes: 30)), 20).toJson(),
        Feed(now.subtract(const Duration(minutes: 90)), 30).toJson(),
        Feed(now.subtract(const Duration(hours: 3)), 40).toJson(),
        Feed(now.add(const Duration(hours: 1)), 60).toJson(),
      ]),
    });

    await tester.pumpWidget(const Melk());
    await tester.pumpAndSettle();

    expect(find.text('50%'), findsOneWidget);
    expect(find.text('50 ml'), findsNWidgets(2));
    expect(find.text('Logged in the last 2 hours'), findsOneWidget);
  });

  testWidgets('changes the feed goal time window with the settings wheel',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const Melk());
    await tester.pumpAndSettle();
    expect(find.byIcon(CupertinoIcons.slider_horizontal_3), findsNothing);
    final setupPrompt =
        find.text('Set a feed goal and time window to track your progress.');
    expect(setupPrompt, findsOneWidget);
    expect(find.text('0%'), findsNothing);
    final goalHeading = find.text('Feed goal');
    await tester.ensureVisible(goalHeading);
    await tester.tap(goalHeading);
    await tester.pumpAndSettle();
    final fields = find.byType(CupertinoTextField);
    for (final field in [fields.first, fields.last]) {
      expect(
          tester.widget<CupertinoTextField>(field).controller!.text, isEmpty);
    }
    await tester.enterText(fields.first, '90');
    await tester.enterText(fields.last, '2.5');
    await tester.tap(find.byIcon(CupertinoIcons.chevron_up_chevron_down).at(1));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(CupertinoPicker), const Offset(0, -43));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect((await SharedPreferences.getInstance()).getDouble('hours'), 3);
    expect(setupPrompt, findsNothing);
    expect(find.text('0%'), findsOneWidget);
  });
  testWidgets('reveals Delete on swipe and confirms before removing a feed',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(667, 320);
    tester.view.padding =
        const FakeViewPadding(left: 24, right: 24, bottom: 21);
    addTearDown(tester.view.reset);
    final time = DateTime.now().subtract(const Duration(hours: 23));
    SharedPreferences.setMockInitialValues({
      'feeds': '[{"time":"${time.toIso8601String()}","amount":90}]',
    });
    await tester.pumpWidget(const Melk());
    await tester.pumpAndSettle();
    final row = _feedButton(90);
    await tester.ensureVisible(row);
    await tester.drag(row, const Offset(-100, 0));
    await tester.pumpAndSettle();
    expect(find.text('Delete feeding?'), findsNothing);
    expect(row, findsOneWidget);
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Cancel'));
    await tester.pumpAndSettle();
    expect(row, findsOneWidget);

    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(24, 24));
    await tester.pumpAndSettle();
    expect(find.text('Delete feeding?'), findsNothing);
    expect(row, findsOneWidget);

    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    final handle = find.byKey(const ValueKey('sheet-drag-handle'));
    final restingPosition = tester.getCenter(handle);
    for (final start in [restingPosition, const Offset(50, 130)]) {
      final pull = await tester.startGesture(start);
      await pull.moveBy(const Offset(0, -20));
      await pull.moveBy(const Offset(0, -80));
      await tester.pump();
      expect(tester.getCenter(handle).dy, lessThan(restingPosition.dy));
      await pull.up();
      var crossedRestingPosition = false;
      var bouncedAgain = false;
      for (var frame = 0; frame < 24; frame++) {
        await tester.pump(const Duration(milliseconds: 16));
        final displacement = tester.getCenter(handle).dy - restingPosition.dy;
        if (displacement > 1) crossedRestingPosition = true;
        if (crossedRestingPosition && displacement < -1) bouncedAgain = true;
      }
      expect(bouncedAgain, isTrue);
      await tester.pumpAndSettle();
      expect(tester.getCenter(handle), restingPosition);
      expect(find.text('Delete feeding?'), findsOneWidget);
    }

    await tester.drag(handle, const Offset(0, 100));
    await tester.pumpAndSettle();
    expect(find.text('Delete feeding?'), findsNothing);
    expect(row, findsOneWidget);

    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(CupertinoButton, 'Delete').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('Delete feeding?'), findsOneWidget);
    expect(row, findsOneWidget);
    await tester.pump(CupertinoRouteTransitionMixin.kTransitionDuration);
    await tester.pump();
    expect(find.text('Delete feeding?'), findsNothing);
    expect(row, findsNothing);
    expect((await SharedPreferences.getInstance()).getString('feeds'), '[]');
  });
  testWidgets('swipes down to close editors without saving', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const Melk());
    await tester.pumpAndSettle();

    for (final (entry, content) in [
      (find.bySemanticsLabel('Log a feed'), find.text('Log a feed')),
      (find.text('Feed goal'), find.text('Edit feed goal')),
    ]) {
      await tester.tap(entry);
      await tester.pumpAndSettle();
      await tester.drag(content, const Offset(0, 160));
      await tester.pumpAndSettle();
      expect(find.text('Save'), findsNothing);
      expect(find.text('Feeding history'), findsOneWidget);
    }
  });

  testWidgets('only rightward swipes close full-screen pages horizontally',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const Melk());
    await tester.pumpAndSettle();

    for (final (entry, content) in [
      (find.bySemanticsLabel('Log a feed'), find.text('Log a feed')),
      (find.text('Feed goal'), find.text('Edit feed goal')),
      (find.text('Daily stats'), find.text('No feeds logged yet')),
    ]) {
      await tester.ensureVisible(entry);
      await tester.tap(entry);
      await tester.pumpAndSettle();
      await tester.drag(content, const Offset(-160, 0));
      await tester.pumpAndSettle();
      expect(content, findsOneWidget);
      await tester.drag(content, const Offset(160, 0));
      await tester.pumpAndSettle();
      expect(content, findsNothing);
      expect(entry, findsOneWidget);
    }
  });

  testWidgets('all secondary full-screen pages enter from below',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const Melk());
    await tester.pumpAndSettle();

    final close = find.byIcon(CupertinoIcons.xmark);
    for (final entry in [
      find.bySemanticsLabel('Log a feed'),
      find.text('Feed goal'),
      find.text('Daily stats'),
    ]) {
      await tester.ensureVisible(entry);
      await tester.tap(entry);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 32));
      final start = tester.getCenter(close);
      await tester.pump(const Duration(milliseconds: 120));
      final during = tester.getCenter(close);
      await tester.pumpAndSettle();
      final end = tester.getCenter(close);
      expect(start.dx, end.dx);
      expect(during.dx, end.dx);
      expect(start.dy, greaterThan(during.dy));
      expect(during.dy, greaterThan(end.dy));
      await tester.tap(close);
      await tester.pumpAndSettle();
    }
  });

  testWidgets('full-screen pages follow swipe drags and return when canceled',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const Melk());
    await tester.pumpAndSettle();

    final entry = find.bySemanticsLabel('Log a feed');
    final close = find.byIcon(CupertinoIcons.xmark);
    final body = find.text('Log a feed');
    for (final direction in [const Offset(0, 1), const Offset(1, 0)]) {
      await tester.tap(entry);
      await tester.pumpAndSettle();
      final origin = tester.getCenter(close);

      final canceled = await tester.startGesture(tester.getCenter(body));
      await canceled.moveBy(direction * 30);
      await canceled.moveBy(direction * 40);
      await tester.pump();
      final dragged = tester.getCenter(close) - origin;
      expect(dragged.dx, direction.dx == 0 ? 0 : greaterThan(0));
      expect(dragged.dy, direction.dy == 0 ? 0 : greaterThan(0));
      await canceled.cancel();
      await tester.pumpAndSettle();
      expect(tester.getCenter(close), origin);

      final dismissed = await tester.startGesture(tester.getCenter(body));
      await dismissed.moveBy(direction * 30);
      await dismissed.moveBy(direction * 130);
      await tester.pump();
      final beforeRelease = tester.getCenter(close);
      await dismissed.up();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      final afterRelease = tester.getCenter(close) - beforeRelease;
      expect(afterRelease.dx, direction.dx == 0 ? 0 : greaterThan(0));
      expect(afterRelease.dy, direction.dy == 0 ? 0 : greaterThan(0));
      await tester.pumpAndSettle();
      expect(close, findsNothing);
    }
  });
}

Finder _feedButton(int amount) => find.descendant(
      of: find.byWidgetPredicate(
        (widget) =>
            widget.key is ObjectKey && (widget.key as ObjectKey).value is Feed,
      ),
      matching: find.widgetWithText(CupertinoButton, '$amount ml'),
    );
