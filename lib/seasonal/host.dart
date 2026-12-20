import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb;

import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/options.dart';
import '../domain/mascot.dart';
import '../l10n/new_year_ru.dart';
import 'sky.dart';
import 'theme.dart';
import 'pet.dart';

class SeasonDate extends InheritedWidget {
  final DateTime date;
  final bool foreground;
  const SeasonDate(
    this.date,
    this.foreground, {
    super.key,
    required super.child,
  });
  static DateTime of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SeasonDate>()?.date ??
      DateTime.now();
  static bool running(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SeasonDate>()?.foreground ??
      true;
  @override
  bool updateShouldNotify(SeasonDate old) =>
      old.date != date || old.foreground != foreground;
}

class SeasonalHost extends StatefulWidget {
  final Options options;
  final SharedPreferences store;
  final Widget child;
  final bool startup;
  final DateTime Function()? clock;
  const SeasonalHost(
    this.options,
    this.store, {
    super.key,
    required this.child,
    required this.startup,
    this.clock,
  });
  @override
  State<SeasonalHost> createState() => _SeasonalHostState();
}

class _SeasonalHostState extends State<SeasonalHost>
    with WidgetsBindingObserver {
  Timer? midnight, intro;
  late DateTime date;
  bool visible = true, greeting = false, splash = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    date = widget.clock?.call() ?? DateTime.now();
    splash = widget.startup && SeasonalTheme.isNewYear(widget.options, date);
    sync();
    if (splash) {
      intro = Timer(const Duration(milliseconds: 1550), () {
        if (mounted) setState(() => splash = false);
      });
    }
  }

  @override
  void didUpdateWidget(SeasonalHost old) {
    super.didUpdateWidget(old);
    if (old.options.data['season'] != widget.options.data['season']) sync();
  }

  void sync() {
    date = widget.clock?.call() ?? DateTime.now();
    final active = SeasonalTheme.isNewYear(widget.options, date);
    if (!active) {
      greeting = false;
      splash = false;
    }
    if (active &&
        SeasonalTheme.eve(date) &&
        widget.store.getInt('newYearGreeting') != date.year) {
      greeting = true;
      widget.store.setInt('newYearGreeting', date.year);
    }
    midnight?.cancel();
    if (visible) {
      midnight = Timer(SeasonalTheme.nextMidnight(date).difference(date), () {
        if (mounted) setState(sync);
      });
    }
    icon(active);
  }

  Future<void> icon(bool active) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      final d = date;
      final nextDates = [
        for (int year = d.year; year <= d.year + 2; year++) ...[
          DateTime(year, 1, 16),
          DateTime(year, 12, 15),
        ],
      ];
      await const MethodChannel('skyletter/seasonal')
          .invokeMethod<void>('icon', {
            'enabled': active,
            'dates': [
              if ((widget.options.data['season'] ?? 0) == 0)
                for (final day in nextDates)
                  if (day.isAfter(d))
                    {
                      'time': day.millisecondsSinceEpoch,
                      'on': SeasonalTheme.isNewYear(widget.options, day),
                    },
            ],
          });
    } on MissingPluginException {
      return;
    } on PlatformException {
      return;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!mounted) return;
    setState(() {
      visible = state == AppLifecycleState.resumed;
      if (visible) {
        sync();
      } else {
        midnight?.cancel();
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    midnight?.cancel();
    intro?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final show = splash || greeting;
    return SeasonDate(
      date,
      visible,
      child: TickerMode(
        enabled: visible,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ExcludeSemantics(
              excluding: show,
              child: TickerMode(enabled: !show, child: widget.child),
            ),
            if (show)
              Material(
                color: blue,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    const WinterSky(null, intro: true),
                    if (greeting && !MediaQuery.disableAnimationsOf(context))
                      const Fireworks(),
                    SafeArea(
                      child: Center(
                        child: SingleChildScrollView(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              FestivePet(
                                Pet.values[widget.options.data['pet'] ?? 0],
                                Mood.mild,
                                size: 206,
                                taps: 1,
                              ),
                              Text(
                                greeting ? WinterRu.happy : WinterRu.brand,
                                style: const TextStyle(
                                  color: gold,
                                  fontSize: 32,
                                  fontWeight: FontWeight.w800,
                                ),
                                textAlign: TextAlign.center,
                              ),
                              if (greeting) ...[
                                Padding(
                                  padding: const EdgeInsets.all(24),
                                  child: Text(
                                    SeasonalTheme.wish(date),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 18,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                                FilledButton(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: gold,
                                    foregroundColor: blue,
                                  ),
                                  onPressed: () => setState(() {
                                    greeting = false;
                                    splash = false;
                                  }),
                                  child: const Text(WinterRu.ok),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class Fireworks extends StatelessWidget {
  const Fireworks({super.key});
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: const Duration(seconds: 5),
    builder: (_, v, _) => CustomPaint(painter: _Burst(v)),
  );
}

class _Burst extends CustomPainter {
  final double t;
  _Burst(this.t);
  @override
  bool shouldRepaint(_Burst old) => old.t != t;
  @override
  void paint(Canvas c, Size s) {
    final p = Paint()
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round;
    for (int j = 0; j < 6; j++) {
      final v = (t - j * .14) / .3;
      if (v < 0 || v >= 1) continue;
      final center = Offset(
        s.width * (j.isEven ? .2 : .8),
        s.height * (.16 + .10 * (j % 3)),
      );
      c.drawCircle(
        center,
        34 * (1 - v),
        p..color = gold.withValues(alpha: .28 * (1 - v)),
      );
      for (int i = 0; i < 24; i++) {
        final a = i * pi / 12;
        c.drawLine(
          center + Offset.fromDirection(a, 90 * v),
          center + Offset.fromDirection(a, 110 * v),
          p..color = (i.isEven ? gold : Colors.white).withValues(alpha: 1 - v),
        );
      }
    }
    for (int i = 0; i < 68; i++) {
      final x = s.width * ((i * .618 + t * .13) % 1),
          y = s.height * ((i * .31 + t * 2) % 1);
      c.drawRect(
        Rect.fromCenter(center: Offset(x, y), width: 4, height: 8),
        p
          ..color = [
            gold,
            Colors.tealAccent,
            Colors.pinkAccent,
          ][i % 3].withValues(alpha: 1 - t),
      );
    }
  }
}
