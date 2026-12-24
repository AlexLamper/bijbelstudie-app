// The works in the library as things you can take from a shelf: a bound book,
// or a scroll between two wooden rollers. The drawing of the work
// (art_library.dart) is the picture on its cover or its parchment.
// The website has the same file: components/learn/art/volumes.ts, edit both.
import 'dart:ui';

import 'art_kit.dart';
import 'art_library.dart';

/// Scrolls for the creeds of the early church, the confession that was thrown
/// over the castle wall and the short prayers; everything longer is a book.
const Map<String, ArtPainter> volumesArt = {
  'rolBelijdenissen': _rolBelijdenissen,
  'rolNgb': _rolNgb,
  'rolGebeden': _rolGebeden,
  'boekHeidelberg': _boekHeidelberg,
  'boekDordt': _boekDordt,
  'boekKortBegrip': _boekKortBegrip,
  'boekHellenbroek': _boekHellenbroek,
  'boekLedeboer': _boekLedeboer,
  'boekFormulieren': _boekFormulieren,
  'boekZiekentroost': _boekZiekentroost,
  'boekKerkorde': _boekKerkorde,
  'boek': _boek,
};

/// What is drawn inside a frame: [art] scaled by [scale] so that its point
/// ([x], [y]) lands in the middle, before a [sky] and on a [ground].
class _Scene {
  const _Scene(this.art, this.x, this.y, this.scale, this.sky, this.ground);

  final ArtPainter art;
  final double x;
  final double y;
  final double scale;
  final Color sky;
  final Color ground;

  void paint(Canvas c, double t, Rect r) {
    c.drawRect(r, fill(sky));
    c.save();
    c.translate(r.left + r.width / 2, r.top + r.height / 2);
    c.scale(scale, scale);
    c.translate(-x, -y);
    c.drawRect(const Rect.fromLTWH(-100, 154, 400, 200), fill(ground));
    art(c, t);
    c.restore();
  }
}

/// A closed book, front cover towards the reader: the rounded back on the
/// left, the pages along the right and the bottom, a ribbon out of them.
void _book(
  Canvas c,
  double t, {
  required Color cover,
  required Color shade,
  required _Scene scene,
  Color trim = Ink.straw,
  Color ribbon = Ink.coral,
  Color ribbonDark = Ink.coralDark,
  bool clasps = false,
  bool corners = false,
}) {
  // Ribbon, hanging from the pages over the lower board.
  final s = wave(t, 4.6) * 1.6;
  void tail(double x, double y, double to, Color color) => c.shape(
    color,
    (p) => p
      ..moveTo(x, y)
      ..lineTo(x + 11, y)
      ..lineTo(x + 11 + s, to)
      ..lineTo(x + 5.5 + s, to - 6)
      ..lineTo(x + s, to)
      ..close(),
  );

  // Back board, then the pages between the boards.
  c.box(24, 12, 158, 160, 9, shade);
  c.box(34, 14, 141, 151, 5, Ink.cream);
  c.box(34, 157, 141, 8, 3, Ink.creamDark);
  c.stroke(const [Offset(44, 159.5), Offset(171, 159.5)], 1.8, Ink.sandDark);
  for (final x in const [169.0, 172.5]) {
    c.stroke([Offset(x, 20), Offset(x, 156)], 1.6, Ink.sandDark);
  }
  tail(132, 158, 188, ribbonDark);
  tail(130, 158, 186, ribbon);

  // Front board with the back of the book.
  c.box(20, 5, 146, 150, 9, cover);
  c.within(
    Path()..addRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(20, 5, 146, 150),
        const Radius.circular(9),
      ),
    ),
    () {
      c.drawRect(const Rect.fromLTWH(20, 5, 21, 150), fill(shade));
      for (final y in const [22.0, 76.0, 130.0]) {
        c.drawRect(Rect.fromLTWH(20, y, 21, 5), fill(trim));
      }
      if (corners) {
        for (final y in const [5.0, 155.0]) {
          final d = y < 50 ? 13.0 : -13.0;
          c.shape(
            trim,
            (p) => p
              ..moveTo(166, y)
              ..lineTo(166 - 13, y)
              ..lineTo(166, y + d)
              ..close(),
          );
        }
      }
    },
  );

  // The picture in its frame, and two lines of gilt lettering.
  c.box(48, 14, 110, 114, 8, trim);
  const plate = Rect.fromLTWH(51, 17, 104, 108);
  c.within(
    Path()
      ..addRRect(RRect.fromRectAndRadius(plate, const Radius.circular(6))),
    () => scene.paint(c, t, plate),
  );
  c.stroke(const [Offset(70, 137), Offset(136, 137)], 4.4, trim);
  c.stroke(const [Offset(84, 146), Offset(122, 146)], 3.4, trim);

  if (clasps) {
    for (final y in const [44.0, 102.0]) {
      c.box(160, y, 20, 10, 4, Ink.strawDark);
      c.oval(163, y + 5, 12, 12, Ink.straw);
    }
  }
}

/// A scroll, opened between two standing rollers: a picture, then the text.
void _scroll(Canvas c, double t, {required _Scene scene, bool seal = false}) {
  // The sheet, sagging a little between the rollers.
  void sheet(double drop, Color color) => c.shape(
    color,
    (p) => p
      ..moveTo(24, 22 + drop)
      ..quadraticBezierTo(100, 30 + drop, 176, 22 + drop)
      ..lineTo(176, 148 + drop)
      ..quadraticBezierTo(100, 156 + drop, 24, 148 + drop)
      ..close(),
  );
  sheet(5, Ink.sandDark);
  sheet(0, Ink.cream);

  const plate = Rect.fromLTWH(45, 33, 110, 86);
  c.box(42.5, 30.5, 115, 91, 7, Ink.sandDark);
  c.within(
    Path()
      ..addRRect(RRect.fromRectAndRadius(plate, const Radius.circular(5))),
    () => scene.paint(c, t, plate),
  );
  c.stroke(const [Offset(50, 131), Offset(150, 131)], 3.6, Ink.sandDark);
  c.stroke(
    [const Offset(50, 141), Offset(seal ? 112 : 128, 141)],
    3.6,
    Ink.sandDark,
  );
  if (seal) {
    final s = wave(t, 4.6) * 1.2;
    for (final (x, lean) in const [(132.0, -3.0), (142.0, 3.0)]) {
      c.stroke(
        [Offset(x, 142), Offset(x + lean + s, 168)],
        7,
        Ink.coralDark,
      );
    }
    c.oval(137, 142, 25, 25, Ink.coralDark);
    c.oval(137, 141, 18, 18, Ink.coral);
  }

  // Rollers: a wooden rod with knobs, the rest of the sheet wound around it.
  for (final x in const [24.0, 176.0]) {
    c.box(x - 6, 6, 12, 172, 5, Ink.woodDark);
    for (final y in const [8.0, 176.0]) {
      c.oval(x, y, 17, 14, Ink.wood);
      c.oval(x - 2.5, y - 2, 6, 4.5, Ink.woodLight);
    }
    c.box(x - 16, 11, 32, 8, 4, Ink.wood);
    c.box(x - 16, 161, 32, 8, 4, Ink.wood);
    c.box(x - 13, 17, 26, 146, 5, Ink.sand);
    c.box(x + 2, 17, 11, 146, 5, Ink.sandDark);
    c.stroke([Offset(x - 7, 24), Offset(x - 7, 156)], 3, Ink.cream);
  }
}

void _rolBelijdenissen(Canvas c, double t) => _scroll(
  c,
  t,
  scene: const _Scene(
    paintBronBelijdenissen,
    100,
    86,
    .54,
    Ink.purpleDark,
    Ink.purple,
  ),
);

void _rolNgb(Canvas c, double t) => _scroll(
  c,
  t,
  seal: true,
  scene: const _Scene(paintBronNgb, 102, 88, .54, Ink.blueDark, Ink.leafDark),
);

void _rolGebeden(Canvas c, double t) => _scroll(
  c,
  t,
  scene: const _Scene(paintBronGebeden, 103, 93, .56, Ink.tealLight, Ink.teal),
);

void _boekHeidelberg(Canvas c, double t) => _book(
  c,
  t,
  cover: Ink.blue,
  shade: Ink.blueDark,
  corners: true,
  scene: const _Scene(
    paintBronHeidelberg,
    100,
    96,
    .56,
    Ink.strawLight,
    Ink.blue,
  ),
);

void _boekDordt(Canvas c, double t) => _book(
  c,
  t,
  cover: Ink.coral,
  shade: Ink.coralDark,
  ribbon: Ink.teal,
  ribbonDark: Ink.tealDark,
  clasps: true,
  scene: const _Scene(
    paintBronDordt,
    100,
    94,
    .59,
    Ink.woodDark,
    Ink.tealDark,
  ),
);

void _boekKortBegrip(Canvas c, double t) => _book(
  c,
  t,
  cover: Ink.purple,
  shade: Ink.purpleDark,
  clasps: true,
  scene: const _Scene(_question, 100, 100, .56, Ink.cream, Ink.cream),
);

void _boekHellenbroek(Canvas c, double t) => _book(
  c,
  t,
  cover: Ink.teal,
  shade: Ink.tealDark,
  corners: true,
  scene: const _Scene(
    paintBronHellenbroek,
    108,
    92,
    .57,
    Ink.strawLight,
    Ink.sandDark,
  ),
);

void _boekLedeboer(Canvas c, double t) => _book(
  c,
  t,
  cover: Ink.straw,
  shade: Ink.strawDark,
  trim: Ink.cream,
  scene: const _Scene(
    paintBronLedeboer,
    97,
    96,
    .64,
    Ink.tealLight,
    Ink.leaf,
  ),
);

void _boekFormulieren(Canvas c, double t) => _book(
  c,
  t,
  cover: Ink.wood,
  shade: Ink.woodDark,
  corners: true,
  scene: const _Scene(
    paintBronFormulieren,
    98,
    98,
    .54,
    Ink.purple,
    Ink.purpleDark,
  ),
);

void _boekZiekentroost(Canvas c, double t) => _book(
  c,
  t,
  cover: Ink.purple,
  shade: Ink.purpleDark,
  scene: const _Scene(
    paintBronZiekentroost,
    98,
    96,
    .56,
    Ink.strawLight,
    Ink.sandDark,
  ),
);

void _boekKerkorde(Canvas c, double t) => _book(
  c,
  t,
  cover: Ink.leaf,
  shade: Ink.leafDark,
  clasps: true,
  scene: const _Scene(
    paintBronKerkorde,
    104,
    92,
    .55,
    Ink.blueLight,
    Ink.leaf,
  ),
);

/// A work the app has no drawing for yet.
void _boek(Canvas c, double t) => _book(
  c,
  t,
  cover: Ink.teal,
  shade: Ink.tealDark,
  scene: const _Scene(_star, 100, 100, .56, Ink.cream, Ink.cream),
);

/// The question of a catechism, with two small stars.
void _question(Canvas c, double t) {
  c.drawPath(
    Path()
      ..moveTo(66, 70)
      ..cubicTo(66, 24, 136, 24, 136, 70)
      ..cubicTo(136, 98, 101, 96, 101, 128),
    line(Ink.purple, 22),
  );
  c.oval(101, 162, 25, 25, Ink.purple);
  final s = wave(t, 3.6) * 2;
  c.twinkle(38, 118, 13 + s, Ink.straw);
  c.twinkle(163, 116, 16 - s, Ink.straw);
}

void _star(Canvas c, double t) {
  final s = wave(t, 3.6) * 2;
  c.twinkle(100, 100, 56 + s, Ink.straw);
  c.twinkle(44, 48, 14 - s, Ink.strawDark);
  c.twinkle(156, 152, 14 - s, Ink.strawDark);
}
