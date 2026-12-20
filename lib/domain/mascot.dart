import 'weather.dart';
import '../l10n/quotes.dart';

enum Pet { cat, dog, panda, bear }

enum Mood { mild, rain, hot, cold, wind, night, storm }

enum Occasion { snow, storm, birthday }

enum Tag { rain, sun, snow, wind, frost, cloud }

Mood moodOf(Forecast f) {
  if (f.code >= 95) return Mood.storm;
  if (f.night) return Mood.night;
  if (rain(f.code)) return Mood.rain;
  if (snow(f.code) || f.temp <= 0) return Mood.cold;
  if (f.now['wind_speed_10m'] >= 8) return Mood.wind;
  if (f.temp >= 28) return Mood.hot;
  return Mood.mild;
}

String animationPath(Pet pet, Mood mood, bool alternate) =>
    'assets/pets/${pet.name}-${mood.name}-${alternate ? 1 : 0}.json';

const tagged = <Tag, List<int>>{
  Tag.rain: [1, 9, 15, 20, 33, 43, 67, 86, 11, 30],
  Tag.sun: [16, 31, 35, 54, 58, 73, 94, 105, 24, 61, 3, 2, 13, 57, 85],
  Tag.snow: [5, 46, 26, 79, 6, 42, 19, 48, 89],
  Tag.wind: [14, 41, 44, 60, 78, 93, 56, 74, 92],
  Tag.frost: [26, 28, 39, 42, 63, 68, 97, 99, 7, 52, 65, 101],
  Tag.cloud: [
    0,
    4,
    8,
    10,
    12,
    17,
    18,
    21,
    22,
    23,
    25,
    27,
    29,
    32,
    34,
    36,
    37,
    38,
    40,
    45,
    47,
    49,
    50,
    51,
    53,
    55,
    59,
    62,
    64,
    66,
    69,
    70,
    71,
    72,
    75,
    76,
    77,
    80,
    81,
    82,
    83,
    84,
    87,
    88,
    90,
    91,
    95,
    96,
    98,
    100,
    102,
    103,
    104,
    106,
    107,
  ],
};
Tag tagFor(Forecast f, int i) {
  final d = f.daily,
      c = d['weather_code'][i],
      high = d['temperature_2m_max'][i];
  if (c is int && snow(c)) return Tag.snow;
  if (c is int && rain(c)) return Tag.rain;
  if (high is num && high <= 0) return Tag.frost;
  if ((d['wind_speed_10m_max']?[i] ?? (i == 0 ? f.now['wind_speed_10m'] : 0)) >=
      8) {
    return Tag.wind;
  }
  return c is int && c <= 1 ? Tag.sun : Tag.cloud;
}

String dailyQuote(Forecast f, [int day = 0]) {
  final ids = tagged[tagFor(f, day)]!;
  final date = DateTime.parse(f.daily['time'][day]);
  return quotes[ids[quoteIndex(date, ids.length)]];
}

String? seasonKey(City city, Forecast f) {
  final now = DateTime.parse(f.now['time']);
  if (f.offline) return null;
  if (snow(f.code)) {
    final year = now.year - (city.lat >= 0 && now.month < 7 ? 1 : 0);
    return 'snow.${city.id}.$year';
  }
  if (f.code >= 95) {
    final year = now.year - (city.lat < 0 && now.month < 7 ? 1 : 0);
    return 'storm.${city.id}.$year';
  }
  return null;
}
