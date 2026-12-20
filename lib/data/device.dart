import '../domain/options.dart';
import '../l10n/settings_ru.dart';

import 'package:flutter/services.dart';

import '../domain/weather.dart';
import '../l10n/ru.dart';
import '../seasonal/theme.dart';

class Device {
  static const channel = MethodChannel('skyletter/device');
  static Future<bool> cancel() async {
    try {
      return await channel.invokeMethod<bool>('sync', {
            'onlyAlerts': true,
            'channel': Ru.bell,
            'alerts': [],
          }) ??
          false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  static List<Map<String, Object>> schedule(
    City city,
    Forecast f,
    Options options,
    DateTime now,
  ) {
    final d = f.daily, alerts = <Map<String, Object>>[];
    if (!options.alarm) return alerts;
    for (int i = 0; i < 9 && alerts.length < 8; i++) {
      final date = DateTime(
        now.year,
        now.month,
        now.day + i,
        options.minute ~/ 60,
        options.minute % 60,
      );
      if (!date.isAfter(now)) continue;
      final local = date.toUtc().add(
        Duration(seconds: f.raw['utc_offset_seconds'] ?? 0),
      );
      final j = d['time'].indexOf(local.toIso8601String().substring(0, 10));
      if (j < 0) continue;
      final code = d['weather_code'][j],
          p = d['precipitation_probability_max'][j],
          rise = d['sunrise'][j],
          set = d['sunset'][j];
      final lines = [
        if (options.part('forecast') && code is int)
          '${Ru.weather(code)} · ${options.degree(d['temperature_2m_min'][j])}…${options.degree(d['temperature_2m_max'][j], full: true)}',
        if (options.part('rain'))
          '${SettingsRu.rain} · ${p == null ? '—' : '$p%'}',
        if (options.part('sun'))
          rise == null || set == null
              ? Ru.polar
              : '${Ru.rise} ${rise.substring(11)} · ${Ru.set} ${set.substring(11)}',
        if (options.part('quote')) SeasonalTheme.quote(options, f, date, j),
      ];
      if (lines.isEmpty) continue;
      alerts.add({
        'at': date.millisecondsSinceEpoch,
        'title': city.name,
        'body': lines.join('\n'),
      });
    }
    return [...alerts, ...SeasonalTheme.evening(options, city, f, now)];
  }

  static Future<bool> update(
    City city,
    Forecast f,
    Options options, {
    bool ask = false,
  }) async {
    final alerts = schedule(city, f, options, DateTime.now());
    try {
      return await channel.invokeMethod<bool>('sync', {
            'ask': ask,
            'alerts': alerts,
            'channel': Ru.bell,
            'city': city.name,
            'value':
                '${options.degree(f.temp, full: true)}  ${Ru.weather(f.code)}',
            'stamp': f.now['time'].replaceFirst('T', ' '),
            'quote': options.widgetQuote
                ? SeasonalTheme.quote(options, f, DateTime.now())
                : '',
          }) ??
          false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }
}
