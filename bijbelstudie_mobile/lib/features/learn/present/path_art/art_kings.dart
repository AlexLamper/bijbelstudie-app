import 'dart:math' as math;
import 'dart:ui';

import 'art_kit.dart';

/// 0 - 1 and round again; pair it with [_swell] so the wrap is invisible.
double _loop(double t, double period, [double phase = 0]) =>
    (t / period + phase) % 1;

/// 0 at both ends of a [_loop], 1 halfway.
double _swell(double x) => math.sin(x * math.pi);

/// An eye whose heavy lid, edged with a lash line, hangs over [lid] of it and
/// slides shut as [open] goes to 0.
void _sleepyEye(
  Canvas c,
  double x,
  double y,
  double open,
  Color skin, {
  double size = 12,
  double lookX = 0,
  double lookY = .4,
  double lid = .42,
  double tilt = 0,
}) {
  final h = size * 1.15;
  final edge = y - h / 2 + h * (1 - (1 - lid) * open);
  c.eye(x, y, 1, size: size, lookX: lookX, lookY: lookY);
  c.turned(x, y, tilt, () {
    c.within(
      Path()..addRect(Rect.fromLTRB(x - size, y - h, x + size, edge)),
      () => c.oval(x, y, size + 2, h + 2, skin),
    );
    c.bend(
      Offset(x - size * .5, edge),
      Offset(x, edge + size * .12 * (1 - open)),
      Offset(x + size * .5, edge),
      2.4,
      Ink.hair,
    );
  });
}

/// Exodus 14: the sea as two curling walls with a dry path between them.
void paintSea(Canvas c, double t) {
  // The path, running away from us.
  c.shape(
    Ink.sand,
    (p) => p
      ..moveTo(94, 88)
      ..quadraticBezierTo(100, 82, 106, 88)
      ..quadraticBezierTo(116, 130, 146, 174)
      ..lineTo(54, 174)
      ..quadraticBezierTo(84, 130, 94, 88)
      ..close(),
  );
  c.oval(103, 112, 9, 4, Ink.sandDark);
  c.oval(92, 134, 13, 5.5, Ink.sandDark);
  c.oval(112, 153, 17, 7, Ink.sandDark);

  _seaWall(c, t, 0);
  c.scaled(100, 166, -1, .9, () => _seaWall(c, t, .45));

  // The fish that leans out of the right-hand wall to have a look.
  final out = wave(t, 5.2) * 3 - now(t, every: 6, length: 2) * 5;
  c.within(Path()..addRect(const Rect.fromLTRB(90, 70, 151, 150)), () {
    c.moved(out, 0, () {
      c.turned(150, 112, wave(t, 2.6) * .05, () {
        c.shape(
          Ink.coralDark,
          (p) => p
            ..moveTo(140, 101)
            ..quadraticBezierTo(148, 90, 158, 92)
            ..lineTo(156, 104)
            ..close(),
        );
        c.oval(146, 112, 38, 27, Ink.coral);
        c.oval(127, 116, 7, 8, Ink.coralDark);
        c.eye(
          138,
          108,
          blink(t, offset: 1.5),
          size: 10,
          lookX: -.7,
          lid: Ink.coralDark,
        );
      });
    });
  });
  // Splash where the fish breaks the surface.
  c.oval(151, 101, 9, 9, Ink.blueLight);
  c.oval(153, 113, 12, 12, Ink.blueLight);
  c.oval(150, 125, 9, 9, Ink.blueLight);
}

/// The left-hand wall; the right-hand one is its mirror image.
void _seaWall(Canvas c, double t, double phase) {
  final s = wave(t, 4.8, phase) * 2.5;
  // Inside of the curl.
  c.shape(
    Ink.blueDark,
    (p) => p
      ..moveTo(30, 60)
      ..quadraticBezierTo(60, 20, 84 + s, 58)
      ..quadraticBezierTo(66, 58, 66, 92)
      ..lineTo(72, 170)
      ..lineTo(30, 170)
      ..close(),
  );
  c.shape(
    Ink.blue,
    (p) => p
      ..moveTo(8, 158)
      ..cubicTo(8, 110, 6, 70, 22, 44)
      ..cubicTo(38, 12, 84 + s, 14, 88 + s, 58)
      ..cubicTo(76 + s, 40, 54, 44, 50, 74)
      ..cubicTo(47, 108, 52, 140, 60, 172)
      ..lineTo(20, 172)
      ..quadraticBezierTo(8, 172, 8, 158)
      ..close(),
  );
  // Streaks that run up into the curl.
  c.bend(
    Offset(24, 150),
    const Offset(18, 100),
    Offset(28 + s * .3, 66),
    5,
    Ink.blueLight,
  );
  c.bend(
    Offset(39, 158),
    const Offset(32, 118),
    Offset(36 + s * .3, 92),
    5,
    Ink.blueLight.withValues(alpha: .7),
  );
  // Foam along the lip.
  for (final (x, y, r, k) in const [
    (30.0, 34.0, 15.0, .3),
    (44.0, 24.0, 19.0, .5),
    (61.0, 24.0, 20.0, .8),
    (75.0, 34.0, 19.0, 1.0),
    (83.0, 46.0, 16.0, 1.0),
    (87.0, 56.0, 11.0, 1.0),
  ]) {
    final d = r + wave(t, 3.6, phase + x / 60) * 1.2;
    c.oval(x + s * k, y, d, d, Ink.blueLight);
  }
}

/// Exodus 20: the two stone tablets against a rock, with a small bird on top.
void paintTablets(Canvas c, double t) {
  c.shape(
    Ink.stoneDark,
    (p) => p
      ..moveTo(18, 160)
      ..cubicTo(14, 120, 30, 96, 52, 78)
      ..cubicTo(74, 56, 124, 52, 146, 82)
      ..cubicTo(170, 100, 188, 126, 182, 160)
      ..quadraticBezierTo(180, 170, 170, 170)
      ..lineTo(30, 170)
      ..quadraticBezierTo(19, 170, 18, 160)
      ..close(),
  );
  c.shape(
    Ink.stone,
    (p) => p
      ..moveTo(18, 160)
      ..cubicTo(14, 120, 30, 96, 52, 78)
      ..cubicTo(66, 64, 90, 58, 110, 62)
      ..cubicTo(80, 86, 56, 120, 58, 170)
      ..lineTo(30, 170)
      ..quadraticBezierTo(19, 170, 18, 160)
      ..close(),
  );

  c.turned(
    136,
    168,
    .09,
    () => _tablet(c, 104, 62, const [30, 22, 34, 26, 18]),
  );
  c.turned(66, 168, -.07, () => _tablet(c, 40, 56, const [24, 34, 20, 30, 26]));

  // Bird.
  final nod = now(t, every: 5, length: 1.2);
  c.stroke(const [Offset(147, 62), Offset(146, 71)], 3, Ink.strawDark);
  c.stroke(const [Offset(154, 62), Offset(154, 72)], 3, Ink.strawDark);
  c.moved(0, 6 + wave(t, 3) * .5, () {
    c.turned(148, 52, nod * .18, () {
      c.shape(
        Ink.coralDark,
        (p) => p
          ..moveTo(158, 44)
          ..lineTo(178, 38)
          ..lineTo(174, 50)
          ..lineTo(158, 56)
          ..close(),
      );
      c.oval(150, 46, 30, 26, Ink.coral);
      c.oval(140, 35, 20, 20, Ink.coral);
      c.shape(
        Ink.straw,
        (p) => p
          ..moveTo(132, 32)
          ..lineTo(121, 37)
          ..lineTo(132, 40)
          ..close(),
      );
      c.oval(155, 46, 17, 12, Ink.coralDark);
      c.eye(138, 33, blink(t), size: 7, lookX: -.5, lid: Ink.coralDark);
    });
  });

  c.twinkle(30, 46, 11 + wave(t, 3.4) * 3, Ink.straw);
  c.twinkle(100, 34, 6 + wave(t, 3.4, .5) * 2, Ink.straw);
  c.twinkle(181, 84, 7 + wave(t, 4.2, .3) * 2.5, Ink.straw);
}

void _tablet(Canvas c, double x, double y, List<double> lines) {
  Path slab(double dx) => Path()
    ..addRRect(
      RRect.fromRectAndCorners(
        Rect.fromLTRB(x + dx, y, x + 56 + dx, 168),
        topLeft: const Radius.circular(28),
        topRight: const Radius.circular(28),
        bottomLeft: const Radius.circular(5),
        bottomRight: const Radius.circular(5),
      ),
    );
  c.drawPath(slab(6), fill(Ink.sandDark));
  c.drawPath(slab(0), fill(Ink.sand));
  for (var i = 0; i < lines.length; i++) {
    final ly = y + 28 + i * 16;
    c.stroke(
      [Offset(x + 11, ly), Offset(x + 11 + lines[i], ly)],
      5,
      Ink.sandDark,
    );
  }
}

/// Joshua 6: a man blowing a ram's horn, with a loose stone on the wall.
void paintTrumpet(Canvas c, double t) {
  final puff = .5 + wave(t, 2.8) * .5;

  // A corner of the wall; its top stone trembles along.
  c.box(130, 144, 33, 23, 5, Ink.stoneDark);
  c.box(161, 144, 27, 23, 5, Ink.stone);
  c.box(130, 123, 18, 22, 5, Ink.stone);
  c.box(146, 123, 26, 22, 5, Ink.stoneDark);
  c.box(170, 123, 18, 22, 5, Ink.stone);
  c.turned(
    170,
    122,
    .1 + wave(t, 1.4) * .05,
    () => c.box(157, 102, 27, 21, 5, Ink.stone),
  );

  // Far arm.
  c.stroke(
    const [Offset(96, 102), Offset(120, 104), Offset(134, 78)],
    17,
    Ink.coralDark,
  );

  // Feet, robe, belt.
  c.oval(66, 163, 27, 12, Ink.skinDeepDark);
  c.oval(96, 163, 27, 12, Ink.skinDeep);
  c.scaled(76, 160, 1 + puff * .02, 1, () {
    c.shape(
      Ink.coral,
      (p) => p
        ..moveTo(38, 150)
        ..cubicTo(42, 120, 40, 86, 74, 84)
        ..cubicTo(108, 84, 106, 120, 114, 150)
        ..quadraticBezierTo(115, 160, 104, 160)
        ..lineTo(48, 160)
        ..quadraticBezierTo(37, 160, 38, 150)
        ..close(),
    );
    c.shape(
      Ink.coralDark,
      (p) => p
        ..moveTo(38, 150)
        ..cubicTo(42, 120, 40, 90, 64, 85)
        ..cubicTo(54, 110, 60, 140, 58, 160)
        ..lineTo(48, 160)
        ..quadraticBezierTo(37, 160, 38, 150)
        ..close(),
    );
    c.stroke(const [Offset(45, 133), Offset(107, 133)], 8, Ink.straw);
  });

  c.turned(76, 90, -.03 - puff * .04, () {
    // Scarf down the back, then the head.
    c.shape(
      Ink.tealDark,
      (p) => p
        ..moveTo(54, 50)
        ..cubicTo(40, 66, 40, 92, 34, 108)
        ..quadraticBezierTo(56, 114, 72, 94)
        ..lineTo(76, 50)
        ..close(),
    );
    c.oval(78, 60, 50, 52, Ink.skinDeep);
    // Beard under the cheek.
    c.shape(
      Ink.hair,
      (p) => p
        ..moveTo(58, 62)
        ..cubicTo(56, 92, 78, 100, 96, 90)
        ..quadraticBezierTo(102, 84, 100, 78)
        ..quadraticBezierTo(74, 82, 68, 60)
        ..close(),
    );
    // Horn: narrow at the lips, wide at the bell.
    c.shape(
      Ink.woodLight,
      (p) => p
        ..moveTo(103, 71)
        ..cubicTo(126, 76, 136, 66, 138, 38)
        ..lineTo(168, 44)
        ..cubicTo(164, 84, 136, 98, 103, 79)
        ..close(),
    );
    c.shape(
      Ink.wood,
      (p) => p
        ..moveTo(103, 76)
        ..cubicTo(132, 84, 152, 74, 158, 42)
        ..lineTo(168, 44)
        ..cubicTo(164, 84, 136, 98, 103, 79)
        ..close(),
    );
    c.turned(153, 41, .2, () => c.oval(153, 41, 31, 13, Ink.woodDark));
    // Cheek, nose, eyes.
    final r = 25 + puff * 6;
    c.oval(90, 74, r, r * .92, Ink.skinDeep);
    c.oval(87, 71, r * .42, r * .3, Ink.skin.withValues(alpha: .75));
    c.oval(103, 62, 14, 12, Ink.skinDeepDark);
    final open = blink(t, every: 5) * (1 - puff * .25);
    c.eye(83, 55, open, size: 11, lookX: .6, lookY: -.3, lid: Ink.hair);
    c.eye(98, 53, open, size: 9.5, lookX: .6, lookY: -.3, lid: Ink.hair);
    // Turban.
    c.shape(
      Ink.teal,
      (p) => p
        ..moveTo(52, 54)
        ..cubicTo(46, 20, 100, 12, 105, 38)
        ..quadraticBezierTo(82, 30, 62, 60)
        ..quadraticBezierTo(54, 62, 52, 54)
        ..close(),
    );
    c.bend(
      const Offset(57, 54),
      const Offset(74, 29),
      const Offset(101, 36),
      7,
      Ink.tealLight,
    );
    final lift = puff * 1.5;
    c.bend(
      Offset(76, 48 - lift),
      Offset(83, 43 - lift),
      Offset(89, 47 - lift),
      4.5,
      Ink.hair,
    );
    c.bend(
      Offset(94, 45 - lift),
      Offset(98, 43 - lift),
      Offset(101, 46 - lift),
      4.5,
      Ink.hair,
    );
    // Near arm, hand round the horn.
    c.oval(137, 79, 17, 15, Ink.skinDeepDark);
    c.stroke(
      const [Offset(62, 104), Offset(88, 118), Offset(108, 92)],
      19,
      Ink.coralDark,
    );
    c.oval(115, 82, 19, 17, Ink.skinDeep);
  });

  // Sound, drifting off the bell.
  for (var i = 0; i < 3; i++) {
    final x = _loop(t, 2.8, i / 3 + .15);
    c.drawArc(
      Rect.fromCircle(center: const Offset(149, 44), radius: 16 + x * 26),
      -1.95,
      1.35,
      false,
      line(Ink.straw.withValues(alpha: _swell(x)), 5),
    );
  }
}

/// 1 Samuel 16: young David on a rock, playing his small harp.
void paintHarp(Canvas c, double t) {
  final sweep = wave(t, 2.8);

  c.shape(
    Ink.stone,
    (p) => p
      ..moveTo(18, 160)
      ..cubicTo(16, 128, 36, 116, 62, 118)
      ..cubicTo(92, 114, 108, 130, 106, 160)
      ..quadraticBezierTo(105, 170, 96, 170)
      ..lineTo(28, 170)
      ..quadraticBezierTo(18, 170, 18, 160)
      ..close(),
  );
  c.shape(
    Ink.stoneDark,
    (p) => p
      ..moveTo(18, 160)
      ..cubicTo(16, 140, 24, 128, 36, 122)
      ..cubicTo(34, 142, 44, 158, 60, 170)
      ..lineTo(28, 170)
      ..quadraticBezierTo(18, 170, 18, 160)
      ..close(),
  );

  // Legs and sandals.
  c.stroke(const [Offset(104, 140), Offset(106, 158)], 12, Ink.skinDark);
  c.oval(113, 163, 28, 11, Ink.woodDark);
  c.stroke(const [Offset(120, 140), Offset(124, 156)], 12, Ink.skin);
  c.oval(132, 162, 28, 12, Ink.wood);

  c.scaled(74, 140, 1, 1 + wave(t, 3.6) * .012, () {
    // Tunic: torso and lap in one.
    c.shape(
      Ink.teal,
      (p) => p
        ..moveTo(44, 126)
        ..cubicTo(44, 100, 48, 78, 74, 78)
        ..cubicTo(96, 78, 98, 96, 100, 110)
        ..cubicTo(118, 108, 134, 114, 134, 130)
        ..lineTo(134, 143)
        ..quadraticBezierTo(133, 149, 126, 149)
        ..lineTo(100, 148)
        ..quadraticBezierTo(96, 142, 88, 141)
        ..lineTo(56, 141)
        ..quadraticBezierTo(44, 140, 44, 126)
        ..close(),
    );
    c.shape(
      Ink.tealDark,
      (p) => p
        ..moveTo(44, 126)
        ..cubicTo(44, 100, 46, 82, 64, 79)
        ..cubicTo(56, 100, 58, 126, 74, 141)
        ..lineTo(56, 141)
        ..quadraticBezierTo(44, 140, 44, 126)
        ..close(),
    );

    // Harp on his knee.
    c.moved(
      5,
      1,
      () => c.turned(134, 112, .06 + sweep * .012, () {
        for (var i = 0; i < 5; i++) {
          final hum = wave(t, .7, i / 5) * .5;
          c.stroke(
            [
              Offset(122.0 + i * 8, 58 - i * 1.0),
              Offset(125 + i * 5 + hum, 104),
            ],
            2,
            Ink.strawDark,
          );
        }
        c.drawPath(
          Path()
            ..moveTo(118, 106)
            ..cubicTo(108, 90, 122, 78, 113, 58),
          line(Ink.wood, 9),
        );
        c.drawPath(
          Path()
            ..moveTo(153, 106)
            ..cubicTo(170, 90, 156, 74, 165, 52),
          line(Ink.wood, 9),
        );
        c.stroke(const [Offset(106, 60), Offset(172, 50)], 8, Ink.woodDark);
        c.box(112, 98, 47, 24, 11, Ink.wood);
        c.box(112, 112, 47, 10, 5, Ink.woodDark);
        // Far hand round the frame.
        c.oval(116, 86, 14, 15, Ink.skinDark);
      }),
    );
    c.stroke(const [Offset(94, 98), Offset(116, 90)], 9, Ink.skinDark);

    // Head, turned to the harp.
    c.turned(76, 82, .05 + wave(t, 5.6) * .04, () {
      c.oval(76, 78, 18, 18, Ink.skinDark);
      for (final (x, y, r) in const [
        (54.0, 58.0, 22.0),
        (56.0, 42.0, 24.0),
        (70.0, 31.0, 26.0),
        (88.0, 32.0, 22.0),
      ]) {
        c.oval(x, y, r, r, Ink.woodDark);
      }
      c.oval(78, 55, 48, 48, Ink.skin);
      c.oval(57, 59, 11, 13, Ink.skinDark);
      for (final (x, y, r) in const [
        (60.0, 43.0, 18.0),
        (72.0, 35.0, 19.0),
        (86.0, 33.0, 18.0),
        (97.0, 38.0, 13.0),
      ]) {
        c.oval(x, y, r, r, Ink.woodDark);
      }
      final open = blink(t, every: 4.6);
      c.eye(81, 55, open, size: 11, lookX: .6, lookY: .5);
      c.eye(97, 55, open, size: 10, lookX: .6, lookY: .5);
      c.stroke(const [Offset(76, 46), Offset(84, 44)], 3.5, Ink.woodDark);
      c.stroke(const [Offset(94, 43), Offset(99, 45)], 3.5, Ink.woodDark);
      c.oval(91, 62, 10, 8, Ink.skinDark);
      c.oval(74, 65, 10, 7, Ink.coral.withValues(alpha: .4));
      c.bend(
        const Offset(82, 69),
        const Offset(89, 75),
        const Offset(96, 68),
        3,
        Ink.hair,
      );
    });

    // Near arm, stroking the strings.
    final hx = 132 + sweep * 9;
    final hy = 84 + sweep * 2;
    c.stroke(
      [const Offset(70, 94), Offset(90 + sweep * 2, 116)],
      19,
      Ink.tealDark,
    );
    c.stroke([Offset(90 + sweep * 2, 116), Offset(hx, hy)], 10, Ink.skin);
    c.oval(hx + 2, hy - 1, 15, 13, Ink.skin);
  });

  // Two notes that float off and fade.
  for (var i = 0; i < 2; i++) {
    final x = _loop(t, 5.6, .3 + i * .5);
    final a = _swell(x);
    final nx = 128 + i * 34 + x * 10 + wave(t, 2.8, i * .5) * 2;
    final ny = 48 - x * 22 - i * 4;
    final col = Ink.purple.withValues(alpha: a);
    c.stroke(
      [Offset(nx + 5, ny), Offset(nx + 5, ny - 18), Offset(nx + 12, ny - 13)],
      3.5,
      col,
    );
    c.oval(nx, ny, 12, 9, col);
  }
}

/// 1 Kings: a king on his throne, pondering and nearly nodding off.
void paintKing(Canvas c, double t) {
  final nod = now(t, every: 6.4, length: 2.6);

  // Throne.
  c.box(46, 40, 108, 126, 18, Ink.wood);
  c.box(56, 50, 88, 100, 12, Ink.coralDark);
  c.oval(50, 38, 19, 19, Ink.straw);
  c.oval(150, 38, 19, 19, Ink.straw);

  // Shoes, robe.
  c.oval(80, 163, 30, 13, Ink.coral);
  c.oval(118, 163, 30, 13, Ink.coral);
  c.scaled(100, 160, 1 + wave(t, 4) * .012, 1 + wave(t, 4) * .01, () {
    c.shape(
      Ink.purple,
      (p) => p
        ..moveTo(48, 148)
        ..cubicTo(52, 120, 54, 88, 100, 88)
        ..cubicTo(146, 88, 148, 120, 152, 148)
        ..quadraticBezierTo(153, 160, 142, 160)
        ..lineTo(58, 160)
        ..quadraticBezierTo(47, 160, 48, 148)
        ..close(),
    );
    c.shape(
      Ink.cream,
      (p) => p
        ..moveTo(88, 96)
        ..lineTo(112, 96)
        ..lineTo(116, 160)
        ..lineTo(84, 160)
        ..close(),
    );
    c.stroke(const [Offset(62, 131), Offset(138, 131)], 9, Ink.straw);
    c.box(91, 123, 18, 16, 4, Ink.strawDark);
  });

  // Arm rests.
  c.box(24, 114, 32, 52, 8, Ink.woodDark);
  c.box(20, 108, 40, 14, 7, Ink.woodLight);
  c.box(144, 114, 32, 52, 8, Ink.woodDark);
  c.box(140, 108, 40, 14, 7, Ink.woodLight);

  // Left arm lies on its rest.
  c.stroke(const [Offset(66, 102), Offset(54, 110)], 21, Ink.purpleDark);
  c.oval(41, 106 - now(t, every: 3.2, length: .8) * 2, 21, 14, Ink.skin);

  // Head sinks into the propping hand.
  c.moved(nod * 2, nod * 4, () {
    c.turned(104, 92, .13 + nod * .06, () {
      c.oval(100, 64, 54, 54, Ink.skin);
      c.oval(73, 66, 11, 14, Ink.skinDark);
      // Beard and moustache.
      c.shape(
        Ink.hair,
        (p) => p
          ..moveTo(73, 64)
          ..cubicTo(72, 104, 88, 112, 100, 112)
          ..cubicTo(112, 112, 128, 104, 127, 64)
          ..cubicTo(122, 78, 112, 78, 100, 77)
          ..cubicTo(88, 78, 78, 78, 73, 64)
          ..close(),
      );
      c.oval(100, 87, 13, 6, Ink.coralDark);
      final open = blink(t, every: 5.4) * (1 - nod);
      _sleepyEye(c, 89, 62, open, Ink.skinDark, lookX: -.3, tilt: -.15);
      _sleepyEye(c, 112, 62, open, Ink.skinDark, lookX: -.3, tilt: .15);
      final brow = nod * 2;
      c.bend(
        Offset(81, 53 + brow),
        Offset(88, 48 + brow),
        Offset(95, 52 + brow),
        5,
        Ink.hair,
      );
      c.bend(
        Offset(106, 51 + brow),
        Offset(113, 46 + brow),
        Offset(120, 51 + brow),
        5,
        Ink.hair,
      );
      c.oval(100, 71, 14, 12, Ink.skinDark);
      // Crown, a little crooked.
      c.turned(100, 42, -.05 + nod * .08, () {
        c.shape(
          Ink.straw,
          (p) => p
            ..moveTo(72, 46)
            ..lineTo(66, 17)
            ..lineTo(85, 30)
            ..lineTo(100, 11)
            ..lineTo(115, 30)
            ..lineTo(134, 17)
            ..lineTo(128, 46)
            ..quadraticBezierTo(100, 52, 72, 46)
            ..close(),
        );
        c.bend(
          const Offset(74, 44),
          const Offset(100, 50),
          const Offset(126, 44),
          7,
          Ink.strawDark,
        );
        c.oval(100, 33, 9, 11, Ink.coral);
        c.oval(82, 36, 6, 7, Ink.teal);
        c.oval(118, 36, 6, 7, Ink.teal);
      });
    });
    // Hand against the cheek.
    c.oval(130, 86, 20, 21, Ink.skin);
  });
  c.stroke(
    [
      const Offset(138, 102),
      const Offset(154, 106),
      Offset(136 + nod * 2, 95 + nod * 4),
    ],
    17,
    Ink.purpleDark,
  );
}

/// 1 Kings 6: the temple with its two pillars, curtain and incense.
void paintTemple(Canvas c, double t) {
  // House.
  c.box(56, 42, 88, 100, 3, Ink.sand);
  c.box(126, 42, 18, 100, 3, Ink.sandDark);
  for (var i = 0; i < 4; i++) {
    c.box(54 + i * 25.5, 18, 16, 18, 4, Ink.sandDark);
  }
  c.box(48, 28, 104, 17, 5, Ink.straw);
  c.box(48, 39, 104, 6, 3, Ink.strawDark);

  // Doorway and its curtain, open a little at the foot.
  final door = Path()
    ..moveTo(74, 142)
    ..lineTo(74, 82)
    ..quadraticBezierTo(74, 58, 100, 58)
    ..quadraticBezierTo(126, 58, 126, 82)
    ..lineTo(126, 142)
    ..close();
  c.drawPath(door, fill(Ink.hair));
  final s = wave(t, 4.4) * 3;
  c.within(door, () {
    for (final (side, m) in const [(1.0, 0.0), (-1.0, 200.0)]) {
      double x(double v) => m + side * v;
      final d = side * s;
      c.shape(
        Ink.purple,
        (p) => p
          ..moveTo(x(70), 54)
          ..lineTo(x(101), 54)
          ..quadraticBezierTo(x(101) + d * .3, 110, x(93) + d, 138)
          ..lineTo(x(70), 138)
          ..close(),
      );
      c.bend(
        Offset(x(88), 58),
        Offset(x(89), 104),
        Offset(x(80) + d * .7, 136),
        5,
        Ink.purpleDark,
      );
    }
  });

  // Steps.
  c.box(22, 136, 156, 14, 4, Ink.stoneLight);
  c.box(22, 145, 156, 5, 2, Ink.stone);
  c.box(16, 147, 168, 12, 4, Ink.stone);
  c.box(10, 157, 180, 14, 4, Ink.stoneDark);

  // The two pillars, standing free on either side.
  for (final x in const [38.0, 162.0]) {
    c.box(x - 9, 66, 18, 70, 3, Ink.wood);
    c.box(x + 2, 66, 7, 70, 3, Ink.woodDark);
    c.box(x - 14, 129, 28, 11, 4, Ink.woodDark);
    c.shape(
      Ink.straw,
      (p) => p
        ..moveTo(x - 15, 54)
        ..lineTo(x + 15, 54)
        ..quadraticBezierTo(x + 13, 72, x, 72)
        ..quadraticBezierTo(x - 13, 72, x - 15, 54)
        ..close(),
    );
    c.box(x - 16, 49, 32, 8, 4, Ink.strawDark);
  }

  // Incense: one curl of smoke from a small altar in front.
  final d = wave(t, 5.6, .1) * 3;
  c.drawPath(
    Path()
      ..moveTo(100, 140)
      ..cubicTo(84 - d, 128, 86 - d, 118, 100, 112)
      ..cubicTo(116 + d, 105, 116 + d, 88, 102 + d, 86)
      ..cubicTo(92 + d, 85, 91 + d, 97, 100 + d, 97),
    line(Ink.stoneLight, 5.5),
  );
  c.box(88, 143, 24, 22, 3, Ink.strawDark);
  c.box(84, 138, 32, 8, 3, Ink.straw);
}

/// Daniel 6: the lion that only wants to sleep.
void paintLion(Canvas c, double t) {
  final yawn = now(t, every: 5.6, length: 2.4);
  final breath = wave(t, 4.2);

  // Tail.
  final s = wave(t, 3.6) * 7;
  c.drawPath(
    Path()
      ..moveTo(168, 152)
      ..cubicTo(194, 150, 190, 126, 178 + s * .4, 114)
      ..quadraticBezierTo(170 + s * .7, 104, 176 + s, 92),
    line(Ink.strawDark, 9),
  );
  c.turned(
    176 + s,
    92,
    .1 + s * .03,
    () => c.oval(177 + s, 84, 18, 25, Ink.woodDark),
  );

  // Body and haunch.
  c.scaled(120, 164, 1, 1 + breath * .015, () {
    c.shape(
      Ink.straw,
      (p) => p
        ..moveTo(50, 164)
        ..lineTo(50, 110)
        ..cubicTo(80, 88, 130, 90, 154, 104)
        ..cubicTo(180, 116, 184, 150, 174, 160)
        ..quadraticBezierTo(170, 166, 160, 166)
        ..close(),
    );
    c.oval(148, 138, 54, 54, Ink.strawDark);
    c.oval(145, 141, 52, 50, Ink.straw);
  });
  c.box(114, 152, 50, 16, 8, Ink.strawLight);

  // Front paws, crossed under the chin.
  c.box(54, 150, 54, 18, 9, Ink.strawDark);
  c.box(22, 150, 54, 18, 9, Ink.strawLight);
  c.stroke(const [Offset(31, 158), Offset(31, 163)], 2.5, Ink.strawDark);
  c.stroke(const [Offset(39, 158), Offset(39, 163)], 2.5, Ink.strawDark);

  c.moved(0, breath * -1 - yawn * 5, () {
    c.turned(72, 120, -yawn * .1, () {
      // Mane.
      for (var i = 0; i < 11; i++) {
        final a = i / 11 * 2 * math.pi;
        c.oval(
          72 + math.cos(a) * 36,
          88 + math.sin(a) * 35,
          33,
          33,
          Ink.woodDark,
        );
      }
      c.oval(72, 88, 82, 80, Ink.wood);
      // Ears, face.
      c.oval(47, 60, 22, 22, Ink.straw);
      c.oval(97, 60, 22, 22, Ink.straw);
      c.oval(47, 61, 11, 11, Ink.coral);
      c.oval(97, 61, 11, 11, Ink.coral);
      c.oval(72, 90, 62, 60, Ink.straw);
      // Mouth opens below the muzzle.
      final drop = yawn * 20;
      c.oval(72, 105 + drop * .5, 26 + yawn * 6, 18 + drop, Ink.strawLight);
      if (yawn > .02) {
        c.oval(72, 105 + drop * .45, 21 + yawn * 4, 8 + drop, Ink.hair);
        c.oval(72, 108 + drop * .75, 14, 4 + drop * .4, Ink.coral);
      }
      c.oval(62, 101, 25, 19, Ink.strawLight);
      c.oval(82, 101, 25, 19, Ink.strawLight);
      c.shape(
        Ink.woodDark,
        (p) => p
          ..moveTo(62, 88)
          ..quadraticBezierTo(72, 84, 82, 88)
          ..quadraticBezierTo(81, 97, 72, 99)
          ..quadraticBezierTo(63, 97, 62, 88)
          ..close(),
      );
      c.bend(
        const Offset(72, 98),
        const Offset(70, 111),
        const Offset(57, 103),
        3,
        Ink.woodDark,
      );
      c.bend(
        const Offset(72, 98),
        const Offset(74, 111),
        const Offset(87, 103),
        3,
        Ink.woodDark,
      );
      // Heavy eyes.
      final open = blink(t, every: 4.8, offset: .6) * (1 - yawn).clamp(0, 1);
      _sleepyEye(
        c,
        57,
        80,
        open,
        Ink.strawDark,
        size: 15,
        lid: .36,
        tilt: -.18,
      );
      _sleepyEye(c, 87, 80, open, Ink.strawDark, size: 15, lid: .36, tilt: .18);
    });
  });
}

/// Jonah 1: the big fish in the waves, winking.
void paintWhale(Canvas c, double t) {
  final bob = wave(t, 4.2) * 2.5;
  final wink = now(t, every: 5.6, length: 1.1);

  c.moved(-3, bob, () {
    c.turned(100, 120, wave(t, 4.2, .2) * .025, () {
      // Spout.
      final h = 1 + wave(t, 2.8) * .1;
      final top = 56 - 26 * h;
      c.bend(
        const Offset(84, 60),
        Offset(84, top - 6),
        Offset(64, top + 9),
        8,
        Ink.blueLight,
      );
      c.bend(
        const Offset(86, 60),
        Offset(86, top - 6),
        Offset(106, top + 9),
        8,
        Ink.blueLight,
      );
      for (var i = 0; i < 2; i++) {
        final x = _loop(t, 2.1, i * .5 + .3);
        final dir = i == 0 ? -1 : 1;
        c.oval(
          85 + dir * (24 + x * 5),
          top + 12 + x * 10,
          7,
          9,
          Ink.blue.withValues(alpha: _swell(x)),
        );
      }

      // Tail, flicking.
      c.turned(152, 100, wave(t, 2.8, .1) * .07, () {
        c.shape(
          Ink.blueDark,
          (p) => p
            ..moveTo(128, 82)
            ..cubicTo(152, 92, 160, 82, 160, 62)
            ..cubicTo(144, 60, 138, 48, 140, 38)
            ..cubicTo(154, 36, 164, 42, 167, 52)
            ..cubicTo(170, 40, 180, 34, 192, 38)
            ..cubicTo(192, 52, 184, 62, 174, 64)
            ..cubicTo(178, 96, 168, 122, 146, 138)
            ..close(),
        );
      });
      // Body and belly.
      final body = Path()
        ..moveTo(16, 112)
        ..cubicTo(16, 74, 46, 56, 84, 56)
        ..cubicTo(128, 56, 158, 80, 162, 116)
        ..cubicTo(160, 150, 130, 164, 90, 164)
        ..cubicTo(44, 164, 16, 146, 16, 112)
        ..close();
      c.drawPath(body, fill(Ink.blue));
      c.within(body, () {
        c.oval(66, 166, 132, 78, Ink.blueLight);
        for (final x in const [54.0, 74.0, 94.0]) {
          c.bend(
            Offset(x, 136),
            Offset(x + 2, 148),
            Offset(x + 10, 160),
            3,
            Ink.blue,
          );
        }
      });
      // Smile, cheek, eye.
      c.bend(
        const Offset(20, 121),
        const Offset(42, 136),
        const Offset(64, 117),
        4,
        Ink.blueDark,
      );
      c.oval(72, 112, 13, 9, Ink.coral.withValues(alpha: .85));
      if (wink > .8) {
        c.bend(
          const Offset(47, 99),
          const Offset(55, 91),
          const Offset(63, 99),
          4,
          Ink.dark,
        );
      } else {
        c.eye(
          55,
          96,
          (1 - wink) * blink(t, every: 6.1),
          size: 17,
          lookX: -.4,
          lookY: -.1,
          lid: Ink.dark,
        );
      }
      // Fin.
      c.turned(104, 122, wave(t, 2.8) * .1, () {
        c.shape(
          Ink.blueDark,
          (p) => p
            ..moveTo(94, 116)
            ..quadraticBezierTo(112, 110, 122, 120)
            ..quadraticBezierTo(136, 136, 134, 150)
            ..quadraticBezierTo(104, 148, 94, 116)
            ..close(),
        );
      });
    });
  });

  // Two rows of waves in front.
  void row(
    double y,
    double amp,
    double phase,
    Color color,
    double l,
    double r,
  ) {
    c.shape(color, (p) {
      p.moveTo(l, y + 8);
      for (var x = l; x <= r; x += 4) {
        final edge = math.min(1.0, math.min(x - l, r - x) / 14);
        p.lineTo(
          x,
          y +
              8 -
              8 * edge +
              math.sin(x / 34 * 2 * math.pi + phase) * amp * edge,
        );
      }
      p.quadraticBezierTo(r - 2, 176, r - 26, 176);
      p.lineTo(l + 26, 176);
      p.quadraticBezierTo(l + 2, 176, l, y + 8);
      p.close();
    });
  }

  row(140, 4, t * 2 * math.pi / 5.6, Ink.tealLight, 8, 192);
  row(149, 4, 2 - t * 2 * math.pi / 5.6, Ink.teal, 10, 190);
  row(162, 3, t * 2 * math.pi / 5.6, Ink.tealDark, 18, 182);
}

/// Isaiah: an old prophet writing on a scroll that never seems to end.
void paintProphet(Canvas c, double t) {
  final look = now(t, every: 6.4, length: 2);
  final write = wave(t, 2.8);
  final roll = wave(t, 5.6) * 3;

  // Stool.
  c.box(28, 138, 62, 12, 5, Ink.wood);
  c.stroke(const [Offset(36, 150), Offset(33, 164)], 8, Ink.woodDark);
  c.stroke(const [Offset(80, 150), Offset(82, 164)], 8, Ink.woodDark);

  // Feet.
  c.oval(106, 163, 28, 12, Ink.skinDark);
  c.oval(120, 164, 28, 12, Ink.skin);

  c.scaled(70, 150, 1, 1 + wave(t, 4) * .012, () {
    // Robe: back, lap and shins in one.
    c.shape(
      Ink.leaf,
      (p) => p
        ..moveTo(28, 132)
        ..cubicTo(26, 104, 36, 80, 66, 80)
        ..cubicTo(92, 80, 96, 98, 98, 112)
        ..cubicTo(118, 110, 130, 118, 130, 134)
        ..lineTo(130, 152)
        ..quadraticBezierTo(129, 160, 120, 160)
        ..lineTo(102, 160)
        ..quadraticBezierTo(94, 159, 92, 146)
        ..lineTo(40, 146)
        ..quadraticBezierTo(28, 145, 28, 132)
        ..close(),
    );
    c.shape(
      Ink.leafDark,
      (p) => p
        ..moveTo(28, 132)
        ..cubicTo(26, 104, 34, 84, 54, 81)
        ..cubicTo(42, 104, 44, 130, 58, 146)
        ..lineTo(40, 146)
        ..quadraticBezierTo(28, 145, 28, 132)
        ..close(),
    );
  });

  // The scroll: over the lap, down the shins, along the floor.
  c.shape(
    Ink.sandDark,
    (p) => p
      ..moveTo(126, 104)
      ..quadraticBezierTo(142, 104, 142, 118)
      ..lineTo(142, 138)
      ..quadraticBezierTo(142, 150, 154, 150)
      ..lineTo(172 + roll, 150)
      ..lineTo(162 + roll, 170)
      ..lineTo(144, 170)
      ..quadraticBezierTo(130, 170, 130, 156)
      ..lineTo(130, 134)
      ..quadraticBezierTo(130, 124, 116, 124)
      ..close(),
  );
  c.shape(
    Ink.sand,
    (p) => p
      ..moveTo(86, 104)
      ..lineTo(126, 104)
      ..quadraticBezierTo(136, 104, 140, 110)
      ..quadraticBezierTo(132, 118, 129, 128)
      ..quadraticBezierTo(126, 124, 116, 124)
      ..lineTo(76, 124)
      ..close(),
  );
  c.shape(
    Ink.sand,
    (p) => p
      ..moveTo(146, 149)
      ..lineTo(174 + roll, 149)
      ..lineTo(163 + roll, 170)
      ..lineTo(142, 170)
      ..quadraticBezierTo(136, 158, 146, 149)
      ..close(),
  );
  c.stroke(const [Offset(96, 109), Offset(118, 109)], 3, Ink.woodDark);
  c.stroke(const [Offset(92, 115), Offset(112, 115)], 3, Ink.woodDark);
  c.stroke(const [Offset(151, 156), Offset(160, 156)], 3, Ink.woodDark);
  c.stroke(const [Offset(147, 163), Offset(156, 163)], 3, Ink.woodDark);
  c.stroke(const [Offset(86, 103), Offset(76, 123)], 11, Ink.sandDark);
  c.stroke(
    [Offset(176 + roll, 150), Offset(167 + roll, 166)],
    14,
    Ink.sandDark,
  );
  c.oval(166 + roll, 167, 7, 7, Ink.woodDark);

  c.turned(68, 84, .06 - look * .12, () {
    // Head.
    c.oval(72, 56, 50, 52, Ink.skin);
    for (final (x, y, r) in const [
      (48.0, 52.0, 17.0),
      (47.0, 63.0, 19.0),
      (52.0, 74.0, 18.0),
    ]) {
      c.oval(x, y, r, r, Ink.hairGreyDark);
    }
    c.oval(56, 60, 11, 14, Ink.skinDark);
    // Beard, down to his lap.
    final b = wave(t, 4, .1) * 1.5;
    c.shape(
      Ink.hairGrey,
      (p) => p
        ..moveTo(56, 68)
        ..cubicTo(50, 92, 62, 112, 86 + b, 118)
        ..cubicTo(98 + b, 104, 102, 86, 98, 66)
        ..quadraticBezierTo(80, 72, 64, 62)
        ..close(),
    );
    c.bend(
      const Offset(70, 82),
      const Offset(72, 98),
      Offset(82 + b, 108),
      4,
      Ink.hairGreyDark,
    );
    c.bend(
      const Offset(86, 82),
      const Offset(89, 92),
      Offset(88 + b, 104),
      4,
      Ink.hairGreyDark,
    );
    // Face.
    final open = blink(t, every: 4.8);
    c.eye(76, 53, open, size: 11, lookX: .5, lookY: .7 - look * 1.3);
    c.eye(92, 53, open, size: 10, lookX: .5, lookY: .7 - look * 1.3);
    final lift = look * 3;
    c.bend(
      Offset(68, 45 - lift),
      Offset(76, 38 - lift),
      Offset(83, 45 - lift),
      6.5,
      Ink.hairGrey,
    );
    c.bend(
      Offset(88, 44 - lift),
      Offset(94, 38 - lift),
      Offset(100, 45 - lift),
      6.5,
      Ink.hairGrey,
    );
    c.oval(88, 62, 15, 12, Ink.skinDark);
    c.bend(
      const Offset(72, 72),
      const Offset(82, 64),
      const Offset(87, 70),
      7,
      Ink.white,
    );
    c.bend(
      const Offset(88, 70),
      const Offset(94, 64),
      const Offset(101, 72),
      7,
      Ink.white,
    );
  });

  // Writing arm.
  final hx = 116 + write * 4 * (1 - look);
  final hy = 103 + wave(t, .7) * .8 * (1 - look) - look * 5;
  c.stroke([Offset(hx - 2, hy + 9), Offset(hx + 13, hy - 24)], 4, Ink.woodDark);
  c.stroke(
    [const Offset(56, 100), const Offset(74, 122), Offset(hx - 14, hy + 5)],
    19,
    Ink.leafDark,
  );
  c.oval(hx, hy, 18, 16, Ink.skin);
}

const Map<String, ArtPainter> kingsArt = {
  'sea': paintSea,
  'tablets': paintTablets,
  'trumpet': paintTrumpet,
  'harp': paintHarp,
  'king': paintKing,
  'temple': paintTemple,
  'lion': paintLion,
  'whale': paintWhale,
  'prophet': paintProphet,
};
