import 'host.dart';

import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:lottie/lottie.dart';

import '../domain/mascot.dart';
import 'theme.dart';
import 'sky.dart';

class FestivePet extends StatefulWidget {
  final Pet pet;
  final Mood mood;
  final int taps;
  final double size;
  final bool still;
  final VoidCallback? loaded;
  const FestivePet(
    this.pet,
    this.mood, {
    super.key,
    this.taps = 0,
    this.size = 132,
    this.still = false,
    this.loaded,
  });
  @override
  State<FestivePet> createState() => _FestivePetState();
}

class _FestivePetState extends State<FestivePet> with TickerProviderStateMixin {
  late final cycle = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 3),
  );
  late final burst = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 820),
    value: 1,
  );
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!widget.still &&
        TickerMode.valuesOf(context).enabled &&
        !MediaQuery.disableAnimationsOf(context)) {
      if (!cycle.isAnimating) cycle.repeat();
    } else {
      cycle.stop();
      burst.stop();
    }
  }

  @override
  void didUpdateWidget(FestivePet old) {
    super.didUpdateWidget(old);
    if (widget.taps != old.taps && widget.taps > 0 && cycle.isAnimating) {
      burst.forward(from: 0);
    }
  }

  @override
  void dispose() {
    cycle.dispose();
    burst.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: SizedBox.square(
      dimension: widget.size,
      child: CustomPaint(
        foregroundPainter: Accessories(
          widget.pet,
          widget.mood,
          widget.taps,
          cycle,
          burst,
          SeasonalTheme.eve(SeasonDate.of(context)),
        ),
        child: Lottie.asset(
          animationPath(widget.pet, widget.mood, widget.taps.isOdd),
          controller: cycle,
          onLoaded: (_) => widget.loaded?.call(),
          frameRate: FrameRate.composition,
          fit: BoxFit.contain,
        ),
      ),
    ),
  );
}

class Accessories extends CustomPainter {
  final Pet pet;
  final Mood mood;
  final int taps;
  final Animation<double> t, b;
  final bool spark;
  Accessories(this.pet, this.mood, this.taps, this.t, this.b, this.spark)
    : super(repaint: Listenable.merge([t, b]));
  @override
  bool shouldRepaint(Accessories old) =>
      old.pet != pet ||
      old.mood != mood ||
      old.taps != taps ||
      old.spark != spark;
  @override
  void paint(Canvas c, Size s) {
    final unit = min(s.width, s.height) / 200;
    c.save();
    c.translate((s.width - unit * 200) / 2, (s.height - unit * 200) / 2);
    c.scale(unit);
    final p = Paint()..strokeCap = StrokeCap.round;
    const red = Color(0xffd72948),
        snow = Color(0xfffff8e9),
        ink = Color(0xff392639);
    final wave = cos(2 * pi * t.value), bob = (1 - wave) * .5;
    final storm = mood == Mood.storm;
    final angle = taps.isOdd
        ? 1 + 9 * wave
        : mood == Mood.night
        ? -7.5 - 1.5 * wave
        : storm
        ? -4 * cos(4 * pi * t.value)
        : -3 * wave;
    final (x, y, w) = switch (pet) {
      Pet.cat => (101.0, 65.0, 83.0),
      Pet.dog => (98.0, 63.0, 98.0),
      Pet.bear => (101.0, 64.0, 89.0),
      Pet.panda => (100.0, 65.0, 92.0),
    };
    c.save();
    c.translate(100, 125 + (storm ? 12 : -5) * bob);
    c.rotate(angle * pi / 180);
    c.translate(-100, -125);
    if (mood == Mood.wind || mood == Mood.cold || mood == Mood.rain) {
      c.restore();
      final r = RRect.fromRectAndRadius(
        const Rect.fromLTWH(56, 133, 88, 20),
        const Radius.circular(9),
      );
      c.drawRRect(r, p..color = red);
      c.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(107, 143, 18, 32),
          const Radius.circular(5),
        ),
        p,
      );
      for (int i = 0; i < 5; i++) {
        fir(c, 67 + i * 16, 150, 13, snow);
      }
      fir(c, 116, 169, 13, gold);
    } else {
      c.translate(x, y);
      final hat = Path()
        ..moveTo(-w / 2, 0)
        ..quadraticBezierTo(-19, -77, 28, -51)
        ..quadraticBezierTo(49, -40, 53, -15)
        ..lineTo(28, -26)
        ..lineTo(w / 2, 0)
        ..close();
      c.drawPath(
        hat,
        p
          ..color = ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4,
      );
      c.drawPath(
        hat,
        p
          ..style = PaintingStyle.fill
          ..color = red,
      );
      c.drawPath(
        Path()
          ..moveTo(-24, -12)
          ..quadraticBezierTo(-9, -54, 16, -49)
          ..quadraticBezierTo(-19, -50, -31, -12)
          ..close(),
        p..color = const Color(0xffff6977),
      );
      c.drawCircle(const Offset(53, -15), 12, p..color = snow);
      c.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: w + 7, height: 17),
          const Radius.circular(8),
        ),
        p,
      );
      if (mood == Mood.hot) {
        for (int i = 0; i < 6; i++) {
          final a = i * pi / 3,
              mid = const Offset(0, -25) + Offset.fromDirection(a, 8);
          c.drawLine(
            const Offset(0, -25),
            const Offset(0, -25) + Offset.fromDirection(a, 13),
            p..strokeWidth = 2.5,
          );
          for (final d in [-.7, .7]) {
            c.drawLine(mid, mid + Offset.fromDirection(a + d, 5), p);
          }
        }
      } else {
        star(c, const Offset(-1, -26), 11, p..color = gold);
      }
      if (storm) {
        final paw = switch (pet) {
          Pet.cat => const Color(0xffff9a42),
          Pet.dog => const Color(0xffe6a05b),
          Pet.panda => ink,
          Pet.bear => const Color(0xffbc784e),
        };
        for (final width in [22.0, 16.0]) {
          c.drawLine(
            const Offset(-52, 75),
            const Offset(-47, 8),
            p
              ..strokeWidth = width
              ..color = width > 20 ? ink : paw,
          );
        }
        c.drawCircle(const Offset(-46, 5), 15, p..color = ink);
        c.drawCircle(const Offset(-46, 5), 12, p..color = paw);
        c.drawCircle(
          const Offset(-46, 7),
          5,
          p..color = const Color(0xfff69097),
        );
      }
      c.restore();
    }
    if (spark) {
      c.drawLine(
        const Offset(57, 149),
        const Offset(24, 93),
        p
          ..strokeWidth = 3
          ..color = gold,
      );
      for (int i = 0; i < 12; i++) {
        final a = i * pi / 6;
        c.drawLine(
          const Offset(24, 93) + Offset.fromDirection(a, 4),
          const Offset(24, 93) +
              Offset.fromDirection(a, 15 + 6 * sin(8 * pi * t.value + i)),
          p
            ..color = i.isEven ? gold : snow
            ..strokeWidth = 2,
        );
      }
    }
    if (b.value < 1 && taps > 0) {
      final v = b.value;
      if (taps.isOdd) {
        c.drawCircle(
          Offset(60 + 128 * v, 140 - 103 * sin(pi * v)),
          12 * (1 - v * .7),
          p..color = Colors.white,
        );
      } else {
        for (int i = 0; i < 20; i++) {
          final o =
              Offset(100, 85 + 65 * v * v) +
              Offset.fromDirection(i * 2.4, 95 * v);
          c.drawCircle(o, 4 * (1 - v), p..color = [gold, red, snow][i % 3]);
        }
      }
    }
    c.restore();
  }
}
