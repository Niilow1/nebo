import 'weather.dart';

List<int> hoursFor(Forecast f, int day) {
  final times = f.hourly['time'] as List;
  return [
    for (int i = 0; i < times.length; i++)
      if (times[i].startsWith(f.daily['time'][day])) i,
  ];
}

int comfort(Forecast f) {
  final n = f.now;
  final t = n['apparent_temperature'] as num;
  final humidity = n['relative_humidity_2m'] as num;
  final wind = n['wind_speed_10m'] as num;
  final penalty =
      (t - 20).abs() * 2 +
      (humidity - 50).abs() * .22 +
      (wind - 3).clamp(0, 30) * 2 +
      (rain(f.code)
          ? 15
          : snow(f.code)
          ? 8
          : 0);
  return (100 - penalty).round().clamp(0, 100);
}

num? ensemble(Json d, String key, int i) {
  if (i < 0) return null;
  final values = <num>[];
  for (final e in d.entries) {
    if (e.key != key && !e.key.startsWith('${key}_member')) continue;
    final row = e.value;
    if (row is List && row.length > i && row[i] is num) values.add(row[i]);
  }
  return values.isEmpty ? null : values.reduce((a, b) => a + b) / values.length;
}

Duration? daylight(Forecast f, int i) {
  final rise = f.daily['sunrise'][i], set = f.daily['sunset'][i];
  if (rise == null || set == null) return null;
  final length = DateTime.parse(set).difference(DateTime.parse(rise));
  return length.isNegative ? null : length;
}
