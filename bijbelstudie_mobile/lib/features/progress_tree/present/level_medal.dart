import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../i18n/i18n.dart';

/// The level as a medal: a disc with the number, inside a ring that shows how
/// far the reader is. With [ribbon] it hangs from two tails, for a level-up.
class LevelMedal extends StatelessWidget {
  const LevelMedal({
    super.key,
    required this.level,
    required this.progress,
    this.size = 132,
    this.ribbon = false,
  });

  final int level;

  /// 0..1 of the ring.
  final double progress;

  /// Diameter of the disc, ring included.
  final double size;
  final bool ribbon;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Semantics(
      label: tr('progress_tree.level_medal.niveau', {'level': level}),
      excludeSemantics: true,
      child: CustomPaint(
        painter: _MedalPainter(
          progress: progress.clamp(0.0, 1.0),
          ribbon: ribbon,
          diameter: size,
          disc: AppTheme.tealTint,
          track: AppTheme.rule,
          arc: AppTheme.teal,
          ribbonDark: AppTheme.tealStrong,
        ),
        child: SizedBox(
          width: size,
          height: ribbon ? size * 1.3 : size,
          child: Align(
            alignment: Alignment.topCenter,
            child: SizedBox.square(
              dimension: size,
              child: Padding(
                padding: EdgeInsets.all(size * 0.22),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '$level',
                    textScaler: TextScaler.noScaling,
                    style: AppTheme.statNumber.copyWith(
                      fontSize: size * 0.4,
                      height: 1,
                      color: AppTheme.tealStrong,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MedalPainter extends CustomPainter {
  const _MedalPainter({
    required this.progress,
    required this.ribbon,
    required this.diameter,
    required this.disc,
    required this.track,
    required this.arc,
    required this.ribbonDark,
  });

  final double progress;
  final bool ribbon;
  final double diameter;
  final Color disc;
  final Color track;
  final Color arc;
  final Color ribbonDark;

  @override
  void paint(Canvas canvas, Size size) {
    final width = diameter * 0.075;
    final centre = Offset(size.width / 2, diameter / 2);
    final radius = (diameter - width) / 2;

    if (ribbon) {
      _tail(canvas, centre, -1, ribbonDark);
      _tail(canvas, centre, 1, arc);
    }

    canvas.drawCircle(centre, diameter / 2, Paint()..color = disc);
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..color = track;
    canvas.drawCircle(centre, radius, ring);
    if (progress > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: centre, radius: radius),
        -math.pi / 2,
        math.pi * 2 * progress,
        false,
        ring
          ..color = arc
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  /// One ribbon tail, from under the disc outwards, with a notch at its end.
  void _tail(Canvas canvas, Offset centre, int side, Color color) {
    final d = diameter;
    Offset at(double x, double y) => centre + Offset(side * x * d, y * d);
    canvas.drawPath(
      Path()
        ..addPolygon([
          at(0.04, 0.36),
          at(0.30, 0.30),
          at(0.36, 0.76),
          at(0.23, 0.68),
          at(0.12, 0.79),
        ], true),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_MedalPainter old) =>
      old.progress != progress ||
      old.ribbon != ribbon ||
      old.diameter != diameter ||
      old.disc != disc ||
      old.track != track ||
      old.arc != arc ||
      old.ribbonDark != ribbonDark;
}
