// Two larger scenes: setting out (sign-in) and the lit Bible (welcome to Pro).
// Same board, palette and calm motion as the drawings along the path.
import 'dart:math' as math;
import 'dart:ui';

import 'art_kit.dart';
import 'art_library.dart';

const Map<String, ArtPainter> welkomArt = {
  'welkomPad': paintWelkomPad,
  'proLamp': paintProLamp,
};

/// On the way in the Bible: a landscape that rises out of an open book, and someone setting out.
void paintWelkomPad(Canvas c, double t) {
  // Sun, with a cloud that drifts past.
  final glow = 1 + wave(t, 5) * 0.04;
  c.oval(118, 38, 64 * glow, 64 * glow, Ink.strawLight.withValues(alpha: 0.4));
  c.oval(118, 38, 40, 40, Ink.straw);
  c.moved(wave(t, 16) * 9, 0, () {
    c.shape(Ink.blueLight, (p) {
      for (final (x, y, w, h) in const [
        (128.0, 50.0, 24.0, 18.0),
        (143.0, 44.0, 28.0, 26.0),
        (158.0, 50.0, 22.0, 18.0),
      ]) {
        p.addOval(Rect.fromLTWH(x - w / 2, y - h / 2, w, h));
      }
      p.addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(116, 48, 54, 12),
          const Radius.circular(6),
        ),
      );
    });
  });

  // The book, lying open; the land grows out of its pages.
  c.shape(
    Ink.tealDark,
    (p) => p
      ..moveTo(12, 132)
      ..lineTo(188, 132)
      ..lineTo(198, 170)
      ..quadraticBezierTo(199, 175, 193, 175)
      ..lineTo(108, 175)
      ..quadraticBezierTo(100, 181, 92, 175)
      ..lineTo(7, 175)
      ..quadraticBezierTo(1, 175, 2, 170)
      ..close(),
  );
  void page(Path p) => p
    ..moveTo(100, 136)
    ..cubicTo(80, 124, 40, 124, 18, 129)
    ..lineTo(9, 163)
    ..cubicTo(38, 158, 80, 160, 100, 172)
    ..close();
  c.moved(0, 4, () {
    c.shape(Ink.sandDark, page);
    mirror(c, 100, () => c.shape(Ink.sandDark, page));
  });
  c.shape(Ink.cream, page);
  mirror(c, 100, () => c.shape(Ink.creamDark, page));
  for (final (x0, x1, y) in const [(22.0, 60.0, 150.0), (20.0, 50.0, 157.0)]) {
    c.bend(
      Offset(x0, y),
      Offset((x0 + x1) / 2, y - 2),
      Offset(x1, y),
      3,
      Ink.sandDark,
    );
  }
  mirror(c, 100, () {
    for (final (x0, x1, y) in const [
      (22.0, 62.0, 150.0),
      (20.0, 66.0, 157.0),
    ]) {
      c.bend(
        Offset(x0, y),
        Offset((x0 + x1) / 2, y - 2),
        Offset(x1, y),
        3,
        Ink.sandDark,
      );
    }
  });

  // The flag at the far end.
  final s = wave(t, 2.8) * 2;
  c.stroke(const [Offset(166, 88), Offset(166, 50)], 4, Ink.woodDark);
  c.shape(
    Ink.coral,
    (p) => p
      ..moveTo(167, 49)
      ..quadraticBezierTo(176, 45 + s, 183, 50)
      ..quadraticBezierTo(188, 53 - s, 193, 50 - s)
      ..lineTo(189, 58)
      ..lineTo(193, 67 - s)
      ..quadraticBezierTo(186, 70 - s, 181, 67)
      ..quadraticBezierTo(174, 63 + s, 167, 66)
      ..close(),
  );

  // Far hill, near hill.
  c.shape(
    Ink.leafDark,
    (p) => p
      ..moveTo(86, 140)
      ..cubicTo(110, 108, 136, 82, 164, 82)
      ..cubicTo(184, 82, 189, 108, 187, 132)
      ..close(),
  );
  c.shape(
    Ink.sand,
    (p) => p
      ..moveTo(162, 82)
      ..cubicTo(166, 94, 138, 94, 134, 104)
      ..cubicTo(132, 110, 142, 112, 144, 120)
      ..lineTo(160, 120)
      ..cubicTo(158, 110, 146, 108, 150, 103)
      ..cubicTo(156, 97, 174, 94, 169, 82)
      ..close(),
  );
  // Tree on the left.
  c.stroke(const [Offset(28, 128), Offset(28, 100)], 6, Ink.woodDark);
  c.turned(28, 118, wave(t, 5.2) * 0.035, () {
    c.oval(18, 92, 22, 21, Ink.leafDark);
    c.oval(39, 92, 22, 21, Ink.leafDark);
    c.oval(28, 82, 28, 27, Ink.leafDark);
    c.oval(25, 86, 25, 23, Ink.leaf);
    for (final (x, y) in const [(21.0, 82.0), (32.0, 90.0), (35.0, 78.0)]) {
      c.oval(x, y, 5.5, 5.5, Ink.coral);
    }
  });
  final near = Path()
    ..moveTo(12, 136)
    ..cubicTo(18, 112, 56, 104, 92, 110)
    ..cubicTo(130, 114, 168, 112, 188, 138)
    ..cubicTo(160, 134, 124, 134, 100, 144)
    ..cubicTo(76, 134, 42, 132, 12, 136)
    ..close();
  c.drawPath(near, fill(Ink.leaf));
  // The path: over the hill, down onto the page and out of the book.
  c.shape(
    Ink.sandDark,
    (p) => p
      ..moveTo(142, 113)
      ..cubicTo(140, 126, 88, 122, 84, 136)
      ..cubicTo(80, 150, 108, 152, 104, 173)
      ..lineTo(148, 164)
      ..cubicTo(150, 146, 118, 146, 122, 137)
      ..cubicTo(126, 128, 160, 128, 162, 116)
      ..close(),
  );
  c.moved(
    -3,
    -1,
    () => c.shape(
      Ink.sand,
      (p) => p
        ..moveTo(144, 114)
        ..cubicTo(140, 126, 88, 122, 84, 136)
        ..cubicTo(80, 150, 108, 152, 104, 172)
        ..lineTo(147, 163)
        ..cubicTo(148, 146, 118, 146, 122, 137)
        ..cubicTo(126, 128, 160, 128, 162, 116)
        ..close(),
    ),
  );
  // Flowers and grass.
  for (final (x, y, color) in const [
    (46.0, 122.0, Ink.straw),
    (168.0, 126.0, Ink.coral),
    (60.0, 130.0, Ink.coral),
  ]) {
    c.stroke([Offset(x, y + 6), Offset(x, y)], 2, Ink.leafDark);
    c.oval(x, y - 1, 6.5, 6.5, color);
  }

  // The traveller, foot after foot.
  final a = (t / 2.6 + 0.25) * 2 * math.pi;
  final bob = math.cos(a * 2) * 1.2;
  c.moved(0, bob, () {
    Offset swing(Offset from, double angle, double length) => Offset(
      from.dx + math.sin(angle) * length,
      from.dy + math.cos(angle) * length,
    );
    void leg(double phase, Color skin) {
      final thigh = 0.05 + 0.42 * math.sin(phase);
      final shin = thigh - (0.22 + 0.22 * math.cos(phase));
      final knee = swing(Offset(82, 118), thigh, 13),
          ankle = swing(knee, shin, 12);
      c.stroke([Offset(82, 118), knee, ankle], 8, skin);
      c.turned(
        ankle.dx,
        ankle.dy,
        -shin * 0.6,
        () => c.box(ankle.dx - 5, ankle.dy - 1, 15, 7, 3.5, Ink.woodDark),
      );
    }

    leg(a + math.pi, Ink.skinDeepDark);
    // Staff in the far hand.
    c.turned(108, 96, 0.08 + math.sin(a) * 0.09, () {
      c.stroke(const [Offset(109, 56), Offset(109, 143)], 4.6, Ink.wood);
      c.bend(Offset(84, 88), Offset(94, 100), Offset(107, 93), 9, Ink.blueDark);
      c.oval(109, 92, 10, 10, Ink.skinDeepDark);
    });
    leg(a, Ink.skinDeep);
    // Tunic and cloak.
    c.shape(
      Ink.blue,
      (p) => p
        ..moveTo(82, 74)
        ..cubicTo(96, 74, 99, 84, 99, 96)
        ..lineTo(102, 122)
        ..quadraticBezierTo(84, 129, 64, 122)
        ..lineTo(66, 92)
        ..cubicTo(66, 80, 71, 74, 82, 74)
        ..close(),
    );
    c.stroke(const [Offset(67, 105), Offset(99, 105)], 4, Ink.strawDark);
    final w = wave(t, 2.6) * 2.5;
    c.shape(
      Ink.coral,
      (p) => p
        ..moveTo(84, 73)
        ..cubicTo(66, 73, 60, 88, 52 + w, 116)
        ..quadraticBezierTo(60 + w, 122, 70, 119)
        ..cubicTo(73, 102, 74, 90, 88, 80)
        ..close(),
    );
    // Satchel on its strap.
    c.stroke(const [Offset(92, 79), Offset(72, 108)], 3.6, Ink.woodDark);
    c.turned(72, 104, math.sin(a) * 0.06, () {
      c.box(60, 104, 23, 18, 5, Ink.wood);
      c.box(60, 104, 23, 9, 4.5, Ink.woodDark);
      c.oval(71.5, 113, 4.5, 4.5, Ink.straw);
    });
    // Near arm.
    final sway = math.sin(a + math.pi) * 0.18;
    c.turned(78, 86, -sway, () {
      c.bend(
        Offset(78, 86),
        Offset(74, 100),
        Offset(86, 106),
        9.5,
        Ink.blueDark,
      );
      c.oval(88, 106, 9.5, 9.5, Ink.skinDeep);
    });
    // Head, looking ahead.
    c.turned(
      84,
      76,
      -0.06 + wave(t, 5.2) * 0.03,
      () => c.scaled(84, 76, 0.78, 0.78, () {
        final x = 85.0, y = 50.0;
        skull(c, x, y, Ink.skinDeep, Ink.skinDeepDark);
        c.shape(
          Ink.hair,
          (p) => p
            ..moveTo(x - 17, y + 10)
            ..cubicTo(x - 30, y - 14, x - 16, y - 32, x + 2, y - 29)
            ..cubicTo(x + 17, y - 29, x + 25, y - 18, x + 20, y - 10)
            ..quadraticBezierTo(x + 6, y - 14, x - 6, y - 13)
            ..quadraticBezierTo(x - 9, y - 3, x - 10, y + 1)
            ..close(),
        );
        c.oval(x - 13, y + 3, 9, 12, Ink.skinDeepDark);
        face(
          c,
          x,
          y,
          blink(t),
          Ink.skinDeepDark,
          Ink.hair,
          lookX: 0.9,
          lookY: -0.3,
          lift: 1,
          browWidth: 3.6,
        );
        smile(c, x, y);
      }),
    );
  });
}

/// Everything lit: the Bible open on its stand, a burning oil lamp beside it.
void paintProLamp(Canvas c, double t) {
  // Light that rises from the pages.
  final beat = wave(t, 5);
  c.oval(
    78,
    90,
    122 + beat * 4,
    118 + beat * 4,
    Ink.strawLight.withValues(alpha: 0.36),
  );
  for (var i = -2; i <= 2; i++) {
    final near = 68 + wave(t, 3.6, i * 0.14) * 2,
        far = near + (i % 2 == 0 ? 13 : 8);
    final sin = math.sin(i * 0.36), cos = math.cos(i * 0.36);
    c.stroke(
      [
        Offset(78 + sin * near, 90 - cos * near),
        Offset(78 + sin * far, 90 - cos * far),
      ],
      6,
      Ink.straw,
    );
  }

  c.scaled(44, 167, 0.92, 0.92, () {
    // The stand.
    c.box(75, 112, 18, 40, 4, Ink.wood);
    c.box(85, 112, 8, 40, 3, Ink.woodDark);
    c.box(42, 156, 84, 11, 5, Ink.woodDark);
    c.box(54, 148, 60, 11, 5, Ink.wood);
    c.oval(84, 134, 28, 11, Ink.woodLight);
    c.shape(
      Ink.woodDark,
      (p) => p
        ..moveTo(30, 108)
        ..lineTo(138, 108)
        ..lineTo(126, 124)
        ..lineTo(42, 124)
        ..close(),
    );

    // The Bible.
    void edge(Path p) => p
      ..moveTo(84, 66)
      ..quadraticBezierTo(50, 52, 20, 64)
      ..lineTo(14, 112)
      ..quadraticBezierTo(50, 104, 84, 121)
      ..close();
    c.shape(Ink.teal, edge);
    mirror(c, 84, () => c.shape(Ink.tealDark, edge));
    void page(Path p) => p
      ..moveTo(84, 65)
      ..cubicTo(70, 51, 42, 51, 25, 57)
      ..lineTo(20, 105)
      ..cubicTo(42, 99, 70, 101, 84, 115)
      ..close();
    c.shape(Ink.cream, page);
    mirror(c, 84, () => c.shape(Ink.creamDark, page));
    void rule(double x0, double x1, double y) => c.bend(
      Offset(x0, y),
      Offset((x0 + x1) / 2, y - 3),
      Offset(x1, y + 2.5),
      3.6,
      Ink.sandDark,
    );
    c.box(32, 63, 13, 13, 3, Ink.coral);
    rule(51, 74, 67);
    rule(51, 74, 76);
    rule(31, 74, 86);
    rule(30, 62, 96);
    mirror(c, 84, () {
      rule(32, 74, 67);
      rule(32, 74, 77);
      rule(31, 74, 87);
      rule(44, 74, 97);
    });
    final s = wave(t, 4.6) * 2;
    c.shape(
      Ink.coral,
      (p) => p
        ..moveTo(80, 111)
        ..lineTo(89, 111)
        ..quadraticBezierTo(90 + s * 0.4, 128, 91 + s, 146)
        ..lineTo(85.5 + s, 140)
        ..lineTo(80 + s, 146)
        ..quadraticBezierTo(80 + s * 0.4, 128, 80, 111)
        ..close(),
    );
  });

  // A small round table with the lamp.
  c.stroke(const [Offset(150, 138), Offset(146, 163)], 7, Ink.woodDark);
  c.stroke(const [Offset(176, 138), Offset(180, 163)], 7, Ink.woodDark);
  c.oval(163, 137, 58, 15, Ink.wood);
  c.oval(163, 134, 58, 14, Ink.woodLight);
  c.oval(
    148,
    92,
    46 + wave(t, 1.9) * 2,
    50,
    Ink.strawLight.withValues(alpha: 0.6),
  );
  flame(c, 145, 108, 30, t);
  c.drawPath(
    Path()
      ..moveTo(178, 112)
      ..cubicTo(194, 104, 194, 126, 176, 124),
    line(Ink.purpleDark, 5),
  );
  c.box(155, 126, 20, 9, 4, Ink.purpleDark);
  c.shape(
    Ink.purple,
    (p) => p
      ..moveTo(139, 107)
      ..quadraticBezierTo(149, 106, 154, 109)
      ..quadraticBezierTo(167, 103, 181, 111)
      ..cubicTo(182, 124, 174, 130, 165, 130)
      ..cubicTo(152, 130, 148, 118, 139, 107)
      ..close(),
  );
  c.shape(
    Ink.purpleDark,
    (p) => p
      ..moveTo(170, 107)
      ..quadraticBezierTo(176, 108, 181, 111)
      ..cubicTo(182, 124, 174, 130, 165, 130)
      ..cubicTo(172, 125, 173, 116, 170, 107)
      ..close(),
  );
  c.oval(166, 106, 13, 8, Ink.purpleDark);
  c.oval(166, 102, 6, 6, Ink.purple);
  c.bend(
    Offset(153, 114),
    Offset(156, 120),
    Offset(160, 123),
    3.4,
    Ink.white.withValues(alpha: 0.55),
  );

  // Twinkles, taking turns.
  c.twinkle(13, 52, 9 + wave(t, 3.6, 0.1) * 3, Ink.teal);
  c.twinkle(156, 44, 11 + wave(t, 4.2, 0.5) * 4, Ink.straw);
  c.twinkle(181, 72, 7 + wave(t, 3.2, 0.7) * 3, Ink.teal);
  c.twinkle(174, 24, 6 * now(t, every: 5, length: 3), Ink.coral);
}
