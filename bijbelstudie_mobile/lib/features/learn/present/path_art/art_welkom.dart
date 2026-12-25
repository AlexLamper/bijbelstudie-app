// Larger scenes: Christian on his way (sign-in), setting out (before the price)
// and the lit Bible (welcome to Pro).
// Same board, palette and calm motion as the drawings along the path.
import 'dart:math' as math;
import 'dart:ui';

import 'art_kit.dart';
import 'art_library.dart';

const Map<String, ArtPainter> welkomArt = {
  'welkomPad': paintWelkomPad,
  'christenreis': paintChristenreis,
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

  _openBook(c);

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

  _farHill(c);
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
  _nearHill(c);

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

/// The open book the land of both walkers grows out of.
void _openBook(Canvas c) {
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
}

/// The far hill, with the path running up to its top.
void _farHill(Canvas c) {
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
}

/// The near hill, with the path running down onto the page, and flowers.
void _nearHill(Canvas c) {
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
}

/// Christian from The Pilgrim's Progress: in patched clothes, the burden roped
/// to his back and the book in his hand, on his way to the narrow gate.
void paintChristenreis(Canvas c, double t) {
  // The light he was told to keep his eye on, behind the gate.
  final glow = 1 + wave(t, 5) * 0.04;
  c.oval(165, 52, 66 * glow, 66 * glow, Ink.strawLight.withValues(alpha: 0.42));
  for (var i = -2; i <= 2; i++) {
    final near = 38 + wave(t, 3.6, i * 0.14) * 1.5,
        far = near + (i % 2 == 0 ? 8 : 5);
    final sin = math.sin(i * 0.5 - 0.3), cos = math.cos(i * 0.5 - 0.3);
    c.stroke(
      [
        Offset(165 + sin * near, 54 - cos * near),
        Offset(165 + sin * far, 54 - cos * far),
      ],
      4.4,
      Ink.straw,
    );
  }
  c.moved(wave(t, 16) * 7, 0, () {
    c.oval(28, 47, 20, 15, Ink.blueLight);
    c.oval(41, 42, 25, 23, Ink.blueLight);
    c.oval(54, 48, 18, 14, Ink.blueLight);
    c.box(18, 45, 46, 10, 5, Ink.blueLight);
  });

  _openBook(c);

  // The narrow gate on the far hill, standing ajar.
  c.shape(
    Ink.stone,
    (p) => p
      ..moveTo(148, 102)
      ..lineTo(148, 52)
      ..cubicTo(148, 28, 183, 28, 183, 52)
      ..lineTo(183, 102)
      ..close(),
  );
  c.shape(
    Ink.stoneDark,
    (p) => p
      ..moveTo(176, 102)
      ..lineTo(176, 52)
      ..cubicTo(176, 42, 171, 35, 164, 34)
      ..cubicTo(175, 33, 183, 40, 183, 52)
      ..lineTo(183, 102)
      ..close(),
  );
  c.shape(
    Ink.strawLight,
    (p) => p
      ..moveTo(155, 102)
      ..lineTo(155, 54)
      ..cubicTo(155, 40, 176, 40, 176, 54)
      ..lineTo(176, 102)
      ..close(),
  );
  c.shape(
    Ink.woodDark,
    (p) => p
      ..moveTo(176, 102)
      ..lineTo(176, 54)
      ..quadraticBezierTo(175, 47, 169, 45)
      ..lineTo(169, 102)
      ..close(),
  );
  for (final (x, y, w) in const [(149.0, 60.0, 5.0), (150.0, 74.0, 4.0)]) {
    c.stroke([Offset(x, y), Offset(x + w, y)], 2, Ink.stoneDark);
  }

  _farHill(c);
  _nearHill(c);

  // Christian, foot after foot, bent under what he carries.
  final a = (t / 3 + 0.25) * 2 * math.pi;
  final bob = math.cos(a * 2) * 1.1;
  c.moved(4, bob, () {
    Offset swing(Offset from, double angle, double length) => Offset(
      from.dx + math.sin(angle) * length,
      from.dy + math.cos(angle) * length,
    );
    void leg(double phase, Color cloth) {
      final thigh = 0.05 + 0.4 * math.sin(phase);
      final shin = thigh - (0.22 + 0.22 * math.cos(phase));
      final knee = swing(const Offset(82, 118), thigh, 13),
          ankle = swing(knee, shin, 12);
      c.stroke([const Offset(82, 118), knee, ankle], 9, cloth);
      c.turned(
        ankle.dx,
        ankle.dy,
        -shin * 0.6,
        () => c.box(ankle.dx - 5, ankle.dy - 1, 15, 7, 3.5, Ink.woodDark),
      );
    }

    leg(a + math.pi, Ink.stoneDark);
    // Staff in the far hand.
    c.turned(114, 96, 0.08 + math.sin(a) * 0.08, () {
      c.stroke(const [Offset(116, 54), Offset(116, 143)], 4.6, Ink.wood);
      c.bend(
        const Offset(88, 86),
        const Offset(100, 92),
        const Offset(114, 84),
        9,
        Ink.blueDark,
      );
      c.oval(116, 83, 10, 10, Ink.skinDark);
    });
    leg(a, Ink.stone);

    // The burden, a full sack that rocks along.
    c.turned(72, 100, math.sin(a) * 0.03, () {
      c.shape(
        Ink.wood,
        (p) => p
          ..moveTo(74, 66)
          ..cubicTo(60, 52, 32, 58, 29, 82)
          ..cubicTo(26, 104, 40, 117, 58, 115)
          ..cubicTo(74, 114, 80, 104, 80, 90)
          ..close(),
      );
      c.shape(
        Ink.woodDark,
        (p) => p
          ..moveTo(29, 86)
          ..cubicTo(27, 105, 40, 117, 58, 115)
          ..cubicTo(74, 114, 80, 104, 80, 90)
          ..cubicTo(72, 106, 44, 110, 29, 86)
          ..close(),
      );
      // Its tied neck.
      c.shape(
        Ink.wood,
        (p) => p
          ..moveTo(50, 62)
          ..lineTo(43, 49)
          ..quadraticBezierTo(52, 52, 60, 47)
          ..lineTo(58, 61)
          ..close(),
      );
      c.stroke(const [Offset(48, 59), Offset(60, 58)], 4, Ink.creamDark);
      // The ropes around it.
      c.bend(
        const Offset(46, 60),
        const Offset(36, 86),
        const Offset(47, 114),
        3.4,
        Ink.creamDark,
      );
      c.bend(
        const Offset(29, 86),
        const Offset(52, 92),
        const Offset(80, 82),
        3.4,
        Ink.creamDark,
      );
    });

    // The coat, frayed at the hem and patched.
    c.shape(
      Ink.blue,
      (p) => p
        ..moveTo(82, 74)
        ..cubicTo(97, 74, 100, 84, 100, 96)
        ..lineTo(103, 121)
        ..lineTo(97, 126)
        ..lineTo(92, 121)
        ..lineTo(85, 127)
        ..lineTo(79, 122)
        ..lineTo(72, 126)
        ..lineTo(65, 120)
        ..lineTo(66, 92)
        ..cubicTo(66, 80, 71, 74, 82, 74)
        ..close(),
    );
    c.stroke(const [Offset(67, 107), Offset(101, 107)], 4, Ink.woodDark);
    c.turned(91, 115, -0.12, () => c.box(87, 111, 9, 9, 1.5, Ink.straw));
    // The strap that holds the burden.
    c.bend(
      const Offset(76, 75),
      const Offset(95, 82),
      const Offset(84, 104),
      3.6,
      Ink.creamDark,
    );

    // Head, eyes on the light.
    c.turned(
      86,
      76,
      wave(t, 5.2) * 0.03,
      () => c.scaled(86, 76, 0.78, 0.78, () {
        const x = 89.0, y = 50.0;
        skull(c, x, y, Ink.skin, Ink.skinDark);
        // Hair at the back and a full beard.
        c.shape(
          Ink.hair,
          (p) => p
            ..moveTo(x - 9, y - 18)
            ..cubicTo(x - 27, y - 18, x - 27, y + 10, x - 18, y + 20)
            ..lineTo(x - 4, y + 24)
            ..lineTo(x - 9, y + 2)
            ..close(),
        );
        c.shape(
          Ink.hair,
          (p) => p
            ..moveTo(x - 15, y + 2)
            ..cubicTo(x - 18, y + 22, x - 4, y + 32, x + 6, y + 32)
            ..cubicTo(x + 18, y + 32, x + 23, y + 18, x + 20, y + 7)
            ..quadraticBezierTo(x + 10, y + 12, x + 1, y + 9)
            ..quadraticBezierTo(x - 6, y + 7, x - 8, y)
            ..close(),
        );
        c.oval(x - 13, y + 3, 9, 12, Ink.skinDark);
        face(
          c,
          x,
          y,
          blink(t),
          Ink.skinDark,
          Ink.hair,
          lookX: 0.9,
          lookY: -0.4,
          lift: 1,
          browWidth: 3.6,
        );
        // Hat with a worn brim.
        c.shape(
          Ink.woodDark,
          (p) => p
            ..moveTo(x - 18, y - 15)
            ..cubicTo(x - 19, y - 42, x + 18, y - 44, x + 18, y - 17)
            ..close(),
        );
        c.stroke(const [Offset(x - 17, y - 18), Offset(x + 17, y - 19)], 5, Ink.coralDark);
        c.bend(
          const Offset(x - 27, y - 11),
          const Offset(x, y - 17),
          const Offset(x + 28, y - 15),
          6.5,
          Ink.woodDark,
        );
      }),
    );

    // Near arm with the book.
    c.turned(80, 86, -math.sin(a + math.pi) * 0.06, () {
      c.turned(104, 98, -0.16, () {
        c.box(97, 87, 19, 23, 2.5, Ink.coralDark);
        c.box(99, 88.5, 16, 20, 1.5, Ink.cream);
        c.box(96, 86, 16.5, 23, 2.5, Ink.coral);
        c.stroke(const [Offset(104.5, 91), Offset(104.5, 101)], 2.2, Ink.strawLight);
        c.stroke(const [Offset(101.5, 94), Offset(107.5, 94)], 2.2, Ink.strawLight);
      });
      c.bend(
        const Offset(78, 86),
        const Offset(74, 104),
        const Offset(95, 105),
        9.5,
        Ink.blueDark,
      );
      c.oval(98, 105, 10, 9.5, Ink.skin);
      c.turned(79, 95, 0.2, () => c.box(75, 91, 8, 8, 1.5, Ink.leaf));
    });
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
