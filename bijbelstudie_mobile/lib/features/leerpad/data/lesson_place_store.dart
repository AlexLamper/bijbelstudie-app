import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../auth/present/auth_controller.dart';
import '../domain/leerpad_models.dart';

/// Something written during a lesson, with the verses that were on screen.
class LessonNote {
  const LessonNote({required this.reference, required this.text});

  final String reference;
  final String text;

  Map<String, Object?> toJson() => {'ref': reference, 'text': text};

  static LessonNote? fromJson(Object? json) {
    if (json is! Map) return null;
    final text = json['text'];
    if (text is! String || text.isEmpty) return null;
    return LessonNote(reference: json['ref'] as String? ?? '', text: text);
  }

  @override
  bool operator ==(Object other) =>
      other is LessonNote && other.reference == reference && other.text == text;

  @override
  int get hashCode => Object.hash(reference, text);
}

/// Where a reader stopped in a lesson: enough to put the screen back as it was.
class LessonPlace {
  const LessonPlace({
    required this.lesson,
    required this.queue,
    required this.index,
    this.missed = const {},
    this.scene = 0,
    this.beats = 1,
    this.picked = const {},
    this.reflection = '',
    this.notes = const [],
  });

  /// [fingerprint] of the lesson this place is in.
  final String lesson;

  /// The steps still in play, as places in the lesson: a missed question is in
  /// here twice.
  final List<int> queue;
  final int index;

  /// Ids of the questions that were missed.
  final Set<String> missed;

  /// In the storyline: the scene, how much of it is open, and what was picked.
  final int scene;
  final int beats;
  final Map<String, int> picked;

  final String reflection;
  final List<LessonNote> notes;

  /// Changes when a new version of the app brings other steps, so an old place
  /// never lands somewhere wrong.
  static String fingerprint(LeerpadLesson lesson) =>
      '${lesson.steps.length}:'
      '${lesson.steps.map((s) => s.questionId ?? '-').join(',')}';

  /// Whether this place can be shown in [of].
  bool fits(LeerpadLesson of) =>
      lesson == fingerprint(of) &&
      queue.isNotEmpty &&
      index >= 0 &&
      index < queue.length &&
      queue.every((i) => i >= 0 && i < of.steps.length);

  Map<String, Object?> toJson() => {
    'lesson': lesson,
    'queue': queue,
    'index': index,
    'missed': missed.toList(),
    'scene': scene,
    'beats': beats,
    'picked': picked,
    'reflection': reflection,
    'notes': [for (final n in notes) n.toJson()],
  };

  static LessonPlace? fromJson(Object? json) {
    if (json is! Map) return null;
    try {
      return LessonPlace(
        lesson: json['lesson'] as String,
        queue: (json['queue'] as List).cast<int>(),
        index: json['index'] as int,
        missed: (json['missed'] as List).cast<String>().toSet(),
        scene: json['scene'] as int? ?? 0,
        beats: json['beats'] as int? ?? 1,
        picked: (json['picked'] as Map? ?? const {}).cast<String, int>(),
        reflection: json['reflection'] as String? ?? '',
        notes: [
          for (final n in json['notes'] as List? ?? const [])
            ?LessonNote.fromJson(n),
        ],
      );
    } catch (_) {
      return null;
    }
  }
}

/// The lessons that were left halfway, on this device and per account.
///
/// Read whole and kept small: only the [_keep] lessons left last. Reading and
/// writing never throw; without the plugin a lesson simply starts at the front.
class LessonPlaceStore {
  LessonPlaceStore(this._userId);

  final String? _userId;
  static const _kKey = 'leerpad.places';
  static const _keep = 20;

  String get _key {
    final id = _userId;
    return id == null || id.isEmpty ? _kKey : '$_kKey.$id';
  }

  static String _id(String studyId, int day) => '$studyId/$day';

  Map<String, Object?>? _cache;

  /// Writes follow each other, so a late one never brings back an old place.
  Future<void> _writing = Future.value();

  Future<Map<String, Object?>> _all() async {
    final cached = _cache;
    if (cached != null) return cached;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      return _cache = raw == null
          ? <String, Object?>{}
          : Map<String, Object?>.from(jsonDecode(raw) as Map);
    } catch (_) {
      return _cache = <String, Object?>{};
    }
  }

  Future<Set<(String, int)>> lessons() async => {
    for (final id in (await _all()).keys)
      if (id.split('/') case [
        final study,
        final day,
      ] when int.tryParse(day) != null)
        (study, int.parse(day)),
  };

  Future<LessonPlace?> read(String studyId, int day) async =>
      LessonPlace.fromJson((await _all())[_id(studyId, day)]);

  Future<void> write(String studyId, int day, LessonPlace place) =>
      _change((all) {
        // Last in the map is left last.
        all.remove(_id(studyId, day));
        all[_id(studyId, day)] = place.toJson();
        while (all.length > _keep) {
          all.remove(all.keys.first);
        }
      });

  Future<void> remove(String studyId, int day) =>
      _change((all) => all.remove(_id(studyId, day)));

  Future<void> _change(void Function(Map<String, Object?> all) change) {
    return _writing = _writing.then((_) async {
      final all = await _all();
      change(all);
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_key, jsonEncode(all));
      } catch (_) {
        // Kept in memory for as long as the app runs.
      }
    });
  }
}

final lessonPlaceStoreProvider = Provider<LessonPlaceStore>(
  (ref) => LessonPlaceStore(
    ref.watch(authControllerProvider.select((user) => user.value?.id)),
  ),
);

/// The lessons that were begun and not finished, for "Verder" on a button.
final lessonPlacesProvider = NotifierProvider<LessonPlaces, Set<(String, int)>>(
  LessonPlaces.new,
);

class LessonPlaces extends Notifier<Set<(String, int)>> {
  @override
  Set<(String, int)> build() {
    final store = ref.watch(lessonPlaceStoreProvider);
    unawaited(
      store.lessons().then((lessons) {
        if (ref.mounted) state = {...lessons, ...state};
      }),
    );
    return const {};
  }

  Future<void> save(String studyId, int day, LessonPlace place) {
    if (!state.contains((studyId, day))) state = {...state, (studyId, day)};
    return ref.read(lessonPlaceStoreProvider).write(studyId, day, place);
  }

  Future<void> forget(String studyId, int day) {
    state = {...state}..remove((studyId, day));
    return ref.read(lessonPlaceStoreProvider).remove(studyId, day);
  }
}
