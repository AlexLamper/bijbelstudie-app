import 'dart:math' as math;
import 'dart:ui';

/// One drawing beside the path. Every drawing lives on a 200 x 200 board whose
/// floor is at [artFloor]; [t] is the time in seconds, and `t == 0` has to be a
/// good still, because that is what a locked or reduced-motion drawing shows.
typedef ArtPainter = void Function(Canvas c, double t);

/// Where feet, hulls and table legs stand on the 200 x 200 board.
const artFloor = 166.0;

/// The one palette every drawing takes its colours from. Flat fills: a base
/// tone plus one darker tone for the shaded side, no outlines, no gradients.
/// All of them hold up on the light page and on the dark one.
abstract final class Ink {
  static const teal = Color(0xFF2BB5A5);
  static const tealDark = Color(0xFF0F8579);
  static const tealLight = Color(0xFF9BE3D9);

  static const skin = Color(0xFFD99A72);
  static const skinDark = Color(0xFFC07F58);
  static const skinDeep = Color(0xFFA9683F);
  static const skinDeepDark = Color(0xFF8E5432);

  static const hair = Color(0xFF4A3428);
  static const hairGrey = Color(0xFFB9BEC6);
  static const hairGreyDark = Color(0xFF9AA1AC);

  static const wood = Color(0xFFC08248);
  static const woodDark = Color(0xFF9A6233);
  static const woodLight = Color(0xFFDDA869);

  static const straw = Color(0xFFF4C95D);
  static const strawDark = Color(0xFFDFAA38);
  static const strawLight = Color(0xFFFBDF93);

  static const cream = Color(0xFFFBF3E4);
  static const creamDark = Color(0xFFE7D8BD);

  static const coral = Color(0xFFEE7B62);
  static const coralDark = Color(0xFFD25F48);
  static const purple = Color(0xFF9A83D8);
  static const purpleDark = Color(0xFF7C64BE);
  static const blue = Color(0xFF5CA9E6);
  static const blueDark = Color(0xFF3F88C5);
  static const blueLight = Color(0xFFB5DBF7);

  static const leaf = Color(0xFF66B36B);
  static const leafDark = Color(0xFF46904F);
  static const stone = Color(0xFFB4BAC5);
  static const stoneDark = Color(0xFF9098A6);
  static const stoneLight = Color(0xFFD3D8E0);
  static const sand = Color(0xFFEBCF9C);
  static const sandDark = Color(0xFFD5B378);

  static const white = Color(0xFFFFFFFF);
  static const dark = Color(0xFF2E2A33);
}

// ---------------------------------------------------------------- motion

/// A smooth to-and-fro between -1 and 1 that takes [period] seconds and starts
/// at 0. [phase] is a share of the period (0 - 1), to keep parts out of step.
double wave(double t, double period, [double phase = 0]) =>
    math.sin((t / period + phase) * 2 * math.pi);

/// How far the eyes are open: 1 nearly always, dipping to 0 for a blink every
/// [every] seconds. Open at `t == 0`.
double blink(double t, {double every = 4.2, double offset = 0}) {
  final x = (t + offset + 1) % every;
  if (x > 0.22) return 1;
  return (x / 0.11 - 1).abs();
}

/// 0 for most of the time, then one hump 0 - 1 - 0 that lasts [length] seconds,
/// every [every] seconds. For the odd nod, hop or wag. 0 at `t == 0`.
double now(
  double t, {
  required double every,
  required double length,
  double offset = 0,
}) {
  final x = (t + offset) % every - (every - length) / 2;
  if (x <= 0 || x >= length) return 0;
  final s = math.sin(x / length * math.pi);
  return s * s;
}

// ---------------------------------------------------------------- shapes

Paint fill(Color color) => Paint()
  ..color = color
  ..isAntiAlias = true;

Paint line(Color color, double width) => Paint()
  ..color = color
  ..style = PaintingStyle.stroke
  ..strokeWidth = width
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;

extension ArtCanvas on Canvas {
  /// An ellipse around a centre.
  void oval(double cx, double cy, double w, double h, Color color) => drawOval(
    Rect.fromCenter(center: Offset(cx, cy), width: w, height: h),
    fill(color),
  );

  /// A rounded box from its top left corner.
  void box(double x, double y, double w, double h, double r, Color color) =>
      drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r)),
        fill(color),
      );

  /// Any shape: `c.shape(Ink.wood, (p) => p..moveTo(..)..quadraticBezierTo(..))`.
  void shape(Color color, void Function(Path p) build) {
    final p = Path();
    build(p);
    drawPath(p, fill(color));
  }

  /// A round-ended line through [points] (straight pieces).
  void stroke(List<Offset> points, double width, Color color) {
    final p = Path()..moveTo(points.first.dx, points.first.dy);
    for (final o in points.skip(1)) {
      p.lineTo(o.dx, o.dy);
    }
    drawPath(p, line(color, width));
  }

  /// A round-ended bend from [a] to [b], pulled towards [via].
  void bend(Offset a, Offset via, Offset b, double width, Color color) =>
      drawPath(
        Path()
          ..moveTo(a.dx, a.dy)
          ..quadraticBezierTo(via.dx, via.dy, b.dx, b.dy),
        line(color, width),
      );

  /// Draws [body] turned by [radians] around ([x], [y]).
  void turned(double x, double y, double radians, void Function() body) {
    save();
    translate(x, y);
    rotate(radians);
    translate(-x, -y);
    body();
    restore();
  }

  /// Draws [body] moved by ([dx], [dy]).
  void moved(double dx, double dy, void Function() body) {
    save();
    translate(dx, dy);
    body();
    restore();
  }

  /// Draws [body] scaled around ([x], [y]). For breathing: 1 +- 0.015.
  void scaled(double x, double y, double sx, double sy, void Function() body) {
    save();
    translate(x, y);
    scale(sx, sy);
    translate(-x, -y);
    body();
    restore();
  }

  /// Draws [body] inside [clip] only.
  void within(Path clip, void Function() body) {
    save();
    clipPath(clip);
    body();
    restore();
  }

  /// The house eye: a white oval with a dark pupil that looks towards
  /// ([lookX], [lookY]) (-1 - 1), closed by [open] (see [blink]).
  void eye(
    double cx,
    double cy,
    double open, {
    double size = 11,
    double lookX = 0,
    double lookY = 0,
    Color lid = Ink.skinDark,
  }) {
    if (open < 0.15) {
      stroke(
        [Offset(cx - size * .45, cy), Offset(cx + size * .45, cy)],
        2.4,
        lid,
      );
      return;
    }
    oval(cx, cy, size, size * 1.15 * open, Ink.white);
    oval(
      cx + lookX * size * .2,
      cy + lookY * size * .2,
      size * .55,
      size * .62 * open,
      Ink.dark,
    );
  }

  /// A four-pointed twinkle, [r] from middle to tip.
  void twinkle(double cx, double cy, double r, Color color) {
    if (r <= 0) return;
    shape(color, (p) {
      p.moveTo(cx, cy - r);
      p.quadraticBezierTo(cx + r * .14, cy - r * .14, cx + r, cy);
      p.quadraticBezierTo(cx + r * .14, cy + r * .14, cx, cy + r);
      p.quadraticBezierTo(cx - r * .14, cy + r * .14, cx - r, cy);
      p.quadraticBezierTo(cx - r * .14, cy - r * .14, cx, cy - r);
    });
  }
}
