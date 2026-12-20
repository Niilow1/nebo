import 'ru.dart';
import 'more.dart';

abstract final class SettingsRu {
  static const units = 'Единицы измерения',
      temp = 'Температура',
      speed = 'Скорость ветра',
      widgets = 'Виджеты главного экрана',
      alerts = 'Уведомления',
      time = 'Время на телефоне',
      about = 'О приложении',
      licenses = 'Лицензии',
      daily = 'Ежедневная сводка',
      when =
          'Время доставки может немного отличаться. Открывайте приложение хотя бы раз в неделю для обновления расписания.',
      needData = 'Сначала обновите прогноз для этого города.',
      one = 'Оставьте хотя бы один пункт сводки.',
      map = 'Карта осадков',
      version = 'Версия 0.7.2',
      sources =
          'Прогноз и сезонные оценки — Open-Meteo и ECMWF. Пыльца — CAMS. Карта © участники OpenStreetMap.',
      privacy =
          'Для прогноза координаты передаются в Open-Meteo. Избранное и последний прогноз сохраняются на устройстве.',
      disk = 'При синхронизации названия и координаты избранных городов передаются на ваш Яндекс Диск. Точка GPS остаётся на телефоне.',
      details = 'Выберите карточки, которые будут видны под текущей погодой.',
      forecast = 'Прогноз на день',
      rain = 'Вероятность осадков',
      label = 'Виджет телефона обновляется при получении прогноза в приложении.',
      phone = 'Виджет телефона',
      summary = 'Состав сводки';
  static const temperature = ['°C', '°F'],
      wind = ['м/с', 'км/ч', 'миль/ч', 'узлы'],
      pressure = ['мм рт. ст.', 'мбар', 'гПа', 'дюйм рт. ст.'];
  static const cards = {
    'map': map,
    'advice': 'Совет по одежде',
    'metrics': 'Показатели погоды',
    'quote': Ru.quote,
    'comfort': More.comfortTitle,
    'hours': Ru.hours,
    'week': Ru.days,
    'plots': 'Графики',
    'sun': Ru.sun,
  };
  static const parts = {
    'forecast': forecast,
    'rain': rain,
    'sun': Ru.sun,
    'quote': Ru.quote,
  };
}