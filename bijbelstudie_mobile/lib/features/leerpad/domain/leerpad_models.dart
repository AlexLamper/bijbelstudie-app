/// The learning path ("Leerpad"): a course is a book's worth of short lessons,
/// each lesson a queue of steps (context, storyline, reading, understanding,
/// depth).
///
/// Everything here is plain data. A course is one JSON document and a lesson is
/// a list of typed steps, so another book is more content, not more code - see
/// `assets/leerpad/` and `docs/leerpad-content.md`.
library;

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

  factory LeerpadPassage.fromJson(Map<String, dynamic> json, String defaultBook) {
    final from = (json['from'] as num).toInt();
    return LeerpadPassage(
      book: json['book'] as String? ?? defaultBook,
      chapter: (json['chapter'] as num).toInt(),
      from: from,
      to: (json['to'] as num?)?.toInt() ?? from,
    );
  }

  String get label => from == to
      ? '$book $chapter:$from'
      : '$book $chapter:$from-$to';
}

sealed class LeerpadStep {
  const LeerpadStep(this.stage);

  /// Which part of the lesson this belongs to: Context, Verhaallijn, Lezen,
  /// Begrip or Verdieping. Shown as the pill above the step.
  final String stage;
}

class InfoStep extends LeerpadStep {
  const InfoStep({
    required String stage,
    required this.title,
    required this.body,
    this.source,
    this.passages = const [],
  }) : super(stage);

  final String title;
  final String body;
  final String? source;

  /// Verses shown below the text, in the reader's own translation.
  final List<LeerpadPassage> passages;
}

class StoryStep extends LeerpadStep {
  const StoryStep({
    required this.n,
    required this.of,
    required this.title,
    required this.ref,
    required this.body,
  }) : super('Verhaallijn');

  final int n;
  final int of;
  final String title;
  final String ref;
  final String body;
}

class PlaceStep extends LeerpadStep {
  const PlaceStep({
    required this.title,
    required this.ref,
    required this.place,
    required this.text,
  }) : super('Verhaallijn');

  final String title;
  final String ref;

  /// The place name as the geo data spells it (Dutch), which is also how the
  /// photograph is found.
  final String place;
  final String text;
}

class MapStep extends LeerpadStep {
  const MapStep({
    required this.title,
    required this.focus,
    required this.notes,
    required this.also,
  }) : super('Verhaallijn');

  final String title;

  /// Places that get a chip and a note. The rest of the chapter's places are
  /// drawn quietly so the map stays honest about where else the text goes.
  final List<String> focus;
  final Map<String, String> notes;

  /// Extra places, by name, for context that the chapter's own place list lacks.
  final List<String> also;
}

class OrderStep extends LeerpadStep {
  const OrderStep({
    required this.id,
    required this.q,
    required this.items,
    required this.exp,
    required this.passage,
  }) : super('Verhaallijn');

  final String id;
  final String q;

  /// In the correct order.
  final List<String> items;
  final String exp;
  final LeerpadPassage passage;
}

class ReadStep extends LeerpadStep {
  const ReadStep({required this.wise, required this.passages}) : super('Lezen');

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
  }) : super('Begrip');

  final String id;
  final List<(String, String)> pairs;
  final String exp;
  final LeerpadPassage passage;
}

class ReflectStep extends LeerpadStep {
  const ReflectStep({required this.q}) : super('Verdieping');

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
    required this.id,
    required this.title,
    required this.chapter,
    required this.steps,
    required this.learned,
  });

  final String id;
  final String title;
  final int chapter;
  final List<LeerpadStep> steps;
  final List<String> learned;
}

enum LeerpadNodeKind { lesson, practice, chest, test }

class LeerpadNode {
  const LeerpadNode({
    required this.id,
    required this.kind,
    required this.title,
    required this.sub,
    required this.xp,
    this.lessonId,
    this.questions = const [],
    this.pass = 0,
  });

  final String id;
  final LeerpadNodeKind kind;
  final String title;
  final String sub;
  final int xp;
  final String? lessonId;
  final List<String> questions;
  final int pass;
}

class LeerpadCourse {
  const LeerpadCourse({
    required this.id,
    required this.book,
    required this.title,
    required this.partTitle,
    required this.lessons,
    required this.nodes,
  });

  final String id;

  /// The app's book name ("Markus"): the key into the Bible and the places.
  final String book;
  final String title;
  final String partTitle;
  final Map<String, LeerpadLesson> lessons;
  final List<LeerpadNode> nodes;

  /// Every graded step by id, for practice rounds and tests.
  Map<String, LeerpadStep> get questions {
    final out = <String, LeerpadStep>{};
    for (final lesson in lessons.values) {
      for (final step in lesson.steps) {
        final id = step.questionId;
        if (id != null) out[id] = step;
      }
    }
    return out;
  }

  factory LeerpadCourse.fromJson(Map<String, dynamic> json) {
    final book = json['book'] as String;
    final lessons = <String, LeerpadLesson>{};
    (json['lessons'] as Map<String, dynamic>).forEach((id, raw) {
      final m = raw as Map<String, dynamic>;
      lessons[id] = LeerpadLesson(
        id: id,
        title: m['title'] as String,
        chapter: (m['chapter'] as num).toInt(),
        steps: (m['steps'] as List)
            .map((s) => _step(s as Map<String, dynamic>, book))
            .toList(growable: false),
        learned: (m['learned'] as List? ?? const []).cast<String>(),
      );
    });
    return LeerpadCourse(
      id: json['id'] as String,
      book: book,
      title: json['title'] as String,
      partTitle: json['partTitle'] as String? ?? json['title'] as String,
      lessons: lessons,
      nodes: (json['nodes'] as List).map((n) {
        final m = n as Map<String, dynamic>;
        return LeerpadNode(
          id: m['id'] as String,
          kind: LeerpadNodeKind.values.byName(m['kind'] as String),
          title: m['title'] as String,
          sub: m['sub'] as String? ?? '',
          xp: (m['xp'] as num?)?.toInt() ?? 0,
          lessonId: m['lesson'] as String?,
          questions: (m['questions'] as List? ?? const []).cast<String>(),
          pass: (m['pass'] as num?)?.toInt() ?? 0,
        );
      }).toList(growable: false),
    );
  }
}

LeerpadPassage _passage(dynamic raw, String book) =>
    LeerpadPassage.fromJson(raw as Map<String, dynamic>, book);

LeerpadStep _step(Map<String, dynamic> j, String book) {
  final stage = j['stage'] as String? ?? '';
  switch (j['t']) {
    case 'info':
      return InfoStep(
        stage: stage,
        title: j['title'] as String,
        body: j['body'] as String,
        source: j['source'] as String?,
        passages: (j['passages'] as List? ?? const [])
            .map((p) => _passage(p, book))
            .toList(growable: false),
      );
    case 'story':
      return StoryStep(
        n: (j['n'] as num).toInt(),
        of: (j['of'] as num).toInt(),
        title: j['title'] as String,
        ref: j['ref'] as String,
        body: j['body'] as String,
      );
    case 'place':
      return PlaceStep(
        title: j['title'] as String,
        ref: j['ref'] as String,
        place: j['place'] as String,
        text: j['text'] as String,
      );
    case 'map':
      return MapStep(
        title: j['title'] as String,
        focus: (j['focus'] as List).cast<String>(),
        notes: (j['notes'] as Map<String, dynamic>).map((k, v) => MapEntry(k, v as String)),
        also: (j['also'] as List? ?? const []).cast<String>(),
      );
    case 'order':
      return OrderStep(
        id: j['id'] as String,
        q: j['q'] as String,
        items: (j['items'] as List).cast<String>(),
        exp: j['exp'] as String,
        passage: _passage(j['passage'], book),
      );
    case 'read':
      return ReadStep(
        wise: j['wise'] as String,
        passages: (j['passages'] as List).map((p) => _passage(p, book)).toList(growable: false),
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
  throw FormatException('Unknown leerpad step: ${j['t']}');
}
