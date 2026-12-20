import 'glass.dart';
import '../seasonal/theme.dart';
import '../seasonal/host.dart';
import '../seasonal/cards.dart';
import 'preferences.dart';
import 'atlas.dart';
import '../l10n/settings_ru.dart';
import 'details.dart';

import 'dart:math';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:share_plus/share_plus.dart';

import '../domain/weather.dart';
import '../l10n/ru.dart';
import '../domain/mascot.dart';
import 'buddy.dart';

String deg(num? x) => x == null ? '—' : '${x.round()}°';
Widget symbol(int code, [bool night = false, double size = 30]) {
  final icon = code == 0
      ? (night ? Icons.nightlight_round : Icons.wb_sunny_rounded)
      : code <= 2
      ? Icons.cloud_queue_rounded
      : code == 3
      ? Icons.cloud_outlined
      : code <= 48
      ? Icons.foggy
      : code >= 95
      ? Icons.thunderstorm_outlined
      : snow(code)
      ? Icons.ac_unit
      : Icons.water_drop_outlined;
  return Builder(
    builder: (c) => Icon(
      icon,
      size: size,
      semanticLabel: Ru.weather(code),
      color: code == 0
          ? Colors.amber
          : size > 40
          ? Colors.white
          : IconTheme.of(c).color,
    ),
  );
}

const bold = TextStyle(fontSize: 18, fontWeight: FontWeight.w700);

class Report extends StatefulWidget {
  final City city;
  final Forecast f;
  final Occasion? surprise;
  const Report(this.city, this.f, {this.surprise, super.key});
  @override
  State<Report> createState() => _ReportState();
}

class _ReportState extends State<Report> {
  final card = GlobalKey();
  Future<void> share() async {
    try {
      final box =
          card.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image = await box.toImage(pixelRatio: 3);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (bytes == null || !mounted) return;
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(bytes.buffer.asUint8List(), mimeType: 'image/png'),
          ],
          fileNameOverrides: ['sky.png'],
          sharePositionOrigin: box.localToGlobal(Offset.zero) & box.size,
        ),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text(Ru.error)));
      }
    }
  }

  Widget panel(String title, List<Widget> children) => GlassCard(
    margin: const EdgeInsets.only(bottom: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: bold),
        const SizedBox(height: 14),
        ...children,
      ],
    ),
  );
  @override
  Widget build(BuildContext context) {
    final f = widget.f, d = f.daily, h = f.hourly, n = f.now, k = f.start;
    final o = Preferences.of(context);
    String deg(num? x) => o.degree(x);
    final metrics = {
      Ru.wind: o.windText(n['wind_speed_10m']),
      Ru.humidity: '${n['relative_humidity_2m']}%',
      Ru.pressure: o.pressureText(n['surface_pressure']),
      Ru.uv: '${h['uv_index'][k] ?? '—'}',
    };
    final winter = SeasonalTheme.isNewYear(o, SeasonDate.of(context));
    final quote = dailyQuote(f);
    final time = n['time'] as String;
    final low = (d['temperature_2m_min'] as List)
            .take(7)
            .cast<num>()
            .reduce(min),
        high = (d['temperature_2m_max'] as List)
            .take(7)
            .cast<num>()
            .reduce(max);
    return GlassScene(
      light: !winter && !f.night,
      cold: f.temp < 5,
      child: Builder(
        builder: (context) => ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            14,
            12,
            14,
            MediaQuery.paddingOf(context).bottom + 26,
          ),
          children: [
            DefaultTextStyle.merge(
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                shadows: [Shadow(color: Colors.black26, blurRadius: 6)],
              ),
              child: Column(
                children: [
                  Text(
                    f.offline
                        ? '${Ru.cached} · ${time.replaceFirst('T', ' ')}'
                        : '${Ru.updated} · ${time.substring(11)}',
                    style: const TextStyle(fontSize: 13),
                  ),
                  FittedBox(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 500),
                          child: Text(
                            o.degree(f.temp, full: true),
                            key: ValueKey(f.temp),
                            style: const TextStyle(
                              fontSize: 108,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -5,
                              height: 1.25,
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        symbol(f.code, f.night, 58),
                      ],
                    ),
                  ),
                  Text(
                    Ru.weather(f.code),
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text('${Ru.like} ${deg(n['apparent_temperature'])}'),
                  Buddy(f, surprise: widget.surprise),
                  if (o.card('advice'))
                    GlassCard(
                      radius: 50,
                      intensity: 0,
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 7,
                      ),
                      child: Text(Ru.advice(f), textAlign: TextAlign.center),
                    ),
                  if (winter) const Countdown(),
                  if (o.card('metrics'))
                    GlassCard(
                      padding: const EdgeInsets.all(14),
                      child: Wrap(
                        runSpacing: 14,
                        children: [
                          for (final e in metrics.entries)
                            FractionallySizedBox(
                              widthFactor: .5,
                              child: Column(
                                children: [
                                  Text(
                                    e.key,
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: GlassCard.ink(context).withValues(
                                        alpha: winter || f.night ? .70 : .86,
                                      ),
                                    ),
                                  ),
                                  Text(e.value, style: bold),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (o.card('quote') && winter)
              Postcard(widget.city, f, card, share)
            else if (o.card('quote'))
              RepaintBoundary(
                key: card,
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    gradient: const LinearGradient(
                      colors: [Color(0xff253d79), Color(0xff5366ad)],
                    ),
                  ),
                  padding: const EdgeInsets.fromLTRB(18, 10, 10, 18),
                  child: DefaultTextStyle.merge(
                    style: const TextStyle(color: Colors.white),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${Ru.quote}   ·   ${widget.city.name}  ${o.degree(f.temp, full: true)}',
                              ),
                            ),
                            IconButton(
                              style: IconButton.styleFrom(
                                backgroundColor: Colors.amber,
                              ),
                              tooltip: Ru.share,
                              onPressed: share,
                              icon: const Icon(
                                Icons.ios_share_rounded,
                                color: Colors.black,
                              ),
                            ),
                          ],
                        ),
                        Text(
                          '«$quote»',
                          style: const TextStyle(
                            fontSize: 18,
                            height: 1.35,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '${Ru.weather(f.code)}   ·   Open-Meteo',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 12),
            Extras(widget.city, f),
            if (o.card('map'))
              panel(SettingsRu.map, [
                SizedBox(
                  height: 274,
                  child: GestureDetector(
                    onTap: () => openPage(context, Atlas(widget.city)),
                    child: AbsorbPointer(
                      child: Atlas(
                        widget.city,
                        compact: true,
                        key: ValueKey(widget.city.id + time),
                      ),
                    ),
                  ),
                ),
              ]),
            if (o.card('hours'))
              panel(Ru.hours, [
                SizedBox(
                  height: 122 * MediaQuery.textScalerOf(context).scale(1),
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    itemCount: 24,
                    itemBuilder: (_, i) {
                      final j = k + i;
                      return Padding(
                        padding: const EdgeInsets.only(right: 18),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            Text(i == 0 ? Ru.now : h['time'][j].substring(11)),
                            symbol(h['weather_code'][j], h['is_day'][j] == 0),
                            Text(deg(h['temperature_2m'][j]), style: bold),
                            Text(
                              '${h['precipitation_probability'][j] ?? 0}%',
                              style: TextStyle(color: GlassCard.ink(context)),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ]),
            if (o.card('week'))
              panel(Ru.days, [
                for (int i = 0; i < 7; i++)
                  InkWell(
                    onTap: () => openPage(context, DayView(widget.city, f, i)),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: Text(
                              i == 0
                                  ? Ru.today
                                  : i == 1
                                  ? Ru.tomorrow
                                  : Ru.week[DateTime.parse(d['time'][i])
                                            .weekday -
                                        1],
                            ),
                          ),
                          symbol(d['weather_code'][i], false, 22),
                          SizedBox(
                            width: 48,
                            child: Text(
                              '${d['precipitation_probability_max'][i] ?? 0}%',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: GlassCard.ink(context),
                                fontSize: 12,
                              ),
                            ),
                          ),
                          Text(deg(d['temperature_2m_min'][i])),
                          Expanded(
                            flex: 2,
                            child: LayoutBuilder(
                              builder: (_, b) {
                                final scale =
                                    max(0.0, b.maxWidth - 14) /
                                    max(1, high - low);
                                return Container(
                                  margin: EdgeInsets.only(
                                    left:
                                        4.0 +
                                        (d['temperature_2m_min'][i] - low) *
                                            scale,
                                    right:
                                        4.0 +
                                        (high - d['temperature_2m_max'][i]) *
                                            scale,
                                  ),
                                  height: 6,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(6),
                                    gradient: const LinearGradient(
                                      colors: [
                                        Colors.lightBlueAccent,
                                        Colors.orangeAccent,
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                          Text(
                            deg(d['temperature_2m_max'][i]),
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ),
                  ),
              ]),
            if (o.card('plots'))
              for (final wet in [false, true])
                panel(wet ? Ru.rainfall : '${SettingsRu.temp}, ${o.tempUnit}', [
                  SizedBox(
                    height: 134,
                    child: CustomPaint(
                      painter: Plot(
                        List<double>.generate(
                          24,
                          (i) => wet
                              ? (h['precipitation'][k + i] ?? 0).toDouble()
                              : o.temperature(h['temperature_2m'][k + i] ?? 0),
                        ),
                        wet,
                        GlassCard.ink(context),
                      ),
                    ),
                  ),
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    children: [
                      for (int i in [0, 6, 12, 18, 23])
                        Text(
                          h['time'][k + i].substring(11),
                          style: const TextStyle(fontSize: 12),
                        ),
                    ],
                  ),
                ]),
            if (o.card('sun'))
              panel(Ru.sun, [
                if (d['sunrise'][0] == null || d['sunset'][0] == null)
                  const Text(Ru.polar)
                else ...[
                  SizedBox(
                    height: 98,
                    child: CustomPaint(
                      painter: Arc(
                        DateTime.parse(d['sunrise'][0]),
                        DateTime.parse(d['sunset'][0]),
                        DateTime.parse(time),
                      ),
                    ),
                  ),
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    children: [
                      Text('${Ru.rise} ${d['sunrise'][0].substring(11)}'),
                      Text('${Ru.set} ${d['sunset'][0].substring(11)}'),
                    ],
                  ),
                ],
              ]),
            const Center(
              child: Text(
                Ru.source,
                style: TextStyle(
                  color: Colors.white,
                  shadows: [Shadow(color: Colors.black54, blurRadius: 5)],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class Plot extends CustomPainter {
  final List<double> data;
  final bool wet;
  final Color ink;
  Plot(this.data, this.wet, this.ink);
  @override
  bool shouldRepaint(Plot old) => true;
  @override
  void paint(Canvas canvas, Size s) {
    final lo = wet ? 0.0 : data.reduce(min), hi = data.reduce(max);
    final p = Paint()
      ..color = wet ? Colors.lightBlue : Colors.orange
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    final path = Path();
    for (int i = 0; i < 24; i++) {
      final x = 15 + (s.width - 30) * i / 23,
          y =
              s.height -
              10 -
              (s.height - 36) * (data[i] - lo) / max(.1, hi - lo);
      if (wet) {
        if (data[i] > 0) {
          canvas.drawRRect(
            RRect.fromLTRBR(
              x - 3,
              y,
              x + 3,
              s.height - 9,
              const Radius.circular(3),
            ),
            p,
          );
        }
      } else if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
      if (i % 6 == 0 ||
          i == 23 ||
          wet &&
              data[i] == hi &&
              hi > 0 &&
              i == data.indexOf(hi) &&
              i % 6 >= 3 &&
              i % 6 <= 3 &&
              i < 21) {
        final t = TextPainter(
          text: TextSpan(
            text: wet ? data[i].toStringAsFixed(1) : deg(data[i]),
            style: TextStyle(
              fontFamily: const bool.fromEnvironment("PREVIEW")
                  ? "Roboto"
                  : null,
              color: ink,
              fontSize: 12,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        t.paint(canvas, Offset(x - t.width / 2, y - 22));
      }
    }
    canvas.drawPath(path, p..style = PaintingStyle.stroke);
  }
}

class Arc extends CustomPainter {
  final DateTime rise, set, now;
  Arc(this.rise, this.set, this.now);
  @override
  bool shouldRepaint(Arc old) => true;
  @override
  void paint(Canvas c, Size s) {
    Offset pos(double x) =>
        Offset(12 + (s.width - 24) * x, s.height - 14 - 68 * sin(pi * x));
    final path = Path()..moveTo(pos(0).dx, pos(0).dy);
    for (int i = 1; i <= 100; i++) {
      final pt = pos(i / 100);
      path.lineTo(pt.dx, pt.dy);
    }
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xffedab17);
    final ratio = set.isAfter(rise)
        ? (now.difference(rise).inSeconds / set.difference(rise).inSeconds)
              .clamp(0.0, 1.0)
        : 0.0;
    final curve = path.computeMetrics().first;
    final split = ratio * curve.length;
    c.drawPath(curve.extractPath(0, split), line);
    for (double x = split; x < curve.length; x += 12) {
      c.drawPath(curve.extractPath(x, min(x + 5, curve.length)), line);
    }
    if (now.isBefore(rise) || now.isAfter(set) || !set.isAfter(rise)) return;
    final point = pos(
      now.difference(rise).inSeconds / set.difference(rise).inSeconds,
    );
    c.drawCircle(
      point,
      15,
      Paint()..color = Colors.amber.withValues(alpha: .3),
    );
    c.drawCircle(point, 9, Paint()..color = Colors.orange);
  }
}
