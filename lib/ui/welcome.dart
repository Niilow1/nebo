import 'glass.dart';

import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../data/disk.dart';
import '../main.dart';
import '../l10n/more.dart';
import 'sky.dart';

final ready = StateProvider<bool>(
  (ref) => ref.read(api).store.getBool('welcome2') ?? false,
);
final mode = StateProvider<ThemeMode>(
  (ref) => ThemeMode.values[ref.read(api).store.getInt('theme') ?? 0],
);

class Welcome extends ConsumerWidget {
  final bool settings;
  const Welcome({super.key, this.settings = false});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.read(api).store;
    return Scaffold(
      body: Stack(
        children: [
          const Positioned.fill(child: Sky(null)),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.wb_sunny_rounded,
                        size: 60,
                        color: Color(0xffffd66b),
                      ),
                      const SizedBox(height: 18),
                      Text(
                        settings ? More.settings : More.welcome,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 30,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (!settings)
                        const Padding(
                          padding: EdgeInsets.all(12),
                          child: Text(
                            More.intro,
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.white, fontSize: 17),
                          ),
                        ),
                      GlassCard(
                        padding: EdgeInsets.zero,
                        intensity: 0,
                        child: Padding(
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                More.theme,
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 8,
                                children: [
                                  for (final m in ThemeMode.values)
                                    ChoiceChip(
                                      shape: const StadiumBorder(),
                                      backgroundColor: Colors.white12,
                                      label: Text(More.modes[m.index]),
                                      selected: ref.watch(mode) == m,
                                      onSelected: (_) {
                                        ref.read(mode.notifier).state = m;
                                        prefs.setInt('theme', m.index);
                                      },
                                    ),
                                ],
                              ),
                              if (cloud) const Account(),
                              const SizedBox(height: 18),
                              FilledButton(
                                onPressed: () {
                                  if (settings) {
                                    Navigator.pop(context);
                                  } else {
                                    prefs.setBool('welcome2', true);
                                    ref.read(ready.notifier).state = true;
                                  }
                                },
                                child: const Text(More.done),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class Account extends ConsumerStatefulWidget {
  const Account({super.key});
  @override
  ConsumerState<Account> createState() => _AccountState();
}

class _AccountState extends ConsumerState<Account> {
  final user = TextEditingController(), pass = TextEditingController();
  String? name, message;
  bool busy = true;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final cred = await Disk.credentials();
      name = cred?.first;
    } catch (_) {
      message = More.failed;
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  void dispose() {
    user.dispose();
    pass.dispose();
    super.dispose();
  }

  Future<void> sync() async {
    setState(() {
      busy = true;
      message = null;
    });
    final client = http.Client();
    try {
      final list = ref.read(cities);
      final creds = name == null
          ? [user.text.trim(), pass.text.trim()]
          : (await Disk.credentials())!;
      final merged = await Disk.merge(client, list, creds.first, creds.last);
      if (!mounted) return;
      await Disk.vault.write(key: Disk.key, value: jsonEncode(creds));
      if (!mounted) return;
      name = creds.first;
      pass.clear();
      final current = ref.read(cities);
      final combined = [
        ...current,
        ...merged.where((c) => !current.any((e) => e.id == c.id)),
      ];
      ref.read(cities.notifier).state = combined;
      await ref
          .read(api)
          .store
          .setStringList(
            'cities',
            combined.map((e) => jsonEncode(e.json)).toList(),
          );
      message = More.synced;
    } on Conflict {
      message = More.conflict;
    } catch (_) {
      message = More.failed;
    } finally {
      client.close();
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Divider(height: 28),
      Text(More.account, style: Theme.of(context).textTheme.titleLarge),
      if (busy)
        const LinearProgressIndicator()
      else if (name == null) ...[
        const Text(More.cloudInfo),
        TextField(
          controller: user,
          autocorrect: false,
          decoration: const InputDecoration(labelText: More.user),
        ),
        TextField(
          controller: pass,
          obscureText: true,
          enableSuggestions: false,
          autocorrect: false,
          decoration: const InputDecoration(labelText: More.pass),
        ),
        OutlinedButton(onPressed: sync, child: const Text(More.login)),
      ] else ...[
        Text(name!),
        OutlinedButton(onPressed: sync, child: const Text(More.sync)),
        TextButton(
          onPressed: () async {
            try {
              await Disk.vault.delete(key: Disk.key);
              if (mounted) {
                setState(() {
                  name = null;
                  message = null;
                  user.clear();
                });
              }
            } catch (_) {
              if (mounted) setState(() => message = More.failed);
            }
          },
          child: const Text(More.logout),
        ),
      ],
      if (message != null) Text(message!),
    ],
  );
}
