import 'glass.dart';
import '../seasonal/theme.dart';
import '../seasonal/host.dart';
import '../seasonal/pet.dart';
import '../l10n/new_year_ru.dart';

import 'package:material_ui/material_ui.dart';
import 'package:lottie/lottie.dart';

import '../domain/mascot.dart';
import '../domain/weather.dart';
import '../l10n/pets.dart';
import 'preferences.dart';

class Buddy extends StatefulWidget {
  final Forecast forecast;
  final Occasion? surprise;
  const Buddy(this.forecast, {this.surprise, super.key});
  @override
  State<Buddy> createState() => _BuddyState();
}

class _BuddyState extends State<Buddy> {
  int taps = 0;
  @override
  void didUpdateWidget(Buddy old) {
    super.didUpdateWidget(old);
    if (old.surprise != widget.surprise ||
        moodOf(old.forecast) != moodOf(widget.forecast)) {
      taps = 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final pet = Pet.values[Preferences.of(context).data['pet'] ?? 0];
    final mood = moodOf(widget.forecast);
    final winter = SeasonalTheme.isNewYear(
      Preferences.of(context),
      SeasonDate.of(context),
    );
    final lines = winter ? WinterRu.lines[mood]! : PetsRu.lines[mood]!;
    final event = taps == 0 ? widget.surprise : null;
    final text = PetsRu.surprises[event] ?? lines[taps % lines.length];
    final quiet = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      button: true,
      hint: PetsRu.tap,
      child: GestureDetector(
        key: const Key('petTap'),
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => taps++),
        child: Row(
          children: [
            Expanded(
              flex: 4,
              child: Stack(
                alignment: Alignment.topRight,
                children: [
                  if (winter)
                    FestivePet(pet, mood, taps: taps)
                  else
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 260),
                      child: Lottie.asset(
                        animationPath(pet, mood, taps.isOdd),
                        key: ValueKey((pet, mood, taps.isOdd)),
                        animate: !quiet,
                        repeat: true,
                        frameRate: FrameRate.composition,
                        fit: BoxFit.contain,
                        width: 148,
                        height: 132,
                      ),
                    ),
                  if (event != null)
                    CircleAvatar(
                      radius: 17,
                      backgroundColor: const Color(0xffffd16d),
                      child: Icon(
                        switch (event) {
                          Occasion.snow => Icons.ac_unit,
                          Occasion.storm => Icons.bolt,
                          Occasion.birthday => Icons.cake,
                        },
                        size: 21,
                        color: const Color(0xff402944),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              flex: 6,
              child: Stack(
                alignment: Alignment.centerLeft,
                children: [
                  GlassCard(
                    radius: 23,
                    margin: const EdgeInsets.only(left: 8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 15,
                      vertical: 14,
                    ),
                    child: AnimatedSize(
                      duration: const Duration(milliseconds: 200),
                      child: Text(
                        text,
                        style: TextStyle(
                          inherit: false,
                          fontFamily: const bool.fromEnvironment('PREVIEW')
                              ? 'Roboto'
                              : null,
                          fontSize: 15,
                          height: 1.28,
                          fontWeight: FontWeight.w600,
                          color: GlassCard.ink(context),
                        ),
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
