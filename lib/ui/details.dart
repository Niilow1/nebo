import 'hourly.dart';
export 'hourly.dart' show DayView;
import 'glass.dart';
import 'lunar.dart';
import 'preferences.dart';

import 'package:material_ui/material_ui.dart';

import '../domain/weather.dart';
import '../domain/outlook.dart';
import '../l10n/ru.dart';
import '../l10n/more.dart';
import '../data/extended.dart';
import 'forecast.dart';
import 'atlas.dart';

void openPage(BuildContext context, Widget page) =>
    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page));

class Extras extends StatelessWidget {
  final City city;
  final Forecast f;
  const Extras(this.city, this.f, {super.key});
  @override
  Widget build(BuildContext context) {
    final score = comfort(f);
    return Column(
      children: [
        GlassCard(
          radius: 30,
          padding: EdgeInsets.zero,
          margin: const EdgeInsets.only(bottom: 12),
          child: Row(
            children: [
              for (final option in [
                (Icons.map_outlined, More.map, Atlas(city) as Widget),
                (Icons.calendar_month, More.month, Month(city, f)),
                (Icons.auto_awesome_outlined, More.helper, Assistant(city, f)),
              ])
                Expanded(
                  child: InkWell(
                    onTap: () => openPage(context, option.$3),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Column(
                        children: [
                          Icon(option.$1, color: GlassCard.ink(context)),
                          Text(
                            option.$2,
                            style: TextStyle(
                              color: GlassCard.ink(context),
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        LunarWater(city, f),
        if (Preferences.of(context).card('comfort'))
          GlassCard(
            padding: EdgeInsets.zero,
            margin: const EdgeInsets.only(bottom: 12),
            child: ExpansionTile(
              shape: const Border(),
              collapsedShape: const Border(),
              title: const Text(More.comfortTitle),
              leading: SizedBox.square(
                dimension: 42,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    CircularProgressIndicator(
                      value: score / 100,
                      backgroundColor: Colors.black12,
                      color: Color.lerp(
                        Colors.orange,
                        Colors.teal,
                        score / 100,
                      ),
                    ),
                    Text('$score'),
                  ],
                ),
              ),
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    '$score / 100 · ${More.score.replaceAll('20°', Preferences.of(context).degree(20, full: true))}',
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class Month extends StatefulWidget {
  final City city;
  final Forecast f;
  const Month(this.city, this.f, {super.key});
  @override
  State<Month> createState() => _MonthState();
}

class _MonthState extends State<Month> {
  late Future<Json> future = seasonal(widget.city);
  @override
  Widget build(BuildContext context) {
    final d = widget.f.daily;
    return Scaffold(
      appBar: AppBar(title: Text('${More.month} · ${widget.city.name}')),
      body: SafeArea(
        child: FutureBuilder<Json>(
          future: future,
          builder: (_, snapshot) {
            final model = snapshot.data;
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Text(More.model),
                if (snapshot.connectionState == ConnectionState.waiting)
                  const LinearProgressIndicator(),
                if (snapshot.hasError)
                  TextButton(
                    onPressed: () =>
                        setState(() => future = seasonal(widget.city)),
                    child: const Text('${More.error} · ${More.tryAgain}'),
                  ),
                for (int i = 0; i < 30; i++) ...[
                  if (i == 16)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 14),
                      child: Text(More.later, style: bold),
                    ),
                  Builder(
                    builder: (_) {
                      final date = DateTime.parse('${d['time'][0]}T00:00:00Z')
                          .add(Duration(days: i));
                      final iso = date.toIso8601String().substring(0, 10);
                      final int j = d['time'].indexOf(iso),
                          k = model?['time'].indexOf(iso) ?? -1;
                      num? value(String name) => j >= 0
                          ? d[name][j]
                          : i >= 16 && model != null
                          ? ensemble(model, name, k)
                          : null;
                      final lo = value('temperature_2m_min'),
                          hi = value('temperature_2m_max');
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Text(shortDate(iso)),
                        title: Text(Ru.week[date.weekday - 1]),
                        onTap: j >= 0
                            ? () => openPage(
                                context,
                                DayView(widget.city, widget.f, j),
                              )
                            : null,
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (j >= 0 && d['weather_code'][j] != null)
                              symbol(d['weather_code'][j], false, 22),
                            const SizedBox(width: 6),
                            Text(
                              lo == null || hi == null
                                  ? More.no
                                  : '${i >= 16 ? '≈ ' : ''}${Preferences.of(context).degree(lo)} / ${Preferences.of(context).degree(hi)}',
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ],
                const Text('Open-Meteo · ECMWF'),
              ],
            );
          },
        ),
      ),
    );
  }
}

class Assistant extends StatefulWidget {
  final City city;
  final Forecast f;
  const Assistant(this.city, this.f, {super.key});
  @override
  State<Assistant> createState() => _AssistantState();
}

class _AssistantState extends State<Assistant> {
  final input = TextEditingController();
  String? reply;
  void ask(String q) {
    if (q.trim().isEmpty) return;
    setState(() => reply = answer(widget.f, q, Preferences.of(context)));
  }

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text('${More.helper} · ${widget.city.name}')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          Text(
            More.local.replaceAll(
              '−20°',
              Preferences.of(context).degree(-20, full: true),
            ),
          ),
          const SizedBox(height: 18),
          TextField(
            controller: input,
            onSubmitted: ask,
            decoration: InputDecoration(
              hintText: More.hint,
              border: const OutlineInputBorder(),
              suffixIcon: IconButton(
                onPressed: () => ask(input.text),
                icon: const Icon(Icons.send),
              ),
            ),
          ),
          if (reply != null)
            GlassCard(
              padding: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Text(reply!, style: bold),
              ),
            ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: [
              for (final q in More.questions)
                GlassCard(
                  radius: 50,
                  intensity: 0,
                  padding: EdgeInsets.zero,
                  child: TextButton(
                    child: Text(q),
                    onPressed: () {
                      input.text = q;
                      ask(q);
                    },
                  ),
                ),
            ],
          ),
        ],
      ),
    ),
  );
}
