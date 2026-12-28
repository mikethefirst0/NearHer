import 'package:flutter/services.dart' show HapticFeedback;
import 'package:material_ui/material_ui.dart';

import 'style.dart' show Motion, Radii, Space;

/// Central haptic vocabulary. Every tactile response goes through here so it
/// stays consistent and can be switched off in one place.
abstract final class Feel {
  /// Global switch (e.g. bound to a settings toggle).
  static bool enabled = true;

  /// Taps on buttons, tiles, chips, calendar days, slider steps.
  static void select() {
    if (enabled) HapticFeedback.selectionClick();
  }

  /// Long-press threshold, sheet snap.
  static void light() {
    if (enabled) HapticFeedback.lightImpact();
  }

  /// Saved entry, marked period, completed action.
  static void success() {
    if (enabled) HapticFeedback.mediumImpact();
  }

  /// Destructive confirmation, red-flag warning.
  static void warning() {
    if (enabled) HapticFeedback.heavyImpact();
  }

  /// Wraps a selection callback (chips, segments, sliders) with a tick.
  static ValueChanged<T>? tick<T>(ValueChanged<T>? onChanged) =>
      onChanged == null
      ? null
      : (value) {
          select();
          onChanged(value);
        };

  /// [Navigator.push] with a selection tick.
  static Future<T?> push<T extends Object?>(
    BuildContext context,
    Route<T> route,
  ) {
    select();
    return Navigator.push(context, route);
  }
}

/// Wraps a tappable surface: shrinks slightly on press and springs back,
/// with a selection haptic on tap. Respects reduce-motion.
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.scale = .97,
    this.haptic = true,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double scale;
  final bool haptic;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v && mounted) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final active = widget.onTap != null || widget.onLongPress != null;
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: active ? (_) => _set(true) : null,
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: widget.onTap == null
            ? null
            : () {
                if (widget.haptic) Feel.select();
                widget.onTap!();
              },
        onLongPress: widget.onLongPress == null
            ? null
            : () {
                Feel.light();
                widget.onLongPress!();
              },
        child: AnimatedScale(
          scale: _down ? widget.scale : 1,
          duration: Motion.of(context, _down ? Motion.fast : Motion.medium),
          curve: _down ? Curves.easeOut : Curves.easeOutBack,
          child: widget.child,
        ),
      ),
    );
  }
}

/// Press-scale only (no gesture handling) for widgets that already own their
/// tap logic, e.g. an [InkWell] inside. Keeps ripple and semantics intact.
class PressScale extends StatefulWidget {
  const PressScale({super.key, required this.child, this.scale = .97});
  final Widget child;
  final double scale;

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v && mounted) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.translucent,
    onPointerDown: (_) => _set(true),
    onPointerUp: (_) => _set(false),
    onPointerCancel: (_) => _set(false),
    child: AnimatedScale(
      scale: _down ? widget.scale : 1,
      duration: Motion.of(context, _down ? Motion.fast : Motion.medium),
      curve: _down ? Curves.easeOut : Curves.easeOutBack,
      child: widget.child,
    ),
  );
}

/// Swipe towards the start edge to delete. [onDelete] must remove the item and
/// offer undo; the delete button of the item stays for accessibility.
class SwipeDelete extends StatelessWidget {
  const SwipeDelete({
    required Key key,
    required this.child,
    required this.onDelete,
    this.margin = EdgeInsets.zero,
  }) : super(key: key);
  final Widget child;
  final VoidCallback onDelete;
  final EdgeInsets margin;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Dismissible(
      key: ValueKey(('swipe', key)),
      direction: DismissDirection.endToStart,
      resizeDuration: Motion.of(context, Motion.medium),
      movementDuration: Motion.of(context, Motion.medium),
      background: Container(
        margin: margin,
        padding: const EdgeInsets.symmetric(horizontal: Space.xl),
        alignment: AlignmentDirectional.centerEnd,
        decoration: BoxDecoration(
          color: c.errorContainer,
          borderRadius: BorderRadius.circular(Radii.lg),
        ),
        child: Icon(Icons.delete_outline, color: c.onErrorContainer),
      ),
      onDismissed: (_) {
        Feel.warning();
        onDelete();
      },
      child: child,
    );
  }
}
