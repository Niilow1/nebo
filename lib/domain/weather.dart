typedef Json = Map<String, dynamic>;

class City {
  final String name;
  final double lat, lon;
  const City(this.name, this.lat, this.lon);
  String get id => '${lat.toStringAsFixed(4)},${lon.toStringAsFixed(4)}';
  Json get json => {'name': name, 'latitude': lat, 'longitude': lon};
  factory City.from(Json j) =>
      City(j['name'], j['latitude'].toDouble(), j['longitude'].toDouble());
}

class Forecast {
  final Json raw;
  final bool offline;
  Forecast(this.raw, {this.offline = false});
  Json get now => raw['current'];
  Json get daily => raw['daily'];
  Json get hourly => raw['hourly'];
  int get start => (hourly['time'] as List).indexWhere(
    (t) => t.substring(0, 13) == now['time'].substring(0, 13),
  );
  int get code => now['weather_code'];
  bool get night => now['is_day'] == 0;
  double get temp => now['temperature_2m'].toDouble();
  bool get umbrella =>
      rain(code) ||
      List.generate(
        6,
        (i) => hourly['precipitation_probability'][start + i] ?? 0,
      ).any((p) => p >= 50);
  void validate() {
    if (start < 0 ||
        hourly['time'].length < start + 24 ||
        daily['time'].length < 7) {
      throw const FormatException();
    }
    for (final key in [
      'temperature_2m',
      'apparent_temperature',
      'weather_code',
      'wind_speed_10m',
      'relative_humidity_2m',
      'surface_pressure',
      'is_day',
    ]) {
      if (now[key] is! num) throw const FormatException();
    }
  }
}

bool snow(int c) => c >= 71 && c <= 77 || c == 85 || c == 86;
bool rain(int c) => c >= 51 && !snow(c);
int quoteIndex(DateTime d, int count) =>
    DateTime.utc(d.year, d.month, d.day).millisecondsSinceEpoch ~/
    86400000 %
    count;
