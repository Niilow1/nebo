import '../ui/glass.dart';

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../domain/weather.dart';
import '../domain/mascot.dart';
import '../l10n/new_year_ru.dart';
import '../l10n/ru.dart';
import '../ui/preferences.dart';
import 'theme.dart';
import 'host.dart';
import 'pet.dart';
import 'sky.dart';

class Countdown extends StatefulWidget {
  const Countdown({super.key});
  @override
  State<Countdown> createState() => _CountdownState();
}

class _CountdownState extends State<Countdown> {
  Timer? timer;
  DateTime now = DateTime.now();
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    timer?.cancel();
    now = DateTime.now();
    if (SeasonDate.running(context) && TickerMode.valuesOf(context).enabled) {
      timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() => now = DateTime.now());
      });
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = SeasonalTheme.left(now);
    String pair(int n) => n.toString().padLeft(2, '0');
    return RepaintBoundary(
      child: GlassCard(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 18),
        child: Row(
          children: [
            const Icon(Icons.auto_awesome, color: gold, size: 29),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    WinterRu.count,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '${WinterRu.days(d.inDays)}  ·  ${pair(d.inHours % 24)}:${pair(d.inMinutes % 60)}:${pair(d.inSeconds % 60)}',
                      style: const TextStyle(
                        color: gold,
                        fontSize: 23,
                        fontWeight: FontWeight.bold,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class Postcard extends StatefulWidget {
  final City city;
  final Forecast f;
  final GlobalKey boundary;
  final VoidCallback share;
  const Postcard(this.city, this.f, this.boundary, this.share, {super.key});
  @override
  State<Postcard> createState() => _PostcardState();
}

class _PostcardState extends State<Postcard> {
  String? loaded;
  @override
  Widget build(BuildContext context) {
    final options = Preferences.of(context),
        pet = Pet.values[options.data['pet'] ?? 0],
        mood = moodOf(widget.f);
    final path = animationPath(pet, mood, false);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RepaintBoundary(
          key: widget.boundary,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: ColoredBox(
              color: blue,
              child: CustomPaint(
                painter: Forest(true),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(17, 18, 17, 28),
                  child: DefaultTextStyle.merge(
                    style: const TextStyle(color: Colors.white),
                    child: Column(
                      children: [
                        const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.auto_awesome, size: 16, color: gold),
                            SizedBox(width: 8),
                            Text(
                              WinterRu.wish,
                              style: TextStyle(
                                color: gold,
                                fontWeight: FontWeight.bold,
                                fontSize: 17,
                              ),
                            ),
                          ],
                        ),
                        Row(
                          children: [
                            Expanded(
                              flex: 4,
                              child: FestivePet(
                                pet,
                                mood,
                                still: true,
                                key: ValueKey(path),
                                loaded: () {
                                  WidgetsBinding.instance.addPostFrameCallback((
                                    _,
                                  ) {
                                    if (mounted && loaded != path) {
                                      setState(() => loaded = path);
                                    }
                                  });
                                },
                              ),
                            ),
                            Expanded(
                              flex: 5,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    widget.city.name,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 18,
                                    ),
                                  ),
                                  FittedBox(
                                    child: Text(
                                      options.degree(widget.f.temp, full: true),
                                      style: const TextStyle(
                                        fontSize: 36,
                                        color: gold,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  Text(Ru.weather(widget.f.code)),
                                ],
                              ),
                            ),
                          ],
                        ),
                        Text(
                          SeasonalTheme.wish(SeasonDate.of(context)),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 18,
                            height: 1.28,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 14),
                        const Text(
                          '${Ru.name}   ·   Open-Meteo',
                          style: TextStyle(
                            color: Color(0xffe6e3ff),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: gold,
              foregroundColor: blue,
            ),
            onPressed: loaded == path ? widget.share : null,
            icon: const Icon(Icons.ios_share_rounded),
            label: const Text(WinterRu.share),
          ),
        ),
      ],
    );
  }
}
