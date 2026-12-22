import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/data/bible_books.dart';
import '../domain/leerpad_models.dart';

/// The books whose chapters have an interactive lesson in the app, by the
/// server's study id. Another book is another JSON file here plus a line in
/// this list; every chapter not listed keeps the classic lesson.
const _bundled = <String, ({String asset, Set<int> chapters})>{
  'boek-markus': (asset: 'assets/leerpad/markus.json', chapters: {1, 2, 3}),
};

/// The study ids above, for the study choice.
Iterable<String> get leerpadStudyIds => _bundled.keys;

bool hasLeerpadLesson(String studyId, int day) =>
    _bundled[studyId]?.chapters.contains(day) ?? false;

final leerpadCourseProvider = FutureProvider.family<LeerpadCourse, String>((
  ref,
  studyId,
) async {
  final entry = _bundled[studyId];
  if (entry == null) throw StateError('No leerpad lessons for $studyId');
  final raw = await rootBundle.loadString(entry.asset);
  return LeerpadCourse.fromJson(jsonDecode(raw) as Map<String, dynamic>);
});

/// One place the Bible names, with the real coordinates from OpenBible.info's
/// geocoding (CC BY 4.0).
class BiblePlace {
  const BiblePlace({
    required this.name,
    required this.point,
    required this.chapters,
  });

  final String name;
  final LatLng point;

  /// Book index (canonical order, see [BibleBooks.all]) to the chapters that
  /// name this place.
  final Map<int, Set<int>> chapters;
}

class PlacesIndex {
  PlacesIndex(this.all);

  final List<BiblePlace> all;

  /// Every place named in the chapter, in the order of the data.
  List<BiblePlace> forChapter(String book, int chapter) {
    final index = BibleBooks.all.indexOf(book);
    if (index < 0) return const [];
    return all
        .where((p) => p.chapters[index]?.contains(chapter) ?? false)
        .toList(growable: false);
  }

  BiblePlace? byName(String name) {
    for (final p in all) {
      if (p.name == name) return p;
    }
    return null;
  }

  factory PlacesIndex.parse(String raw) {
    final rows = jsonDecode(raw) as List;
    final places = <BiblePlace>[];
    for (final row in rows) {
      final r = row as List;
      final chapters = <int, Set<int>>{};
      for (final part in (r[3] as String).split(';')) {
        final bits = part.split(':');
        chapters[int.parse(bits[0])] = bits[1]
            .split(',')
            .map(int.parse)
            .toSet();
      }
      places.add(
        BiblePlace(
          name: r[0] as String,
          point: LatLng((r[1] as num).toDouble(), (r[2] as num).toDouble()),
          chapters: chapters,
        ),
      );
    }
    return PlacesIndex(places);
  }
}

final placesIndexProvider = FutureProvider<PlacesIndex>((ref) async {
  return PlacesIndex.parse(
    await rootBundle.loadString('assets/leerpad/places.json'),
  );
});

/// Coast, lakes and rivers of the biblical world, from Natural Earth (public
/// domain). Bundled, so the maps work offline and show no modern roads or
/// borders.
class BaseMap {
  const BaseMap({
    required this.land,
    required this.water,
    required this.rivers,
  });

  final List<List<LatLng>> land;
  final List<List<LatLng>> water;
  final List<List<LatLng>> rivers;

  static List<List<LatLng>> _shapes(Object? raw) => [
    for (final shape in (raw as List? ?? const []).cast<List<dynamic>>())
      [
        for (var i = 0; i + 1 < shape.length; i += 2)
          LatLng(
            (shape[i] as num).toDouble(),
            (shape[i + 1] as num).toDouble(),
          ),
      ],
  ];

  factory BaseMap.parse(String raw) {
    final j = jsonDecode(raw) as Map<String, dynamic>;
    return BaseMap(
      land: _shapes(j['land']),
      water: [..._shapes(j['holes']), ..._shapes(j['lakes'])],
      rivers: _shapes(j['rivers']),
    );
  }
}

final baseMapProvider = FutureProvider<BaseMap>((ref) async {
  return BaseMap.parse(
    await rootBundle.loadString('assets/leerpad/basemap.json'),
  );
});
