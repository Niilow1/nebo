import '../l10n/settings_ru.dart';

class Options {
  final Map<String, dynamic> data;
  const Options([this.data = const {}]);
  Options change(String key, Object value) => Options({...data, key: value});
  int get temp => data['temp'] ?? 0;
  int get wind => data['wind'] ?? 0;
  int get pressure => data['pressure'] ?? 0;
  bool get alarm => data['alarm'] ?? false;
  int get minute => data['minute'] ?? 480;
  bool card(String key) => data['card.$key'] ?? key != 'map';
  bool part(String key) =>
      data['alert.$key'] ?? (key == 'forecast' || key == 'quote');
  bool get widgetQuote => data['widgetQuote'] ?? true;
  String get tempUnit => SettingsRu.temperature[temp];
  String get windUnit => SettingsRu.wind[wind];
  String get pressureUnit => SettingsRu.pressure[pressure];
  double temperature(num c) => temp == 0 ? c.toDouble() : c * 1.8 + 32;
  double speed(num ms) => ms * [1.0, 3.6, 3600 / 1609.344, 3600 / 1852][wind];
  double barometer(num hPa) =>
      hPa * [0.750061683, 1.0, 1.0, 1 / 33.8638866667][pressure];
  String degree(num? c, {bool full = false}) =>
      c == null ? '—' : '${temperature(c).round()}${full ? tempUnit : '°'}';
  String windText(num ms) => '${speed(ms).toStringAsFixed(1)} $windUnit';
  String pressureText(num hPa) =>
      '${barometer(hPa).toStringAsFixed(pressure == 3 ? 2 : 0)} $pressureUnit';
  String layerUnit(int i, String fallback) => switch (i) {
    1 => tempUnit,
    2 => windUnit,
    3 => pressureUnit,
    _ => fallback,
  };
  double layerValue(int i, num value) => switch (i) {
    1 => temperature(value),
    2 => speed(value),
    3 => barometer(value),
    4 => value * 100.0,
    _ => value.toDouble(),
  };
}
