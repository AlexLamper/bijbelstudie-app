import 'dart:convert';

import '../../../i18n/i18n.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/data/bible_books.dart';
import '../domain/leerpad_models.dart';
import 'leerpad_index.g.dart';

/// The books that lead the study choice.
const leerpadLeading = [
  'boek-markus',
  'boek-johannes',
  'boek-genesis',
  'boek-psalmen',
];

bool hasLeerpadLesson(String studyId, int day) =>
    leerpadIndex[studyId]?.contains(day) ?? false;

/// The lessons of one study: `assets/leerpad/<studyId>.json`, written by
/// `lessen/bouw.py`.
final leerpadCourseProvider = FutureProvider.family<LeerpadCourse, String>((
  ref,
  studyId,
) async {
  if (!leerpadIndex.containsKey(studyId)) {
    throw StateError('No leerpad lessons for $studyId');
  }
  Future<String> load(String path) => rootBundle.loadString(path, cache: false);
  // The website's lessons in this language, copied as they are. A study it has
  // not written yet in this language is read in English.
  final raw = appLocale == AppLocale.nl
      ? await load('assets/leerpad/$studyId.json')
      : await load('assets/leerpad/${appLocale.code}/$studyId.json')
          .onError((_, _) => load('assets/leerpad/en/$studyId.json'));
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

  /// The place of this name. Several places share a name (Gibea, Mizpa,
  /// Succoth), so the one this chapter speaks of goes first.
  BiblePlace? byName(
    String name, {
    required String book,
    required int chapter,
  }) {
    final index = BibleBooks.all.indexOf(book);
    BiblePlace? first;
    for (final p in all) {
      if (p.name != name) continue;
      if (p.chapters[index]?.contains(chapter) ?? false) return p;
      first ??= p;
    }
    return first;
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
