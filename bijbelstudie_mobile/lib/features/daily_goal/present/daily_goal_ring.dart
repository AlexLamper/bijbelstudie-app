import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

/// Today's goal as an arc that is open at the bottom, with the minutes inside.
/// It fills from the left, and a full arc is a reached goal.
///
/// The arc animates to its new value, so it visibly moves when the reader
/// comes back from reading. [size] is the full circle; the arc leaves the
/// bottom quarter empty, so the widget is as high as [heightFor] says.
class DailyGoalArc extends StatelessWidget {
  const DailyGoalArc({
    super.key,
    required this.progress,
    required this.size,
    required this.stroke,
    required this.child,
  });

  /// 0..1
  final double progress;
  final double size;
  final double stroke;
  final Widget child;

  static double heightFor(double size, double stroke) =>
      // The ends lie 30 degrees under the middle.
      size / 2 + (size - stroke) / 4 + stroke / 2;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return SizedBox(
      width: size,
      height: heightFor(size, stroke),
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: progress.clamp(0.0, 1.0)),
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 700),
        curve: const Cubic(.33, 1, .68, 1),
        builder: (context, value, child) => CustomPaint(
          painter: _ArcPainter(
            value: value,
            stroke: stroke,
            track: AppTheme.ruleStrong,
            arc: AppTheme.lightTeal,
          ),
          child: child,
        ),
        child: child,
      ),
    );
  }
}

class _ArcPainter extends CustomPainter {
  _ArcPainter({
    required this.value,
    required this.stroke,
    required this.track,
    required this.arc,
  });

  final double value;
  final double stroke;
  final Color track;
  final Color arc;

  static const _start = math.pi * 5 / 6;
  static const _sweep = math.pi * 4 / 3;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & Size.square(size.width)).deflate(stroke / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = track;
    canvas.drawArc(rect, _start, _sweep, false, paint);
    if (value <= 0) return;
    canvas.drawArc(rect, _start, _sweep * value, false, paint..color = arc);
  }

  @override
  bool shouldRepaint(_ArcPainter old) =>
      old.value != value ||
      old.stroke != stroke ||
      old.track != track ||
      old.arc != arc;
}

/// A short burst of dots out of the arc: the goal's celebration. Plays once
/// when built with [play] true; draws nothing otherwise or after it ends.
class GoalBurst extends StatefulWidget {
  const GoalBurst({super.key, required this.size, required this.play});

  final double size;
  final bool play;

  @override
  State<GoalBurst> createState() => _GoalBurstState();
}

class _GoalBurstState extends State<GoalBurst> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  bool _played = false;

  void _playOnce() {
    if (!widget.play || _played) return;
    _played = true;
    if (!MediaQuery.disableAnimationsOf(context)) _c.forward(from: 0);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _playOnce();
  }

  @override
  void didUpdateWidget(GoalBurst old) {
    super.didUpdateWidget(old);
    _playOnce();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) => CustomPaint(
          size: Size.square(widget.size),
          painter: _BurstPainter(t: _c.value, colors: [AppTheme.positive, AppTheme.teal]),
        ),
      ),
    );
  }
}

class _BurstPainter extends CustomPainter {
  _BurstPainter({required this.t, required this.colors});

  final double t;
  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0 || t >= 1) return;
    final c = size.center(Offset.zero);
    final eased = Curves.easeOutCubic.transform(t);
    final r0 = size.width * 0.42;
    final r = r0 + size.width * 0.38 * eased;
    final alpha = (1 - t).clamp(0.0, 1.0);
    for (var i = 0; i < 12; i++) {
      final a = i / 12 * math.pi * 2 - math.pi / 2;
      final p = c + Offset(math.cos(a), math.sin(a)) * r;
      canvas.drawCircle(
        p,
        size.width * 0.045 * (1 - eased * 0.5),
        Paint()..color = colors[i % colors.length].withValues(alpha: alpha),
      );
    }
  }

  @override
  bool shouldRepaint(_BurstPainter old) => old.t != t;
}
