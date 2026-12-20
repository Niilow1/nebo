import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/options.dart';
import '../main.dart';

final preferences = StateProvider<Options>((ref) {
  final store = ref.read(api).store;
  final saved = store.getString('options3');
  return Options(
    saved == null
        ? {'alarm': store.getBool('alarm') ?? false}
        : jsonDecode(saved),
  );
});

class Preferences extends InheritedWidget {
  final Options value;
  const Preferences({super.key, required super.child, required this.value});
  static Options of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<Preferences>()?.value ??
      const Options();
  @override
  bool updateShouldNotify(Preferences oldWidget) => oldWidget.value != value;
}
