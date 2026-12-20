import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:sensors_plus/sensors_plus.dart';

import '../domain/weather.dart';

const blue = Color(0xff101c49),
    violet = Color(0xff39245e),
    gold = Color(0xffffd681);
void star(Canvas c, Offset center, double r, Paint p) {
  final path = Path();
  for (int i = 0; i < 10; i++) {
    final a = pi * i / 5 - pi / 2,
        v = center + Offset.fromDirection(a, i.isEven ? r : r * .44);
    if (i == 0) {
      path.moveTo(v.dx, v.dy);
    } else {
      path.lineTo(v.dx, v.dy);
    }
  }
  c.drawPath(path..close(), p);
}

void fir(Canvas c, double x, double y, double h, Color color) {
  final path = Path()..moveTo(x, y - h);
  for (final d in [1, -1]) {
    for (int j = 1; j <= 4; j++) {
      final k = d == 1 ? j : 5 - j;
      final outer = Offset(x + d * h * (.10 + k * .05), y - h + k * h * .25);
      final inner = Offset(
        x + d * h * (k - 1) * .046,
        y - h + (k - 1) * h * .25,
      );
      if (d == 1) {
        path.lineTo(inner.dx, inner.dy);
        path.lineTo(outer.dx, outer.dy);
      } else {
        path.lineTo(outer.dx, outer.dy);
        path.lineTo(inner.dx, inner.dy);
      }
    }
  }
  c.drawPath(path..close(), Paint()..color = color);
}

class WinterSky extends StatefulWidget {
  static Stream<UserAccelerometerEvent> Function()? sensor;
  static void enableMotion() {
    sensor = () => userAccelerometerEventStream(
      samplingPeriod: const Duration(milliseconds: 100),
    );
  }

  final Forecast? forecast;
  final bool intro;
  const WinterSky(this.forecast, {super.key, this.intro = false});
  @override
  State<WinterSky> createState() => _WinterSkyState();
}

class _WinterSkyState extends State<WinterSky>
    with SingleTickerProviderStateMixin {
  late final anim = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 24),
  );
  StreamSubscription<UserAccelerometerEvent>? sub;
  Timer? timer;
  bool storm = false;
  int last = 0;
  void motion(UserAccelerometerEvent e) {
    final mag = e.x * e.x + e.y * e.y + e.z * e.z;
    if (!mounted || mag < 155 || storm) return;
    final ms = e.timestamp.millisecondsSinceEpoch;
    if (ms - last < 90) return;
    if (last != 0 && ms - last < 640) {
      setState(() => storm = true);
      timer = Timer(const Duration(seconds: 4), () {
        if (mounted) setState(() => storm = false);
      });
    }
    last = ms;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final run =
        TickerMode.valuesOf(context).enabled &&
        !MediaQuery.disableAnimationsOf(context);
    if (run) {
      if (!anim.isAnimating) anim.repeat();
      if (!widget.intro) {
        sub ??= WinterSky.sensor?.call().listen(
          motion,
          onError: (_) {},
          cancelOnError: true,
        );
      }
    } else {
      anim.stop();
      sub?.cancel();
      sub = null;
      timer?.cancel();
      last = 0;
      storm = false;
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    sub?.cancel();
    anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final f = widget.forecast;
    final density = storm
        ? 128
        : f == null
        ? 32
        : snow(f.code) || f.temp <= 0
        ? 68
        : f.temp >= 28
        ? 13
        : 32;
    return IgnorePointer(
      child: Stack(
        fit: StackFit.expand,
        children: [
          RepaintBoundary(
            child: CustomPaint(
              painter: Forest(widget.intro || f?.night == true),
            ),
          ),
          RepaintBoundary(
            child: CustomPaint(
              painter: Flakes(
                anim,
                density,
                storm,
                f != null && rain(f.code),
                MediaQuery.paddingOf(context).top,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class Forest extends CustomPainter {
  final bool night;
  Forest(this.night);
  @override
  bool shouldRepaint(Forest old) => night != old.night;
  @override
  void paint(Canvas c, Size s) {
    final w = s.width, h = s.height, rect = Offset.zero & s;
    c.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: night
              ? [
                  const Color(0xfa071437),
                  const Color(0xd0251957),
                  const Color(0xeb1c2459),
                ]
              : [
                  const Color(0xef122857),
                  const Color(0xb22b2460),
                  const Color(0xf0262755),
                ],
        ).createShader(rect),
    );
    if (night) {
      for (int i = 0; i < 3; i++) {
        final y = h * .15 + i * 19;
        final path = Path()
          ..moveTo(0, y)
          ..cubicTo(w * .31, y - 90, w * .58, y + 137, w, y - 55)
          ..lineTo(w, y + 85)
          ..cubicTo(w * .63, y + 190, w * .3, y - 15, 0, y + 95)
          ..close();
        c.drawPath(
          path,
          Paint()
            ..shader = const LinearGradient(
              colors: [
                Color(0x0038eabb),
                Color(0x303ae9ca),
                Color(0x189d88ff),
                Color(0x0038eabb),
              ],
            ).createShader(rect),
        );
      }
    }
    final random = Random(81);
    for (int j = 0; j < 2; j++) {
      for (double x = -10; x < w + 45; x += 28 + random.nextDouble() * 30) {
        fir(
          c,
          x,
          h + 5,
          40 + random.nextDouble() * 85 + j * 18,
          j == 0 ? const Color(0xff27356b) : const Color(0xff0a193b),
        );
      }
    }
  }
}

class Flakes extends CustomPainter {
  final Animation<double> t;
  final int count;
  final bool storm, wet;
  final double inset;
  static final seeds = List.generate(128, (i) {
    final r = Random(i * 7);
    return (r.nextDouble(), r.nextDouble(), r.nextDouble(), r.nextInt(3) + 1);
  });
  Flakes(this.t, this.count, this.storm, this.wet, this.inset)
    : super(repaint: t);
  @override
  bool shouldRepaint(Flakes old) =>
      old.wet != wet ||
      old.count != count ||
      old.inset != inset ||
      old.storm != storm;
  @override
  void paint(Canvas c, Size s) {
    final p = Paint(), w = s.width, h = s.height, a = t.value;
    for (int i = 0; i < count; i++) {
      final seed = seeds[i],
          x =
              (seed.$1 * w +
                  sin(a * pi * 4 + i) * 12 +
                  (storm ? a * 8 * w : 0)) %
              w,
          y = (seed.$2 + a * seed.$4 * (storm ? 3 : 1)) % 1 * h;
      p.color = seed.$3 > .7
          ? const Color(0x74ffffff)
          : const Color(0x43ffffff);
      c.drawCircle(Offset(x, y), .6 + seed.$3 * 1.65, p);
    }
    if (wet) {
      p
        ..color = const Color(0x44aacffc)
        ..strokeWidth = 1.3;
      for (int i = 0; i < 32; i++) {
        final v = seeds[90 + i];
        final at = Offset(w * v.$2, h * ((v.$1 + a * 13) % 1));
        c.drawLine(at, at + const Offset(-2, 10), p);
      }
    }
    final y = inset + 2;
    final cord = Path()..moveTo(0, y);
    for (int i = 0; i < 3; i++) {
      cord.relativeQuadraticBezierTo(w / 6, 24, w / 3, 0);
    }
    c.drawPath(
      cord,
      p
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1
        ..color = const Color(0x99dbb178),
    );
    p.style = PaintingStyle.fill;
    for (int i = 0; i < 18; i++) {
      final f = (i + .5) / 18, x = w * f, k = (f * 3) % 1;
      final point = Offset(x, y + 48 * k * (1 - k) + 2);
      final glow = .5 + .5 * sin(a * 16 * pi + i);
      c.drawCircle(
        point,
        6 + glow * 4,
        p..color = gold.withValues(alpha: .07 + .08 * glow),
      );
      c.drawCircle(
        point,
        3,
        p
          ..color = Color.lerp(
            const Color(0xfff49942),
            const Color(0xfffff2ba),
            glow,
          )!,
      );
    }
  }
}
