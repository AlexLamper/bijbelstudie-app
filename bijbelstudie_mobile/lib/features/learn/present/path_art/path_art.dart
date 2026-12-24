import 'package:flutter/widgets.dart';

import 'art_beginnings.dart';
import 'art_church.dart';
import 'art_goals.dart';
import 'art_gospel.dart';
import 'art_jesus.dart';
import 'art_kings.dart';
import 'art_kit.dart';
import 'art_library.dart';
import 'art_reading_sill.dart';
import 'art_volumes.dart';
import 'art_welkom.dart';

/// The soft patch every drawing stands on.
void paintArtGround(Canvas c, Color color) => c.oval(100, 164, 176, 34, color);

/// Every drawing by name. Which passage gets which one: `art_for.dart`.
const Map<String, ArtPainter> artPainters = {
  'manger': paintManger,
  'readingSill': paintReadingSill,
  ...beginningsArt,
  ...kingsArt,
  ...jesusArt,
  ...churchArt,
  ...goalsArt,
  ...libraryArt,
  ...volumesArt,
  ...welkomArt,
};
