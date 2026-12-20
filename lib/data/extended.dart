import 'package:latlong2/latlong.dart';

import 'dart:convert';

import 'package:http/http.dart' as http;

import '../domain/weather.dart';

Future<Json> seasonal(City city) async {
  final uri = Uri.https('seasonal-api.open-meteo.com', '/v1/seasonal', {
    'latitude': '${city.lat}',
    'longitude': '${city.lon}',
    'timezone': 'auto',
    'forecast_days': '32',
    'daily': 'temperature_2m_max,temperature_2m_min',
  });
  final res = await http.get(uri).timeout(const Duration(seconds: 18));
  if (res.statusCode != 200) throw const FormatException();
  return jsonDecode(res.body)['daily'] as Json;
}

const fields = [
  'precipitation',
  'temperature_2m',
  'wind_speed_10m',
  'surface_pressure',
  'snow_depth',
];
const pollen = [
  'birch_pollen',
  'ragweed_pollen',
  null,
  null,
  'alder_pollen',
  'mugwort_pollen',
  'grass_pollen',
  null,
];
Future<List<Json>> grid(List<City> points, bool air) async {
  final uri = Uri.https(
    air ? 'air-quality-api.open-meteo.com' : 'api.open-meteo.com',
    air ? '/v1/air-quality' : '/v1/forecast',
    {
      'latitude': points.map((c) => c.lat.toStringAsFixed(4)).join(','),
      'longitude': points.map((c) => c.lon.toStringAsFixed(4)).join(','),
      'forecast_hours': '24',
      'timezone': 'auto',
      'hourly': air ? pollen.whereType<String>().join(',') : fields.join(','),
      if (!air) 'wind_speed_unit': 'ms',
    },
  );
  final res = await http.get(uri).timeout(const Duration(seconds: 18));
  if (res.statusCode != 200) throw const FormatException();
  final list = jsonDecode(res.body) as List;
  if (list.length != points.length) throw const FormatException();
  return [for (final item in list) item['hourly'] as Json];
}

Future<(double, int)?> water(City c) async {
  final uri = Uri.https('marine-api.open-meteo.com', '/v1/marine', {
    'latitude': '${c.lat}',
    'longitude': '${c.lon}',
    'cell_selection': 'sea',
    'current': 'sea_surface_temperature',
  });
  final res = await http.get(uri).timeout(const Duration(seconds: 10));
  if (res.statusCode != 200) throw const FormatException();
  final j = jsonDecode(res.body);
  final distance = const Distance().as(
    LengthUnit.Meter,
    LatLng(c.lat, c.lon),
    LatLng(j['latitude'].toDouble(), j['longitude'].toDouble()),
  );
  final v = j['current']?['sea_surface_temperature'];
  return distance <= 25000 && v is num
      ? (v.toDouble(), (distance / 1000).round())
      : null;
}