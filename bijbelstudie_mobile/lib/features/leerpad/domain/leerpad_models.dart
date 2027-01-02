/// The interactive lessons inside "Mijn pad": per bible book one JSON document,
/// per chapter one lesson, per lesson a list of typed steps (context,
/// storyline, reading, understanding, depth).
///
/// Everything here is plain data, so another book is more content, not more
/// code. The path itself (which lesson is open, energy, XP, practice rounds,
/// tests) stays the server's: see features/learn.
library;

import 'verse_numbering.dart';
import '../../../i18n/content.dart';
import '../../../i18n/i18n.dart';

/// A stretch of verses in one chapter. The book defaults to the course's book.
class LeerpadPassage {
  const LeerpadPassage({
    required this.book,
    required this.chapter,
    required this.from,
    required this.to,
  });

  final String book;
  final int chapter;
  final int from;
  final int to;

  factory LeerpadPassage.fromJson(
    Map<String, dynamic> json,
    String defaultBook,
  ) {
    final from = (json['from'] as num).toInt();
    return LeerpadPassage(
      book: json['book'] as String? ?? defaultBook,
      chapter: (json['chapter'] as num).toInt(),
      from: from,
      to: (json['to'] as num?)?.toInt() ?? from,
    );
  }

  String get label =>
      from == to ? '$book $chapter:$from' : '$book $chapter:$from-$to';

  /// These verses in the numbering of the reader's translation.
  List<VersePiece> piecesIn(String versionId) =>
      versePieces(versionId, book, chapter, from, to);

  String labelIn(String versionId) => piecesLabel(book, piecesIn(versionId));
}

sealed class LeerpadStep {
  const LeerpadStep(this.stageKey);

  /// Which part of the lesson this belongs to: Context, Verhaallijn, Lezen,
  /// Begrip or Verdieping. Shown as the pill above the step.
  final String stageKey;

  /// The app's own stages are keys; a lesson file brings the words themselves.
  String get stage => trOrText(stageKey);
}

class InfoStep extends LeerpadStep {
  const InfoStep({
    required String stage,
    required this.title,
    required this.body,
    this.source,
    this.passages = const [],
    this.facts = const [],
  }) : super(stage);

  final String title;
  final String body;
  final String? source;

  /// Verses shown below the text, in the reader's own translation.
  final List<LeerpadPassage> passages;

  /// Short facts shown as a row of icons rather than as prose.
  final List<LeerpadFact> facts;
}

class LeerpadFact {
  const LeerpadFact(this.icon, this.label, this.value);

  final String icon;
  final String label;
  final String value;
}

/// How a book is built up, drawn as connected parts with the reader's own
/// chapter marked.
class OutlineStep extends LeerpadStep {
  const OutlineStep({
    required String stage,
    required this.title,
    required this.body,
    required this.current,
    required this.parts,
  }) : super(stage);

  final String title;
  final String body;
  final int current;
  final List<LeerpadPart> parts;
}

class LeerpadPart {
  const LeerpadPart({
    required this.icon,
    required this.title,
    required this.range,
    required this.desc,
  });

  final String icon;
  final String title;
  final String range;
  final String desc;
}

/// The chapter as a walk: scene after scene, each opened beat by beat.
class JourneyStep extends LeerpadStep {
  const JourneyStep({
    required String stage,
    required this.title,
    required this.scenes,
  }) : super(stage);

  final String title;
  final List<LeerpadScene> scenes;
}

/// What a scene shows besides its text: one thing, or nothing.
enum SceneVisual { map, photo, none }

class LeerpadScene {
  const LeerpadScene({
    required this.title,
    required this.ref,
    required this.icon,
    required this.place,
    required this.beats,
    this.visual = SceneVisual.map,
    this.mapPlaces = const [],
  });

  final String title;
  final String ref;
  final String icon;
  final SceneVisual visual;

  /// Other places the text names here: pins on the map, without a journey to
  /// them.
  final List<String> mapPlaces;

  /// As the geo data spells it; null when the text names no place.
  final String? place;
  final List<LeerpadBeat> beats;
}

sealed class LeerpadBeat {
  const LeerpadBeat();
}

class TextBeat extends LeerpadBeat {
  const TextBeat(this.text);
  final String text;
}

/// Verses from the reader's own translation.
class VerseBeat extends LeerpadBeat {
  const VerseBeat(this.passage);
  final LeerpadPassage passage;
}

/// A light question inside the story. Never graded.
class AskBeat extends LeerpadBeat {
  const AskBeat({
    required this.q,
    required this.options,
    required this.answer,
    required this.reply,
  });

  final String q;
  final List<String> options;
  final int answer;
  final String reply;
}

class MapStep extends LeerpadStep {
  const MapStep({
    String stageKey = 'leerpad.leerpad_models.verhaallijn',
    required this.title,
    required this.focus,
    required this.notes,
    required this.also,
    this.tasks = const [],
  }) : super(stageKey);

  final String title;

  /// Places that get a chip and a note. The rest of the chapter's places are
  /// drawn quietly so the map stays honest about where else the text goes.
  final List<String> focus;
  final Map<String, String> notes;

  /// Extra places, by name, for context that the chapter's own place list lacks.
  final List<String> also;

  /// "Waar gebeurde dit? Tik op de kaart."
  final List<MapTask> tasks;
}

class MapTask {
  const MapTask({required this.q, required this.place, required this.exp});

  final String q;
  final String place;
  final String exp;
}

class OrderStep extends LeerpadStep {
  const OrderStep({
    String stageKey = 'leerpad.leerpad_models.verhaallijn',
    required this.id,
    required this.q,
    required this.items,
    required this.exp,
    required this.passage,
  }) : super(stageKey);

  final String id;
  final String q;

  /// In the correct order.
  final List<String> items;
  final String exp;
  final LeerpadPassage passage;
}

class ReadStep extends LeerpadStep {
  const ReadStep({required this.wise, required this.passages}) : super('leerpad.leerpad_models.lezen');

  final String wise;
  final List<LeerpadPassage> passages;
}

class ChoiceStep extends LeerpadStep {
  const ChoiceStep({
    required String stage,
    required this.id,
    required this.kind,
    required this.q,
    required this.options,
    required this.answer,
    required this.exp,
    required this.passage,
  }) : super(stage);

  final String id;
  final String kind;
  final String q;
  final List<String> options;
  final int answer;
  final String exp;
  final LeerpadPassage passage;
}

class MatchStep extends LeerpadStep {
  const MatchStep({
    required this.id,
    required this.pairs,
    required this.exp,
    required this.passage,
  }) : super('leerpad.leerpad_models.begrip');

  final String id;
  final List<(String, String)> pairs;
  final String exp;
  final LeerpadPassage passage;
}

class ReflectStep extends LeerpadStep {
  const ReflectStep({required this.q}) : super('leerpad.leerpad_models.verdieping');

  final String q;
}

/// A step that is graded and can come back later.
extension LeerpadQuestion on LeerpadStep {
  String? get questionId => switch (this) {
    ChoiceStep s => s.id,
    OrderStep s => s.id,
    MatchStep s => s.id,
    _ => null,
  };

  LeerpadPassage? get answerPassage => switch (this) {
    ChoiceStep s => s.passage,
    OrderStep s => s.passage,
    MatchStep s => s.passage,
    _ => null,
  };

  String? get explanation => switch (this) {
    ChoiceStep s => s.exp,
    OrderStep s => s.exp,
    MatchStep s => s.exp,
    _ => null,
  };
}

class LeerpadLesson {
  const LeerpadLesson({
    required this.book,
    required this.title,
    required this.chapter,
    required this.steps,
  });

  /// A theme study moves between books, so the book belongs to the lesson.
  final String book;
  final String title;
  final int chapter;
  final List<LeerpadStep> steps;
}

/// The lessons of one study, keyed by day (a book study: the chapter).
class LeerpadCourse {
  const LeerpadCourse({
    required this.book,
    required this.studyId,
    required this.lessons,
  });

  /// The app's book name ("Markus"): the key into the Bible and the places.
  final String book;

  /// The server's study these lessons belong to ("boek-markus").
  final String studyId;
  final Map<int, LeerpadLesson> lessons;

  factory LeerpadCourse.fromJson(Map<String, dynamic> json) {
    final book = json['book'] as String;
    return LeerpadCourse(
      book: book,
      studyId: json['studyId'] as String,
      lessons: {
        for (final MapEntry(:key, :value)
            in (json['lessons'] as Map<String, dynamic>).entries)
          int.parse(key): LeerpadLesson(
            book: (value as Map<String, dynamic>)['book'] as String? ?? book,
            title: value['title'] as String,
            chapter: (value['chapter'] as num).toInt(),
            steps: [
              for (final step in value['steps'] as List)
                _step(
                  step as Map<String, dynamic>,
                  value['book'] as String? ?? book,
                ),
            ],
          ),
      },
    );
  }
}

LeerpadPassage _passage(dynamic raw, String book) =>
    LeerpadPassage.fromJson(raw as Map<String, dynamic>, book);

LeerpadBeat _beat(Map<String, dynamic> j, String book) => switch (j['k']) {
  'text' => TextBeat(j['text'] as String),
  'verse' => VerseBeat(_passage(j['passage'], book)),
  'ask' => AskBeat(
    q: j['q'] as String,
    options: (j['options'] as List).cast<String>(),
    answer: (j['answer'] as num).toInt(),
    reply: j['reply'] as String? ?? '',
  ),
  _ => throw FormatException(tr('leerpad.leerpad_models.unknown-leerpad-beat', {'j': j['k']})),
};

LeerpadStep _step(Map<String, dynamic> j, String book) {
  final stage = j['stage'] as String? ?? '';
  switch (j['t']) {
    case 'info':
      return InfoStep(
        stage: stage,
        title: j['title'] as String,
        body: j['body'] as String? ?? '',
        source: j['source'] as String?,
        passages: (j['passages'] as List? ?? const [])
            .map((p) => _passage(p, book))
            .toList(growable: false),
        facts: [
          for (final f
              in (j['facts'] as List? ?? const []).cast<Map<String, dynamic>>())
            LeerpadFact(
              f['icon'] as String? ?? 'book',
              f['label'] as String,
              f['value'] as String,
            ),
        ],
      );
    case 'outline':
      return OutlineStep(
        stage: stage,
        title: j['title'] as String,
        body: j['body'] as String? ?? '',
        current: (j['current'] as num?)?.toInt() ?? 0,
        parts: [
          for (final p in (j['parts'] as List).cast<Map<String, dynamic>>())
            LeerpadPart(
              icon: p['icon'] as String? ?? 'book',
              title: p['title'] as String,
              range: p['range'] as String,
              desc: p['desc'] as String? ?? '',
            ),
        ],
      );
    case 'journey':
      return JourneyStep(
        stage: stage,
        title: j['title'] as String,
        scenes: [
          for (final s in (j['scenes'] as List).cast<Map<String, dynamic>>())
            LeerpadScene(
              title: s['title'] as String,
              ref: ownRef(content.defaultBible, s['ref'] as String, book),
              icon: s['icon'] as String? ?? 'book',
              place: s['place'] as String?,
              visual:
                  SceneVisual.values.asNameMap()[s['visual']] ??
                  SceneVisual.map,
              mapPlaces: (s['mapPlaces'] as List? ?? const []).cast<String>(),
              beats: [
                for (final b
                    in (s['beats'] as List).cast<Map<String, dynamic>>())
                  _beat(b, book),
              ],
            ),
        ],
      );
    case 'map':
      return MapStep(
        stageKey: stage.isEmpty ? 'leerpad.leerpad_models.verhaallijn' : stage,
        title: j['title'] as String,
        focus: (j['focus'] as List).cast<String>(),
        notes: (j['notes'] as Map<String, dynamic>).map(
          (k, v) => MapEntry(k, v as String),
        ),
        also: (j['also'] as List? ?? const []).cast<String>(),
        tasks: [
          for (final t
              in (j['tasks'] as List? ?? const []).cast<Map<String, dynamic>>())
            MapTask(
              q: t['q'] as String,
              place: t['place'] as String,
              exp: t['exp'] as String? ?? '',
            ),
        ],
      );
    case 'order':
      return OrderStep(
        stageKey: stage.isEmpty ? 'leerpad.leerpad_models.verhaallijn' : stage,
        id: j['id'] as String,
        q: j['q'] as String,
        items: (j['items'] as List).cast<String>(),
        exp: j['exp'] as String,
        passage: _passage(j['passage'], book),
      );
    case 'read':
      return ReadStep(
        wise: j['wise'] as String,
        passages: (j['passages'] as List)
            .map((p) => _passage(p, book))
            .toList(growable: false),
      );
    case 'mc':
      return ChoiceStep(
        stage: stage,
        id: j['id'] as String,
        kind: j['kind'] as String,
        q: j['q'] as String,
        options: (j['options'] as List).cast<String>(),
        answer: (j['answer'] as num).toInt(),
        exp: j['exp'] as String,
        passage: _passage(j['passage'], book),
      );
    case 'match':
      return MatchStep(
        id: j['id'] as String,
        pairs: (j['pairs'] as List)
            .map((p) => ((p as List)[0] as String, p[1] as String))
            .toList(growable: false),
        exp: j['exp'] as String,
        passage: _passage(j['passage'], book),
      );
    case 'reflect':
      return ReflectStep(q: j['q'] as String);
  }
  throw FormatException(tr('leerpad.leerpad_models.unknown-leerpad-step', {'j': j['t']}));
}
