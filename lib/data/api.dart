import 'package:flutter/foundation.dart' show kIsWeb;

import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:geolocator/geolocator.dart';

import '../domain/weather.dart';

class Api {
  final SharedPreferences store;
  Api(this.store);
  Future<Json> get(Uri uri) async {
    final res = await http.get(uri).timeout(const Duration(seconds: 12));
    if (res.statusCode != 200) throw const FormatException();
    return jsonDecode(utf8.decode(res.bodyBytes));
  }

  Future<List<Json>> search(String s) async {
    final j = await get(
      Uri.https('geocoding-api.open-meteo.com', '/v1/search', {
        'name': s.trim(),
        'language': 'ru',
        'count': '15',
      }),
    );
    return List<Json>.from(j['results'] ?? []);
  }

  Future<City> locate(String title) async {
    if (kIsWeb) {
      if (Uri.base.scheme != "https" &&
          !["localhost", "127.0.0.1"].contains(Uri.base.host)) {
        throw StateError("https");
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          timeLimit: Duration(seconds: 20),
        ),
      );
      return City(title, pos.latitude, pos.longitude);
    }
    var p = await Geolocator.checkPermission();
    if (p == LocationPermission.denied) {
      p = await Geolocator.requestPermission();
    }
    if (p == LocationPermission.denied ||
        p == LocationPermission.deniedForever) {
      throw StateError('gps');
    }
    final pos = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.low,
        timeLimit: Duration(seconds: 20),
      ),
    );
    return City(title, pos.latitude, pos.longitude);
  }

  Forecast? cached(City city) {
    try {
      final f = Forecast(jsonDecode(store.getString(city.id)!), offline: true);
      f.validate();
      return f;
    } catch (_) {
      return null;
    }
  }

  Future<Forecast> forecast(City city) async {
    final j = await get(
      Uri.https('api.open-meteo.com', '/v1/forecast', {
        'latitude': '${city.lat}',
        'longitude': '${city.lon}',
        'timezone': 'auto',
        'forecast_days': '16',
        'wind_speed_unit': 'ms',
        'current': 'temperature_2m,apparent_temperature,weather_code,is_day,wind_speed_10m,relative_humidity_2m,surface_pressure',
        'hourly': 'temperature_2m,apparent_temperature,precipitation_probability,precipitation,weather_code,uv_index,is_day,wind_speed_10m,wind_direction_10m,wind_gusts_10m,relative_humidity_2m,surface_pressure,visibility',
        'daily': 'temperature_2m_max,temperature_2m_min,precipitation_probability_max,weather_code,sunrise,sunset,daylight_duration,wind_speed_10m_max',
      }),
    );
    final f = Forecast(j)..validate();
    await store.setString(city.id, jsonEncode(j));
    return f;
  }
}