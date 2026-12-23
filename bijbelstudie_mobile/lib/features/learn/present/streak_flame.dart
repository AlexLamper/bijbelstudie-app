import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

/// The two-tone flame of the reading streak; grey while there is none.
class StreakFlame extends StatelessWidget {
  const StreakFlame({super.key, required this.size, this.lit = true});

  final double size;
  final bool lit;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return CustomPaint(
      size: Size.square(size),
      painter: _FlamePainter(
        lit ? const Color(0xFFEA580C) : AppTheme.ruleStrong,
        lit ? const Color(0xFFF4C95D) : AppTheme.rule,
      ),
    );
  }
}

class _FlamePainter extends CustomPainter {
  const _FlamePainter(this.outer, this.inner);

  final Color outer;
  final Color inner;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    final flame = Path()
      ..moveTo(12.5, 1.8)
      ..relativeCubicTo(.6, 3.9, 5.9, 6.3, 5.9, 12.1)
      ..relativeArcToPoint(
        const Offset(-12.8, 0),
        radius: const Radius.circular(6.4),
      )
      ..relativeCubicTo(0, -2.6, 1.3, -4.6, 2.7, -6.1)
      ..relativeCubicTo(.3, 1.4, 1, 2.2, 1.8, 2.6)
      ..relativeCubicTo(0, -3.5, .6, -6.3, 2.4, -8.6)
      ..close();
    canvas.drawPath(flame, Paint()..color = outer);
    final heart = Path()
      ..moveTo(12.2, 11.3)
      ..relativeCubicTo(.4, 1.9, 2.7, 2.7, 2.7, 5.2)
      ..relativeArcToPoint(
        const Offset(-5.8, 0),
        radius: const Radius.circular(2.9),
      )
      ..relativeCubicTo(0, -2.2, 2.2, -3.1, 3.1, -5.2)
      ..close();
    canvas.drawPath(heart, Paint()..color = inner);
  }

  @override
  bool shouldRepaint(_FlamePainter old) =>
      old.outer != outer || old.inner != inner;
}
