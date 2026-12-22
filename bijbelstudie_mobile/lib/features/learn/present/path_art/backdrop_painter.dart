import 'package:flutter/widgets.dart';

import 'art_kit.dart';
import 'path_art_view.dart';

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
      (104.0, 14.0, .05, .06),
      (54.0, 12.0, .09, .08),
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
