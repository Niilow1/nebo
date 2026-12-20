import '../seasonal/theme.dart';
import '../seasonal/host.dart';
import '../seasonal/sky.dart';
import 'preferences.dart';

import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../domain/weather.dart';

class Sky extends StatefulWidget {
  final Forecast? f;
  const Sky(this.f, {super.key});
  @override
  State<Sky> createState() => _SkyState();
}

class _SkyState extends State<Sky> with SingleTickerProviderStateMixin {
  late final AnimationController anim = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 24),
  );
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final run =
        TickerMode.valuesOf(context).enabled &&
        !MediaQuery.disableAnimationsOf(context) &&
        !SeasonalTheme.isNewYear(
          Preferences.of(context),
          SeasonDate.of(context),
        );
    if (run && !anim.isAnimating) {
      anim.repeat();
    } else if (!run) {
      anim.stop();
    }
  }

  @override
  void dispose() {
    anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.f?.night ?? false, c = widget.f?.code ?? 0;
    final h =
        int.tryParse(widget.f?.now['time']?.substring(11, 13) ?? '') ?? 12;
    final colors = n
        ? [0xff111934, 0xff35437a, 0xff3f416c]
        : rain(c)
        ? [0xff344a67, 0xff637f97, 0xffc7d7de]
        : snow(c)
        ? [0xff466889, 0xff91b7d1, 0xffdeedf6]
        : c >= 3
        ? [0xff486582, 0xff7299b4, 0xffcadce9]
        : h < 8 || h >= 18
        ? [0xff515799, 0xffc98189, 0xffffcea5]
        : [0xff1464bd, 0xff479ee6, 0xffb7e5fc];
    final winter = SeasonalTheme.isNewYear(
      Preferences.of(context),
      SeasonDate.of(context),
    );
    return Stack(
      fit: StackFit.expand,
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 900),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: colors.map(Color.new).toList(),
            ),
          ),
          child: winter
              ? null
              : RepaintBoundary(
                  child: CustomPaint(painter: Atmosphere(anim, n, c)),
                ),
        ),
        if (winter) WinterSky(widget.f),
      ],
    );
  }
}

class Atmosphere extends CustomPainter {
  final Animation<double> a;
  final bool night;
  final int code;
  Atmosphere(this.a, this.night, this.code) : super(repaint: a);
  @override
  bool shouldRepaint(Atmosphere old) => night != old.night || code != old.code;
  @override
  void paint(Canvas canvas, Size s) {
    final r = Random(72), p = Paint(), t = a.value, w = s.width, h = s.height;
    if (night) {
      for (int i = 0; i < 80; i++) {
        p.color = Colors.white.withValues(
          alpha: .5 + .35 * sin(t * 4 * pi + i),
        );
        canvas.drawCircle(
          Offset(r.nextDouble() * w, r.nextDouble() * h * .6),
          .5 + r.nextDouble(),
          p,
        );
      }
    } else if (code <= 2) {
      final pos = Offset(w * .86, h * .2 + sin(t * 2 * pi) * 8);
      canvas.drawCircle(
        pos,
        170,
        Paint()
          ..shader = const RadialGradient(
            colors: [Color(0xaaffdf87), Color(0x00fff2bd)],
          ).createShader(Rect.fromCircle(center: pos, radius: 170)),
      );
      canvas.drawCircle(
        pos,
        36 + 3 * sin(t * 4 * pi),
        p..color = const Color(0x99fff2bc),
      );
    }
    if (code > 0) {
      for (int i = 0; i < 6; i++) {
        final x = (r.nextDouble() + t) % 1 * (w + 340) - 170,
            y = h * (.12 + r.nextDouble() * .42);
        p
          ..color = Colors.white.withValues(alpha: night ? 0.05 : 0.12)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14);
        for (int j = -1; j < 2; j++) {
          canvas.drawOval(
            Rect.fromCenter(
              center: Offset(x + 54 * j, y + j.abs() * 17),
              width: 152,
              height: 92,
            ),
            p,
          );
        }
      }
    }
    p
      ..maskFilter = null
      ..color = Colors.white54
      ..strokeWidth = 1.3;
    if (rain(code) || snow(code)) {
      for (int i = 0; i < 90; i++) {
        final b = snow(code);
        final pos = Offset(
          r.nextDouble() * w + sin(i + t * 4 * pi) * 12,
          (r.nextDouble() + t * (b ? 2 : 14)) % 1 * h,
        );
        if (b) {
          canvas.drawCircle(pos, 1 + r.nextDouble() * 2, p);
        } else {
          canvas.drawLine(pos, pos + const Offset(-3, 13), p);
        }
      }
    }
  }
}