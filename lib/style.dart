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
  );
  final bg = theme == 'AMOLED'
      ? Colors.black
      : dark
      ? const Color(0xff19171e)
      : wallpaper != null
      ? scheme.surface
      : blue
      ? const Color(0xfff1f6fc)
      : const Color(0xfffff7f6);
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surfaceContainerLow,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: scheme.outlineVariant),
      ),
    ),
    chipTheme: ChipThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      side: BorderSide(color: scheme.outlineVariant),
      selectedColor: scheme.secondaryContainer,
    ),
    scaffoldBackgroundColor: bg,
    appBarTheme: AppBarTheme(
      backgroundColor: bg,
      scrolledUnderElevation: 0,
      centerTitle: false,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: scheme.surface,
      height: 72,
      indicatorColor: scheme.primaryContainer,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 52),
        textStyle: const TextStyle(
          fontFamily: 'Roboto',
          fontWeight: FontWeight.w600,
          fontSize: 16,
        ),
      ),
    ),
  );
}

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
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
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
  padding: const EdgeInsets.only(bottom: 8),
  child: Text(
    text,
    style: const TextStyle(
      fontSize: 20,
      height: 1.25,
      fontWeight: FontWeight.w700,
    ),
  ),
);
const gap = SizedBox(height: 12);

class Ring extends StatelessWidget {
  const Ring(this.r, {super.key});
  final Rhythm r;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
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
          tween: Tween(begin: 0, end: value),
          curve: Curves.easeOutCubic,
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 460),
          builder: (_, v, child) => CustomPaint(
            painter: _Arc(v, c.primary, c.onPrimaryContainer, forecast),
            child: child,
          ),
          child: Center(
            child: r.day == null
                ? Icon(Icons.spa_outlined, size: 52, color: c.primary)
                : FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${r.day}',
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
