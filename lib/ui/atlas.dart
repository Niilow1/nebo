import 'dart:async';
import 'dart:ui' as ui;

import 'preferences.dart';

import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../domain/weather.dart';
import '../data/extended.dart';
import '../l10n/more.dart';

class Atlas extends StatefulWidget {
  final City city;
  final bool compact;
  const Atlas(this.city, {super.key, this.compact = false});
  @override
  State<Atlas> createState() => _AtlasState();
}

class _AtlasState extends State<Atlas> {
  Timer? delay;
  int hour = 0;
  void moved() {
    delay?.cancel();
    if (cache.isNotEmpty || !busy) {
      version++;
      setState(() {
        cache.clear();
        busy = true;
      });
    }
    delay = Timer(const Duration(milliseconds: 600), () {
      if (mounted) refresh(move: true);
    });
  }

  final controller = MapController();
  final cache = <bool, List<Json>>{};
  List<City> points = [];
  int layer = 0, kind = 0, version = 0;
  bool busy = false, failed = false;
  bool get air => layer == 5;
  String? get field => air ? pollen[kind] : fields[layer];
  @override
  void dispose() {
    delay?.cancel();
    controller.dispose();
    super.dispose();
  }

  Future<void> refresh({bool move = false}) async {
    final token = ++version;
    if (move) {
      final count = widget.compact ? 3 : 5;
      final cam = controller.camera, size = cam.nonRotatedSize;
      points =
          [
                for (int i = 0; i < count; i++)
                  for (int j = 0; j < count; j++)
                    cam.screenOffsetToLatLng(
                      Offset(
                        size.width * ((j + .5) / count),
                        size.height * ((i + .5) / count),
                      ),
                    ),
              ]
              .map(
                (p) => City(
                  '',
                  p.latitude.clamp(-85.0, 85.0),
                  ((p.longitude + 180) % 360) - 180,
                ),
              )
              .toList();
      cache.clear();
    }
    final mode = air;
    setState(() {
      failed = false;
      busy = field != null && !cache.containsKey(mode);
    });
    if (!busy) return;
    try {
      final rows = await grid(points, mode);
      if (mounted && version == token) {
        setState(() {
          cache[mode] = rows;
          busy = false;
        });
      }
    } catch (_) {
      if (mounted && version == token) {
        setState(() {
          busy = false;
          failed = true;
        });
      }
    }
  }

  double? read(Json row) {
    final a = row[field];
    final v = a is List && a.length > hour ? a[hour] : null;
    if (v is! num) return null;
    return Preferences.of(context).layerValue(layer, v);
  }

  @override
  Widget build(BuildContext context) {
    final o = Preferences.of(context);
    final compact = widget.compact;
    final rows = cache[air] ?? [];

    final range = const [
      (0, 8),
      (-40, 40),
      (0, 30),
      (960, 1040),
      (0, 250),
      (0, 100),
    ][layer];
    final low = o.layerValue(layer, range.$1),
        high = o.layerValue(layer, layer == 4 ? 2.5 : range.$2);
    final palette = const [
      [0x0000aaff, 0xff51bafc, 0xff315ada, 0xffba39ab, 0xfffc4155],
      [0xff5d087b, 0xff3845fb, 0xff26dbff, 0xffffda3c, 0xffee3542],
      [0xff6736e9, 0xff327df2, 0xff1bc898, 0xffffbc25, 0xffad0034],
      [0xff462699, 0xff268aea, 0xff76dbca, 0xffffbd5b, 0xffc54575],
      [0xffb4efff, 0xff60d2ff, 0xff318be7, 0xff3057c8, 0xff412073],
      [0xffc4efce, 0xffb3d934, 0xffffbb36, 0xffe84362, 0xff8a1254],
    ][layer].map(Color.new).toList();
    Color shade(double? v) {
      if (v == null) return Colors.transparent;
      final x = ((v - low) / (high - low) * 4).clamp(0.0, 4.0),
          i = min(x.floor(), 3);
      return Color.lerp(palette[i], palette[i + 1], x - i)!;
    }

    final center = rows.isEmpty ? null : rows[rows.length ~/ 2],
        v = center == null ? null : read(center);
    final times = center?['time'] as List? ?? [];
    final unit = o.layerUnit(layer, More.units[layer]);
    String fmt(double n) => n.toStringAsFixed(
      layer == 3 && o.pressure == 3
          ? 2
          : n == n.round()
          ? 0
          : 1,
    );
    final msg = busy
        ? '…'
        : failed
        ? More.error
        : field == null
        ? More.missing
        : v == null
        ? More.no
        : '${fmt(v)} $unit';
    Widget pill(Widget child) => Material(
      elevation: 4,
      color: Colors.white,
      shape: const StadiumBorder(),
      child: DefaultTextStyle(
        style: const TextStyle(
          color: Colors.black,
          fontWeight: FontWeight.w600,
          fontSize: 15,
        ),
        child: IconTheme(
          data: const IconThemeData(color: Colors.black),
          child: child,
        ),
      ),
    );
    final map = Stack(
      fit: StackFit.expand,
      children: [
        FlutterMap(
          mapController: controller,
          options: MapOptions(
            initialCenter: LatLng(widget.city.lat, widget.city.lon),
            initialZoom: compact ? 8 : 9,
            minZoom: 3,
            maxZoom: 14,
            onPositionChanged: (_, gesture) {
              if (gesture) moved();
            },
            onMapReady: () => WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) refresh(move: true);
            }),
            interactionOptions: const InteractionOptions(
              flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
            ),
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'ru.skyletter.skyletter',
              maxNativeZoom: 19,
            ),
          ],
        ),
        if (rows.isNotEmpty)
          IgnorePointer(
            child: CustomPaint(
              painter: _Field(rows.map((r) => shade(read(r))).toList()),
            ),
          ),
        const Center(
          child: IgnorePointer(
            child: Padding(
              padding: EdgeInsets.only(bottom: 38),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Icon(Icons.location_on, size: 50, color: Colors.white),
                  Icon(Icons.location_on, size: 42, color: Colors.red),
                ],
              ),
            ),
          ),
        ),
        Center(
          child: IgnorePointer(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(26, 0, 26, 135),
              child: pill(
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 9,
                  ),
                  child: Text(msg, textAlign: TextAlign.center),
                ),
              ),
            ),
          ),
        ),
        if (!compact)
          SafeArea(
            child: Align(
              alignment: Alignment.topRight,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    pill(
                      PopupMenuButton<int>(
                        initialValue: layer,
                        onSelected: (i) {
                          layer = i;
                          refresh();
                        },
                        itemBuilder: (_) => [
                          for (int i = 0; i < 6; i++)
                            PopupMenuItem(
                              value: i,
                              child: Text(More.layers[i]),
                            ),
                        ],
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                const [
                                  Icons.water_drop_outlined,
                                  Icons.thermostat,
                                  Icons.air,
                                  Icons.speed,
                                  Icons.ac_unit,
                                  Icons.grass,
                                ][layer],
                              ),
                              const SizedBox(width: 8),
                              Text(More.layers[layer]),
                              const Icon(Icons.expand_more),
                            ],
                          ),
                        ),
                      ),
                    ),
                    if (air) ...[
                      const SizedBox(height: 8),
                      pill(
                        PopupMenuButton<int>(
                          initialValue: kind,
                          onSelected: (i) {
                            kind = i;
                            refresh();
                          },
                          itemBuilder: (_) => [
                            for (int i = 0; i < pollen.length; i++)
                              PopupMenuItem(
                                value: i,
                                child: Text(More.types[i]),
                              ),
                          ],
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Text('${More.types[kind]}  ▾'),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        if (!compact)
          Align(
            alignment: Alignment.bottomLeft,
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: pill(const BackButton(color: Colors.black)),
            ),
          ),
        if (failed)
          Align(
            alignment: Alignment.bottomRight,
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: pill(
                IconButton(
                  onPressed: () => refresh(move: true),
                  icon: const Icon(Icons.refresh),
                ),
              ),
            ),
          ),
        const Align(
          alignment: Alignment.bottomRight,
          child: ColoredBox(
            color: Colors.white,
            child: Text(
              '© OpenStreetMap contributors · Open-Meteo / CAMS',
              style: TextStyle(color: Colors.black, fontSize: 10),
            ),
          ),
        ),
        if (busy)
          const Align(
            alignment: Alignment.topCenter,
            child: LinearProgressIndicator(),
          ),
      ],
    );
    if (compact) {
      return ClipRRect(borderRadius: BorderRadius.circular(20), child: map);
    }
    return Scaffold(
      body: Column(
        children: [
          Expanded(child: map),
          Container(
            height: 10,
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: palette),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      for (int i = 0; i <= 4; i++)
                        Text(
                          '${fmt(low + (high - low) * i / 4)}${i == 4 ? ' $unit' : ''}',
                          style: const TextStyle(fontSize: 12),
                        ),
                    ],
                  ),
                  if (times.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      '${times[hour].substring(8, 10)}.${times[hour].substring(5, 7)}   ·   ${times[hour].substring(11)}',
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Slider(
                      value: hour.toDouble(),
                      min: 0,
                      max: 23,
                      divisions: 23,
                      activeColor: Colors.red,
                      onChanged: (n) => setState(() => hour = n.round()),
                    ),
                  ],
                  Text(
                    air ? More.region : More.legend,
                    style: const TextStyle(fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Field extends CustomPainter {
  final List<Color> colors;
  _Field(this.colors);
  @override
  void paint(Canvas canvas, Size s) {
    final n = sqrt(colors.length).round();
    final positions = <Offset>[], tints = <Color>[];
    void add(int x, int y) {
      positions.add(
        Offset(
          s.width * ((x + .5) / n).clamp(0, 1),
          s.height * ((y + .5) / n).clamp(0, 1),
        ),
      );
      final c = colors[y.clamp(0, n - 1) * n + x.clamp(0, n - 1)];
      tints.add(c.withValues(alpha: c.a * .61));
    }

    for (int y = -1; y < n; y++) {
      for (int x = -1; x < n; x++) {
        add(x, y);
        add(x + 1, y);
        add(x, y + 1);
        add(x + 1, y);
        add(x + 1, y + 1);
        add(x, y + 1);
      }
    }
    final mesh = ui.Vertices(ui.VertexMode.triangles, positions, colors: tints);
    canvas.drawVertices(mesh, BlendMode.dst, Paint()..isAntiAlias = false);
    mesh.dispose();
  }

  @override
  bool shouldRepaint(_Field old) => true;
}
