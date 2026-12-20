import '../domain/weather.dart';

abstract final class Ru {
  static const off = 'Уведомления выключены',
      name = 'Небо',
      defaultCity = 'Москва',
      location = 'Моё местоположение',
      webCards = 'Карточки главного экрана',
      gps = 'Геопозиция недоступна. Введите название города в поле поиска.',
      error = 'Не удалось получить данные',
      retry = 'Повторить',
      city = 'Найти город',
      empty = 'Город не найден',
      saved = 'Избранное',
      cached = 'Сохранено',
      like = 'Ощущается как',
      wind = 'Ветер',
      humidity = 'Влажность',
      pressure = 'Давление',
      uv = 'УФ-индекс',
      speed = 'м/с',
      mm = 'мм рт. ст.',
      hours = 'Ближайшие 24 часа',
      days = 'На неделю',
      today = 'Сегодня',
      tomorrow = 'Завтра',
      now = 'Сейчас',
      sun = 'Солнце',
      rise = 'Рассвет',
      set = 'Закат',
      quote = 'Мысль дня',
      share = 'Поделиться',
      alerts = 'Настроить уведомления',
      allow = 'Разрешите уведомления в настройках',
      source = 'Данные предоставлены Open-Meteo.com',
      rainfall = 'Осадки, мм',
      degrees = 'Температура, °C',
      polar = 'Нет данных о восходе или закате',
      bell = 'Ежедневный прогноз',
      updated = 'Обновлено',
      choose = 'Выбрать город';
  static const week = [
    'Понедельник',
    'Вторник',
    'Среда',
    'Четверг',
    'Пятница',
    'Суббота',
    'Воскресенье',
  ];
  static String weather(int c) => switch (c) {
    0 => 'Ясно',
    1 => 'Малооблачно',
    2 => 'Облачно с прояснениями',
    3 => 'Пасмурно',
    45 || 48 => 'Туман',
    >= 95 => 'Гроза',
    >= 71 && <= 77 || 85 || 86 => 'Снег',
    >= 51 && <= 57 => 'Морось',
    _ => 'Дождь',
  };
  static String advice(Forecast f) => [
    if (f.umbrella && !rain(f.code)) 'Возьми зонт',
    if (f.now['apparent_temperature'] < 5)
      'Надень шапку'
    else if (f.now['apparent_temperature'] < 16)
      'Пригодится куртка'
    else if ((f.hourly['uv_index'][f.start] ?? 0) >= 3)
      'Не забудь солнцезащитный крем'
    else if (rain(f.code))
      'Выбирай непромокаемую обувь'
    else if (!f.umbrella)
      'Подойдёт лёгкая одежда',
  ].join('  ·  ');
}
