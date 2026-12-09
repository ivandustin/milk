import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:shared_preferences/shared_preferences.dart';

void main() => runApp(const LittleSips());

class LittleSips extends StatelessWidget {
  const LittleSips({super.key});
  @override
  Widget build(BuildContext context) {
    return CupertinoApp(
      title: 'Little Sips',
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
  Feed(this.time, this.amount);
  final DateTime time;
  final int amount;
  Map<String, dynamic> toJson() => {
        'time': time.toIso8601String(),
        'amount': amount,
      };
  factory Feed.fromJson(Map<String, dynamic> json) =>
      Feed(DateTime.parse(json['time'] as String), json['amount'] as int);
}

class Dashboard extends StatefulWidget {
  const Dashboard({super.key});
  @override
  State<Dashboard> createState() => _DashboardState();
}

class _DashboardState extends State<Dashboard> {
  List<Feed> feeds = [];
  int goal = 90, expiry = 4;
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
    expiry = prefs.getInt('expiry') ?? 4;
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
    await prefs.setInt('expiry', expiry);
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

  Future<void> addFeed() async {
    final result = await Navigator.of(context).push<Feed>(
      CupertinoPageRoute(
          fullscreenDialog: true, builder: (_) => _FeedEditor(goal: goal)),
    );
    if (result == null || !mounted) return;
    setState(() {
      feeds.add(result);
      feeds.sort((a, b) => b.time.compareTo(a.time));
    });
    await _save();
  }

  Future<void> settings() async {
    final result = await Navigator.of(context).push<_Preferences>(
      CupertinoPageRoute(
        fullscreenDialog: true,
        builder: (_) =>
            _SettingsEditor(initial: _Preferences(goal, hours, expiry)),
      ),
    );
    if (result == null || !mounted) return;
    setState(() {
      goal = result.goal;
      hours = result.hours;
      expiry = result.expiry;
    });
    await _save();
  }

  Future<bool> confirmDeleteFeed(Feed feed) async {
    final confirmed = await showCupertinoDialog<bool>(
      context: context,
      builder: (context) => CupertinoAlertDialog(
        title: const Text('Delete feeding?'),
        content: Text(
            '${feed.amount} ml · ${date(feed.time)} · ${clock(feed.time)}'),
        actions: [
          CupertinoDialogAction(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel')),
          CupertinoDialogAction(
              isDestructiveAction: true,
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Delete')),
        ],
      ),
    );
    return confirmed == true && mounted;
  }

  Future<void> deleteFeed(Feed feed) async {
    if (!mounted) return;
    setState(() => feeds.remove(feed));
    await _save();
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final window = Duration(seconds: (hours * 3600).round());
    final cutoff = now.subtract(window);
    final recent = feeds
        .where((feed) => feed.time.isAfter(cutoff) && !feed.time.isAfter(now))
        .toList();
    final total = recent.fold(0, (sum, feed) => sum + feed.amount);
    final weightedIntake = recent.fold(0.0, (sum, feed) {
      final elapsed = now.difference(feed.time);
      final fractionLeft = 1 - elapsed.inMicroseconds / window.inMicroseconds;
      return sum + feed.amount * fractionLeft;
    });
    final remaining = (goal - weightedIntake).round();
    final progress = weightedIntake / goal;
    final percent = (progress * 100).round();
    final hoursLabel =
        hours == hours.roundToDouble() ? '${hours.round()}' : '$hours';
    final palette = _Palette(context);
    final inset = _pageInset(context);
    return CupertinoPageScaffold(
      child: SafeArea(
        child: !loaded
            ? const _LoadingScreen()
            : Stack(
                fit: StackFit.expand,
                children: [
                  SingleChildScrollView(
                    physics: const BouncingScrollPhysics(
                      parent: AlwaysScrollableScrollPhysics(),
                    ),
                    padding: EdgeInsets.fromLTRB(inset, 32, inset, 120),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1000),
                        child: LayoutBuilder(builder: (context, constraints) {
                          final intake = _Panel(
                            color: palette.mint,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(children: [
                                  const Expanded(
                                      child:
                                          Text('Intake goal', style: _section)),
                                  _Control(
                                      icon: CupertinoIcons.slider_horizontal_3,
                                      label: 'Settings',
                                      onPressed: settings),
                                ]),
                                Text('Last $hoursLabel hours',
                                    style: TextStyle(color: palette.muted)),
                                const SizedBox(height: 20),
                                Text.rich(TextSpan(
                                  text: '${remaining.abs()}',
                                  style: const TextStyle(
                                      fontSize: 46,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -2),
                                  children: [
                                    TextSpan(
                                        text: remaining < 0
                                            ? ' ml above goal'
                                            : ' ml left',
                                        style: const TextStyle(
                                            fontSize: 16, letterSpacing: 0))
                                  ],
                                )),
                                const SizedBox(height: 18),
                                Align(
                                  alignment: AlignmentDirectional.centerEnd,
                                  child: Text(
                                    '$percent%',
                                    semanticsLabel: '$percent percent of goal',
                                    style: _strong,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Semantics(
                                  label: 'Time-adjusted goal progress',
                                  value:
                                      '${weightedIntake.round()} of $goal millilitres',
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(12),
                                    child: ColoredBox(
                                      color: palette.surface,
                                      child: SizedBox(
                                          width: double.infinity,
                                          height: 12,
                                          child: FractionallySizedBox(
                                            alignment: AlignmentDirectional
                                                .centerStart,
                                            widthFactor: (weightedIntake / goal)
                                                .clamp(0.0, 1.0),
                                            child: ColoredBox(
                                                color: palette.accent),
                                          )),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 18),
                                Text(
                                  '$total ml logged · $goal ml goal',
                                  style: _strong,
                                ),
                                const SizedBox(height: 12),
                                Text(
                                    'Time-adjusted estimate for tracking. Babies’ needs vary.',
                                    style: TextStyle(
                                        fontSize: 13, color: palette.muted)),
                              ],
                            ),
                          );
                          final history = Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const Text('Feeding history', style: _section),
                              const SizedBox(height: 16),
                              if (feeds.isEmpty)
                                _Panel(
                                    color: palette.blue,
                                    child: const Text('No feeds logged yet',
                                        textAlign: TextAlign.center)),
                              for (final feed in feeds) ...[
                                _feedRow(feed, now, palette),
                                const SizedBox(height: 12),
                              ],
                            ],
                          );
                          return constraints.maxWidth >= 720
                              ? Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                      Expanded(flex: 4, child: intake),
                                      const SizedBox(width: 32),
                                      Expanded(flex: 6, child: history),
                                    ])
                              : Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                      intake,
                                      const SizedBox(height: 32),
                                      history,
                                    ]);
                        }),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 16,
                    right: 16,
                    bottom: 16,
                    child: Center(child: _LogFeedAction(onPressed: addFeed)),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _feedRow(Feed feed, DateTime now, _Palette palette) {
    final left = feed.time.add(Duration(hours: expiry)).difference(now);
    final minutes = math.max(1, (left.inSeconds / 60).ceil());
    Future<void> requestDelete() async {
      if (await confirmDeleteFeed(feed)) await deleteFeed(feed);
    }

    return _SwipeToDelete(
      key: ObjectKey(feed),
      onDelete: requestDelete,
      child: _Panel(
        color: palette.surface,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        child: Row(children: [
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text('${feed.amount} ml', style: _strong),
                Text('${date(feed.time)} · ${clock(feed.time)}',
                    style: TextStyle(fontSize: 13, color: palette.muted)),
              ])),
          const SizedBox(width: 6),
          DecoratedBox(
            decoration: BoxDecoration(
                color: left <= Duration.zero ? palette.peach : palette.mint,
                borderRadius: BorderRadius.circular(12)),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Text(
                  left <= Duration.zero
                      ? 'Expired'
                      : '${minutes ~/ 60}h ${minutes % 60}m left',
                  style: const TextStyle(
                      fontSize: 12, fontWeight: FontWeight.w600)),
            ),
          ),
        ]),
      ),
    );
  }
}

class _SwipeToDelete extends StatefulWidget {
  const _SwipeToDelete(
      {super.key, required this.onDelete, required this.child});

  final VoidCallback onDelete;
  final Widget child;

  @override
  State<_SwipeToDelete> createState() => _SwipeToDeleteState();
}

class _SwipeToDeleteState extends State<_SwipeToDelete> {
  static const double _revealWidth = 96;
  double _offset = 0;
  bool _dragging = false;
  bool _open = false;

  void _settle(bool open) {
    setState(() {
      _open = open;
      _dragging = false;
      _offset = open ? -_revealWidth : 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final duration = _dragging || MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 180);
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: Stack(children: [
        if (_offset < 0 || _open)
          Positioned(
            right: 0,
            top: 0,
            bottom: 0,
            width: _revealWidth,
            child: ExcludeSemantics(
              excluding: !_open || _dragging,
              child: CupertinoButton(
                color: const Color(0xffb72d43),
                borderRadius: BorderRadius.zero,
                padding: EdgeInsets.zero,
                onPressed: _open && !_dragging ? widget.onDelete : null,
                disabledColor: const Color(0xffb72d43),
                child: const Text(
                  'Delete',
                  style: TextStyle(
                      color: CupertinoColors.white,
                      fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ),
        GestureDetector(
          behavior: HitTestBehavior.deferToChild,
          onHorizontalDragStart: (_) => setState(() => _dragging = true),
          onHorizontalDragUpdate: (details) => setState(() {
            _offset = (_offset + details.delta.dx).clamp(-_revealWidth, 0.0);
          }),
          onHorizontalDragCancel: () => _settle(_open),
          onHorizontalDragEnd: (details) {
            final velocity = details.primaryVelocity ?? 0;
            _settle(velocity < -250 ||
                (velocity <= 250 && _offset < -_revealWidth / 2));
          },
          child: AnimatedContainer(
            duration: duration,
            curve: Curves.easeOut,
            transform: Matrix4.translationValues(_offset, 0, 0),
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

double _pageInset(BuildContext context) {
  final width = MediaQuery.sizeOf(context).width;
  if (width < 360) return 16;
  if (width < 720) return 24;
  return 36;
}

const _section =
    TextStyle(fontSize: 20, fontWeight: FontWeight.w800, letterSpacing: -.4);
const _strong = TextStyle(fontWeight: FontWeight.w700);

class _LoadingScreen extends StatelessWidget {
  const _LoadingScreen();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Semantics(
        liveRegion: true,
        label: 'Little Sips, loading',
        excludeSemantics: true,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const _LoadingMascot(),
            const SizedBox(height: 16),
            const Text('Little Sips', style: _section),
          ],
        ),
      ),
    );
  }
}

class _LoadingMascot extends StatefulWidget {
  const _LoadingMascot();

  @override
  State<_LoadingMascot> createState() => _LoadingMascotState();
}

class _LoadingMascotState extends State<_LoadingMascot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _pulse.stop();
      _pulse.value = 0;
    } else if (!_pulse.isAnimating) {
      _pulse.repeat();
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return AnimatedBuilder(
      animation: _pulse,
      child: const CustomPaint(size: Size.square(72), painter: _DropFace()),
      builder: (context, child) {
        if (still) return child!;
        final phase = _pulse.value;
        final flight = ((phase - .12) / .76).clamp(0.0, 1.0);
        final lift = 16 * 4 * flight * (1 - flight);
        final squash = 1 - (math.min(phase, 1 - phase) / .12).clamp(0.0, 1.0);
        return Transform.translate(
          offset: Offset(0, -lift),
          child: Transform.scale(
            scaleX: 1 + .11 * squash,
            scaleY: 1 - .13 * squash,
            alignment: Alignment.bottomCenter,
            child: child,
          ),
        );
      },
    );
  }
}

class _DropFace extends CustomPainter {
  const _DropFace();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 72, size.height / 72);
    final drop = Path()
      ..moveTo(36, 4)
      ..cubicTo(31, 16, 10, 31, 10, 47)
      ..cubicTo(10, 75, 62, 75, 62, 47)
      ..cubicTo(62, 31, 41, 16, 36, 4)
      ..close();
    canvas.drawPath(drop, Paint()..color = const Color(0xffa6ded0));
    final ink = Paint()..color = const Color(0xff32464d);
    final blush = Paint()..color = const Color(0xffd27480);
    final smile = Path()
      ..moveTo(30, 46)
      ..quadraticBezierTo(36, 49, 42, 46)
      ..quadraticBezierTo(41, 56, 36, 56)
      ..quadraticBezierTo(31, 56, 30, 46)
      ..close();
    canvas.drawPath(smile, ink);
    canvas.drawOval(
        Rect.fromCenter(center: const Offset(36, 53), width: 5, height: 3),
        blush);
    for (final x in [26.0, 46.0]) {
      canvas.drawOval(
          Rect.fromCenter(center: Offset(x, 49), width: 7, height: 4), blush);
      canvas.drawPath(
        Path()
          ..moveTo(x - 3, 43)
          ..quadraticBezierTo(x, 38, x + 3, 43),
        ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(_DropFace oldDelegate) => false;
}

class _Palette {
  _Palette(BuildContext context)
      : dark = MediaQuery.platformBrightnessOf(context) == Brightness.dark;

  final bool dark;
  Color get surface => dark ? const Color(0xff302837) : const Color(0xfffffcf8);
  Color get mint => dark ? const Color(0xff293f38) : const Color(0xffdcf3e6);
  Color get blue => dark ? const Color(0xff303652) : const Color(0xffe9edff);
  Color get peach => dark ? const Color(0xff563b39) : const Color(0xffffe5da);
  Color get muted => dark ? const Color(0xffdbcfde) : const Color(0xff5f5265);
  Color get accent => dark ? const Color(0xffddc4ef) : const Color(0xff634972);
  Color get onAccent =>
      dark ? const Color(0xff211c27) : const Color(0xffffffff);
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

class _Control extends StatelessWidget {
  const _Control(
      {required this.icon, required this.label, required this.onPressed});
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => CupertinoButton(
        padding: const EdgeInsets.all(11),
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
    final radius = BorderRadius.circular(32);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: const Color(0xff241e2c).withValues(alpha: .18),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: CupertinoButton(
        padding: const EdgeInsetsDirectional.fromSTEB(7, 7, 20, 7),
        borderRadius: radius,
        color: palette.surface,
        onPressed: onPressed,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 36,
              height: 36,
              decoration:
                  BoxDecoration(color: palette.mint, shape: BoxShape.circle),
              alignment: Alignment.center,
              child: Icon(CupertinoIcons.plus, size: 18, color: palette.muted),
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                'Log a feed',
                style: TextStyle(
                  color: palette.accent,
                  fontFamily: 'Lato',
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PrimaryAction extends StatelessWidget {
  const _PrimaryAction(
      {required this.label, required this.onPressed, this.icon});
  final String label;
  final VoidCallback onPressed;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final palette = _Palette(context);
    return CupertinoButton(
      padding: const EdgeInsets.symmetric(horizontal: 19, vertical: 12),
      color: palette.accent,
      borderRadius: BorderRadius.circular(17),
      onPressed: onPressed,
      child: DefaultTextStyle(
        style: TextStyle(
            color: palette.onAccent, fontWeight: FontWeight.w700, fontSize: 16),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[
            Icon(icon, color: palette.onAccent, size: 18),
            const SizedBox(width: 8)
          ],
          Text(label),
        ]),
      ),
    );
  }
}

class _Editor extends StatelessWidget {
  const _Editor(
      {required this.title,
      required this.child,
      required this.save,
      this.bottomAction = false});
  final String title;
  final Widget child;
  final VoidCallback save;
  final bool bottomAction;

  @override
  Widget build(BuildContext context) => CupertinoPageScaffold(
        child: SafeArea(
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
                        label: 'Cancel',
                        onPressed: () => Navigator.pop(context)),
                    const SizedBox(width: 8),
                    Expanded(child: Text(title, style: _section)),
                    if (!bottomAction)
                      _PrimaryAction(label: 'Save', onPressed: save),
                  ]),
                ),
                Expanded(child: child),
                if (bottomAction)
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                        _pageInset(context), 12, _pageInset(context), 20),
                    child: SizedBox(
                      width: double.infinity,
                      child: _PrimaryAction(
                          label: 'Save',
                          icon: CupertinoIcons.check_mark,
                          onPressed: save),
                    ),
                  ),
              ]),
            ),
          ),
        ),
      );
}

class _FeedEditor extends StatefulWidget {
  const _FeedEditor({required this.goal});
  final int goal;

  @override
  State<_FeedEditor> createState() => _FeedEditorState();
}

class _FeedEditorState extends State<_FeedEditor> {
  late int amount = widget.goal;
  late final int maxAmount = widget.goal * 2;
  static const int volumeStep = 10;
  int get minAmount => math.min(widget.goal, volumeStep);
  DateTime time = DateTime.now();
  bool pickingTime = false;

  void changeAmount(int next) =>
      setState(() => amount = next.clamp(minAmount, maxAmount));

  @override
  Widget build(BuildContext context) {
    final palette = _Palette(context);
    final localizations = CupertinoLocalizations.of(context);
    final bottleHeight =
        (MediaQuery.sizeOf(context).height * .34).clamp(140.0, 320.0);
    void pickVolume(Offset position) {
      final fraction = (1 - position.dy / bottleHeight).clamp(0.0, 1.0);
      final rawAmount = fraction * maxAmount;
      changeAmount(fraction == 1
          ? maxAmount
          : (rawAmount / volumeStep).round() * volumeStep);
    }

    return _Editor(
      title: 'Log a feed',
      bottomAction: true,
      save: () => Navigator.pop(context, Feed(time, amount)),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
            _pageInset(context), 16, _pageInset(context), 32),
        child: Column(children: [
          _Panel(
            color: palette.surface,
            child: Column(children: [
              Text('Milk volume',
                  style: TextStyle(
                      color: palette.muted,
                      fontSize: 13,
                      fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                _Control(
                    icon: CupertinoIcons.minus,
                    label: 'Decrease by 10 ml',
                    onPressed: amount > minAmount
                        ? () => changeAmount(
                            math.max(amount - volumeStep, minAmount))
                        : null),
                Flexible(
                    child: Text('$amount ml',
                        style: const TextStyle(
                            fontSize: 44,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -2))),
                _Control(
                    icon: CupertinoIcons.plus,
                    label: 'Increase by 10 ml',
                    onPressed: amount < maxAmount
                        ? () => changeAmount(
                            math.min(amount + volumeStep, maxAmount))
                        : null),
              ]),
              const SizedBox(height: 18),
              Container(
                width: 44,
                height: 24,
                decoration: BoxDecoration(
                    color: palette.peach,
                    borderRadius:
                        const BorderRadius.vertical(top: Radius.circular(22))),
              ),
              Container(
                width: 102,
                height: 16,
                decoration: BoxDecoration(
                    color: palette.accent,
                    borderRadius: BorderRadius.circular(8)),
              ),
              Container(
                width: 156,
                height: bottleHeight,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                    color: palette.blue,
                    borderRadius: BorderRadius.circular(32)),
                child: Stack(fit: StackFit.expand, children: [
                  Align(
                    alignment: Alignment.bottomCenter,
                    child: AnimatedFractionallySizedBox(
                      duration: const Duration(milliseconds: 100),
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
                    alignment: Alignment(
                        0, (1 - 2 * amount / maxAmount).clamp(-.92, .92)),
                    child: Container(
                      width: 34,
                      height: 5,
                      decoration: BoxDecoration(
                          color: palette.accent,
                          borderRadius: BorderRadius.circular(4)),
                    ),
                  ),
                  Semantics(
                    label: 'Bottle volume',
                    value: '$amount millilitres',
                    increasedValue: amount < maxAmount
                        ? '${math.min(amount + volumeStep, maxAmount)} millilitres'
                        : null,
                    decreasedValue: amount > minAmount
                        ? '${math.max(amount - volumeStep, minAmount)} millilitres'
                        : null,
                    onIncrease: amount < maxAmount
                        ? () => changeAmount(
                            math.min(amount + volumeStep, maxAmount))
                        : null,
                    onDecrease: amount > minAmount
                        ? () => changeAmount(
                            math.max(amount - volumeStep, minAmount))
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
            ]),
          ),
          const SizedBox(height: 16),
          _Panel(
            color: palette.surface,
            padding: EdgeInsets.zero,
            child: CupertinoButton(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
              onPressed: () => setState(() => pickingTime = !pickingTime),
              child: Row(children: [
                const Icon(CupertinoIcons.clock, size: 21),
                const SizedBox(width: 12),
                Expanded(
                    child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Feeding time',
                        style: TextStyle(color: palette.muted, fontSize: 12)),
                    const SizedBox(height: 3),
                    Text(
                      '${localizations.datePickerMediumDate(time)} · ${localizations.datePickerHour((time.hour + 11) % 12 + 1)}:${time.minute.toString().padLeft(2, '0')} ${time.hour >= 12 ? localizations.postMeridiemAbbreviation : localizations.anteMeridiemAbbreviation}',
                      style: _strong,
                    ),
                  ],
                )),
                Icon(
                    pickingTime
                        ? CupertinoIcons.chevron_up
                        : CupertinoIcons.chevron_down,
                    size: 16),
              ]),
            ),
          ),
          if (pickingTime) ...[
            const SizedBox(height: 12),
            _Panel(
              color: palette.surface,
              padding: EdgeInsets.zero,
              child: SizedBox(
                  height: 196,
                  child: CupertinoDatePicker(
                    initialDateTime: time,
                    maximumDate: DateTime.now(),
                    onDateTimeChanged: (value) => setState(() => time = value),
                  )),
            ),
          ],
        ]),
      ),
    );
  }
}

class _Preferences {
  const _Preferences(this.goal, this.hours, this.expiry);
  final int goal;
  final double hours;
  final int expiry;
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
  late final expiry = TextEditingController(text: '${widget.initial.expiry}');
  bool invalid = false;

  @override
  void dispose() {
    goal.dispose();
    hours.dispose();
    expiry.dispose();
    super.dispose();
  }

  void save() {
    final g = int.tryParse(goal.text);
    final h = double.tryParse(hours.text);
    final e = int.tryParse(expiry.text);
    if (g == null ||
        g < 1 ||
        g > 100000 ||
        h == null ||
        !h.isFinite ||
        h < 1 / 3600 ||
        h > 100000 ||
        e == null ||
        e < 1 ||
        e > 100000) {
      setState(() => invalid = true);
      return;
    }
    Navigator.pop(context, _Preferences(g, h, e));
  }

  @override
  Widget build(BuildContext context) {
    final palette = _Palette(context);
    return _Editor(
      title: 'Settings',
      save: save,
      bottomAction: true,
      child: ListView(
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
                const Text('Intake goal', style: _section),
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
                          child: _field('Amount', 'ml', goal)),
                      SizedBox(
                          width: fieldWidth,
                          child: _field('Over', 'hours', hours, decimal: true)),
                    ],
                  );
                }),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _Panel(
            color: palette.peach,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('Bottle freshness', style: _section),
                const SizedBox(height: 18),
                _field('Expires after', 'hours', expiry),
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
                  'Use whole numbers for milk and expiry. The goal period can include decimals. All values must be positive and at most 100,000.',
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
    final route = CupertinoModalPopupRoute<int>(
      semanticsDismissible: true,
      builder: (context) => ColoredBox(
        color: _Palette(context).surface,
        child: SafeArea(
          top: false,
          child: SizedBox(
            width: 480,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: Row(children: [
                    _Control(
                      icon: CupertinoIcons.xmark,
                      label: 'Cancel',
                      onPressed: () => Navigator.pop(context),
                    ),
                    Expanded(child: Text(label, style: _section)),
                    _PrimaryAction(
                      label: 'Done',
                      onPressed: () => Navigator.pop(context, selected),
                    ),
                  ]),
                ),
                SizedBox(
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
              ],
            ),
          ),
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
