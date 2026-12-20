import 'dart:convert';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../domain/weather.dart';
import '../domain/moon.dart';
import '../data/hydrology.dart';
import '../domain/water.dart';
import '../l10n/hour_ru.dart';
import '../l10n/more.dart';
import 'glass.dart';
import 'preferences.dart';

class LunarWater extends StatefulWidget {
  final City city;
  final Forecast f;
  const LunarWater(this.city, this.f, {super.key});
  @override
  State<LunarWater> createState() => _Water();
}

class _Water extends State<LunarWater> {
  @override
  Widget build(BuildContext context) => GlassCard(
    margin: const EdgeInsets.only(bottom: 12),
    padding: EdgeInsets.zero,
    child: Column(
      children: [
        ListTile(
          leading: const Icon(Icons.nightlight_outlined),
          title: const Text(More.moon),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => showModalBottomSheet<void>(
            context: context,
            isScrollControlled: true,
            useSafeArea: true,
            backgroundColor: Colors.transparent,
            builder: (_) => Calendar(widget.city, widget.f),
          ),
        ),
        WaterTile(widget.city, key: ValueKey(widget.city.id)),
      ],
    ),
  );
}

class WaterTile extends StatefulWidget {
  final City city;
  const WaterTile(this.city, {super.key});
  @override
  State<WaterTile> createState() => _Tile();
}

class _Tile extends State<WaterTile> with WidgetsBindingObserver {
  late Future<Snapshot> future = load();
  Snapshot? previous;
  Future<Snapshot> load() async {
    final db = await localData();
    if (!mounted) throw StateError('disposed');
    final raw = db.store.getString('water7.${widget.city.id}');
    if (raw != null) {
      final Json data = jsonDecode(raw);
      if (DateTime.now().millisecondsSinceEpoch - data['at'] >= 10800000) {
        setState(() => previous = (data: data, stale: true));
      }
    }
    return db.reading(widget.city);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) setState(() => future = load());
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Snapshot>(
    future: future,
    builder: (context, s) {
      final snapshot = s.data ?? previous;
      final item = snapshot?.data['reading'];
      final r = item == null ? null : WaterReading.from(item);
      final inland = r != null && r.type != Basin.sea;
      return ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 12),
        leading: Icon(r?.ice == true ? Icons.ac_unit : Icons.waves_outlined),
        title: Text(
          r == null
              ? HourRu.water
              : '${HourRu.water} · ${HourRu.basins[r.type.index]}${r.name.isEmpty ? "" : " · ${r.name}"}',
        ),
        subtitle: Text(
          [
            if (s.hasError)
              HourRu.error
            else if (snapshot == null)
              '…'
            else if (r == null)
              HourRu.dry
            else if (inland) ...[
              if (r.ice) HourRu.ice,
              HourRu.estimate,
              HourRu.osm,
            ] else
              HourRu.sea,
            if (snapshot?.stale == true) HourRu.saved,
          ].join('\n'),
        ),
        trailing: r == null
            ? null
            : Text(
                '${inland ? "≈ " : ""}${Preferences.of(context).degree(r.celsius, full: true)}',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                ),
              ),
        onTap: () => setState(() => future = load()),
      );
    },
  );
}

String moonLabel(double p) =>
    More.phases[p < .02 || p > .98
        ? 0
        : (p - .5).abs() < .02
        ? 3
        : (p - .25).abs() < .02
        ? 2
        : (p - .75).abs() < .02
        ? 5
        : p < .5
        ? 1
        : 4];
Widget moonIcon(double p) =>
    SizedBox.square(dimension: 48, child: CustomPaint(painter: _Disk(p)));

class Calendar extends StatefulWidget {
  final City city;
  final Forecast f;
  final DateTime? initial;
  const Calendar(this.city, this.f, {this.initial, super.key});
  @override
  State<Calendar> createState() => _Calendar();
}

class _Calendar extends State<Calendar> {
  late final today = DateTime.parse("${widget.f.daily['time'][0]}T00:00Z");
  late DateTime day = widget.initial ?? today;
  @override
  Widget build(BuildContext context) {
    final offset = Duration(seconds: widget.f.raw['utc_offset_seconds'] ?? 0);
    final first = DateTime.utc(day.year, day.month),
        blank = first.weekday - 1,
        count = DateTime.utc(day.year, day.month + 1, 0).day;
    final midnight = day.subtract(offset),
        p = phase(midnight.add(const Duration(hours: 12))),
        times = moonTimes(midnight, widget.city);
    final name = moonLabel(p);
    final data = [
      '${(50 - 50 * cos(2 * pi * p)).toStringAsFixed(1)}%',
      '${(29.53 * p).toStringAsFixed(1)} ${More.age}',
      times.$1,
      times.$2,
    ];
    return FractionallySizedBox(
      heightFactor: .95,
      child: Container(
        decoration: const BoxDecoration(
          borderRadius: BorderRadius.vertical(top: Radius.circular(34)),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xff0c1026), Color(0xff292e70)],
          ),
        ),
        child: SafeArea(
          child: DefaultTextStyle(
            style: Theme.of(context).textTheme.bodyMedium!
                .copyWith(color: Colors.white, fontSize: 15),
            child: ListView(
              padding: const EdgeInsets.all(14),
              children: [
                Stack(
                  alignment: Alignment.topCenter,
                  children: [
                    Container(
                      width: 110,
                      height: 110,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(color: Colors.white24, blurRadius: 36),
                        ],
                      ),
                      child: CustomPaint(painter: _Disk(p)),
                    ),
                    Align(
                      alignment: Alignment.topRight,
                      child: CloseButton(color: Colors.white),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Center(
                  child: Text(
                    '${widget.city.name} · ${day.day}.${day.month}.${day.year}',
                  ),
                ),
                Center(
                  child: Text(
                    name,
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    for (int i = 0; i < 4; i++)
                      Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Column(
                            children: [
                              Text(
                                More.stats[i],
                                style: const TextStyle(color: Colors.white70),
                              ),
                              Text(
                                data[i],
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 18,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 20),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (int i = 0; i < 12; i++)
                        Builder(
                          builder: (c) {
                            final d = DateTime.utc(today.year, today.month + i),
                                active = d == first;
                            return GestureDetector(
                              onTap: () => setState(
                                () => day =
                                    d == DateTime.utc(today.year, today.month)
                                    ? today
                                    : d,
                              ),
                              child: Container(
                                margin: const EdgeInsets.only(right: 8),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: active ? Colors.white : Colors.white12,
                                  borderRadius: BorderRadius.circular(30),
                                ),
                                child: Text(
                                  More.months[d.month - 1],
                                  style: TextStyle(
                                    color: active ? Colors.black : Colors.white,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    for (final s in More.weekdays)
                      Expanded(child: Center(child: Text(s))),
                  ],
                ),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 7,
                  ),
                  itemCount: count + blank,
                  itemBuilder: (_, i) {
                    if (i < blank) return const SizedBox();
                    final d = first.add(Duration(days: i - blank));
                    return GestureDetector(
                      onTap: () => setState(() => day = d),
                      child: Container(
                        margin: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: d == day
                              ? Border.all(color: Colors.white)
                              : null,
                        ),
                        child: CustomPaint(
                          painter: _Disk(
                            phase(
                              d.subtract(offset).add(const Duration(hours: 12)),
                            ),
                            small: true,
                          ),
                          child: Center(
                            child: Text(
                              '${d.day}',
                              style: TextStyle(
                                color: d == today ? Colors.amber : Colors.white,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
                const Center(
                  child: Text(
                    More.approx,
                    style: TextStyle(fontSize: 12, color: Colors.white70),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Disk extends CustomPainter {
  final double p;
  final bool small;
  _Disk(this.p, {this.small = false});
  @override
  void paint(Canvas c, Size s) {
    final r = s.shortestSide * .47;
    c.translate(s.width / 2, s.height / 2);
    c.drawCircle(Offset.zero, r, Paint()..color = const Color(0xff181d40));
    if (p > .5) c.scale(-1, 1);
    final path = Path()..moveTo(0, -r);
    for (int i = 0; i <= 60; i++) {
      final a = pi * i / 60;
      path.lineTo(r * sin(a), -r * cos(a));
    }
    for (int i = 60; i >= 0; i--) {
      final a = pi * i / 60;
      path.lineTo(r * cos(2 * pi * p) * sin(a), -r * cos(a));
    }
    c.drawPath(
      path,
      Paint()
        ..color = small ? const Color(0xff505989) : const Color(0xffe6edff),
    );
  }

  @override
  bool shouldRepaint(_Disk old) => old.p != p || small != old.small;
}
