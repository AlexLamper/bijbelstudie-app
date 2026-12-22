import 'package:flutter/widgets.dart';

import 'art_kit.dart';
import 'path_art_view.dart';

/// (x share, y share, size, depth): depth is how much it moves with the scroll.
const _spots = <(double, double, double, double)>[
  (.07, .05, 1.0, .35),
  (.90, .10, .8, .22),
  (.30, .17, .6, .22),
  (.76, .24, 1.1, .35),
  (.13, .33, .8, .22),
  (.94, .41, 1.0, .35),
  (.38, .46, .6, .22),
  (.06, .55, 1.1, .35),
  (.70, .60, .7, .22),
  (.88, .72, 1.0, .35),
  (.20, .76, .7, .22),
  (.55, .84, .8, .35),
  (.04, .92, .8, .22),
  (.82, .95, .6, .22),
];

class BackdropPainter extends CustomPainter {
  BackdropPainter({
    required this.mood,
    required this.time,
    required this.scroll,
    required this.dark,
  }) : super(repaint: Listenable.merge([time, scroll]));

  final PathMood mood;
  final ValueNotifier<double> time;
  final ScrollController scroll;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final t = time.value;
    final offset = scroll.hasClients ? scroll.offset : 0.0;
    canvas.clipRect(Offset.zero & size);
    _hills(canvas, size, t, offset);

    final tall = size.height + 80;
    for (var i = 0; i < _spots.length; i++) {
      final (x, y, s, depth) = _spots[i];
      final phase = i * .37;
      final dy = (y * tall - offset * depth) % tall - 40;
      final dx = x * size.width + wave(t, 9, phase) * 4;
      canvas.save();
      canvas.translate(dx, dy + wave(t, 7, phase) * 4);
      // Every third one is just a dot.
      if (i % 3 == 2) {
        canvas.oval(0, 0, 7 * s, 7 * s, _tint(i, .9));
      } else {
        _shape(canvas, i, s, t, phase);
      }
      canvas.restore();
    }
  }

  void _shape(Canvas c, int i, double s, double t, double phase) {
    switch (mood) {
      case PathMood.stars:
        c.twinkle(0, 0, (9 + wave(t, 4, phase) * 1.5) * s, _tint(i, 1));
      case PathMood.water:
        final p = Path()..moveTo(-12 * s, 0);
        for (var k = 0; k < 2; k++) {
          p.relativeQuadraticBezierTo(3 * s, -6 * s, 6 * s, 0);
          p.relativeQuadraticBezierTo(3 * s, 6 * s, 6 * s, 0);
        }
        c.drawPath(p, line(_tint(i, 1), 3 * s));
      case PathMood.leaves:
        c.rotate(i * 1.3 + wave(t, 6, phase) * .15);
        c.stroke([Offset(0, -11 * s), Offset(0, 11 * s)], 1.6 * s, _tint(i, 1));
        for (final (y, side) in const [(-5.0, 1.0), (-1.0, -1.0), (4.0, 1.0)]) {
          c.turned(0, y * s, side * .9, () {
            c.oval(side * 5.5 * s, y * s, 10 * s, 4.6 * s, _tint(i, 1));
          });
        }
    }
  }

  Color _tint(int i, double strength) {
    final base = i.isEven ? Ink.teal : (dark ? Ink.blueLight : Ink.blue);
    return base.withValues(alpha: (dark ? .20 : .24) * strength);
  }

  void _hills(Canvas c, Size size, double t, double offset) {
    final w = size.width, h = size.height;
    final water = mood == PathMood.water;
    final color = switch (mood) {
      PathMood.stars => Ink.straw,
      PathMood.water => Ink.blue,
      PathMood.leaves => Ink.leaf,
    };
    // Sideways drift: with the scroll, and for water also by itself.
    for (final (level, lift, speed, alpha) in const [
      (118.0, 20.0, .05, .08),
      (62.0, 16.0, .09, .10),
    ]) {
      final shift =
          offset * speed + (water ? wave(t, 11, speed * 4) * 14 : 0) + level;
      final p = Path()..moveTo(0, h);
      for (var x = 0.0; x <= w + 12; x += 12) {
        final u = (x + shift) / w;
        p.lineTo(
          x,
          h -
              level -
              lift * wave(u, water ? .8 : 1.25) -
              lift * .35 * wave(u, .55, .2),
        );
      }
      p
        ..lineTo(w, h)
        ..close();
      c.drawPath(p, fill(color.withValues(alpha: alpha * (dark ? .7 : 1))));
    }
  }

  @override
  bool shouldRepaint(BackdropPainter old) =>
      old.mood != mood || old.dark != dark;
}
