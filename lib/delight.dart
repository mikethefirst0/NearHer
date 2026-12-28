import 'package:material_ui/material_ui.dart';

import 'lang.dart' show tr;
import 'style.dart';

/// A short check-mark bloom for a completed action. Purely visual, never
/// blocks touches, and is skipped with reduce-motion.
void celebrate(BuildContext context, {Color? color}) {
  if (MediaQuery.disableAnimationsOf(context)) return;
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  final accent = color ?? Theme.of(context).colorScheme.primary;
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => _Bloom(
      accent,
      onDone: () {
        entry.remove();
        entry.dispose();
      },
    ),
  );
  overlay.insert(entry);
}

class _Bloom extends StatelessWidget {
  const _Bloom(this.color, {required this.onDone});
  final Color color;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Center(
      child: TweenAnimationBuilder<double>(
        key: const ValueKey('success-bloom'),
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 900),
        onEnd: onDone,
        builder: (context, t, child) {
          final grow = Curves.easeOutBack.transform((t / .4).clamp(0, 1));
          final fade = 1 - Curves.easeIn.transform(((t - .6) / .4).clamp(0, 1));
          return Opacity(
            opacity: fade,
            child: SizedBox.square(
              dimension: 160,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  // A single ring expanding away from the badge.
                  Container(
                    width: 72 + 88 * t,
                    height: 72 + 88 * t,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: color.withValues(alpha: (1 - t) * .5),
                        width: 3,
                      ),
                    ),
                  ),
                  Transform.scale(scale: grow, child: child),
                ],
              ),
            ),
          );
        },
        child: Container(
          width: 72,
          height: 72,
          decoration: BoxDecoration(shape: BoxShape.circle, color: color),
          child: Icon(
            Icons.check_rounded,
            size: 40,
            color: Theme.of(context).colorScheme.surface,
          ),
        ),
      ),
    ),
  );
}

/// Illustration mark for empty states.
class EmptyMark extends StatelessWidget {
  const EmptyMark(this.icon, {super.key});
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return ExcludeSemantics(
      child: Center(
        child: Container(
          width: 88,
          height: 88,
          decoration: BoxDecoration(shape: BoxShape.circle, color: c.surface),
          child: Icon(icon, size: 40, color: c.primary),
        ),
      ),
    );
  }
}

/// Placeholder bars shown while content loads; still with reduce-motion.
class Skeleton extends StatefulWidget {
  const Skeleton({super.key});

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton>
    with SingleTickerProviderStateMixin {
  late final pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
    value: 1,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      pulse.value = 1;
    } else if (!pulse.isAnimating) {
      pulse.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.surfaceContainerHighest;
    return Semantics(
      label: tr('Загрузка'),
      child: FadeTransition(
        opacity: Tween(begin: .45, end: 1.0).animate(pulse),
        child: Padding(
          padding: const EdgeInsets.all(Space.l),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final width in const [1.0, .8, .6])
                FractionallySizedBox(
                  widthFactor: width,
                  child: Container(
                    height: Space.l,
                    margin: const EdgeInsets.only(bottom: Space.m),
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(Radii.sm),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
