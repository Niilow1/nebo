import 'dart:math';

import 'weather.dart';

enum Basin { sea, river, lake, reservoir }

class WaterReading {
  final Basin type;
  final double celsius;
  final String name;
  final bool ice;
  const WaterReading(
    this.type,
    this.celsius, {
    this.name = '',
    this.ice = false,
  });
  Json get json => {
    'type': type.name,
    'temp': celsius,
    'name': name,
    'ice': ice,
  };
  factory WaterReading.from(Json j) => WaterReading(
    Basin.values.byName(j['type']),
    j['temp'].toDouble(),
    name: j['name'],
    ice: j['ice'],
  );
}

abstract interface class WaterTemperatureProvider {
  Future<WaterReading?> read(City city);
}

// Air means are oldest first. Triangular weights peak three or nine days ago.
WaterReading estimate(Basin type, List<double> days, {String name = ''}) {
  if (type == Basin.sea || days.length < 7 || days.any((x) => !x.isFinite)) {
    throw ArgumentError();
  }
  final river = type == Basin.river;
  final n = min(days.length, river ? 7 : 14);
  if (days.reversed.take(7).every((x) => x < -5)) {
    return WaterReading(type, 0, name: name, ice: true);
  }
  double sum = 0, total = 0;
  for (var lag = 1; lag <= n; lag++) {
    final weight = max(1, (river ? 5 : 10) - (lag - (river ? 3 : 9)).abs());
    sum += weight * days[days.length - lag];
    total += weight;
  }
  final mean = sum / total;
  final temp = river ? mean : mean - max(0, mean - 10) * .18;
  return WaterReading(type, temp.clamp(0.0, river ? 28.0 : 30.0), name: name);
}

(Basin, String)? nearest(City city, List elements, [double radius = 25000]) {
  double best = radius + .01;
  (Basin, String)? result;
  final longitudeScale = 111195 * cos(city.lat * pi / 180);
  for (final e in elements) {
    final t = e['tags'] ?? {};
    final kind = t['water'];
    if ([
      'pool',
      'swimming_pool',
      'wastewater',
      'ditch',
      'canal',
      'basin',
      'stream',
    ].contains(kind)) {
      continue;
    }
    final basin = t['waterway'] == 'river' || kind == 'river'
        ? Basin.river
        : kind == 'reservoir' || t['landuse'] == 'reservoir'
        ? Basin.reservoir
        : Basin.lake;
    void scan(List points) {
      Point<double>? prev;
      for (final p in points) {
        if (p == null) {
          prev = null;
          continue;
        }
        final q = Point<double>(
          ((p['lon'] - city.lon + 540) % 360 - 180) * longitudeScale,
          (p['lat'] - city.lat) * 111195.0,
        );
        var dist = q.magnitude;
        if (prev != null) {
          final d = q - prev, len = d.x * d.x + d.y * d.y;
          if (len > 0) {
            dist =
                (prev +
                        d *
                            ((-prev.x * d.x - prev.y * d.y) / len).clamp(
                              0.0,
                              1.0,
                            ))
                    .magnitude;
          }
        }
        if (dist < best) {
          best = dist;
          result = (basin, (t['name:ru'] ?? t['name'] ?? '') as String);
        }
        prev = q;
      }
    }

    if (e['lat'] != null) scan([e]);
    scan(e['geometry'] ?? []);
    for (final m in e['members'] ?? []) {
      scan(m['geometry'] ?? []);
    }
  }
  return result;
}
