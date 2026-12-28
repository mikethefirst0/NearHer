import 'dart:math' as math;

import 'package:material_ui/material_ui.dart' hide Text;

import 'lang.dart';

import 'cycle.dart';
import 'journal.dart';

/// Accent of the wallpaper palette on Android 12 and newer; null elsewhere.
Color? systemAccent;

ThemeData palette(bool partner, String theme, bool dark) {
  final wallpaper = theme == Journal.materialYou ? systemAccent : null;
  final blue =
      wallpaper == null && (theme == 'Океан' || (partner && theme != 'Роза'));
  final seed =
      wallpaper ?? (blue ? const Color(0xff275f87) : const Color(0xff9e3d61));
  final scheme = ColorScheme.fromSeed(
    seedColor: seed,
    brightness: dark ? Brightness.dark : Brightness.light,
    dynamicSchemeVariant: wallpaper != null
        ? DynamicSchemeVariant.tonalSpot
        : DynamicSchemeVariant.fidelity,
  );
  final bg = theme == 'AMOLED'
      ? Colors.black
      : dark
      ? const Color(0xff1b1517)
      : wallpaper != null
      ? scheme.surface
      : blue
      ? const Color(0xfff1f6fc)
      : const Color(0xfffbf6f3);
  final text = _typography(scheme);
  final shape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(Radii.md),
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: 'Manrope',
    textTheme: text,
    splashFactory: InkSparkle.splashFactory,
    visualDensity: VisualDensity.standard,
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
      },
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surfaceContainerLow,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: Space.l,
        vertical: Space.m + 2,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.md),
        borderSide: BorderSide(color: scheme.outlineVariant),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.md),
        borderSide: BorderSide(color: scheme.outlineVariant),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.md),
        borderSide: BorderSide(color: scheme.primary, width: 2),
      ),
    ),
    chipTheme: ChipThemeData(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.sm),
      ),
      side: BorderSide(color: scheme.outlineVariant),
      selectedColor: scheme.secondaryContainer,
      labelStyle: text.labelLarge,
      padding: const EdgeInsets.symmetric(horizontal: Space.s, vertical: 6),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: scheme.surfaceContainerLow,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.lg),
      ),
    ),
    listTileTheme: ListTileThemeData(
      shape: shape,
      minVerticalPadding: Space.m,
      contentPadding: const EdgeInsets.symmetric(horizontal: Space.l),
      titleTextStyle: text.titleMedium,
      subtitleTextStyle: text.bodyMedium?.copyWith(
        color: scheme.onSurfaceVariant,
      ),
    ),
    dividerTheme: DividerThemeData(
      color: scheme.outlineVariant.withValues(alpha: .5),
      space: Space.xl,
      thickness: 1,
    ),
    scaffoldBackgroundColor: bg,
    appBarTheme: AppBarTheme(
      backgroundColor: bg,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: text.titleLarge,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: scheme.surfaceContainer,
      height: 76,
      elevation: 0,
      indicatorColor: scheme.primaryContainer,
      indicatorShape: const StadiumBorder(),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => text.labelMedium?.copyWith(
          fontWeight: s.contains(WidgetState.selected)
              ? FontWeight.w700
              : FontWeight.w500,
        ),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: scheme.surfaceContainerLow,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(Radii.xl)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: scheme.surfaceContainerHigh,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.xl),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: shape,
      backgroundColor: scheme.inverseSurface,
      contentTextStyle: text.bodyMedium?.copyWith(
        color: scheme.onInverseSurface,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 52),
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: Space.xl),
        textStyle: text.labelLarge?.copyWith(fontSize: 16),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 52),
        shape: const StadiumBorder(),
        side: BorderSide(color: scheme.outlineVariant),
        textStyle: text.labelLarge?.copyWith(fontSize: 16),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 48),
        shape: const StadiumBorder(),
        textStyle: text.labelLarge,
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        minimumSize: const Size(48, 48),
        textStyle: text.labelLarge,
      ),
    ),
  );
}

/// Spacing scale (dp). Use instead of ad-hoc paddings.
abstract final class Space {
  static const double xs = 4, s = 8, m = 12, l = 16, xl = 24, xxl = 32;
}

/// Corner radii (dp).
abstract final class Radii {
  static const double sm = 12, md = 16, lg = 24, xl = 28;
}

/// Motion tokens: durations and curves shared by all animations.
abstract final class Motion {
  static const fast = Duration(milliseconds: 150);
  static const medium = Duration(milliseconds: 260);
  static const slow = Duration(milliseconds: 420);
  static const enter = Curves.easeOutCubic;
  static const exit = Curves.easeInCubic;
  static const emphasized = Curves.easeInOutCubicEmphasized;

  /// Returns [d], or zero when the system asks to reduce motion.
  static Duration of(BuildContext context, Duration d) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : d;
}

/// Soft accent per cycle phase — the app's visual signature.
abstract final class PhaseColors {
  static Color menstrual(bool dark) =>
      dark ? const Color(0xffe8899f) : const Color(0xffb8476a);
  static Color follicular(bool dark) =>
      dark ? const Color(0xff9fd3b8) : const Color(0xff3f7d62);
  static Color ovulation(bool dark) =>
      dark ? const Color(0xfff2c38b) : const Color(0xffa8692a);
  static Color luteal(bool dark) =>
      dark ? const Color(0xffbcaee8) : const Color(0xff6a58a8);
}

FontVariation _w(double w) => FontVariation('wght', w);

TextStyle _t(double size, double weight, double height, [double ls = 0]) =>
    TextStyle(
      fontFamily: 'Manrope',
      fontSize: size,
      height: height,
      letterSpacing: ls,
      fontWeight: FontWeight.values[((weight ~/ 100) - 1).clamp(0, 8)],
      fontVariations: [_w(weight)],
    );

TextTheme _typography(ColorScheme c) {
  final base = TextTheme(
    displayLarge: _t(56, 700, 1.05, -1.2),
    displayMedium: _t(44, 700, 1.08, -.8),
    displaySmall: _t(36, 700, 1.1, -.5),
    headlineLarge: _t(32, 700, 1.15, -.4),
    headlineMedium: _t(28, 700, 1.18, -.3),
    headlineSmall: _t(24, 700, 1.2, -.2),
    titleLarge: _t(20, 700, 1.25, -.1),
    titleMedium: _t(16, 650, 1.3),
    titleSmall: _t(14, 650, 1.3),
    bodyLarge: _t(16, 450, 1.45),
    bodyMedium: _t(14, 450, 1.45),
    bodySmall: _t(12, 500, 1.4),
    labelLarge: _t(14, 650, 1.2),
    labelMedium: _t(12, 600, 1.2),
    labelSmall: _t(11, 600, 1.2),
  );
  return base.apply(bodyColor: c.onSurface, displayColor: c.onSurface);
}

/// Tabular figures for dates, counters and lab values.
const tabular = [FontFeature.tabularFigures()];

const _months = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];
String displayDay(String isoDay) {
  if (!english) return isoDay.split('-').reversed.join('.');
  final p = isoDay.split('-');
  return '${int.parse(p[2])} ${_months[int.parse(p[1]) - 1].substring(0, 3)} ${p[0]}';
}

String pretty(DateTime d) => english
    ? '${d.day} ${_months[d.month - 1]}'
    : '${d.day} ${const ['января', 'февраля', 'марта', 'апреля', 'мая', 'июня', 'июля', 'августа', 'сентября', 'октября', 'ноября', 'декабря'][d.month - 1]}';

class Panel extends StatelessWidget {
  const Panel(this.children, {super.key, this.tint = false});
  final List<Widget> children;
  final bool tint;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: Space.m),
      padding: const EdgeInsets.all(Space.l),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(Radii.lg),
        color: tint ? c.primaryContainer : c.surfaceContainerLow,
        border: Border.all(color: c.outlineVariant.withValues(alpha: .44)),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: children,
        ),
      ),
    );
  }
}

Widget title(String text) => Padding(
  padding: const EdgeInsets.only(bottom: Space.s),
  child: Builder(
    builder: (context) => Text(
      text,
      style: Theme.of(context).textTheme.titleLarge?.copyWith(fontSize: 20),
    ),
  ),
);
const gap = SizedBox(height: 12);

/// A number that counts to its value; instant with reduce-motion.
class CountUp extends StatelessWidget {
  const CountUp(
    this.value,
    this.format, {
    super.key,
    this.style,
    this.textKey,
    this.intro = true,
  });
  final num value;
  final String Function(double) format;
  final TextStyle? style;
  final Key? textKey;

  /// Count from zero on first show, not only when the value changes.
  final bool intro;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: intro ? 0 : null, end: value.toDouble()),
    duration: Motion.of(context, Motion.slow),
    curve: Motion.enter,
    builder: (_, v, _) => Text(
      format(v),
      key: textKey,
      style: (style ?? const TextStyle()).copyWith(fontFeatures: tabular),
    ),
  );
}

/// Accent of a cycle phase; the theme primary when the phase is unknown.
Color phaseColor(String phase, ColorScheme c) {
  final dark = c.brightness == Brightness.dark;
  return switch (phase) {
    'menstrual' => PhaseColors.menstrual(dark),
    'follicular' => PhaseColors.follicular(dark),
    'ovulation' => PhaseColors.ovulation(dark),
    'luteal' => PhaseColors.luteal(dark),
    _ => c.primary,
  };
}

class Ring extends StatelessWidget {
  const Ring(this.r, {super.key, this.intro = true});
  final Rhythm r;
  final bool intro;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final ink = phaseColor(r.phase, c);
    final value = ((r.day ?? 0) / (r.average ?? 28)).clamp(0.0, 1.0);
    final forecast =
        r.next != null &&
            !r.next!.isBefore(r.today) &&
            r.included(r.periods.first)
        ? math.min(.22, r.markingDays / (r.average ?? 28))
        : 0.0;
    return Center(
      child: SizedBox.square(
        dimension: 192,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: intro ? 0 : value, end: value),
          curve: Motion.enter,
          duration: Motion.of(context, Motion.slow),
          builder: (_, v, child) => CustomPaint(
            painter: _Arc(v, ink, c.onPrimaryContainer, forecast),
            child: child,
          ),
          child: Center(
            child: r.day == null
                ? Icon(Icons.spa_outlined, size: 52, color: ink)
                : FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CountUp(
                          r.day!,
                          (v) => '${v.round()}',
                          intro: intro,
                          style: TextStyle(
                            fontSize: 52,
                            height: 1.05,
                            fontWeight: FontWeight.w600,
                            color: c.onPrimaryContainer,
                          ),
                        ),
                        const Text('день цикла'),
                      ],
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

class _Arc extends CustomPainter {
  final double v;
  final Color ink, dot;
  final double forecast;
  _Arc(this.v, this.ink, this.dot, this.forecast);
  @override
  void paint(Canvas canvas, Size size) {
    final o = size.center(Offset.zero);
    final pen = Paint()
      ..strokeWidth = 11
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke
      ..color = ink.withValues(alpha: .14);
    canvas.drawCircle(o, 83, pen);
    if (forecast > 0) {
      final sweep = 2 * math.pi * forecast;
      canvas.drawArc(
        Rect.fromCircle(center: o, radius: 94),
        -math.pi / 2 - sweep,
        sweep,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round
          ..color = dot.withValues(alpha: .7),
      );
    }
    final a = math.pi * 2 * v;
    canvas.drawArc(
      Rect.fromCircle(center: o, radius: 83),
      -math.pi / 2,
      a,
      false,
      pen..color = ink,
    );
    for (var i = 0; i < 36; i++) {
      canvas.drawCircle(
        o + Offset.fromDirection(i * math.pi / 18, 68),
        i % 3 == 0 ? 1.7 : .8,
        Paint()..color = ink.withValues(alpha: .48),
      );
    }
    if (v > 0) {
      final p = o + Offset.fromDirection(a - math.pi / 2, 83);
      canvas.drawCircle(p, 9, Paint()..color = Colors.white);
      canvas.drawCircle(p, 6, Paint()..color = dot);
    }
  }

  @override
  bool shouldRepaint(_Arc old) =>
      v != old.v ||
      ink != old.ink ||
      dot != old.dot ||
      forecast != old.forecast;
}
