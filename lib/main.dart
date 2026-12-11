import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb;
import 'package:flutter/physics.dart';
import 'package:flutter/semantics.dart'
    show CustomSemanticsAction, SemanticsRole;
import 'package:flutter_svg/flutter_svg.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _pageScrollPhysics = BouncingScrollPhysics(
  parent: AlwaysScrollableScrollPhysics(),
);

void main() => runApp(const Melk());

class Melk extends StatelessWidget {
  const Melk({super.key});
  @override
  Widget build(BuildContext context) {
    return CupertinoApp(
      title: 'Melk',
      debugShowCheckedModeBanner: false,
      theme: const CupertinoThemeData(
        textTheme: CupertinoTextThemeData(
          textStyle: TextStyle(
            fontFamily: 'Lato',
            fontSize: 16,
            color: CupertinoColors.label,
          ),
          pickerTextStyle: TextStyle(
            fontFamily: 'Lato',
            fontSize: 20,
            color: CupertinoColors.label,
          ),
          dateTimePickerTextStyle: TextStyle(
            fontFamily: 'Lato',
            fontSize: 20,
            color: CupertinoColors.label,
          ),
        ),
        primaryColor: CupertinoDynamicColor.withBrightness(
          color: Color(0xff634972),
          darkColor: Color(0xffddc4ef),
        ),
        scaffoldBackgroundColor: CupertinoDynamicColor.withBrightness(
          color: Color(0xfffff7ef),
          darkColor: Color(0xff211c27),
        ),
      ),
      home: const Dashboard(),
    );
  }
}

class Feed {
  Feed(this.time, this.amount, {DateTime? bottleTime})
      : bottleTime = bottleTime ?? time;
  final DateTime time;
  final DateTime bottleTime;
  final int amount;
  bool get reusedBottle => bottleTime.isBefore(time);

  Map<String, dynamic> toJson() => {
        'time': time.toIso8601String(),
        'amount': amount,
        if (bottleTime != time) 'bottleTime': bottleTime.toIso8601String(),
      };
  factory Feed.fromJson(Map<String, dynamic> json) {
    final bottleTime = json['bottleTime'];
    return Feed(
      DateTime.parse(json['time'] as String),
      json['amount'] as int,
      bottleTime: bottleTime is String ? DateTime.tryParse(bottleTime) : null,
    );
  }
}

class Dashboard extends StatefulWidget {
  const Dashboard({super.key});
  @override
  State<Dashboard> createState() => _DashboardState();
}

class _DashboardState extends State<Dashboard> {
  List<Feed> feeds = [];
  int goal = 90;
  double hours = 2.5;
  bool loaded = false;
  late Timer timer;
  @override
  void initState() {
    super.initState();
    _load();
    timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    timer.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    try {
      final raw = jsonDecode(prefs.getString('feeds') ?? '[]') as List;
      feeds = raw
          .map((e) => Feed.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (_) {
      feeds = [];
    }
    goal = prefs.getInt('goal') ?? 90;
    hours = (prefs.get('hours') as num?)?.toDouble() ?? 2.5;
    if (mounted) setState(() => loaded = true);
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'feeds',
      jsonEncode(feeds.map((f) => f.toJson()).toList()),
    );
    await prefs.setInt('goal', goal);
    await prefs.setDouble('hours', hours);
  }

  String clock(DateTime t) =>
      '${t.hour % 12 == 0 ? 12 : t.hour % 12}:${t.minute.toString().padLeft(2, '0')} ${t.hour < 12 ? 'AM' : 'PM'}';
  String date(DateTime t) {
    final now = DateTime.now();
    final day = DateTime(t.year, t.month, t.day);
    final today = DateTime(now.year, now.month, now.day);
    if (day == today) return 'Today';
    if (day == today.subtract(const Duration(days: 1))) return 'Yesterday';
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${months[t.month - 1]} ${t.day}, ${t.year}';
  }

  Future<void> addFeed() => _editFeed();

  Future<void> _editFeed([Feed? original]) async {
    final otherFeeds = feeds.where((feed) => feed != original).toList();
    final dependentFeeds =
        original != null && original.bottleTime == original.time
            ? otherFeeds
                .where((feed) => feed.bottleTime == original.bottleTime)
                .toList()
            : <Feed>[];
    DateTime? latestTime;
    for (final feed in dependentFeeds) {
      if (latestTime == null || feed.time.isBefore(latestTime)) {
        latestTime = feed.time;
      }
    }
    final result = await Navigator.of(context).push<Feed>(
      _FullPage.route(
        context,
        builder: (_) => _FeedEditor(
          goal: goal,
          previousFeeds: otherFeeds
              .where((feed) => !dependentFeeds.contains(feed))
              .toList(),
          initial: original,
          latestTime: latestTime,
        ),
      ),
    );
    if (result == null || !mounted) return;
    setState(() {
      if (original != null) feeds.remove(original);
      if (original != null && original.bottleTime != result.bottleTime) {
        feeds = feeds.map((feed) {
          if (!dependentFeeds.contains(feed)) return feed;
          return Feed(feed.time, feed.amount, bottleTime: result.bottleTime);
        }).toList();
      }
      feeds.add(result);
      feeds.sort((a, b) => b.time.compareTo(a.time));
    });
    await _save();
  }

  Future<void> settings() async {
    final result = await Navigator.of(context).push<_Preferences>(
      _FullPage.route(
        context,
        builder: (_) => _SettingsEditor(initial: _Preferences(goal, hours)),
      ),
    );
    if (result == null || !mounted) return;
    setState(() {
      goal = result.goal;
      hours = result.hours;
    });
    await _save();
  }

  Future<void> _showBottleInfo(Feed feed) async {
    final route = _PickerSheetRoute<void>(
      context: context,
      builder: (context) => _PickerSheet(
        actionLabel: 'OK',
        showCancel: false,
        onConfirm: () => Navigator.pop(context),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Column(
            children: [
              Semantics(
                namesRoute: true,
                header: true,
                child: Text(feed.reusedBottle ? 'Bottle age' : 'First use',
                    style: _section),
              ),
              const SizedBox(height: 12),
              Text(
                feed.reusedBottle
                    ? 'The timer shows elapsed time since the bottle’s first recorded use.'
                    : 'This is the first recorded feeding with this bottle. If you reuse it, the timer counts from this feeding.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                'First recorded use: ${date(feed.bottleTime)} at ${clock(feed.bottleTime)}',
                textAlign: TextAlign.center,
                style: TextStyle(color: _Palette(context).muted),
              ),
              if (feed.reusedBottle) ...[
                const SizedBox(height: 8),
                const Text(
                  'The timer does not indicate when milk expires or whether it is safe to use.',
                  textAlign: TextAlign.center,
                ),
              ],
            ],
          ),
        ),
      ),
    );
    await Navigator.of(context, rootNavigator: true).push(route);
  }

  Future<bool> confirmDeleteFeed(Feed feed) async {
    final navigator = Navigator.of(context, rootNavigator: true);
    final route = _PickerSheetRoute<bool>(
      context: context,
      builder: (context) => Semantics(
        role: SemanticsRole.alertDialog,
        child: _PickerSheet(
          actionLabel: 'Delete',
          destructive: true,
          onConfirm: () => Navigator.pop(context, true),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Column(
              children: [
                Semantics(
                  namesRoute: true,
                  header: true,
                  child: const Text('Delete feeding?', style: _section),
                ),
                const SizedBox(height: 12),
                Text(
                  '${feed.amount} ml · ${date(feed.time)} · ${clock(feed.time)}',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: _Palette(context).muted),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    final confirmed = await navigator.push(route);
    await route.completed;
    return confirmed == true && mounted;
  }

  Future<void> deleteFeed(Feed feed) async {
    if (!mounted) return;
    setState(() => feeds.remove(feed));
    await _save();
  }

  void _showDailyStats() {
    final now = DateTime.now();
    final stats = <DateTime, ({int total, int count})>{};
    for (final feed in feeds) {
      if (feed.time.isAfter(now)) continue;
      final localTime = feed.time.toLocal();
      final day = DateTime(localTime.year, localTime.month, localTime.day);
      final previous = stats[day] ?? (total: 0, count: 0);
      stats[day] =
          (total: previous.total + feed.amount, count: previous.count + 1);
    }
    final days = stats.keys.toList()..sort((a, b) => b.compareTo(a));
    Navigator.of(context).push<void>(
      _FullPage.route(
        context,
        builder: (_) => _DailyFeedingStats(days: days, stats: stats),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final startOfToday = DateTime(now.year, now.month, now.day);
    final startOfYesterday = DateTime(now.year, now.month, now.day - 1);
    final startOfAverageWindow = DateTime(now.year, now.month, now.day - 7);
    var todayTotal = 0;
    var todayCount = 0;
    DateTime? lastFeed;
    var yesterdayTotal = 0;
    var yesterdayCount = 0;
    var previousDaysTotal = 0;
    final loggedDays = <DateTime>{};
    for (final feed in feeds) {
      if (feed.time.isAfter(now)) continue;
      if (lastFeed == null || feed.time.isAfter(lastFeed)) {
        lastFeed = feed.time;
      }
      if (feed.time.isBefore(startOfAverageWindow)) continue;
      if (feed.time.isBefore(startOfToday)) {
        if (!feed.time.isBefore(startOfYesterday)) {
          yesterdayTotal += feed.amount;
          yesterdayCount++;
        }
        final time = feed.time.toLocal();
        loggedDays.add(DateTime(time.year, time.month, time.day));
        previousDaysTotal += feed.amount;
        continue;
      }
      todayTotal += feed.amount;
      todayCount++;
    }
    final lastFeedToday =
        lastFeed != null && !lastFeed.isBefore(startOfToday) ? lastFeed : null;
    final dailyAverage = loggedDays.isEmpty
        ? null
        : (previousDaysTotal / loggedDays.length).round();
    final window = Duration(seconds: (hours * 3600).round());
    final cutoff = now.subtract(window);
    final recent = feeds
        .where((feed) => feed.time.isAfter(cutoff) && !feed.time.isAfter(now))
        .toList();
    final total = recent.fold(0, (sum, feed) => sum + feed.amount);
    recent.sort((a, b) => a.time.compareTo(b.time));
    final goalPerMicrosecond = goal / window.inMicroseconds;
    double drain(double amount, DateTime from, DateTime to) => math.max(
          0.0,
          amount - to.difference(from).inMicroseconds * goalPerMicrosecond,
        );

    var balance = 0.0;
    var previousTime = cutoff;
    for (final feed in recent) {
      balance = drain(balance, previousTime, feed.time) + feed.amount;
      previousTime = feed.time;
    }
    final adjustedIntake = drain(balance, previousTime, now);
    final estimated = adjustedIntake.round();
    final remaining = goal - estimated;
    final progress = adjustedIntake / goal;
    final percent = (progress * 100).round();
    final hoursLabel =
        hours == hours.roundToDouble() ? '${hours.round()}' : '$hours';
    final durationLabel = '$hoursLabel ${hours == 1 ? 'hour' : 'hours'}';
    final palette = _Palette(context);
    final inset = _pageInset(context);
    final safePadding = MediaQuery.paddingOf(context);
    return CupertinoPageScaffold(
      child: !loaded
          ? const SafeArea(child: _LoadingScreen())
          : Container(
              constraints: const BoxConstraints.expand(),
              padding: EdgeInsets.only(bottom: _bottomGestureInset(context)),
              child: SingleChildScrollView(
                physics: _pageScrollPhysics,
                padding: safePadding.copyWith(bottom: 0) +
                    EdgeInsets.fromLTRB(inset, 32, inset, 32),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1000),
                    child: LayoutBuilder(builder: (context, constraints) {
                      const estimateRowPadding =
                          EdgeInsets.symmetric(horizontal: 20, vertical: 14);
                      final estimateCaption =
                          TextStyle(fontSize: 14, color: palette.muted);
                      final intake = _Panel(
                        color: palette.mint,
                        padding: EdgeInsets.zero,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Padding(
                              padding: const EdgeInsets.all(20),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Semantics(
                                          header: true,
                                          child: const Text(
                                              'Estimated milk remaining',
                                              style: _section),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Icon(CupertinoIcons.chevron_right,
                                          size: 16, color: palette.muted),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  LayoutBuilder(
                                    builder: (context, constraints) {
                                      const gap = 16.0;
                                      final detailsWidth =
                                          MediaQuery.textScalerOf(context)
                                              .scale(120);
                                      final stacked = constraints.maxWidth <
                                          _IntakeLevel.size +
                                              gap +
                                              detailsWidth;
                                      return Flex(
                                        direction: stacked
                                            ? Axis.vertical
                                            : Axis.horizontal,
                                        spacing: gap,
                                        children: [
                                          _IntakeLevel(
                                            progress: progress.clamp(0.0, 1.0),
                                            palette: palette,
                                          ),
                                          Flexible(
                                            flex: stacked ? 0 : 1,
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.stretch,
                                              children: [
                                                Text(
                                                  '$estimated ml',
                                                  style: _section.copyWith(
                                                    fontSize: 40,
                                                    letterSpacing: -1,
                                                    color: palette.accent,
                                                  ),
                                                ),
                                                Text(
                                                  '$percent% of a usual feed',
                                                  style: _strong.copyWith(
                                                    fontSize: 16,
                                                  ),
                                                ),
                                                if (lastFeed != null) ...[
                                                  const SizedBox(height: 8),
                                                  Text(
                                                    'Last feed ${_elapsedLabel(now.difference(lastFeed))} ago',
                                                    style: estimateCaption
                                                        .copyWith(fontSize: 13),
                                                  ),
                                                ],
                                              ],
                                            ),
                                          ),
                                        ],
                                      );
                                    },
                                  ),
                                ],
                              ),
                            ),
                            ColoredBox(
                              color: palette.surface,
                              child: Padding(
                                padding: estimateRowPadding,
                                child: MergeSemantics(
                                  child: OverflowBar(
                                    alignment: MainAxisAlignment.spaceBetween,
                                    overflowAlignment: OverflowBarAlignment.end,
                                    spacing: 12,
                                    overflowSpacing: 4,
                                    children: [
                                      const Text('Usual feed amount',
                                          style: _strong),
                                      Text(
                                        '$goal ml',
                                        style: _section.copyWith(
                                          fontSize: 20,
                                          color: palette.accent,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            if (remaining > 0)
                              ColoredBox(
                                color: palette.gold,
                                child: Padding(
                                  padding: estimateRowPadding,
                                  child: Text(
                                    '$remaining ml to reach the usual feed amount',
                                    style: _strong,
                                  ),
                                ),
                              ),
                            Container(
                              padding: estimateRowPadding,
                              decoration: BoxDecoration(
                                color: palette.blue,
                                borderRadius: const BorderRadius.vertical(
                                  bottom: Radius.circular(24),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '$total ml logged in the last $durationLabel',
                                    style: _strong,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'The estimate decreases over time based on your usual feed settings. Babies’ needs vary.',
                                    style: estimateCaption,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                      final historyCutoff =
                          now.subtract(const Duration(hours: 24));
                      final recentFeeds = feeds.where((feed) =>
                          feed.time.isAfter(historyCutoff) &&
                          !feed.time.isAfter(now));
                      final latestFreshIndex =
                          feeds.indexWhere((feed) => !feed.reusedBottle);
                      final latestFresh =
                          latestFreshIndex < 0 ? null : feeds[latestFreshIndex];
                      final history = Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text('Feeding history', style: _section),
                          const SizedBox(height: 16),
                          _LogFeedAction(onPressed: addFeed),
                          const SizedBox(height: 12),
                          if (recentFeeds.isEmpty)
                            _Panel(
                                color: palette.blue,
                                child: const Text(
                                    'No feeds logged in the last 24 hours',
                                    textAlign: TextAlign.center)),
                          for (final feed in recentFeeds) ...[
                            _feedRow(
                              feed,
                              now,
                              palette,
                              showBottleAge: feed.reusedBottle &&
                                  latestFresh != null &&
                                  feed.bottleTime
                                      .isAtSameMomentAs(latestFresh.time),
                            ),
                            const SizedBox(height: 12),
                          ],
                        ],
                      );
                      final intakeCards = Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Semantics(
                            hint: 'Opens feed settings',
                            child: CupertinoButton(
                              padding: EdgeInsets.zero,
                              onPressed: settings,
                              child: DefaultTextStyle(
                                style: DefaultTextStyle.of(context).style,
                                child: intake,
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          _FeedingSummary(
                            onPressed: _showDailyStats,
                            palette: palette,
                            total: todayTotal,
                            count: todayCount,
                            lastFeed: lastFeedToday == null
                                ? null
                                : clock(lastFeedToday.toLocal()),
                            yesterdayTotal: yesterdayTotal,
                            yesterdayCount: yesterdayCount,
                            dailyAverage: dailyAverage,
                            daysWithFeeds: loggedDays.length,
                          ),
                        ],
                      );
                      return constraints.maxWidth >= 720
                          ? Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                  Expanded(flex: 4, child: intakeCards),
                                  const SizedBox(width: 32),
                                  Expanded(flex: 6, child: history),
                                ])
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                  intakeCards,
                                  const SizedBox(height: 32),
                                  history,
                                ]);
                    }),
                  ),
                ),
              ),
            ),
    );
  }

  Widget _feedRow(Feed feed, DateTime now, _Palette palette,
      {required bool showBottleAge}) {
    final reusedBottle = feed.reusedBottle;
    final elapsed = now.difference(feed.bottleTime);
    final elapsedLabel = _elapsedLabel(elapsed);
    final feedingElapsed = _elapsedLabel(now.difference(feed.time));
    Future<void> requestDelete() async {
      if (await confirmDeleteFeed(feed)) await deleteFeed(feed);
    }

    final details = Row(
      children: [
        Flexible(
          child: _Panel(
            color: palette.feedAmount(feed.amount / goal),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            child: Text(
              '${feed.amount} ml',
              style: TextStyle(
                color: CupertinoColors.label.resolveFrom(context),
                fontSize: 22,
                fontWeight: FontWeight.w800,
                letterSpacing: -.6,
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(clock(feed.time),
                  style: _strong.copyWith(
                      fontSize: 16,
                      color: CupertinoColors.label.resolveFrom(context))),
              const SizedBox(height: 4),
              Wrap(
                spacing: 8,
                runSpacing: 3,
                children: [
                  Text(date(feed.time),
                      style: TextStyle(color: palette.muted, fontSize: 13)),
                  Text('$feedingElapsed ago',
                      semanticsLabel: feedingElapsed == '<1 min'
                          ? 'Fed less than one minute ago'
                          : 'Fed $feedingElapsed ago',
                      style: TextStyle(color: palette.muted, fontSize: 13)),
                ],
              ),
            ],
          ),
        ),
      ],
    );
    final bottleAge = CupertinoButton(
      padding: EdgeInsets.zero,
      onPressed: () => _showBottleInfo(feed),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: reusedBottle ? palette.gold : palette.mint,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(CupertinoIcons.timer, size: 16, color: palette.accent),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  elapsedLabel,
                  semanticsLabel:
                      'Elapsed since first recorded use: $elapsedLabel',
                  style: TextStyle(
                    color: palette.muted,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    final firstUse = CupertinoButton(
      padding: EdgeInsets.zero,
      onPressed: () => _showBottleInfo(feed),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: palette.blue,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(CupertinoIcons.sparkles, size: 14, color: palette.accent),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  'First use',
                  semanticsLabel: 'First recorded use of this bottle',
                  style: TextStyle(
                    color: palette.muted,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    final bottleIndicator =
        reusedBottle ? (showBottleAge ? bottleAge : null) : firstUse;

    final panel = _Panel(
      color: palette.surface,
      padding: const EdgeInsets.all(14),
      child: SizedBox(
        width: double.infinity,
        child: LayoutBuilder(
          builder: (context, constraints) {
            if (bottleIndicator == null) return details;
            return Row(
              children: [
                Expanded(child: details),
                const SizedBox(width: 8),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: constraints.maxWidth * .36,
                  ),
                  child: bottleIndicator,
                ),
              ],
            );
          },
        ),
      ),
    );

    return _SwipeToDelete(
      key: ObjectKey(feed),
      onDelete: requestDelete,
      child: Semantics(
        label: reusedBottle ? 'Reused bottle' : null,
        hint: 'Edit feeding',
        child: CupertinoButton(
          padding: EdgeInsets.zero,
          borderRadius: BorderRadius.circular(24),
          onPressed: () => _editFeed(feed),
          child: panel,
        ),
      ),
    );
  }
}

String _elapsedLabel(Duration elapsed) {
  if (elapsed.inMinutes < 1) return '<1 min';
  if (elapsed.inHours < 1) return '${elapsed.inMinutes} min';
  if (elapsed.inDays < 1) {
    return '${elapsed.inHours}h ${elapsed.inMinutes % 60}m';
  }
  return '${elapsed.inDays}d ${elapsed.inHours % 24}h';
}

class _PickerSheetRoute<T> extends RawDialogRoute<T> {
  final _sheetKey = GlobalKey<_SwipeToDismissState>();

  _PickerSheetRoute({
    required BuildContext context,
    required WidgetBuilder builder,
  }) : super(
          barrierDismissible: true,
          barrierColor: CupertinoDynamicColor.resolve(
              kCupertinoModalBarrierColor, context),
          barrierLabel:
              CupertinoLocalizations.of(context).modalBarrierDismissLabel,
          transitionDuration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : CupertinoRouteTransitionMixin.kTransitionDuration,
          pageBuilder: (context, animation, secondaryAnimation) =>
              builder(context),
          transitionBuilder: (context, animation, secondaryAnimation, child) {
            return SafeArea(
              bottom: false,
              child: Align(
                alignment: Alignment.bottomCenter,
                child: CupertinoFullscreenDialogTransition(
                  primaryRouteAnimation: animation,
                  secondaryRouteAnimation: secondaryAnimation,
                  linearTransition: false,
                  child: child,
                ),
              ),
            );
          },
        );

  @override
  Widget buildModalBarrier() => GestureDetector(
        excludeFromSemantics: true,
        onVerticalDragStart: (_) {
          if (isCurrent) _sheetKey.currentState?._startDrag();
        },
        onVerticalDragUpdate: (details) {
          if (isCurrent) _sheetKey.currentState?._updateDrag(details.delta.dy);
        },
        onVerticalDragCancel: () => _sheetKey.currentState?._reset(),
        onVerticalDragEnd: (details) {
          if (isCurrent) {
            _sheetKey.currentState?._finishDrag(details.primaryVelocity ?? 0);
          }
        },
        child: super.buildModalBarrier(),
      );
}

bool _isDismissSwipe(double offset, double? velocity) =>
    offset >= 72 || (offset >= 16 && (velocity ?? 0) > 500);

const _deleteRed = Color(0xffb72d43);

class _SwipeToDelete extends StatefulWidget {
  const _SwipeToDelete(
      {super.key, required this.onDelete, required this.child});

  final VoidCallback onDelete;
  final Widget child;

  @override
  State<_SwipeToDelete> createState() => _SwipeToDeleteState();
}

class _SwipeToDeleteState extends State<_SwipeToDelete>
    with SingleTickerProviderStateMixin {
  static const double _revealWidth = 96;
  static const double _stretchLimit = 8;
  static final _spring = SpringDescription.withDampingRatio(
    mass: 1,
    stiffness: 390,
    ratio: .75,
  );
  late final _reveal = AnimationController.unbounded(vsync: this);

  double _dragDistance = 0;
  bool _dragging = false;
  bool _open = false;

  @override
  void dispose() {
    _reveal.dispose();
    super.dispose();
  }

  void _settle(bool open, [double velocity = 0]) {
    setState(() {
      _open = open;
      _dragging = false;
    });
    final target = open ? _revealWidth : 0.0;
    if (MediaQuery.disableAnimationsOf(context) || _reveal.value == target) {
      _reveal.value = target;
      return;
    }
    if (!open) {
      _reveal.animateTo(
        0,
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOutCubic,
      );
      return;
    }
    _reveal.animateWith(ScrollSpringSimulation(
      _spring,
      _reveal.value,
      target,
      velocity.clamp(-550.0, 550.0),
      tolerance: const Tolerance(distance: .2, velocity: 5),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final background = _Palette(context).surface;
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: Stack(children: [
        Positioned.fill(child: ColoredBox(color: background)),
        Positioned.fill(
          child: ClipRect(
            clipper:
                _DeleteRevealClipper(_reveal, _revealWidth + _stretchLimit),
            child: Stack(children: [
              const Positioned.fill(child: ColoredBox(color: _deleteRed)),
              Positioned(
                right: 0,
                top: 0,
                bottom: 0,
                width: _revealWidth,
                child: ExcludeSemantics(
                  excluding: !_open || _dragging,
                  child: CupertinoButton(
                    color: _deleteRed,
                    borderRadius: BorderRadius.zero,
                    padding: EdgeInsets.zero,
                    onPressed: _open && !_dragging ? widget.onDelete : null,
                    disabledColor: _deleteRed,
                    child: const Text(
                      'Delete',
                      style: TextStyle(
                          color: CupertinoColors.white,
                          fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ),
            ]),
          ),
        ),
        GestureDetector(
          behavior: HitTestBehavior.deferToChild,
          onHorizontalDragStart: (_) {
            _reveal.stop();
            _dragDistance =
                _reveal.value.clamp(0.0, _revealWidth + _stretchLimit);
            setState(() => _dragging = true);
          },
          onHorizontalDragUpdate: (details) {
            _dragDistance = math.max(0, _dragDistance - details.delta.dx);
            final excess = math.max(0, _dragDistance - _revealWidth);
            _reveal.value = math.min(_dragDistance, _revealWidth) +
                _stretchLimit * excess / (excess + 42);
          },
          onHorizontalDragCancel: () => _settle(_open),
          onHorizontalDragEnd: (details) {
            final velocity = -(details.primaryVelocity ?? 0);
            final projected = _reveal.value + velocity * .10;
            _settle(projected >= _revealWidth / 2, velocity);
          },
          child: AnimatedBuilder(
            animation: _reveal,
            builder: (context, child) => Transform.translate(
              offset: Offset(
                  -_reveal.value.clamp(0.0, _revealWidth + _stretchLimit), 0),
              child: child,
            ),
            child: Semantics(
              customSemanticsActions: {
                const CustomSemanticsAction(label: 'Delete feeding'):
                    widget.onDelete,
              },
              child: widget.child,
            ),
          ),
        ),
      ]),
    );
  }
}

class _DeleteRevealClipper extends CustomClipper<Rect> {
  _DeleteRevealClipper(this.reveal, this.maxWidth) : super(reclip: reveal);

  final Animation<double> reveal;
  final double maxWidth;

  @override
  Rect getClip(Size size) {
    final width =
        reveal.value.clamp(0.0, math.min(size.width, maxWidth)).toDouble();
    return Rect.fromLTWH(size.width - width, 0, width, size.height);
  }

  @override
  bool shouldReclip(_DeleteRevealClipper oldClipper) =>
      reveal != oldClipper.reveal || maxWidth != oldClipper.maxWidth;
}

double _bottomGestureInset(BuildContext context) {
  // iOS browsers can report no safe area even near the home indicator.
  final webGestureInset =
      kIsWeb && defaultTargetPlatform == TargetPlatform.iOS ? 34.0 : 0.0;
  return math.max(
    math.max(MediaQuery.paddingOf(context).bottom, webGestureInset),
    MediaQuery.systemGestureInsetsOf(context).bottom,
  );
}

double _pageInset(BuildContext context) {
  final width = MediaQuery.sizeOf(context).width;
  if (width < 360) return 16;
  if (width < 720) return 24;
  return 36;
}

const _section =
    TextStyle(fontSize: 20, fontWeight: FontWeight.w800, letterSpacing: -.4);
const _strong = TextStyle(fontWeight: FontWeight.w700);

class _LoadingScreen extends StatefulWidget {
  const _LoadingScreen();

  @override
  State<_LoadingScreen> createState() => _LoadingScreenState();
}

class _LoadingScreenState extends State<_LoadingScreen>
    with SingleTickerProviderStateMixin {
  late final _float = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 950),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _float.stop();
      _float.value = 0;
    } else if (!_float.isAnimating) {
      _float.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _float.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Semantics(
        liveRegion: true,
        label: 'Melk, loading',
        excludeSemantics: true,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedBuilder(
              animation: _float,
              builder: (context, child) => Transform.translate(
                offset:
                    Offset(0, -5 * Curves.easeInOut.transform(_float.value)),
                child: child,
              ),
              child: SvgPicture.asset('web/art/pip.svg', width: 80, height: 80),
            ),
            const SizedBox(height: 16),
            const Text('Melk', style: _section),
          ],
        ),
      ),
    );
  }
}

class _Palette {
  _Palette(BuildContext context)
      : dark = MediaQuery.platformBrightnessOf(context) == Brightness.dark;

  final bool dark;
  Color get surface => dark ? const Color(0xff302837) : const Color(0xfffffcf8);
  Color get mint => dark ? const Color(0xff293f38) : const Color(0xffdcf3e6);
  Color get blue => dark ? const Color(0xff303652) : const Color(0xffe9edff);
  Color get gold => dark ? const Color(0xff4c4028) : const Color(0xfff5e9bd);
  Color get peach => dark ? const Color(0xff563b39) : const Color(0xffffe5da);
  Color get muted => dark ? const Color(0xffdbcfde) : const Color(0xff5f5265);
  Color get accent => dark ? const Color(0xffddc4ef) : const Color(0xff634972);
  Color get onAccent =>
      dark ? const Color(0xff211c27) : const Color(0xffffffff);

  Color feedAmount(double fractionOfGoal) {
    final red = dark ? const Color(0xff713441) : const Color(0xffffc3ca);
    if (fractionOfGoal <= 1) {
      return Color.lerp(surface, mint, fractionOfGoal.clamp(.2, 1.0))!;
    }
    return Color.lerp(mint, red, (fractionOfGoal - 1).clamp(0.0, 1.0))!;
  }
}

class _IntakeLevel extends StatefulWidget {
  const _IntakeLevel({
    required this.progress,
    required this.palette,
  });

  static const size = 132.0;

  final double progress;
  final _Palette palette;

  @override
  State<_IntakeLevel> createState() => _IntakeLevelState();
}

class _IntakeLevelState extends State<_IntakeLevel>
    with TickerProviderStateMixin {
  late final _motion = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );
  late final _wave = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 6),
  );
  late final _animation = Listenable.merge([_motion, _wave]);
  late var _level = Tween(begin: 0.0, end: widget.progress);
  bool _reduceMotion = false;

  double get _visibleLevel =>
      _level.transform(Curves.easeInOutCubic.transform(_motion.value));

  @override
  void initState() {
    super.initState();
    _motion.addStatusListener(_updateWave);
    if (widget.progress > 0) _motion.forward();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (_reduceMotion) _motion.value = 1;
    _updateWave(_motion.status);
  }

  @override
  void didUpdateWidget(covariant _IntakeLevel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.progress == widget.progress) return;
    _level = Tween(begin: _visibleLevel, end: widget.progress);
    if (_reduceMotion) {
      _motion.value = 1;
    } else {
      _motion.forward(from: 0);
    }
  }

  void _updateWave(AnimationStatus status) {
    final showsSurface = widget.progress > 0 && widget.progress < 1;
    if (!_reduceMotion && (showsSurface || status == AnimationStatus.forward)) {
      if (!_wave.isAnimating) _wave.repeat();
    } else {
      _wave.stop();
      _wave.value = 0;
    }
  }

  @override
  void dispose() {
    _motion.dispose();
    _wave.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: _IntakeLevel.size,
        child: AnimatedBuilder(
          animation: _animation,
          builder: (context, child) => CustomPaint(
            painter: _MilkLevelPainter(
              _visibleLevel,
              _wave.value * 2 * math.pi,
              widget.palette.dark,
            ),
          ),
        ),
      );
}

class _MilkLevelPainter extends CustomPainter {
  const _MilkLevelPainter(this.level, this.phase, this.dark);

  final double level;
  final double phase;
  final bool dark;

  // The outline includes the inlet, rounded stomach body, and curved outlet.
  static final _stomach = Path()
    ..moveTo(50, 7)
    ..lineTo(66, 7)
    ..cubicTo(65, 21, 67, 31, 73, 34)
    ..cubicTo(82, 25, 97, 25, 109, 34)
    ..cubicTo(129, 49, 127, 76, 111, 97)
    ..cubicTo(96, 116, 75, 124, 53, 117)
    ..cubicTo(33, 111, 30, 99, 19, 102)
    ..cubicTo(16, 103, 14, 107, 14, 111)
    ..lineTo(5, 107)
    ..cubicTo(5, 93, 15, 85, 28, 86)
    ..cubicTo(40, 87, 44, 92, 53, 85)
    ..cubicTo(65, 75, 68, 60, 60, 47)
    ..cubicTo(52, 35, 48, 24, 50, 7)
    ..close();
  static final _bounds = _stomach.getBounds();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 132, size.height / 132);
    canvas.drawPath(
      _stomach,
      Paint()..color = dark ? const Color(0xffa54452) : const Color(0xffeb8b91),
    );

    if (level > 0) {
      final top = _bounds.bottom - _bounds.height * level;
      final wave =
          math.min(10.0, math.min(top - _bounds.top, _bounds.bottom - top));
      final tilt = wave * .45 * math.sin(phase);
      final curl = wave * (1 + .25 * math.cos(phase));
      final milk = Path()
        ..moveTo(0, top + tilt)
        ..cubicTo(44, top - curl, 88, top + curl, 132, top - tilt)
        ..lineTo(132, 132)
        ..lineTo(0, 132)
        ..close();
      canvas.save();
      canvas.clipPath(_stomach);
      canvas.drawPath(milk, Paint()..color = CupertinoColors.white);
      canvas.restore();
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(_MilkLevelPainter oldDelegate) =>
      level != oldDelegate.level ||
      phase != oldDelegate.phase ||
      dark != oldDelegate.dark;
}

class _Panel extends StatelessWidget {
  const _Panel(
      {required this.color,
      required this.child,
      this.padding = const EdgeInsets.all(24)});
  final Color color;
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
            color: color, borderRadius: BorderRadius.circular(24)),
        child: Padding(padding: padding, child: child),
      );
}

class _DailyFeedingStats extends StatelessWidget {
  const _DailyFeedingStats({required this.days, required this.stats});

  final List<DateTime> days;
  final Map<DateTime, ({int total, int count})> stats;

  @override
  Widget build(BuildContext context) {
    final palette = _Palette(context);
    final localizations = CupertinoLocalizations.of(context);
    final inset = _pageInset(context);
    final padding = EdgeInsets.fromLTRB(inset, 20, inset, 32);
    return _FullPage(
      title: 'Daily feeding stats',
      child: days.isEmpty
          ? ListView(
              physics: _pageScrollPhysics,
              padding: padding,
              children: [
                _Panel(
                  color: palette.blue,
                  child: const Text('No feeds logged yet',
                      textAlign: TextAlign.center),
                ),
              ],
            )
          : ListView.separated(
              physics: _pageScrollPhysics,
              padding: padding,
              itemCount: days.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final day = days[index];
                final (:total, :count) = stats[day]!;
                return _Panel(
                  color: palette.peach,
                  child: MergeSemantics(
                    child: OverflowBar(
                      alignment: MainAxisAlignment.spaceBetween,
                      spacing: 12,
                      overflowSpacing: 8,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${localizations.datePickerMediumDate(day)}, ${day.year}',
                              style: _strong,
                            ),
                            Text(
                              count == 1 ? '1 feed' : '$count feeds',
                              style: TextStyle(color: palette.muted),
                            ),
                          ],
                        ),
                        Text(
                          '$total ml',
                          semanticsLabel: '$total millilitres logged',
                          style: _section.copyWith(color: palette.accent),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}

class _FeedingSummary extends StatelessWidget {
  const _FeedingSummary({
    required this.onPressed,
    required this.palette,
    required this.total,
    required this.count,
    required this.lastFeed,
    required this.yesterdayTotal,
    required this.yesterdayCount,
    required this.dailyAverage,
    required this.daysWithFeeds,
  });

  final VoidCallback onPressed;
  final _Palette palette;
  final int total;
  final int count;
  final String? lastFeed;
  final int yesterdayTotal;
  final int yesterdayCount;
  final int? dailyAverage;
  final int daysWithFeeds;

  @override
  Widget build(BuildContext context) {
    final caption = TextStyle(fontSize: 14, color: palette.muted);
    final supportingValue = _section.copyWith(
      fontSize: 20,
      color: palette.accent,
    );
    final card = _Panel(
      color: palette.peach,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Semantics(
                        header: true,
                        child: const Text('Feeding summary', style: _section),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Icon(CupertinoIcons.chevron_right,
                        size: 16, color: palette.muted),
                  ],
                ),
                const SizedBox(height: 14),
                MergeSemantics(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 12,
                        runSpacing: 4,
                        children: [
                          const Text('Today', style: _strong),
                          Text(
                            count == 1 ? '1 feed' : '$count feeds',
                            style: caption,
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      OverflowBar(
                        alignment: MainAxisAlignment.spaceBetween,
                        overflowAlignment: OverflowBarAlignment.end,
                        spacing: 12,
                        overflowSpacing: 4,
                        children: [
                          if (lastFeed case final time?)
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Last feed',
                                    style: caption.copyWith(fontSize: 12)),
                                Text(time,
                                    style: _strong.copyWith(fontSize: 14)),
                              ],
                            )
                          else
                            const SizedBox.shrink(),
                          Text(
                            '$total ml',
                            textAlign: TextAlign.end,
                            semanticsLabel: '$total millilitres logged',
                            style: _section.copyWith(
                              fontSize: 36,
                              letterSpacing: -0.8,
                              color: palette.accent,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          ColoredBox(
            color: palette.surface,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              child: MergeSemantics(
                child: OverflowBar(
                  alignment: MainAxisAlignment.spaceBetween,
                  overflowAlignment: OverflowBarAlignment.end,
                  spacing: 12,
                  overflowSpacing: 4,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Yesterday', style: _strong),
                        Text(
                          yesterdayCount == 1
                              ? '1 feed'
                              : '$yesterdayCount feeds',
                          style: caption,
                        ),
                      ],
                    ),
                    Text(
                      '$yesterdayTotal ml',
                      semanticsLabel: '$yesterdayTotal millilitres logged',
                      style: supportingValue,
                    ),
                  ],
                ),
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            decoration: BoxDecoration(
              color: palette.blue,
              borderRadius: const BorderRadius.vertical(
                bottom: Radius.circular(24),
              ),
            ),
            child: MergeSemantics(
              child: OverflowBar(
                alignment: MainAxisAlignment.spaceBetween,
                overflowAlignment: OverflowBarAlignment.end,
                spacing: 12,
                overflowSpacing: 4,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('7-day average', style: _strong),
                      Text(
                        daysWithFeeds == 0
                            ? 'No feeds in the previous 7 days'
                            : 'Based on $daysWithFeeds of the previous 7 days',
                        style: caption,
                      ),
                    ],
                  ),
                  if (dailyAverage case final average?)
                    Text(
                      '$average ml/day',
                      semanticsLabel: '$average millilitres per day',
                      style: supportingValue,
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
    return CupertinoButton(
      padding: EdgeInsets.zero,
      borderRadius: BorderRadius.circular(24),
      onPressed: onPressed,
      child: DefaultTextStyle(
        style: DefaultTextStyle.of(context).style,
        child: card,
      ),
    );
  }
}

class _Control extends StatelessWidget {
  const _Control(
      {required this.icon, required this.label, required this.onPressed});
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => CupertinoButton(
        minimumSize: const Size(48, 56),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 12),
        onPressed: onPressed,
        child: Icon(icon, semanticLabel: label, size: 21),
      );
}

class _LogFeedAction extends StatelessWidget {
  const _LogFeedAction({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final palette = _Palette(context);
    return CupertinoButton(
      padding: const EdgeInsets.symmetric(vertical: 18),
      borderRadius: BorderRadius.circular(24),
      color: palette.surface,
      onPressed: onPressed,
      child: Icon(
        CupertinoIcons.plus,
        size: 25,
        color: palette.accent,
        semanticLabel: 'Log a feed',
      ),
    );
  }
}

class _PrimaryAction extends StatelessWidget {
  const _PrimaryAction({
    required this.label,
    required this.onPressed,
    this.icon,
    this.destructive = false,
    this.secondary = false,
  });
  final String label;
  final VoidCallback onPressed;
  final IconData? icon;
  final bool destructive;
  final bool secondary;

  @override
  Widget build(BuildContext context) {
    final palette = _Palette(context);
    final foreground = destructive
        ? CupertinoColors.white
        : secondary
            ? palette.accent
            : palette.onAccent;
    return CupertinoButton(
      minimumSize: const Size(48, 56),
      padding: const EdgeInsets.symmetric(horizontal: 19, vertical: 14),
      color: destructive
          ? _deleteRed
          : secondary
              ? palette.accent.withValues(alpha: .12)
              : palette.accent,
      borderRadius: BorderRadius.circular(17),
      onPressed: onPressed,
      child: DefaultTextStyle(
        style: TextStyle(
            color: foreground, fontWeight: FontWeight.w700, fontSize: 16),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[
            Icon(icon, color: foreground, size: 18),
            const SizedBox(width: 8)
          ],
          Flexible(child: Text(label, textAlign: TextAlign.center)),
        ]),
      ),
    );
  }
}

class _PickerSheet extends StatelessWidget {
  const _PickerSheet({
    required this.child,
    required this.actionLabel,
    required this.onConfirm,
    this.destructive = false,
    this.showCancel = true,
    this.height,
  });

  final Widget child;
  final double? height;
  final String actionLabel;
  final VoidCallback onConfirm;
  final bool destructive;
  final bool showCancel;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: math.min(MediaQuery.sizeOf(context).width, 480),
        height: height,
        child: _SwipeToDismiss(
          key: (ModalRoute.of(context) as _PickerSheetRoute?)?._sheetKey,
          allowUpwardPull: true,
          decoration: BoxDecoration(
            color: _Palette(context).surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(child: child),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  child: Row(
                    children: [
                      if (showCancel) ...[
                        Expanded(
                          child: _PrimaryAction(
                            label: 'Cancel',
                            secondary: true,
                            onPressed: () => Navigator.pop(context),
                          ),
                        ),
                        const SizedBox(width: 12),
                      ],
                      Expanded(
                        child: _PrimaryAction(
                          label: actionLabel,
                          destructive: destructive,
                          onPressed: onConfirm,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

class _SwipeToDismiss extends StatefulWidget {
  const _SwipeToDismiss({
    super.key,
    required this.child,
    this.allowUpwardPull = false,
    this.fullPage = false,
    this.decoration,
  });

  final Widget child;
  final bool allowUpwardPull;
  final bool fullPage;
  final BoxDecoration? decoration;

  @override
  State<_SwipeToDismiss> createState() => _SwipeToDismissState();
}

class _SwipeToDismissState extends State<_SwipeToDismiss>
    with SingleTickerProviderStateMixin {
  static const double _upwardPullLimit = 32;
  static final _reboundSpring = SpringDescription.withDampingRatio(
    mass: 1,
    stiffness: 420,
    ratio: .34,
  );
  late final _position = AnimationController.unbounded(vsync: this)
    ..addListener(_updatePageOcclusion);
  double _dragOffset = 0;
  Axis _axis = Axis.vertical;
  bool _scrollPull = false;
  bool _dismissing = false;

  double get _offset {
    if (_dragOffset >= 0) return _dragOffset;
    return _upwardPullLimit * _dragOffset / (_upwardPullLimit - _dragOffset);
  }

  @override
  void dispose() {
    _position.dispose();
    super.dispose();
  }

  void _updatePageOcclusion() {
    if (!widget.fullPage) return;
    final route = ModalRoute.of(context);
    if (route != null && route.animation?.isCompleted == true) {
      // Reveal the previous page in the space uncovered by the drag.
      route.overlayEntries.first.opaque = route.opaque && _position.value == 0;
    }
  }

  void _reset([double velocity = 0]) {
    if (_dismissing) return;
    if (MediaQuery.disableAnimationsOf(context) || _position.value == 0) {
      _position.value = 0;
    } else if (_position.value < 0) {
      _position.animateWith(ScrollSpringSimulation(
        _reboundSpring,
        _position.value,
        0,
        (velocity * .4).clamp(-400.0, 400.0),
        tolerance: const Tolerance(distance: .2, velocity: 5),
      ));
    } else {
      _position.animateTo(
        0,
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOut,
      );
    }
  }

  void _startDrag([Axis axis = Axis.vertical]) {
    if (_dismissing) return;
    _position.stop();
    if (_axis != axis) _position.value = 0;
    _axis = axis;
    final offset = _position.value;
    final upwardOffset = math.max(offset, -_upwardPullLimit + 1);
    _dragOffset = offset >= 0
        ? offset
        : _upwardPullLimit * upwardOffset / (_upwardPullLimit + upwardOffset);
  }

  void _updateDrag(double delta) {
    if (_dismissing) return;
    final nextOffset = _dragOffset + delta;
    _dragOffset = widget.allowUpwardPull ? nextOffset : math.max(0, nextOffset);
    _position.value = _offset;
  }

  Future<void> _finishDrag([double velocity = 0]) async {
    if (_dismissing) return;
    if (!_isDismissSwipe(_position.value, velocity) ||
        ModalRoute.of(context)?.isCurrent != true) {
      _reset(velocity);
      return;
    }
    if (widget.fullPage) {
      _dismissing = true;
      final size = context.size!;
      final destination = _axis == Axis.horizontal ? size.width : size.height;
      if (MediaQuery.disableAnimationsOf(context)) {
        _position.value = destination;
      } else {
        await _position.animateTo(
          destination,
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
        );
        if (!mounted) return;
      }
    }
    if (ModalRoute.of(context)?.isCurrent == true) {
      Navigator.pop(context);
    } else {
      _dismissing = false;
      _reset();
    }
  }

  void _cancelScrollPull() {
    if (!_scrollPull) return;
    _scrollPull = false;
    _reset();
  }

  void _releaseScrollPull() {
    if (!_scrollPull) return;
    _scrollPull = false;
    _finishDrag();
  }

  bool _onScroll(ScrollNotification notification) {
    if (notification.metrics.axis != Axis.vertical ||
        notification.depth != 0 ||
        _dismissing) {
      return false;
    }
    if (notification is ScrollUpdateNotification &&
        notification.dragDetails != null) {
      final pull = math.max(0.0,
          notification.metrics.minScrollExtent - notification.metrics.pixels);
      if (pull > 0 && !_scrollPull) {
        _startDrag();
        _scrollPull = true;
      }
      if (_scrollPull) _position.value = pull;
    } else if (notification is ScrollEndNotification ||
        notification is ScrollUpdateNotification) {
      _releaseScrollPull();
    }
    return false;
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onVerticalDragStart: (_) => _startDrag(),
        onVerticalDragUpdate: (details) => _updateDrag(details.delta.dy),
        onVerticalDragCancel: _reset,
        onVerticalDragEnd: (details) =>
            _finishDrag(details.primaryVelocity ?? 0),
        onHorizontalDragStart:
            widget.fullPage ? (_) => _startDrag(Axis.horizontal) : null,
        onHorizontalDragUpdate:
            widget.fullPage ? (details) => _updateDrag(details.delta.dx) : null,
        onHorizontalDragCancel: widget.fullPage ? _reset : null,
        onHorizontalDragEnd: widget.fullPage
            ? (details) => _finishDrag(details.primaryVelocity ?? 0)
            : null,
        child: AnimatedBuilder(
          animation: _position,
          builder: (context, child) {
            final offset = _position.value;
            return Transform.translate(
              offset: _axis == Axis.horizontal
                  ? Offset(offset, 0)
                  : Offset(0, offset),
              child: widget.fullPage
                  ? child!
                  : Stack(
                      fit: StackFit.passthrough,
                      clipBehavior: Clip.none,
                      children: [
                        if (widget.decoration
                            case final BoxDecoration decoration)
                          Positioned(
                            left: 0,
                            right: 0,
                            top: 0,
                            bottom: math.min(0, offset),
                            child: DecoratedBox(decoration: decoration),
                          ),
                        child!,
                      ],
                    ),
            );
          },
          child: widget.fullPage
              ? Listener(
                  onPointerUp: (_) => _releaseScrollPull(),
                  onPointerCancel: (_) => _cancelScrollPull(),
                  child: NotificationListener<ScrollNotification>(
                    onNotification: _onScroll,
                    child: widget.child,
                  ),
                )
              : ClipRRect(
                  borderRadius: widget.decoration?.borderRadius
                          ?.resolve(Directionality.of(context)) ??
                      BorderRadius.zero,
                  clipBehavior:
                      widget.decoration == null ? Clip.none : Clip.antiAlias,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const _DragHandle(),
                      Flexible(child: widget.child),
                    ],
                  ),
                ),
        ),
      );
}

class _DragHandle extends StatelessWidget {
  const _DragHandle();

  @override
  Widget build(BuildContext context) => SizedBox(
        key: const ValueKey('sheet-drag-handle'),
        width: double.infinity,
        height: 24,
        child: Center(
          child: Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: _Palette(context).muted.withValues(alpha: .4),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
      );
}

class _FullPage extends StatelessWidget {
  const _FullPage(
      {required this.title,
      required this.child,
      this.save,
      this.bottomAction = false});
  final String title;
  final Widget child;
  final VoidCallback? save;
  final bool bottomAction;

  static PageRoute<T> route<T>(
    BuildContext context, {
    required WidgetBuilder builder,
  }) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return PageRouteBuilder<T>(
        fullscreenDialog: true,
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
        pageBuilder: (context, _, __) => builder(context),
      );
    }
    return CupertinoPageRoute<T>(fullscreenDialog: true, builder: builder);
  }

  @override
  Widget build(BuildContext context) => _SwipeToDismiss(
        fullPage: true,
        child: CupertinoPageScaffold(
          child: SafeArea(
            minimum: EdgeInsets.only(bottom: _bottomGestureInset(context)),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Column(children: [
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                        _pageInset(context), 12, _pageInset(context), 12),
                    child: Row(children: [
                      _Control(
                          icon: CupertinoIcons.xmark,
                          label: save == null ? 'Close' : 'Cancel',
                          onPressed: () => Navigator.pop(context)),
                      const SizedBox(width: 8),
                      Expanded(child: Text(title, style: _section)),
                      if (!bottomAction && save != null)
                        _PrimaryAction(label: 'Save', onPressed: save!),
                    ]),
                  ),
                  Expanded(child: child),
                  if (bottomAction && save != null)
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                          _pageInset(context), 12, _pageInset(context), 20),
                      child: SizedBox(
                        width: double.infinity,
                        child: _PrimaryAction(
                            label: 'Save',
                            icon: CupertinoIcons.check_mark,
                            onPressed: save!),
                      ),
                    ),
                ]),
              ),
            ),
          ),
        ),
      );
}

class _FeedEditor extends StatefulWidget {
  const _FeedEditor({
    required this.goal,
    required this.previousFeeds,
    this.initial,
    this.latestTime,
  });
  final int goal;
  final List<Feed> previousFeeds;
  final Feed? initial;
  final DateTime? latestTime;

  @override
  State<_FeedEditor> createState() => _FeedEditorState();
}

class _FeedEditorState extends State<_FeedEditor> {
  late int amount = widget.initial?.amount ?? widget.goal;
  late final int maxAmount = math.max(widget.goal * 2, amount);
  static const int volumeStep = 10;
  static const int minAmount = 0;
  late DateTime time = widget.initial?.time ?? DateTime.now();
  late DateTime? reusedBottleTime = _initialBottleTime;

  DateTime? get _initialBottleTime {
    final initial = widget.initial;
    if (initial == null || initial.bottleTime == initial.time) return null;
    return initial.bottleTime;
  }

  Feed? get previousFeed {
    Feed? previous;
    for (final feed in widget.previousFeeds) {
      if (!feed.time.isAfter(time) &&
          (previous == null || feed.time.isAfter(previous.time))) {
        previous = feed;
      }
    }
    return previous;
  }

  Future<void> pickTime() async {
    final latest = widget.latestTime ?? DateTime.now();
    var selected = time;
    final route = _PickerSheetRoute<DateTime>(
      context: context,
      builder: (context) => _PickerSheet(
        height: math.min(MediaQuery.sizeOf(context).height * .82, 420),
        actionLabel: 'Done',
        onConfirm: () => Navigator.pop(context, selected),
        child: Column(children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Text('Feeding time', style: _section),
          ),
          Expanded(
              child: CupertinoDatePicker(
            initialDateTime: time,
            maximumDate: latest,
            onDateTimeChanged: (value) => selected = value,
          )),
        ]),
      ),
    );
    final result = await Navigator.of(context, rootNavigator: true).push(route);
    await route.completed;
    if (result != null && mounted) {
      setState(() {
        time = result;
        if (reusedBottleTime != null) {
          if (widget.initial == null) {
            reusedBottleTime = previousFeed?.bottleTime;
          } else if (reusedBottleTime!.isAfter(time)) {
            reusedBottleTime = null;
          }
        }
      });
    }
  }

  void changeAmount(int next) =>
      setState(() => amount = next.clamp(minAmount, maxAmount));

  Widget _bottle(BuildContext context, _Palette palette) {
    const bottleHeight = 128.0;

    void pickVolume(Offset position) {
      final fraction = (1 - position.dy / bottleHeight).clamp(0.0, 1.0);
      final rawAmount = fraction * maxAmount;
      changeAmount(fraction == 1
          ? maxAmount
          : (rawAmount / volumeStep).round() * volumeStep);
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 36,
          height: 18,
          decoration: BoxDecoration(
              color: palette.peach,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(22))),
        ),
        Container(
          width: 76,
          height: 12,
          decoration: BoxDecoration(
              color: palette.accent, borderRadius: BorderRadius.circular(8)),
        ),
        Container(
          width: 100,
          height: bottleHeight,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
              color: palette.blue, borderRadius: BorderRadius.circular(32)),
          child: Stack(fit: StackFit.expand, children: [
            Align(
              alignment: Alignment.bottomCenter,
              child: AnimatedFractionallySizedBox(
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 140),
                alignment: Alignment.bottomCenter,
                heightFactor: amount / maxAmount,
                widthFactor: 1,
                child: ColoredBox(color: palette.mint),
              ),
            ),
            Positioned(
              top: 16,
              right: 12,
              bottom: 16,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: List.generate(
                    7,
                    (i) => Container(
                        width: i.isEven ? 19 : 9,
                        height: 2,
                        color: palette.muted)),
              ),
            ),
            Align(
              alignment:
                  Alignment(0, (1 - 2 * amount / maxAmount).clamp(-.92, .92)),
              child: Container(
                width: 34,
                height: 5,
                decoration: BoxDecoration(
                    color: palette.accent,
                    borderRadius: BorderRadius.circular(4)),
              ),
            ),
            Semantics(
              container: true,
              label: 'Bottle volume',
              value: '$amount millilitres',
              increasedValue: amount < maxAmount
                  ? '${math.min(amount + volumeStep, maxAmount)} millilitres'
                  : null,
              decreasedValue: amount > minAmount
                  ? '${math.max(amount - volumeStep, minAmount)} millilitres'
                  : null,
              onIncrease: amount < maxAmount
                  ? () => changeAmount(math.min(amount + volumeStep, maxAmount))
                  : null,
              onDecrease: amount > minAmount
                  ? () => changeAmount(math.max(amount - volumeStep, minAmount))
                  : null,
              child: MouseRegion(
                cursor: SystemMouseCursors.resizeUpDown,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  excludeFromSemantics: true,
                  onTapUp: (details) => pickVolume(details.localPosition),
                  onVerticalDragStart: (details) =>
                      pickVolume(details.localPosition),
                  onVerticalDragUpdate: (details) =>
                      pickVolume(details.localPosition),
                ),
              ),
            ),
          ]),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = _Palette(context);
    final localizations = CupertinoLocalizations.of(context);
    final dateLabel = localizations.datePickerMediumDate(time);
    final hour = localizations.datePickerHour((time.hour + 11) % 12 + 1);
    final minute = localizations.datePickerMinute(time.minute);
    final period = time.hour < 12
        ? localizations.anteMeridiemAbbreviation
        : localizations.postMeridiemAbbreviation;

    final previous = previousFeed;

    return _FullPage(
      title: widget.initial == null ? 'Log a feed' : 'Edit feed',
      bottomAction: true,
      save: () => Navigator.pop(
        context,
        Feed(time, amount, bottleTime: reusedBottleTime),
      ),
      child: ListView(
        physics: _pageScrollPhysics,
        padding: EdgeInsets.fromLTRB(
            _pageInset(context), 8, _pageInset(context), 16),
        children: [
          _Panel(
            color: palette.surface,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('Milk volume', style: _strong),
                const SizedBox(height: 12),
                LayoutBuilder(builder: (context, constraints) {
                  final controls = Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('$amount ml',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              fontSize: 38,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -1.2)),
                      const SizedBox(height: 8),
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _volumeButton(
                            palette,
                            CupertinoIcons.minus,
                            'Decrease by 10 ml',
                            amount > minAmount
                                ? () => changeAmount(amount - volumeStep)
                                : null,
                          ),
                          _volumeButton(
                            palette,
                            CupertinoIcons.plus,
                            'Increase by 10 ml',
                            amount < maxAmount
                                ? () => changeAmount(amount + volumeStep)
                                : null,
                          ),
                        ],
                      ),
                    ],
                  );
                  final bottle = _bottle(context, palette);
                  if (constraints.maxWidth < 240) {
                    return Column(children: [
                      bottle,
                      const SizedBox(height: 12),
                      controls,
                    ]);
                  }
                  return Row(children: [
                    bottle,
                    const SizedBox(width: 12),
                    Expanded(child: controls),
                  ]);
                }),
              ],
            ),
          ),
          const SizedBox(height: 12),
          CupertinoButton(
            padding: const EdgeInsets.all(16),
            color: palette.surface,
            borderRadius: BorderRadius.circular(24),
            onPressed: pickTime,
            child: Row(children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: palette.peach,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Icon(CupertinoIcons.clock,
                      size: 22, color: palette.accent),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Feeding time',
                        style: TextStyle(color: palette.muted, fontSize: 13)),
                    const SizedBox(height: 4),
                    Text('$hour:$minute $period',
                        style: _strong.copyWith(
                            fontSize: 20,
                            color: CupertinoColors.label.resolveFrom(context))),
                    Text(dateLabel,
                        style: TextStyle(color: palette.muted, fontSize: 13)),
                  ],
                ),
              ),
              Icon(CupertinoIcons.chevron_right,
                  color: palette.accent, size: 16),
            ]),
          ),
          const SizedBox(height: 12),
          _Panel(
            color: palette.surface,
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Reuse bottle', style: _strong),
                      const SizedBox(height: 4),
                      Text(
                        reusedBottleTime != null
                            ? 'Using an earlier bottle'
                            : previous == null
                                ? 'No earlier feed to reuse'
                                : 'Use the bottle from the previous feed',
                        style: TextStyle(color: palette.muted, fontSize: 13),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Semantics(
                  label: 'Reuse bottle',
                  child: CupertinoSwitch(
                    value: reusedBottleTime != null,
                    onChanged: previous == null && reusedBottleTime == null
                        ? null
                        : (value) => setState(() {
                              reusedBottleTime =
                                  value ? previous?.bottleTime : null;
                            }),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _volumeButton(
    _Palette palette,
    IconData icon,
    String label,
    VoidCallback? onPressed,
  ) =>
      CupertinoButton(
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.all(12),
        color: palette.blue,
        disabledColor: palette.blue.withValues(alpha: .45),
        borderRadius: BorderRadius.circular(14),
        onPressed: onPressed,
        child: Icon(icon,
            semanticLabel: label,
            size: 20,
            color: onPressed == null
                ? palette.muted.withValues(alpha: .6)
                : palette.accent),
      );
}

class _Preferences {
  const _Preferences(this.goal, this.hours);
  final int goal;
  final double hours;
}

class _SettingsEditor extends StatefulWidget {
  const _SettingsEditor({required this.initial});
  final _Preferences initial;

  @override
  State<_SettingsEditor> createState() => _SettingsEditorState();
}

class _SettingsEditorState extends State<_SettingsEditor> {
  late final goal = TextEditingController(text: '${widget.initial.goal}');
  late final hours = TextEditingController(text: '${widget.initial.hours}');
  bool invalid = false;

  @override
  void dispose() {
    goal.dispose();
    hours.dispose();
    super.dispose();
  }

  void save() {
    final g = int.tryParse(goal.text);
    final h = double.tryParse(hours.text);
    if (g == null ||
        g < 1 ||
        g > 100000 ||
        h == null ||
        !h.isFinite ||
        h < 1 / 3600 ||
        h > 100000) {
      setState(() => invalid = true);
      return;
    }
    Navigator.pop(context, _Preferences(g, h));
  }

  @override
  Widget build(BuildContext context) {
    final palette = _Palette(context);
    return _FullPage(
      title: 'Settings',
      save: save,
      bottomAction: true,
      child: ListView(
        physics: _pageScrollPhysics,
        padding: EdgeInsets.fromLTRB(
          _pageInset(context),
          20,
          _pageInset(context),
          32,
        ),
        children: [
          _Panel(
            color: palette.mint,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('Usual feed', style: _section),
                const SizedBox(height: 8),
                const Text(
                    'Set how much your baby usually drinks in one feed and how long you expect it to last.'),
                const SizedBox(height: 18),
                LayoutBuilder(builder: (context, constraints) {
                  final fieldWidth = constraints.maxWidth >= 280
                      ? (constraints.maxWidth - 12) / 2
                      : constraints.maxWidth;
                  return Wrap(
                    spacing: 12,
                    runSpacing: 16,
                    children: [
                      SizedBox(
                          width: fieldWidth,
                          child: _field('Amount per feed', 'ml', goal)),
                      SizedBox(
                          width: fieldWidth,
                          child: _field('Expected to last', 'hours', hours,
                              decimal: true)),
                    ],
                  );
                }),
              ],
            ),
          ),
          if (invalid) ...[
            const SizedBox(height: 16),
            Semantics(
              liveRegion: true,
              child: _Panel(
                color: palette.surface,
                child: const Text(
                  'Use a whole number for the milk amount. The expected duration can include decimals. All values must be positive and at most 100,000.',
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _pickNumber(
    String label,
    String unit,
    TextEditingController controller, {
    required bool decimal,
  }) async {
    FocusScope.of(context).unfocus();
    final step = unit == 'ml' ? 5.0 : (decimal ? 0.5 : 1.0);
    final optionCount = (100000 / step).floor();
    final current = double.tryParse(controller.text);
    final initial = current != null && current.isFinite
        ? (current.clamp(0.0, 100000.0) / step).round().clamp(1, optionCount)
        : 1;
    var selected = initial;
    String format(int index) {
      final value = index * step;
      return value == value.truncateToDouble()
          ? value.toInt().toString()
          : value.toString();
    }

    final scrollController =
        FixedExtentScrollController(initialItem: initial - 1);
    final route = _PickerSheetRoute<int>(
      context: context,
      builder: (context) => _PickerSheet(
        actionLabel: 'Done',
        onConfirm: () => Navigator.pop(context, selected),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Text(label, style: _section),
            ),
            Flexible(
              child: SizedBox(
                height: 176,
                child: CupertinoPicker.builder(
                  itemExtent: 40,
                  scrollController: scrollController,
                  childCount: optionCount,
                  onSelectedItemChanged: (index) => selected = index + 1,
                  itemBuilder: (context, index) => Center(
                    child: Text('${format(index + 1)} $unit'),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    final result = await Navigator.of(context).push(route);
    await route.completed;
    scrollController.dispose();
    if (result != null && mounted) controller.text = format(result);
  }

  Widget _field(String label, String unit, TextEditingController controller,
      {bool decimal = false}) {
    final palette = _Palette(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(label,
            style: TextStyle(
                color: palette.muted,
                fontSize: 13,
                fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        Semantics(
          label: '$label in $unit',
          child: CupertinoTextField(
            controller: controller,
            keyboardType: TextInputType.numberWithOptions(decimal: decimal),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            suffix: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(unit,
                    style: TextStyle(color: palette.muted, fontSize: 12)),
                _Control(
                  icon: CupertinoIcons.chevron_up_chevron_down,
                  label: 'Choose $label with number wheel',
                  onPressed: () =>
                      _pickNumber(label, unit, controller, decimal: decimal),
                ),
              ],
            ),
            decoration: BoxDecoration(
              color: palette.surface,
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
      ],
    );
  }
}
