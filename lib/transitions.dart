import 'package:material_ui/material_ui.dart';

import 'feel.dart';
import 'style.dart';

/// Opens [page] as a container transform: the new screen grows out of the
/// widget that owns [card] and shrinks back into it on return.
Future<T?> openFrom<T>(BuildContext card, WidgetBuilder page) {
  Feel.select();
  final navigator = Navigator.of(card);
  final box = card.findRenderObject()! as RenderBox;
  final origin =
      box.localToGlobal(
        Offset.zero,
        ancestor: navigator.context.findRenderObject(),
      ) &
      box.size;
  final duration = Motion.of(card, Motion.slow);
  return navigator.push(
    PageRouteBuilder<T>(
      transitionDuration: duration,
      reverseTransitionDuration: duration,
      pageBuilder: (context, _, _) => page(context),
      transitionsBuilder: (context, animation, _, child) =>
          _Container(origin, animation, child),
    ),
  );
}

/// Gives [builder] a callback that opens [page] out of the built widget.
class OpenCard extends StatelessWidget {
  const OpenCard({super.key, required this.page, required this.builder});
  final WidgetBuilder page;
  final Widget Function(VoidCallback open) builder;

  @override
  Widget build(BuildContext context) =>
      Builder(builder: (card) => builder(() => openFrom(card, page)));
}

class _Container extends StatelessWidget {
  const _Container(this.origin, this.animation, this.child);
  final Rect origin;
  final Animation<double> animation;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final surface = Theme.of(context).scaffoldBackgroundColor;
    return LayoutBuilder(
      builder: (context, box) {
        final full = Offset.zero & box.biggest;
        return AnimatedBuilder(
          animation: animation,
          child: child,
          builder: (context, child) {
            final t = Motion.emphasized.transform(animation.value);
            return Stack(
              children: [
                Positioned.fromRect(
                  rect: Rect.lerp(origin, full, t)!,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(Radii.lg * (1 - t)),
                    child: ColoredBox(
                      color: surface.withValues(alpha: (t * 4).clamp(0, 1)),
                      child: Opacity(
                        opacity: ((t - .15) / .6).clamp(0, 1),
                        child: OverflowBox(
                          alignment: Alignment.topCenter,
                          minWidth: full.width,
                          maxWidth: full.width,
                          minHeight: full.height,
                          maxHeight: full.height,
                          child: child,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

/// Shared-element flight that keeps text styles while in the overlay.
class Flight extends StatelessWidget {
  const Flight({super.key, required this.tag, required this.child});
  final Object tag;
  final Widget child;

  @override
  Widget build(BuildContext context) => Hero(
    tag: tag,
    // The shuttle is built afresh: show final values, not another count-up.
    flightShuttleBuilder: (context, _, _, _, to) => MediaQuery(
      data: MediaQuery.of(to).copyWith(disableAnimations: true),
      child: Material(
        type: MaterialType.transparency,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: (to.widget as Hero).child,
        ),
      ),
    ),
    child: Material(type: MaterialType.transparency, child: child),
  );
}
