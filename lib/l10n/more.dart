import '../domain/options.dart';
import '../domain/weather.dart';
import '../domain/outlook.dart';
import 'ru.dart';

String shortDate(String iso) =>
    '${iso.substring(8, 10)}.${iso.substring(5, 7)}';

abstract final class More {
  static const moon = 'Лунный цикл',
      sea = 'Вода у побережья',
      km = 'км',
      approx = 'Примерное время по часовому поясу города',
      age = 'дн.',
      stats = ['Видимость', 'Возраст', 'Восход', 'Заход'],
      phases = [
        'Новолуние',
        'Растущая Луна',
        'Первая четверть',
        'Полнолуние',
        'Убывающая Луна',
        'Последняя четверть',
      ],
      months = [
        'Январь',
        'Февраль',
        'Март',
        'Апрель',
        'Май',
        'Июнь',
        'Июль',
        'Август',
        'Сентябрь',
        'Октябрь',
        'Ноябрь',
        'Декабрь',
      ],
      weekdays = ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'];
  static const map = 'Карта',
      month = 'На месяц',
      helper = 'Помощник',
      hours = 'По часам',
      comfortTitle = 'Индекс комфорта',
      no = 'Нет данных',
      tryAgain = 'Повторить',
      settings = 'Настройки',
      theme = 'Оформление',
      welcome = 'Добро пожаловать в Небо',
      intro = 'Прогноз по часам, карты и короткие подсказки для вашего дня.',
      done = 'Готово',
      modes = ['Как в системе', 'Светлая', 'Тёмная'],
      score =
          'Примерная оценка для прогулки. За основу взяты 20° и влажность 50%. Холод, жара, ветер и осадки снижают оценку.',
      model =
          'Первые 16 дней — прогноз. Дальше — ориентир по средним значениям сезонной модели для региона. Погода в конкретный день может сильно отличаться.',
      later = 'Сезонная оценка',
      hint = 'Спросите о прогнозе',
      local =
          'Ответы по прогнозу выбранного города. Сильным морозом считаем −20° и ниже.',
      questions = [
        'Когда снег?',
        'Когда дни станут длиннее?',
        'Когда сильный мороз?',
        'Во сколько восход?',
        'Сколько длится день?',
        'Когда дождь?',
      ],
      unknown =
          'Попробуйте вопрос о снеге, восходе, длине дня, дожде или морозе.',
      unavailable = 'В доступном прогнозе такого явления пока нет.',
      error = 'Не удалось загрузить данные',
      layers = ['Осадки', 'Температура', 'Ветер', 'Давление', 'Глубина снега', 'Пыльца'],
      types = ['Берёза', 'Амброзия', 'Липа', 'Сорняки', 'Ольха', 'Полынь', 'Злаки', 'Лещина'],
      units = ['мм/ч', '°C', 'м/с', 'мм рт. ст.', 'см', 'зёрен/м³'],
      area = 'Обновить область',
      missing = 'Open-Meteo не даёт отдельный прогноз для этого вида.',
      region = 'Пыльца доступна в Европе в сезон цветения.',
      legend = 'Прогноз по сетке · время в центре карты',
      account = 'Яндекс Диск',
      login = 'Войти и синхронизировать',
      logout = 'Выйти',
      sync = 'Синхронизировать',
      synced = 'Избранные города синхронизированы',
      cloudInfo = 'Вход через Яндекс Диск. В Яндекс ID создайте пароль приложения «Файлы WebDAV». Он даёт доступ ко всему Диску. Небо работает только с файлом Nebo-cities-v1.json. Списки городов объединяются, точка GPS остаётся на телефоне.',
      user = 'Логин Яндекса',
      pass = 'Пароль приложения WebDAV',
      failed = 'Не получилось синхронизировать. Проверьте сеть, логин, пароль приложения и доступ к WebDAV.',
      conflict = 'Файл на Диске изменился или имеет другой формат. Проверьте его и повторите синхронизацию.',
      saved = 'Сохранено на телефоне';
}

String answer(
  Forecast f,
  String question, [
  Options options = const Options(),
]) {
  final q = question.toLowerCase(), h = f.hourly, d = f.daily;
  final day = q.contains('завтра') ? 1 : 0;
  final date = shortDate(d['time'][day]);
  if (q.contains('восход') || q.contains('рассвет') || q.contains('взойд')) {
    final t = d['sunrise'][day];
    return t == null
        ? Ru.polar
        : '$date · Восход в ${t.substring(11)} по времени города.';
  }
  if (q.contains('длиннее') || q.contains('прибав') || q.contains('увелич')) {
    for (int i = 1; i < d['time'].length; i++) {
      final a = daylight(f, i - 1), b = daylight(f, i);
      if (a != null && b != null && b > a) {
        return 'Первое заметное увеличение — ${shortDate(d['time'][i])}, на ${(b - a).inMinutes} мин. Данные округлены до минут.';
      }
    }
    return 'В пределах прогноза увеличения светового дня пока нет.';
  }
  if (q.contains('длится') ||
      q.contains('долгот') ||
      q.contains('длин') ||
      q.contains('светов')) {
    final t = daylight(f, day);
    return t == null
        ? Ru.polar
        : '$date · Световой день длится ${t.inHours} ч ${t.inMinutes % 60} мин.';
  }
  final frost = q.contains('мороз') || q.contains('холод'),
      flakes = q.contains('снег') || q.contains('снеж'),
      drops = q.contains('дожд');
  if (!frost && !flakes && !drops) return More.unknown;
  for (int i = f.start; i < h['time'].length; i++) {
    final c = h['weather_code'][i],
        t = h['temperature_2m'][i],
        time = h['time'][i];
    if (day == 1 && !time.startsWith(d['time'][1])) continue;
    if (c is! int || t is! num) continue;
    if (frost
        ? t <= -20
        : flakes
        ? snow(c)
        : rain(c)) {
      return '${shortDate(time)} в ${time.substring(11)} · ${Ru.weather(c)}, ${options.degree(t, full: true)}.';
    }
  }
  return More.unavailable;
}
