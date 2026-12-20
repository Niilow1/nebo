import '../domain/mascot.dart';
import '../domain/options.dart';
import '../domain/weather.dart';
import '../l10n/new_year_ru.dart';
import '../l10n/ru.dart';

abstract final class SeasonalTheme {
  static bool isNewYear(Options options, [DateTime? at]) {
    final d = at ?? DateTime.now();
    return switch (options.data['season']) {
      1 => true,
      2 => false,
      _ => d.month == 12 && d.day >= 15 || d.month == 1 && d.day <= 15,
    };
  }

  static bool eve(DateTime d) => d.month == 12 && d.day == 31;
  static DateTime nextMidnight(DateTime d) =>
      DateTime(d.year, d.month, d.day + 1);
  static Duration left(DateTime d) => DateTime(d.year + 1).difference(d);
  static String wish(DateTime d) =>
      WinterRu.wishes[quoteIndex(d, WinterRu.wishes.length)];
  static String quote(Options o, Forecast f, DateTime d, [int day = 0]) =>
      isNewYear(o, d) ? wish(d) : dailyQuote(f, day);
  static List<Map<String, Object>> evening(
    Options o,
    City city,
    Forecast f,
    DateTime now,
  ) {
    final when = DateTime(now.year, 12, 31, 19);
    if (!o.alarm ||
        !isNewYear(o, when) ||
        !when.isAfter(now) ||
        now.month != 12) {
      return [];
    }
    final h = f.hourly;
    final midnight = DateTime.utc(now.year + 1)
        .toIso8601String()
        .substring(0, 13);
    final i = (h['time'] as List).indexWhere((s) => s.startsWith(midnight));
    if (i < 0 ||
        h['weather_code'][i] is! int ||
        h['temperature_2m'][i] is! num) {
      return [];
    }
    return [
      {
        'at': when.millisecondsSinceEpoch,
        'title': '${WinterRu.before} · ${city.name}',
        'body':
            '${WinterRu.night} · ${Ru.weather(h['weather_code'][i])}, ${o.degree(h['temperature_2m'][i], full: true)}\n${wish(when)}',
      },
    ];
  }
}
