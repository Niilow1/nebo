import 'dart:ui' show ImageFilter;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

class GlassScene extends StatefulWidget {
  final bool light, cold;
  final Widget child;
  const GlassScene({
    super.key,
    required this.light,
    required this.cold,
    required this.child,
  });
  @override
  State<GlassScene> createState() => _Scene();
}

class _Scene extends State<GlassScene> with WidgetsBindingObserver {
  bool simple = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    check();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) check();
  }

  Future<void> check() async {
    try {
      final v =
          await const MethodChannel('skyletter/glass')
              .invokeMethod<bool>('simple') ??
          false;
      if (mounted && v != simple) setState(() => simple = v);
    } on PlatformException {
      if (mounted) setState(() => simple = true);
    } on MissingPluginException {
      /* iOS and tests */
    }
  }

  @override
  Widget build(BuildContext context) => _Palette(
    widget.light,
    widget.cold,
    simple || MediaQuery.disableAnimationsOf(context),
    BackdropGroup(child: widget.child),
  );
}

class _Palette extends InheritedWidget {
  final bool light, cold, simple;
  const _Palette(this.light, this.cold, this.simple, Widget child)
    : super(child: child);
  @override
  bool updateShouldNotify(_Palette old) =>
      light != old.light || cold != old.cold || simple != old.simple;
}

class GlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding, margin;
  final double radius, intensity;
  const GlassCard({
    super.key,
    required this.child,
    this.radius = 28,
    this.padding = const EdgeInsets.all(18),
    this.margin = EdgeInsets.zero,
    this.intensity = 1,
  });
  static Color ink(BuildContext c) =>
      c.dependOnInheritedWidgetOfExactType<_Palette>()?.light == true
      ? const Color(0xff08182d)
      : Colors.white;
  @override
  Widget build(BuildContext context) {
    final p = context.dependOnInheritedWidgetOfExactType<_Palette>();
    final light = p?.light ?? Theme.of(context).brightness == Brightness.light;
    final fg = light ? const Color(0xff08182d) : Colors.white;
    final tint = p?.cold == true
        ? const Color(0xffdbf2ff)
        : const Color(0xfffff4df);
    final r = BorderRadius.circular(radius);
    final theme = Theme.of(context);
    final sub = fg.withValues(alpha: light ? .86 : .70);
    final body = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: r,
        border: Border.all(color: Colors.white.withValues(alpha: .23)),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            for (final a in light ? [.40, .30] : [.20, .08])
              Color.alphaBlend(
                tint.withValues(alpha: a),
                light ? const Color(0x70d9eeff) : const Color(0x99020c24),
              ),
          ],
        ),
      ),
      child: Theme(
        data: theme.copyWith(
          colorScheme: theme.colorScheme.copyWith(
            onSurface: fg,
            onSurfaceVariant: sub,
            primary: p == null ? theme.colorScheme.primary : fg,
          ),
          textTheme: theme.textTheme.apply(bodyColor: fg, displayColor: fg),
          iconTheme: IconThemeData(color: fg),
        ),
        child: DefaultTextStyle(
          style: theme.textTheme.bodyMedium!.copyWith(color: fg),
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
    return Padding(
      padding: margin,
      child: RepaintBoundary(
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: r,
            boxShadow: const [
              BoxShadow(
                color: Color(0x10071835),
                blurRadius: 18,
                offset: Offset(0, 6),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: r,
            child: intensity <= 0 || p?.simple == true
                ? body
                : BackdropFilter.grouped(
                    filter: ImageFilter.blur(
                      sigmaX: (24 * intensity).clamp(20, 28),
                      sigmaY: (24 * intensity).clamp(20, 28),
                    ),
                    child: body,
                  ),
          ),
        ),
      ),
    );
  }
}
