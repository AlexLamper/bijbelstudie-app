import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// The darker side of a raised thing in [fill]: always darker than the face, in
/// both themes, so it reads as a shadow.
Color edgeOf(Color fill) =>
    Color.lerp(fill, Colors.black, AppTheme.isDark ? .34 : .2)!;

/// A face on an [edge] that sinks into it while a finger is on it.
class PressDown extends StatefulWidget {
  const PressDown({
    super.key,
    required this.child,
    required this.edge,
    required this.radius,
    required this.onTap,
    this.depth = 6,
    this.pressedScale = 0.98,
    this.enabled = true,
  });

  final Widget child;
  final Color edge;
  final BorderRadius radius;
  final double depth;

  /// How much smaller the face gets while it is pushed in.
  final double pressedScale;
  final bool enabled;
  final VoidCallback? onTap;

  @override
  State<PressDown> createState() => _PressDownState();
}

class _PressDownState extends State<PressDown> {
  /// A quick tap lifts the finger before the push is visible, so the face
  /// stays in for at least this long.
  static const _minHold = Duration(milliseconds: 140);

  bool _down = false;
  bool _lifted = false;
  Offset _start = Offset.zero;
  Timer? _hold;

  void _set(bool down) {
    if (mounted && _down != down) setState(() => _down = down);
  }

  void _press(PointerDownEvent event) {
    _start = event.position;
    _lifted = false;
    _hold?.cancel();
    _hold = Timer(_minHold, () {
      _hold = null;
      if (_lifted) _set(false);
    });
    _set(true);
  }

  void _lift() {
    _lifted = true;
    if (_hold == null) _set(false);
  }

  /// The finger turned into a scroll: let go at once.
  void _cancel() {
    _hold?.cancel();
    _hold = null;
    _set(false);
  }

  @override
  void dispose() {
    _hold?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final down = _down && widget.enabled;
    final depth = widget.depth;
    // In fast, back out with a little spring.
    final duration = Duration(milliseconds: down ? 60 : 220);
    final curve = down ? Curves.easeOut : Curves.easeOutBack;
    // Raw pointers, not onTapDown: inside a scroll view that one waits, and a
    // quick tap would show nothing at all.
    return Listener(
      onPointerDown: widget.enabled ? _press : null,
      onPointerMove: (event) {
        if ((event.position - _start).distance > kTouchSlop) _cancel();
      },
      onPointerUp: (_) => _lift(),
      onPointerCancel: (_) => _cancel(),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.enabled ? widget.onTap : null,
        child: Padding(
          padding: EdgeInsets.only(bottom: depth),
          child: AnimatedScale(
            scale: down ? widget.pressedScale : 1,
            duration: duration,
            curve: curve,
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: down ? 1 : 0),
              duration: duration,
              curve: curve,
              child: widget.child,
              builder: (context, t, child) => Transform.translate(
                offset: Offset(0, (depth - 1) * t),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: widget.radius,
                    boxShadow: [
                      BoxShadow(
                        color: widget.edge,
                        // The spring overshoots; the edge never turns inside out.
                        offset: Offset(0, math.max(1, depth - (depth - 1) * t)),
                      ),
                    ],
                  ),
                  child: child,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
