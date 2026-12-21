import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/data/bible_books.dart';
import '../domain/leerpad_models.dart';

/// Courses bundled with the app. Another book is another JSON file here plus a
/// line in this list; nothing else in the app needs to know about it.
const leerpadCourseAssets = <String, String>{
  'markus': 'assets/leerpad/markus.json',
};

final leerpadCourseProvider =
    FutureProvider.family<LeerpadCourse, String>((ref, id) async {
  final asset = leerpadCourseAssets[id];
  if (asset == null) throw StateError('Unknown leerpad course: $id');
  final raw = await rootBundle.loadString(asset);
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

  /// Every place named in the chapter, best known first is not needed: the
  /// order of the data is stable.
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
        chapters[int.parse(bits[0])] =
            bits[1].split(',').map(int.parse).toSet();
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
  return PlacesIndex.parse(await rootBundle.loadString('assets/leerpad/places.json'));
});

/// What the reader has finished in a course, kept on the device.
class LeerpadProgress {
  const LeerpadProgress({
    this.done = const {},
    this.xp = 0,
    this.streak = 0,
    this.lastDay,
    this.xpToday = 0,
  });

  final Set<String> done;
  final int xp;
  final int streak;
  final String? lastDay;
  final int xpToday;

  static String today() {
    final n = DateTime.now();
    return '${n.year}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
  }

  /// XP earned today, zero once the date has moved on.
  int get xpDay => lastDay == today() ? xpToday : 0;

  LeerpadProgress completed(String nodeId, int gained) {
    final day = today();
    final isNewDay = lastDay != day;
    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    final y =
        '${yesterday.year}-${yesterday.month.toString().padLeft(2, '0')}-${yesterday.day.toString().padLeft(2, '0')}';
    final nextStreak = !isNewDay
        ? streak
        : (lastDay == y ? streak + 1 : 1);
    return LeerpadProgress(
      done: {...done, nodeId},
      xp: xp + gained,
      streak: gained > 0 ? nextStreak : streak,
      lastDay: gained > 0 ? day : lastDay,
      xpToday: (isNewDay ? 0 : xpToday) + gained,
    );
  }

  Map<String, dynamic> toJson() => {
        'done': done.toList(),
        'xp': xp,
        'streak': streak,
        'lastDay': lastDay,
        'xpToday': xpToday,
      };

  factory LeerpadProgress.fromJson(Map<String, dynamic> j) => LeerpadProgress(
        done: ((j['done'] as List?) ?? const []).cast<String>().toSet(),
        xp: (j['xp'] as num?)?.toInt() ?? 0,
        streak: (j['streak'] as num?)?.toInt() ?? 0,
        lastDay: j['lastDay'] as String?,
        xpToday: (j['xpToday'] as num?)?.toInt() ?? 0,
      );
}

class LeerpadProgressController extends AsyncNotifier<LeerpadProgress> {
  LeerpadProgressController(this.courseId);

  final String courseId;

  String get _key => 'leerpad.v1.$courseId';

  @override
  Future<LeerpadProgress> build() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null) return const LeerpadProgress();
    try {
      return LeerpadProgress.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return const LeerpadProgress();
    }
  }

  Future<void> complete(String nodeId, int gained) async {
    final current = state.value ?? const LeerpadProgress();
    final next = current.completed(nodeId, gained);
    state = AsyncData(next);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(next.toJson()));
  }

  Future<void> reset() async {
    state = const AsyncData(LeerpadProgress());
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }
}

final leerpadProgressProvider = AsyncNotifierProvider.family<
    LeerpadProgressController, LeerpadProgress, String>(
  LeerpadProgressController.new,
);
