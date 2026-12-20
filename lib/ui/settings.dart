import 'package:flutter/foundation.dart' show kIsWeb;

import 'glass.dart';
import '../seasonal/theme.dart';
import '../seasonal/host.dart';
import '../seasonal/pet.dart';
import '../l10n/new_year_ru.dart';

import 'package:lottie/lottie.dart';

import '../domain/mascot.dart';
import '../l10n/pets.dart';

import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/options.dart';
import '../data/device.dart';
import '../l10n/ru.dart';
import '../l10n/more.dart';
import '../l10n/settings_ru.dart';
import '../main.dart';
import 'preferences.dart';
import 'welcome.dart';

Future<void> save(WidgetRef ref, Options next, {bool publish = false}) async {
  final prefs = ref.read(api).store;
  ref.read(preferences.notifier).state = next;
  if (!kIsWeb && publish) {
    final city = ref.read(cities)[ref.read(selected)];
    final f =
        ref.read(weather(city)).asData?.value ?? ref.read(api).cached(city);
    if (f != null) {
      Device.update(city, f, next);
    }
  }
  await prefs.setString('options3', jsonEncode(next.data));
}

class SettingsPage extends ConsumerWidget {
  final VoidCallback onLocation;
  const SettingsPage({super.key, required this.onLocation});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final o = ref.watch(preferences), theme = ref.watch(mode);
    final city = ref.watch(cities)[ref.watch(selected)];
    final pet = Pet.values[o.data['pet'] ?? 0];
    void push(Widget page) =>
        Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page));
    Widget heading(String text) => Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Text(
        text,
        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 21),
      ),
    );
    Widget choice(
      String title,
      IconData icon,
      List<String> items,
      int current,
      ValueChanged<int> update,
    ) => Column(
      children: [
        Row(
          children: [
            Icon(icon, size: 22, color: const Color(0xffa9afbf)),
            const SizedBox(width: 12),
            Text(title, style: const TextStyle(fontSize: 17)),
          ],
        ),
        const SizedBox(height: 14),
        Pills(items, current, update),
      ],
    );
    return SheetScreen(
      title: More.settings,
      children: [
        Block(
          children: [
            choice(
              SettingsRu.temp,
              Icons.thermostat_outlined,
              SettingsRu.temperature,
              o.temp,
              (i) => save(ref, o.change('temp', i), publish: true),
            ),
            const SizedBox(height: 26),
            choice(
              PetsRu.wind,
              Icons.air,
              SettingsRu.wind,
              o.wind,
              (i) => save(ref, o.change('wind', i)),
            ),
            const SizedBox(height: 26),
            choice(
              Ru.pressure,
              Icons.speed,
              SettingsRu.pressure,
              o.pressure,
              (i) => save(ref, o.change('pressure', i)),
            ),
          ],
        ),
        Block(
          children: [
            heading(WinterRu.title),
            Pills(
              WinterRu.modes,
              o.data['season'] ?? 0,
              (i) => save(ref, o.change('season', i), publish: true),
            ),
            const SizedBox(height: 8),
            const Text(WinterRu.period),
            if (!kIsWeb && SeasonalTheme.isNewYear(o, SeasonDate.of(context)))
              const Text(WinterRu.more),
            const SizedBox(height: 22),
            heading(PetsRu.theme),
            Pills([PetsRu.system, ...More.modes.skip(1)], theme.index, (i) {
              ref.read(mode.notifier).state = ThemeMode.values[i];
              ref.read(api).store.setInt('theme', i);
            }),
          ],
        ),
        Block(
          compact: true,
          children: [
            MenuLine(Icons.location_on_outlined, PetsRu.location, () {
              Navigator.pop(context);
              onLocation();
            }, value: city.name),
            const Rule(),
            MenuLine(
              Icons.pets,
              PetsRu.title,
              () => push(const PetPage()),
              value: PetsRu.names[pet.index],
              leading: PetIcon(pet),
            ),
          ],
        ),
        Block(
          compact: true,
          children: [
            const SizedBox(height: 12),
            heading(kIsWeb ? Ru.webCards : PetsRu.widgets),
            MenuLine(
              Icons.map_outlined,
              PetsRu.home,
              () => push(const CardsPage()),
              leading: const MapGlyph(),
            ),
            if (!kIsWeb) const Rule(),
            if (!kIsWeb)
              MenuLine(
                Icons.widgets_outlined,
                PetsRu.phone,
                () => push(const PhonePage()),
              ),
          ],
        ),
        Block(
          compact: true,
          children: [
            if (!kIsWeb)
              MenuLine(
                Icons.notifications_none,
                SettingsRu.alerts,
                () => push(const AlertsPage()),
              ),
            if (!kIsWeb) const Rule(),
            MenuLine(
              Icons.info_outline,
              SettingsRu.about,
              () => push(const AboutPage()),
            ),
          ],
        ),
      ],
    );
  }
}

bool dark(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark;
Color paper(BuildContext context) =>
    dark(context) ? const Color(0xff20212c) : Colors.white;
Color base(BuildContext context) =>
    dark(context) ? const Color(0xff12131b) : const Color(0xfff6f7f9);

class SheetScreen extends StatelessWidget {
  final String title;
  final List<Widget> children;
  const SheetScreen({super.key, required this.title, required this.children});
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: base(context),
    appBar: AppBar(
      centerTitle: true,
      backgroundColor: paper(context),
      scrolledUnderElevation: 0,
      title: Text(
        title,
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
      ),
    ),
    body: SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 580),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ),
      ),
    ),
  );
}

class Block extends StatelessWidget {
  final List<Widget> children;
  final bool compact;
  const Block({super.key, this.compact = false, required this.children});
  @override
  Widget build(BuildContext context) => GlassCard(
    intensity: 0,
    margin: const EdgeInsets.only(bottom: 9),
    padding: EdgeInsets.symmetric(horizontal: 20, vertical: compact ? 7 : 22),

    child: Material(
      color: Colors.transparent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    ),
  );
}

class Rule extends StatelessWidget {
  const Rule({super.key});
  @override
  Widget build(BuildContext context) => Divider(
    height: 1,
    indent: 58,
    color: Theme.of(context).dividerColor.withValues(alpha: .14),
  );
}

class MenuLine extends StatelessWidget {
  final IconData icon;
  final String title;
  final VoidCallback action;
  final String? value;
  final Widget? leading;
  const MenuLine(
    this.icon,
    this.title,
    this.action, {
    super.key,
    this.value,
    this.leading,
  });
  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: InkWell(
      onTap: action,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 13),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: base(context),
                borderRadius: BorderRadius.circular(13),
              ),
              child: leading ?? Icon(icon, size: 24),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(fontSize: 16, height: 1.28),
              ),
            ),
            if (value != null)
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: MediaQuery.sizeOf(context).width * .24,
                ),
                child: Text(
                  value!,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: dark(context)
                        ? const Color(0xffc7c7da)
                        : const Color(0xff55596d),
                    fontSize: 15,
                  ),
                ),
              ),
            const Icon(
              Icons.chevron_right_rounded,
              size: 27,
              color: Color(0xff9699a8),
            ),
          ],
        ),
      ),
    ),
  );
}

class Pills extends StatelessWidget {
  final List<String> items;
  final int selected;
  final ValueChanged<int> onSelect;
  const Pills(this.items, this.selected, this.onSelect, {super.key});
  @override
  Widget build(BuildContext context) {
    final active = dark(context)
        ? const Color(0xffeceefa)
        : const Color(0xff252532);
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(
          color: dark(context) ? Colors.white24 : const Color(0xffe3e4ea),
        ),
        borderRadius: BorderRadius.circular(40),
      ),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Row(
          children: [
            for (int i = 0; i < items.length; i++)
              Expanded(
                flex: items[i].length > 7 ? 16 : 10,
                child: Semantics(
                  selected: selected == i,
                  button: true,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onSelect(i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      height: 40,
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      decoration: BoxDecoration(
                        color: selected == i ? active : Colors.transparent,
                        borderRadius: BorderRadius.circular(28),
                      ),
                      child: Center(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            items[i],
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: selected == i
                                  ? paper(context)
                                  : dark(context)
                                  ? const Color(0xffc7c7da)
                                  : const Color(0xff55596d),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class MapGlyph extends StatelessWidget {
  const MapGlyph({super.key});
  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      width: 37,
      height: 34,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(9),
        gradient: const LinearGradient(
          colors: [Color(0xff4c9aff), Color(0xff76dca3)],
        ),
      ),
      child: const Stack(
        alignment: Alignment.center,
        children: [
          Icon(Icons.map_rounded, color: Color(0xffffefb8), size: 32),
          Icon(Icons.location_on_rounded, color: Color(0xffef5262), size: 20),
        ],
      ),
    ),
  );
}

class PetIcon extends StatelessWidget {
  final Pet pet;
  const PetIcon(this.pet, {super.key});
  @override
  Widget build(BuildContext context) =>
      SeasonalTheme.isNewYear(Preferences.of(context), SeasonDate.of(context))
      ? FestivePet(pet, Mood.mild, still: true, size: 48)
      : Lottie.asset(
          animationPath(pet, Mood.mild, false),
          fit: BoxFit.contain,
          animate: false,
        );
}

class PetPage extends ConsumerWidget {
  const PetPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final o = ref.watch(preferences);
    final birthday = o.data['birthday'] as String?;
    final bits = birthday == null || birthday.isEmpty
        ? [1, 1]
        : birthday.split('-').map(int.parse).toList();
    return SheetScreen(
      title: PetsRu.title,
      children: [
        Block(
          children: [
            for (final p in Pet.values) ...[
              if (p.index > 0) const Rule(),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: SizedBox.square(dimension: 56, child: PetIcon(p)),
                title: Text(PetsRu.names[p.index]),
                trailing: Icon(
                  (o.data['pet'] ?? 0) == p.index
                      ? Icons.check_circle
                      : Icons.circle_outlined,
                ),
                onTap: () => save(ref, o.change('pet', p.index)),
              ),
            ],
          ],
        ),
        Block(
          children: [
            MenuLine(
              Icons.cake_outlined,
              PetsRu.birthday,
              () async {
                int month = bits[0], day = bits[1];
                final date = await showModalBottomSheet<String>(
                  context: context,
                  showDragHandle: true,
                  builder: (ctx) => StatefulBuilder(
                    builder: (ctx, change) => SafeArea(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text(
                              PetsRu.birthday,
                              style: TextStyle(
                                fontSize: 21,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                              children: [
                                DropdownButton<int>(
                                  value: day,
                                  items: [
                                    for (
                                      int i = 1;
                                      i <= DateTime(2000, month + 1, 0).day;
                                      i++
                                    )
                                      DropdownMenuItem(
                                        value: i,
                                        child: Text('$i'),
                                      ),
                                  ],
                                  onChanged: (v) => change(() => day = v!),
                                ),
                                DropdownButton<int>(
                                  value: month,
                                  items: [
                                    for (int i = 1; i <= 12; i++)
                                      DropdownMenuItem(
                                        value: i,
                                        child: Text(PetsRu.months[i - 1]),
                                      ),
                                  ],
                                  onChanged: (v) => change(() {
                                    month = v!;
                                    day = day.clamp(
                                      1,
                                      DateTime(2000, month + 1, 0).day,
                                    );
                                  }),
                                ),
                              ],
                            ),
                            FilledButton(
                              onPressed: () =>
                                  Navigator.pop(ctx, '$month-$day'),
                              child: const Text(More.done),
                            ),
                            TextButton(
                              onPressed: () => Navigator.pop(ctx, ''),
                              child: const Text(PetsRu.none),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
                if (date != null && context.mounted) {
                  save(ref, o.change('birthday', date));
                }
              },
              value: birthday == null || birthday.isEmpty
                  ? PetsRu.choose
                  : '${bits[1].toString().padLeft(2, '0')}.${bits[0].toString().padLeft(2, '0')}',
            ),
            const Text(PetsRu.privacy),
          ],
        ),
      ],
    );
  }
}

class CardsPage extends ConsumerWidget {
  const CardsPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final o = ref.watch(preferences);
    const icons = {
      'metrics': Icons.air,
      'advice': Icons.checkroom,
      'quote': Icons.format_quote,
      'comfort': Icons.favorite_outline,
      'hours': Icons.schedule,
      'week': Icons.calendar_month,
      'plots': Icons.show_chart,
      'sun': Icons.wb_sunny_outlined,
    };
    return SheetScreen(
      title: kIsWeb ? Ru.webCards : PetsRu.widgets,
      children: [
        Block(
          compact: true,
          children: [
            for (final entry in SettingsRu.cards.entries) ...[
              if (entry.key != 'map') const Rule(),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                secondary: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: base(context),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: entry.key == 'map'
                      ? const MapGlyph()
                      : Icon(icons[entry.key]),
                ),
                title: Text(entry.value),
                value: o.card(entry.key),
                onChanged: (v) => save(ref, o.change('card.${entry.key}', v)),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

class PhonePage extends ConsumerWidget {
  const PhonePage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final o = ref.watch(preferences);
    return SheetScreen(
      title: SettingsRu.phone,
      children: [
        Block(
          children: [
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text(Ru.quote),
              subtitle: const Text(SettingsRu.label),
              value: o.widgetQuote,
              onChanged: (v) =>
                  save(ref, o.change('widgetQuote', v), publish: true),
            ),
          ],
        ),
      ],
    );
  }
}

String clock(Options o) =>
    '${(o.minute ~/ 60).toString().padLeft(2, '0')}:${(o.minute % 60).toString().padLeft(2, '0')}';

class AlertsPage extends ConsumerStatefulWidget {
  const AlertsPage({super.key});
  @override
  ConsumerState<AlertsPage> createState() => _AlertsState();
}

class _AlertsState extends ConsumerState<AlertsPage> {
  bool busy = false;
  void notice(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  Future<void> apply(Options next) async {
    if (busy) return;
    if (!SettingsRu.parts.keys.any(next.part)) {
      notice(SettingsRu.one);
      return;
    }
    final old = ref.read(preferences);
    final city = ref.read(cities)[ref.read(selected)];
    final f =
        ref.read(weather(city)).asData?.value ?? ref.read(api).cached(city);
    setState(() => busy = true);
    try {
      if (next.alarm || old.alarm) {
        if (next.alarm &&
            (f == null ||
                Device.schedule(city, f, next, DateTime.now()).isEmpty)) {
          notice(SettingsRu.needData);
          return;
        }
        final ok = f == null
            ? await Device.cancel()
            : await Device.update(city, f, next, ask: next.alarm && !old.alarm);
        if (!mounted) return;
        if (!ok) {
          notice(Ru.allow);
          return;
        }
      }
      await save(ref, next);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final o = ref.watch(preferences);
    final city = ref.watch(cities)[ref.watch(selected)];
    return Scaffold(
      appBar: AppBar(title: const Text(SettingsRu.alerts)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(14),
          children: [
            if (busy) const LinearProgressIndicator(),
            GlassCard(
              intensity: 0,
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  SwitchListTile(
                    title: const Text(SettingsRu.daily),
                    subtitle: Text(
                      SeasonalTheme.isNewYear(o, SeasonDate.of(context))
                          ? '${city.name}\n${WinterRu.alert}'
                          : city.name,
                    ),
                    value: o.alarm,
                    onChanged: busy ? null : (v) => apply(o.change('alarm', v)),
                  ),
                  ListTile(
                    title: const Text(SettingsRu.time),
                    trailing: Text(
                      clock(o),
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    onTap: busy
                        ? null
                        : () async {
                            final t = await showTimePicker(
                              context: context,
                              initialTime: TimeOfDay(
                                hour: o.minute ~/ 60,
                                minute: o.minute % 60,
                              ),
                            );
                            if (mounted && t != null) {
                              apply(o.change('minute', t.hour * 60 + t.minute));
                            }
                          },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Text(
              SettingsRu.summary,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            GlassCard(
              intensity: 0,
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (final entry in SettingsRu.parts.entries)
                    CheckboxListTile(
                      title: Text(entry.value),
                      value: o.part(entry.key),
                      onChanged: busy
                          ? null
                          : (v) => apply(o.change('alert.${entry.key}', v!)),
                    ),
                ],
              ),
            ),
            const Padding(
              padding: EdgeInsets.all(12),
              child: Text(SettingsRu.when),
            ),
          ],
        ),
      ),
    );
  }
}

class AboutPage extends StatelessWidget {
  const AboutPage({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text(SettingsRu.about)),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const Icon(Icons.wb_sunny_rounded, color: Colors.amber, size: 76),
          Text(
            Ru.name,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineLarge,
          ),
          const Text(SettingsRu.version, textAlign: TextAlign.center),
          const SizedBox(height: 28),
          const Text(SettingsRu.sources),
          const SizedBox(height: 16),
          const Text(SettingsRu.privacy),
          const SizedBox(height: 18),
          OutlinedButton(
            onPressed: () => showLicensePage(
              context: context,
              applicationName: Ru.name,
              applicationVersion: '0.5.0',
            ),
            child: const Text(SettingsRu.licenses),
          ),
        ],
      ),
    ),
  );
}
