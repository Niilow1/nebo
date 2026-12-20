import 'package:flutter/foundation.dart' show kIsWeb;

import '../seasonal/theme.dart';
import '../seasonal/host.dart';
import '../domain/mascot.dart';
import 'settings.dart';
import 'preferences.dart';
import '../l10n/more.dart';

import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/weather.dart';
import '../l10n/ru.dart';
import '../main.dart';
import 'forecast.dart';
import 'sky.dart';
import '../data/device.dart';

class Home extends ConsumerStatefulWidget {
  const Home({super.key});
  @override
  ConsumerState<Home> createState() => _HomeState();
}

class _HomeState extends ConsumerState<Home> {
  late final pages = PageController(initialPage: ref.read(selected));
  late Timer clock;
  late final AppLifecycleListener life;
  @override
  void initState() {
    super.initState();
    clock = Timer.periodic(const Duration(minutes: 15), (_) => refresh());
    life = AppLifecycleListener(
      onPause: () => clock.cancel(),
      onResume: () {
        clock.cancel();
        clock = Timer.periodic(const Duration(minutes: 15), (_) => refresh());
        refresh();
      },
    );
  }

  void refresh() {
    ref.invalidate(weather(ref.read(cities)[ref.read(selected)]));
  }

  @override
  void dispose() {
    clock.cancel();
    life.dispose();
    pages.dispose();
    super.dispose();
  }

  Future<void> choose() async {
    final c = await showModalBottomSheet<City>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const Finder(),
    );
    if (c == null || !mounted) return;
    final list = [...ref.read(cities)];
    int index = list.indexWhere(
      (e) => e.id == c.id || c.name == Ru.location && e.name == Ru.location,
    );
    if (index < 0) {
      index = list.length;
      list.add(c);
    } else {
      list[index] = c;
    }
    ref.read(cities.notifier).state = list;
    ref.read(selected.notifier).state = index;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) pages.jumpToPage(index);
    });
    await ref
        .read(api)
        .store
        .setStringList('cities', list.map((e) => jsonEncode(e.json)).toList());
  }

  @override
  Widget build(BuildContext context) {
    final list = ref.watch(cities), index = ref.watch(selected);
    final city = list[index];
    final provider = weather(city);
    final prefs = ref.read(api).store;
    ref.listen(selected, (prev, next) {
      prefs.setInt('active', next);
      final c = ref.read(cities)[next];
      final f = ref.read(weather(c)).asData?.value;
      if (!kIsWeb && f != null && !f.offline) {
        Device.update(c, f, ref.read(preferences));
      }
    });
    ref.listen(weather(city), (before, next) {
      final f = next.asData?.value;
      if (!kIsWeb && f != null && !f.offline) {
        Device.update(city, f, ref.read(preferences));
      }
    });
    final current = ref.watch(provider).asData?.value;
    final options = ref.watch(preferences);
    final enabled = options.alarm;
    final now = DateTime.now();
    Occasion? surprise;
    if (options.data['birthday'] == '${now.month}-${now.day}') {
      surprise = Occasion.birthday;
    } else if (current != null) {
      final key = seasonKey(city, current);
      if (key != null) {
        final stamp = current.daily['time'][0] as String;
        final seen = prefs.getString(key);
        if (seen == null || seen == stamp) {
          surprise = snow(current.code) ? Occasion.snow : Occasion.storm;
          if (seen == null) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted && ref.read(selected) == index) {
                prefs.setString(key, stamp);
              }
            });
          }
        }
      }
    }
    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(child: Sky(current)),
          SafeArea(
            bottom: false,
            child: Column(
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    12,
                    SeasonalTheme.isNewYear(options, SeasonDate.of(context))
                        ? 18
                        : 6,
                    12,
                    0,
                  ),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: More.settings,
                        icon: const Icon(
                          Icons.settings_outlined,
                          color: Colors.white,
                        ),
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) => SettingsPage(onLocation: choose),
                          ),
                        ),
                      ),
                      Expanded(
                        child: TextButton(
                          onPressed: choose,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Flexible(
                                child: Text(
                                  city.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 21,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              const Icon(
                                Icons.expand_more,
                                color: Colors.white,
                              ),
                            ],
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: Ru.city,
                        onPressed: choose,
                        icon: const Icon(
                          Icons.search_rounded,
                          color: Colors.white,
                        ),
                      ),
                      if (!kIsWeb)
                        IconButton(
                          tooltip: Ru.alerts,
                          onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute<void>(
                              builder: (_) => const AlertsPage(),
                            ),
                          ),
                          icon: Icon(
                            enabled
                                ? Icons.notifications_active_rounded
                                : Icons.notifications_none_rounded,
                            color: Colors.white,
                          ),
                        ),
                    ],
                  ),
                ),
                if (list.length > 1)
                  Wrap(
                    spacing: 4,
                    children: List.generate(
                      list.length,
                      (i) => AnimatedContainer(
                        duration: const Duration(milliseconds: 260),
                        height: 5,
                        width: i == index ? 16 : 5,
                        decoration: BoxDecoration(
                          color: i == index ? Colors.white : Colors.white38,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                  ),
                Expanded(
                  child: PageView.builder(
                    controller: pages,
                    itemCount: list.length,
                    onPageChanged: (i) => ref.read(selected.notifier).state = i,
                    itemBuilder: (_, i) => Consumer(
                      builder: (context, ref, _) {
                        final p = weather(list[i]);
                        return ref
                            .watch(p)
                            .when(
                              loading: () => const Center(
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                ),
                              ),
                              error: (_, _) => Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Text(
                                      Ru.error,
                                      style: TextStyle(color: Colors.white),
                                    ),
                                    FilledButton(
                                      onPressed: () => ref.invalidate(p),
                                      child: const Text(Ru.retry),
                                    ),
                                  ],
                                ),
                              ),
                              data: (f) => RefreshIndicator(
                                onRefresh: () async {
                                  ref.invalidate(p);
                                  await Future<void>.delayed(
                                    const Duration(milliseconds: 700),
                                  );
                                },
                                child: Report(
                                  list[i],
                                  f,
                                  surprise: i == index ? surprise : null,
                                  key: ValueKey(list[i].id),
                                ),
                              ),
                            );
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class Finder extends ConsumerStatefulWidget {
  const Finder({super.key});
  @override
  ConsumerState<Finder> createState() => _FinderState();
}

class _FinderState extends ConsumerState<Finder> {
  List<Json> results = [];
  String? message;
  bool busy = false;
  Timer? timer;
  int version = 0;
  void search(String text) {
    timer?.cancel();
    final token = ++version;
    setState(() {
      busy = text.trim().length >= 2;
      message = null;
      results = [];
    });
    if (!busy) return;
    timer = Timer(const Duration(milliseconds: 380), () async {
      try {
        final data = await ref.read(api).search(text);
        if (mounted && version == token) {
          setState(() {
            results = data;
            message = data.isEmpty ? Ru.empty : null;
          });
        }
      } catch (_) {
        if (mounted && version == token) setState(() => message = Ru.error);
      } finally {
        if (mounted && version == token) setState(() => busy = false);
      }
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(
      16,
      18,
      16,
      MediaQuery.viewInsetsOf(context).bottom,
    ),
    child: Column(
      children: [
        TextField(
          onChanged: search,
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.search),
            hintText: Ru.city,
            border: OutlineInputBorder(),
          ),
        ),
        if (busy) const LinearProgressIndicator(),
        Expanded(
          child: ListView(
            children: [
              ListTile(
                leading: const Icon(Icons.my_location),
                title: const Text(Ru.location),
                onTap: () async {
                  try {
                    final c = await ref.read(api).locate(Ru.location);
                    if (context.mounted) Navigator.pop(context, c);
                  } catch (_) {
                    if (mounted) setState(() => message = Ru.gps);
                  }
                },
              ),
              if (message != null) Text(message!),
              for (final r in results)
                ListTile(
                  title: Text(r['name']),
                  subtitle: Text(
                    [r['admin1'], r['country']].whereType<String>().join(', '),
                  ),
                  trailing: const Icon(Icons.star_outline),
                  onTap: () => Navigator.pop(context, City.from(r)),
                ),
              const Divider(),
              const Text(Ru.saved),
              for (final c in ref.watch(cities))
                ListTile(
                  leading: const Icon(Icons.star_rounded, color: Colors.amber),
                  title: Text(c.name),
                  onTap: () => Navigator.pop(context, c),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}
