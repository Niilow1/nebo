import 'package:flutter/foundation.dart' show kIsWeb;

import 'seasonal/sky.dart';
import 'seasonal/host.dart';
import 'ui/preferences.dart';
import 'ui/welcome.dart';

import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data/api.dart';
import 'domain/weather.dart';
import 'l10n/ru.dart';
import 'ui/home.dart';

final api = Provider<Api>((ref) => throw StateError('Api'));
final cities = StateProvider<List<City>>((ref) {
  final saved = ref.read(api).store.getStringList('cities');
  return saved == null || saved.isEmpty
      ? [const City(Ru.defaultCity, 55.75, 37.62)]
      : saved.map((e) => City.from(jsonDecode(e))).toList();
});
final selected = StateProvider<int>(
  (ref) => (ref.read(api).store.getInt('active') ?? 0).clamp(
    0,
    ref.read(cities).length - 1,
  ),
);
final weather = StreamProvider.autoDispose.family<Forecast, City>((
  ref,
  c,
) async* {
  final a = ref.watch(api);
  final old = a.cached(c);
  if (old != null) yield old;
  try {
    yield await a.forecast(c);
  } catch (_) {
    if (old == null) rethrow;
  }
});
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!kIsWeb) WinterSky.enableMotion();
  final store = await SharedPreferences.getInstance();
  runApp(
    ProviderScope(
      overrides: [api.overrideWithValue(Api(store))],
      child: const SkyApp(startup: true),
    ),
  );
}

class SkyApp extends ConsumerWidget {
  final bool startup;
  const SkyApp({super.key, this.startup = false});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ThemeData theme(Brightness b) => ThemeData(
      brightness: b,
      fontFamily: const bool.fromEnvironment('PREVIEW') ? 'Roboto' : null,
      colorSchemeSeed: const Color(0xff2671df),
      useMaterial3: true,
    );
    final options = ref.watch(preferences);
    final store = ref.read(api).store;
    return MaterialApp(
      builder: (context, child) => Preferences(
        value: options,
        child: SeasonalHost(options, store, startup: startup, child: child!),
      ),
      debugShowCheckedModeBanner: false,
      title: Ru.name,
      locale: const Locale('ru'),
      supportedLocales: const [Locale('ru')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: theme(Brightness.light),
      darkTheme: theme(Brightness.dark),
      themeMode: ref.watch(mode),
      home: ref.watch(ready) ? const Home() : const Welcome(),
    );
  }
}
