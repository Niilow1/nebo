import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../domain/weather.dart';
import '../domain/outlook.dart';
import '../domain/moon.dart';
import '../data/hydrology.dart';
import '../l10n/hour_ru.dart';
import '../l10n/ru.dart';
import '../l10n/more.dart';
import 'preferences.dart';
import 'forecast.dart';
import 'glass.dart';
import 'sky.dart';
import 'lunar.dart';

// Each lazy row has its own viewport. A single controller mirrors the active
// position and supplies its offset to rows that enter the vertical viewport.
class HourController extends ScrollController {
  final ValueChanged<double> onScroll;
  HourController(this.onScroll) : super(keepScrollOffset: false);
  final listeners = <ScrollPosition, VoidCallback>{};
  bool moving = false;
  double x = 0;
  @override
  ScrollPosition createScrollPosition(
    ScrollPhysics physics,
    ScrollContext context,
    ScrollPosition? oldPosition,
  ) => ScrollPositionWithSingleContext(
    physics: physics,
    context: context,
    initialPixels: x,
    keepScrollOffset: false,
    oldPosition: oldPosition,
  );
  @override
  void attach(ScrollPosition position) {
    super.attach(position);
    void sync() {
      if (moving || !position.hasContentDimensions) return;
      moving = true;
      try {
        x = position.pixels.clamp(0.0, position.maxScrollExtent);
        for (final p in positions) {
          if (p != position && p.hasContentDimensions && p.pixels != x) {
            p.jumpTo(x);
          }
        }
        onScroll(x);
      } finally {
        moving = false;
      }
    }

    listeners[position] = sync;
    position.addListener(sync);
  }

  @override
  void detach(ScrollPosition position) {
    position.removeListener(listeners.remove(position)!);
    super.detach(position);
  }
}

class DayView extends StatefulWidget {
  final City city;
  final Forecast f;
  final int day;
  const DayView(this.city, this.f, this.day, {super.key});
  @override
  State<DayView> createState() => _DayState();
}

class _DayState extends State<DayView> with WidgetsBindingObserver {
  Timer? boundary;
  int revision = 0;
  bool resetHours = true;
  late String currentHour;

  void updateHour() {
    final cityNow = DateTime.now().toUtc().add(Duration(seconds: zone));
    currentHour = cityNow.toIso8601String().substring(0, 13);
    final next = DateTime.utc(
      cityNow.year,
      cityNow.month,
      cityNow.day,
      cityNow.hour + 1,
    );
    boundary?.cancel();
    boundary = Timer(next.difference(cityNow), () {
      if (mounted) setState(updateHour);
    });
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    updateHour();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      setState(updateHour);
    } else {
      boundary?.cancel();
    }
  }

  late int day = widget.day;
  int tab = 1;
  late final hours = HourController(followHours);
  double columnWidth = 0;
  late final times = (h['time'] as List).cast<String>();
  late final dayForHour = [
    for (final time in times)
      (d['time'] as List).indexOf(time.substring(0, 10)),
  ];
  // The leftmost column's centre determines which date owns the viewport.
  void followHours(double offset) {
    if (!mounted || resetHours || tab != 1 || columnWidth <= 0 || times.isEmpty) {
      return;
    }
    final index = (offset / columnWidth).round().clamp(0, times.length - 1);
    final next = dayForHour[index];
    if (next < 0 || next == day) return;
    setState(() => day = next);
    revealDay(next);
  }

  late final chips = ScrollController(
    initialScrollOffset: max(0, min(day, 9) - 1) * 88.0,
  );
  late final magnetic = loadKp();
  Future<Snapshot?> loadKp() async {
    try {
      return await (await localData()).kp();
    } catch (_) {
      return null;
    }
  }

  Forecast get f => widget.f;
  Json get d => f.daily;
  Json get h => f.hourly;
  DateTime get date => DateTime.parse('${d["time"][day]}T00:00Z');
  int get zone => f.raw['utc_offset_seconds'] ?? 0;
  int get count => (d['time'] as List).length;
  @override
  void dispose() {
    boundary?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    hours.dispose();
    chips.dispose();
    super.dispose();
  }

  String label(int i) {
    final t = DateTime.parse(d['time'][i]);
    return '${HourRu.days[t.weekday - 1]}, ${t.day}';
  }

  String title(int k) {
    final o = Preferences.of(context);
    return HourRu.metrics[k] +
        switch (k) {
          1 => ', ${o.windUnit}',
          3 => ', ${o.pressureUnit}',
          _ => '',
        };
  }

  void choose(int i) {
    setState(() {
      updateHour();
      resetHours = true;
      revision++;
      day = i;
      tab = 1;
    });
    revealDay(i);
  }

  void revealDay(int i) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || day != i || !chips.hasClients) return;
      chips.animateTo(
        (min(i, 9) * 88.0 - chips.position.viewportDimension / 2 + 44).clamp(
          0.0,
          chips.position.maxScrollExtent,
        ),
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final o = Preferences.of(context);
    final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
    final available =
        MediaQuery.sizeOf(context).width -
        MediaQuery.paddingOf(context).horizontal -
        20;
    final width =
        available / max(1, (available / (91 * max(1.0, scale))).floor());
    final active = times.indexWhere((time) => time.startsWith(currentHour));
    if (columnWidth != 0 && columnWidth != width && !resetHours) {
      hours.x = hours.x / columnWidth * width;
      revision++;
    }
    columnWidth = width;
    if (resetHours) {
      // Start all lazy strips at the same column, including the first frame.
      final first = active >= 0 && dayForHour[active] == day
          ? active
          : dayForHour.indexOf(day);
      hours.x = (width * max(0, first)).clamp(
        0.0,
        max(0.0, width * times.length - available),
      );
      resetHours = false;
    }
    final start = max(0, day - 9);
    Widget strip(int k, double height) => SizedBox(
      key: ValueKey((revision, k)),
      height: height * max(1.0, scale),
      child: ListView.builder(
        key: ValueKey('strip$k'),
        primary: false,
        controller: hours,
        physics: const ClampingScrollPhysics(),
        scrollDirection: Axis.horizontal,
        itemExtent: width,
        itemCount: times.length,
        itemBuilder: (_, i) => cell(k, i, i == active),
      ),
    );
    final bg = Theme.of(context);
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          Sky(f),
          SafeArea(
            child: GlassScene(
              light: true,
              cold: f.temp < 5,
              child: Theme(
                data: ThemeData(
                  brightness: Brightness.light,
                  fontFamily: const bool.fromEnvironment('PREVIEW')
                      ? 'Roboto'
                      : null,
                ),
                child: Column(
                  children: [
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        const BackButton(color: Colors.white),
                        Expanded(
                          child: Text(
                            HourRu.title,
                            style: bg.textTheme.titleLarge?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (f.offline)
                          const Padding(
                            padding: EdgeInsets.only(right: 12),
                            child: Icon(Icons.cloud_off, color: Colors.white),
                          ),
                      ],
                    ),
                    Container(
                      margin: const EdgeInsets.fromLTRB(10, 0, 10, 8),
                      decoration: BoxDecoration(
                        color: const Color(0xffeff2f8),
                        borderRadius: BorderRadius.circular(26),
                      ),
                      child: Row(
                        children: [
                          for (int i = 0; i < 3; i++)
                            Expanded(
                              child: InkWell(
                                onTap: () {
                                  if (i == 1) {
                                    choose(day);
                                  } else {
                                    setState(() => tab = i);
                                  }
                                },
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 200),
                                  alignment: Alignment.center,
                                  height: 44,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: tab == i
                                        ? const Color(0xff242738)
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(24),
                                  ),
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      HourRu.tabs[i],
                                      style: TextStyle(
                                        color: tab == i
                                            ? Colors.white
                                            : Colors.black87,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 15,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (tab == 1) ...[
                      SizedBox(
                        height: 44,
                        child: ListView.builder(
                          controller: chips,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          scrollDirection: Axis.horizontal,
                          itemExtent: 88,
                          itemCount: min(10, count - start),
                          itemBuilder: (_, j) {
                            final i = j + start;
                            return GestureDetector(
                              key: ValueKey(
                                day == i ? "selected-day-$i" : "day-$i",
                              ),
                              onTap: () => choose(i),
                              child: Container(
                                alignment: Alignment.center,
                                margin: const EdgeInsets.only(right: 6),
                                decoration: BoxDecoration(
                                  color: day == i
                                      ? const Color(0xff242738)
                                      : const Color(0xffeceff5),
                                  border: Border.all(color: Colors.white54),
                                  borderRadius: BorderRadius.circular(24),
                                ),
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    label(i),
                                    style: TextStyle(
                                      color: day == i
                                          ? Colors.white
                                          : Colors.black87,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      GlassCard(
                        intensity: 0,
                        radius: 19,
                        padding: EdgeInsets.zero,
                        margin: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        child: strip(-1, 42),
                      ),
                      Expanded(
                        child: ListView.builder(
                          key: const ValueKey('blocks'),
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          itemCount: 9,
                          itemBuilder: (_, k) {
                            if (k == 8) return field();
                            return GlassCard(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              margin: const EdgeInsets.only(bottom: 10),
                              child: k == 6
                                  ? sun()
                                  : k == 7
                                  ? moon()
                                  : Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        Padding(
                                          padding: const EdgeInsets.fromLTRB(
                                            16,
                                            0,
                                            12,
                                            10,
                                          ),
                                          child: Text(title(k), style: bold),
                                        ),
                                        strip(
                                          k,
                                          k == 0
                                              ? 134
                                              : k == 1
                                              ? 120
                                              : 48,
                                        ),
                                        if (k >= 3)
                                          Padding(
                                            padding: const EdgeInsets.fromLTRB(
                                              14,
                                              10,
                                              14,
                                              0,
                                            ),
                                            child: FilledButton.tonal(
                                              onPressed: () =>
                                                  chart(k, hoursFor(f, day)),
                                              style: FilledButton.styleFrom(
                                                backgroundColor: const Color(
                                                  0xffe6e9ef,
                                                ),
                                                foregroundColor: Colors.black87,
                                              ),
                                              child: const Row(
                                                mainAxisAlignment:
                                                    MainAxisAlignment.center,
                                                children: [
                                                  Text(HourRu.graph),
                                                  Icon(Icons.chevron_right),
                                                ],
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                            );
                          },
                        ),
                      ),
                    ] else
                      Expanded(
                        child: ListView.builder(
                          key: ValueKey(tab),
                          padding: const EdgeInsets.all(10),
                          itemCount: min(count, tab == 0 ? 10 : 14),
                          itemBuilder: (_, i) => GlassCard(
                            intensity: 0,
                            padding: EdgeInsets.zero,
                            margin: const EdgeInsets.only(bottom: 8),
                            child: ListTile(
                              onTap: () => choose(i),
                              leading: symbol(d['weather_code'][i], false, 28),
                              title: Text(
                                '${label(i)} ${HourRu.months[DateTime.parse(d["time"][i]).month - 1]}',
                              ),
                              subtitle: Text(Ru.weather(d['weather_code'][i])),
                              trailing: Text(
                                '${o.degree(d["temperature_2m_min"][i])}  /  ${o.degree(d["temperature_2m_max"][i])}',
                                style: bold,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  num? value(String name, int i) {
    final a = h[name];
    return a is List && i < a.length ? a[i] as num? : null;
  }

  Widget cell(int k, int i, bool current) {
    final o = Preferences.of(context);
    final v = k < 0 ? null : value(HourRu.fields[k], i);
    final dir = value('wind_direction_10m', i),
        gust = value('wind_gusts_10m', i);
    final warn =
        v != null &&
        (k == 3 && (v * .75006 < 750 || v * .75006 > 765) ||
            k == 4 && v < 1000);
    String number(num? x) => x == null
        ? '—'
        : x
              .toStringAsFixed(1)
              .replaceFirst(RegExp(r'\.0$'), '')
              .replaceFirst('.', ',');
    final text = v == null
        ? '—'
        : switch (k) {
            1 => number(o.speed(v)),
            3 => o.barometer(v).toStringAsFixed(o.pressure == 3 ? 2 : 0),
            4 =>
              v < 1000
                  ? '${v.round()} ${HourRu.meters}'
                  : '${number(v / 1000)} ${More.km}',
            5 => max(0, v.round()).toString(),
            _ => v.round().toString(),
          };
    final code = value('weather_code', i);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: current && k < 0
            ? const Color(0xffffd45b)
            : warn
            ? const Color(0xffffe8a4)
            : current
            ? const Color(0x66ffdf72)
            : null,
        border: Border(
          left: i > 0 && dayForHour[i] != dayForHour[i - 1]
              ? const BorderSide(color: Color(0x80505e80), width: 2)
              : BorderSide.none,
          right: const BorderSide(color: Colors.black12, width: .6),
        ),
      ),
      child: Center(
        child: k < 0
            ? Text(
                h['time'][i].substring(11),
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                ),
              )
            : k == 0
            ? Column(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  if (code != null)
                    symbol(code.toInt(), value('is_day', i) == 0, 30),
                  Text(
                    o.degree(v),
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(HourRu.feels, style: TextStyle(fontSize: 13)),
                  ),
                  Text(
                    o.degree(
                      value('apparent_temperature', i) ??
                          (i == f.start ? f.now['apparent_temperature'] : null),
                    ),
                    style: bold,
                  ),
                ],
              )
            : k == 1
            ? Column(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  Text(text, style: bold),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (dir != null && v != 0) ...[
                        Transform.rotate(
                          angle: (dir + 180) * pi / 180,
                          child: const Icon(
                            Icons.navigation_outlined,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Text(HourRu.directions[(dir / 45).round() % 8]),
                      ] else
                        Text(v == 0 ? HourRu.calm : '—'),
                    ],
                  ),
                  const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(HourRu.gust, style: TextStyle(fontSize: 13)),
                  ),
                  Text(gust == null ? '—' : number(o.speed(gust)), style: bold),
                ],
              )
            : FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(text, style: bold),
              ),
      ),
    );
  }

  void chart(int k, List<int> ids) {
    final o = Preferences.of(context);
    final data = <double?>[
      for (final i in ids)
        switch (value(HourRu.fields[k], i)) {
          null => null,
          final v =>
            k == 3
                ? o.barometer(v)
                : k == 4
                ? v / 1000
                : max(0, v.round()).toDouble(),
        },
    ];
    final name = title(k) + (k == 4 ? ', ${More.km}' : '');
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(name, style: bold),
              const SizedBox(height: 18),
              if (data.whereType<double>().isEmpty)
                const Text(More.no)
              else
                SizedBox(
                  height: 180,
                  width: double.infinity,
                  child: CustomPaint(
                    painter: _Chart(
                      data,
                      Theme.of(ctx).colorScheme.onSurface,
                      k == 3 && o.pressure == 3
                          ? 2
                          : k == 4
                          ? 1
                          : 0,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget sun() {
    final a = d['sunrise'][day],
        b = d['sunset'][day],
        secs = d['daylight_duration']?[day];
    final length = secs is num
        ? Duration(seconds: secs.round())
        : daylight(f, day);
    return Column(
      children: [
        Text(
          length == null
              ? HourRu.sun
              : '${HourRu.sun}  ${length.inHours} ${HourRu.hour} ${length.inMinutes % 60} ${HourRu.minute}',
          style: bold,
          textAlign: TextAlign.center,
        ),
        if (a == null || b == null)
          const Text(Ru.polar)
        else
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Column(
              children: [
                SizedBox(
                  width: double.infinity,
                  height: 98,
                  child: CustomPaint(
                    painter: Arc(
                      DateTime.parse(a),
                      DateTime.parse(b),
                      DateTime.now()
                          .toUtc()
                          .add(Duration(seconds: zone))
                          .copyWith(isUtc: false),
                    ),
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.arrow_upward_rounded),
                        Text(a.substring(11), style: bold),
                      ],
                    ),
                    Row(
                      children: [
                        const Icon(Icons.arrow_downward_rounded),
                        Text(b.substring(11), style: bold),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        const Divider(),
        WaterTile(widget.city, key: ValueKey(widget.city.id)),
      ],
    );
  }

  Widget moon() {
    final p = phase(date.add(Duration(seconds: 43200 - zone)));
    return ListTile(
      leading: moonIcon(p),
      title: const Text(More.moon),
      subtitle: Text(moonLabel(p), style: bold),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: Colors.transparent,
        builder: (_) => Calendar(widget.city, f, initial: date),
      ),
    );
  }

  Widget field() => FutureBuilder<Snapshot?>(
    future: magnetic,
    builder: (_, s) {
      final values = s.data == null
          ? <double>[]
          : kpFor(s.data!.data, date, zone);
      if (values.isEmpty) return const SizedBox.shrink();
      final lo = values.reduce(min).round(), hi = values.reduce(max).round();
      final color = Color.lerp(Colors.green, Colors.red, hi / 9)!;
      return GlassCard(
        margin: const EdgeInsets.only(bottom: 16),
        child: Row(
          children: [
            SizedBox.square(
              dimension: 64,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  SizedBox.expand(
                    child: CircularProgressIndicator(
                      value: hi / 9,
                      color: color,
                      backgroundColor: color.withValues(alpha: .28),
                      strokeWidth: 6,
                    ),
                  ),
                  Text(lo == hi ? '$hi' : '$lo–$hi', style: bold),
                ],
              ),
            ),
            const SizedBox(width: 20),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(HourRu.magnet, style: bold),
                  Text(
                    HourRu.states[hi < 4
                        ? 0
                        : hi < 5
                        ? 1
                        : hi < 6
                        ? 2
                        : 3],
                  ),
                  Text(
                    HourRu.source + (s.data!.stale ? ' · ${HourRu.saved}' : ''),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    },
  );
}

class _Chart extends CustomPainter {
  final List<double?> data;
  final Color ink;
  final int digits;
  _Chart(this.data, this.ink, this.digits);
  @override
  bool shouldRepaint(_Chart old) => true;
  @override
  void paint(Canvas c, Size s) {
    final values = data.whereType<double>(),
        low = values.reduce(min),
        high = values.reduce(max);
    final paint = Paint()
      ..color = Colors.blue
      ..strokeWidth = 2.5;
    void label(String t, double x, double y) {
      final p = TextPainter(
        text: TextSpan(
          text: t,
          style: TextStyle(color: ink, fontSize: 13, fontFamily: 'Roboto'),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      p.paint(
        c,
        Offset((x - p.width / 2).clamp(0.0, max(0.0, s.width - p.width)), y),
      );
      p.dispose();
    }

    Offset? prev;
    for (int i = 0; i < data.length; i++) {
      final x = 12 + (s.width - 24) * i / max(1, data.length - 1), v = data[i];
      final show = i % 6 == 0 || i == data.length - 1;
      if (show) label('${i.toString().padLeft(2, '0')}:00', x, s.height - 20);
      if (v == null) {
        prev = null;
        continue;
      }
      final point = Offset(
        x,
        s.height - 38 - (s.height - 68) * (v - low) / max(.001, high - low),
      );
      if (prev != null) c.drawLine(prev, point, paint);
      c.drawCircle(point, 2.7, paint);
      if (show) label(v.toStringAsFixed(digits), x, point.dy - 22);
      prev = point;
    }
  }
}