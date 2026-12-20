import 'package:flutter/foundation.dart' show kIsWeb;

import 'dart:isolate';
import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/weather.dart';
import '../domain/water.dart';
import 'extended.dart';

Future<dynamic> _fetch(Uri uri) async {
  final res = await http
      .get(
        uri,
        headers: {
          'Accept': 'application/json',
          if (!kIsWeb) 'User-Agent': 'NeboWeather/0.7 (ru.skyletter.skyletter)',
        },
      )
      .timeout(const Duration(seconds: 26));
  if (res.statusCode != 200) {
    throw FormatException('${uri.host} HTTP ${res.statusCode}');
  }
  final bytes = res.bodyBytes;
  if (!kIsWeb && bytes.length > 80000) {
    return Isolate.run(() => jsonDecode(utf8.decode(bytes)));
  }
  return jsonDecode(utf8.decode(bytes));
}

class SeaProvider implements WaterTemperatureProvider {
  @override
  Future<WaterReading?> read(City city) async {
    final r = await water(city);
    return r == null ? null : WaterReading(Basin.sea, r.$1);
  }
}

class EstimatedInlandProvider implements WaterTemperatureProvider {
  @override
  Future<WaterReading?> read(City city) async {
    final lat = city.lat, lon = city.lon;
    final prefs = await SharedPreferences.getInstance();
    final key = 'basin7.${city.id}', raw = prefs.getString(key);
    final Json? saved = raw == null ? null : jsonDecode(raw);
    final now = DateTime.now().millisecondsSinceEpoch;
    (Basin, String)? found;
    if (saved != null &&
        now >= saved['at'] &&
        now - saved['at'] < const Duration(days: 30).inMilliseconds) {
      found = (Basin.values.byName(saved['type']), saved['name'] as String);
    } else {
      for (final radius in [3000, 25000]) {
        final a = radius / 110000 + .002, b = a / max(.01, cos(lat * pi / 180));
        final box =
            '${max(-90, lat - a)},${max(-180, lon - b)},${min(90, lat + a)},${min(180, lon + b)}';
        final query =
            '[out:json][timeout:16][bbox:$box];(nwr["natural"="water"];way["waterway"="river"];nwr["water"~"^(lake|reservoir|river)\$"];);out geom($box);';
        final params = {'data': query};
        Future<List> search(Uri uri) async {
          final data = await _fetch(uri);
          if (data['remark'] != null) throw const FormatException();
          return data['elements'] as List;
        }

        late final List elements;
        final main = Uri.https(
          'maps.mail.ru',
          '/osm/tools/overpass/api/interpreter',
          params,
        );
        try {
          const proxy = String.fromEnvironment('WATER_PROXY');
          final endpoint = kIsWeb && proxy.startsWith('https://')
              ? Uri.parse(proxy).replace(
                  queryParameters: {
                    'lat': '$lat',
                    'lon': '$lon',
                    'radius': '$radius',
                  },
                )
              : main;
          elements = await search(endpoint);
        } catch (_) {
          try {
            elements = await search(
              Uri.https('overpass-api.de', '/api/interpreter', params),
            );
          } on FormatException {
            await Future<void>.delayed(const Duration(seconds: 2));
            elements = await search(main);
          }
        }
        found = kIsWeb
            ? nearest(city, elements, radius.toDouble())
            : await Isolate.run(
                () => nearest(city, elements, radius.toDouble()),
              );
        if (found != null) break;
      }
      if (found != null) {
        await prefs.setString(
          key,
          jsonEncode({'at': now, 'type': found.$1.name, 'name': found.$2}),
        );
      }
    }
    if (found == null) return null;
    final j = await _fetch(
      Uri.https('api.open-meteo.com', '/v1/forecast', {
        'latitude': '$lat',
        'longitude': '$lon',
        'past_days': '14',
        'forecast_days': '1',
        'timezone': 'auto',
        'daily': 'temperature_2m_mean',
      }),
    );
    final temps = (j['daily']['temperature_2m_mean'] as List);
    if (temps.length != 15) throw const FormatException();
    return estimate(
      found.$1,
      temps.take(14).map((v) => (v as num).toDouble()).toList(),
      name: found.$2,
    );
  }
}

typedef Snapshot = ({Json data, bool stale});

class LocalData {
  final SharedPreferences store;
  final List<WaterTemperatureProvider> sources;
  LocalData(this.store, {List<WaterTemperatureProvider>? providers})
    : sources = providers ?? [SeaProvider(), EstimatedInlandProvider()];
  static final pending = <String, Future<Snapshot>>{};
  Future<Snapshot> cached(String key, Future<Json> Function() load) =>
      pending.putIfAbsent(
        key,
        () => _read(key, load).whenComplete(() {
          pending.remove(key);
        }),
      );
  Future<Snapshot> _read(String key, Future<Json> Function() load) async {
    final raw = store.getString(key);
    final Json? old = raw == null ? null : jsonDecode(raw);
    final now = DateTime.now().millisecondsSinceEpoch;
    if (old != null && now >= old['at'] && now - old['at'] < 10800000) {
      return (data: old, stale: false);
    }
    try {
      final j = await load();
      j['at'] = now;
      await store.setString(key, jsonEncode(j));
      return (data: j, stale: false);
    } catch (_) {
      if (old != null) return (data: old, stale: true);
      rethrow;
    }
  }

  Future<Snapshot> reading(City c) => cached('water7.${c.id}', () async {
    Object? failure;
    for (final source in sources) {
      try {
        final r = await source.read(c);
        if (r != null) return {'reading': r.json};
      } catch (error) {
        failure = error;
      }
    }
    if (failure != null) throw failure;
    return {'reading': null};
  });
  Future<Snapshot> kp() => cached('kp7', () async {
    final data = await _fetch(
      Uri.https(
        'services.swpc.noaa.gov',
        '/products/noaa-planetary-k-index-forecast.json',
      ),
    );
    final rows = <String, double>{};
    for (final r in data) {
      final key = r is List ? r[0] : r['time_tag'],
          value = double.tryParse('${r is List ? r[1] : r["kp"]}');
      if (value != null &&
          value >= 0 &&
          value <= 9 &&
          DateTime.tryParse(key) != null) {
        rows[key] = value;
      }
    }
    if (rows.isEmpty) throw const FormatException();
    return {'values': rows};
  });
}

Future<LocalData> localData() async =>
    LocalData(await SharedPreferences.getInstance());

List<double> kpFor(Json data, DateTime day, int seconds) {
  final values = <double>[];
  final start = day.subtract(Duration(seconds: seconds));
  (data['values'] as Map).forEach((time, v) {
    final t = DateTime.parse(time.endsWith('Z') ? time : '${time}Z');
    if (t.isBefore(start.add(const Duration(days: 1))) &&
        t.add(const Duration(hours: 3)).isAfter(start)) {
      values.add(v.toDouble());
    }
  });
  return values;
}
