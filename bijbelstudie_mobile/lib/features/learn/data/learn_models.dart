/// "Mijn pad" as `/api/v1/learn` answers it (the website's lib/learn/state.ts).
library;

import '../../leerpad/data/leerpad_titles.g.dart';
import '../../../i18n/i18n.dart';

int _int(Object? v) => v is num ? v.round() : 0;
String _str(Object? v) => v is String ? v : '';
Map<String, dynamic>? _map(Object? v) =>
    v is Map ? Map<String, dynamic>.from(v) : null;
List<Map<String, dynamic>> _list(Object? v) => (v as List? ?? const [])
    .whereType<Map>()
    .map(Map<String, dynamic>.from)
    .toList(growable: false);

/// The path follows whole Bible books. The older theme studies ("De opstanding
/// van Jezus", "De Bergrede") are no longer offered; the server still sends
/// them, for the website. Daniel is a book under a name of its own.
bool isBookStudy(String id) => id.startsWith('boek-') || id == 'daniel';

class LearnStudyCard {
  const LearnStudyCard({
    required this.id,
    required this.title,
    required this.type,
    required this.image,
    required this.lessonCount,
    required this.avgMinutes,
    required this.search,
    this.description = '',
    this.firstLessons = const [],
  });

  final String id;
  final String title;

  /// What the book is about, in one sentence.
  final String description;

  /// The titles of the first three lessons.
  final List<String> firstLessons;
  final String type;
  final String image;
  final int lessonCount;
  final int avgMinutes;

  /// Lower-cased text the search field matches on.
  final String search;

  /// "Abraham" rather than "Het geloof van Abraham", for buttons and chips.
  String get shortName => title
      .replaceFirst('Het geloof van ', '')
      .replaceFirst('Het leven van ', '')
      .split(' - ')
      .first;

  factory LearnStudyCard.fromJson(Map<String, dynamic> j) => LearnStudyCard(
    id: _str(j['id']),
    title: _str(j['title']),
    type: _str(j['type']),
    image: _str(j['image']),
    lessonCount: _int(j['lessonCount']),
    avgMinutes: _int(j['avgMinutes']),
    search: _str(j['search']),
    description: _str(j['description']),
    firstLessons: [
      for (final title in j['firstLessons'] as List? ?? const [])
        if (title is String) title,
    ],
  );
}

/// What the part test is called, everywhere.
final testTitle = tr('learn.learn_models.test-je-bijbelkennis');

/// A server (or a cached answer) from before that name still sends the old one.
String testName(String title) =>
    title.toLowerCase().contains('tussentoets') ? testTitle : title;

class LearnNode {
  const LearnNode({
    required this.id,
    required this.kind,
    required this.state,
    required this.day,
    required this.part,
    required this.title,
    required this.subtitle,
    required this.button,
  });

  final String id;

  /// lesson | practice | chest | test
  final String kind;

  /// done | current | locked
  final String state;
  final int? day;
  final int part;
  final String title;
  final String subtitle;
  final String button;

  LearnNode copyWith({String? title, String? button}) => LearnNode(
    id: id,
    kind: kind,
    state: state,
    day: day,
    part: part,
    title: title ?? this.title,
    subtitle: subtitle,
    button: button ?? this.button,
  );

  bool get done => state == 'done';
  bool get locked => state == 'locked';

  factory LearnNode.fromJson(Map<String, dynamic> j) => LearnNode(
    id: _str(j['id']),
    kind: _str(j['kind']),
    state: _str(j['state']),
    day: j['day'] is num ? _int(j['day']) : null,
    part: _int(j['part']),
    title: testName(_str(j['title'])),
    // "Les 3 van 16 - Markus 3 - 13 min": the time is left out.
    subtitle: _str(
      j['subtitle'],
    ).replaceFirst(RegExp(r'\s+-\s+[^-\d]*\d+\s*min\.?\s*$'), ''),
    button: _str(j['button']),
  );
}

class LearnEnergy {
  const LearnEnergy({
    required this.left,
    required this.max,
    required this.unlimited,
  });

  final int left;
  final int max;
  final bool unlimited;

  bool get empty => !unlimited && left <= 0;

  factory LearnEnergy.fromJson(Map<String, dynamic>? j) => LearnEnergy(
    left: _int(j?['left']),
    max: _int(j?['max']),
    unlimited: j?['unlimited'] == true,
  );
}

class LearnState {
  const LearnState({
    required this.suggestions,
    required this.study,
    required this.totalMinutes,
    required this.nodes,
    required this.currentId,
    required this.topEyebrow,
    required this.topTitle,
    required this.topDay,
    required this.lessonsDone,
    required this.reviewCount,
    required this.reviewCost,
    required this.energy,
    required this.streak,
    required this.xp,
    required this.xpToday,
    required this.xpGoal,
    required this.finished,
    required this.nextStudy,
    required this.percentCorrect,
  });

  final List<LearnStudyCard> suggestions;

  /// Null until the reader has chosen one.
  final LearnStudyCard? study;
  final int totalMinutes;
  final List<LearnNode> nodes;
  final String? currentId;
  final String topEyebrow;
  final String topTitle;
  final int? topDay;
  final int lessonsDone;
  final int reviewCount;
  final int reviewCost;
  final LearnEnergy energy;
  final int streak;
  final int xp;
  final int xpToday;
  final int xpGoal;
  final bool finished;
  final LearnStudyCard? nextStudy;
  final int? percentCorrect;

  /// The path with "Verder met les" on the lessons that were left halfway.
  LearnState withBegun(Set<int> days) => days.isEmpty
      ? this
      : LearnState(
          suggestions: suggestions,
          study: study,
          totalMinutes: totalMinutes,
          nodes: [
            for (final node in nodes)
              node.kind == 'lesson' && !node.done && days.contains(node.day)
                  ? node.copyWith(button: tr('learn.learn_models.verder-met-les'))
                  : node,
          ],
          currentId: currentId,
          topEyebrow: topEyebrow,
          topTitle: topTitle,
          topDay: topDay,
          lessonsDone: lessonsDone,
          reviewCount: reviewCount,
          reviewCost: reviewCost,
          energy: energy,
          streak: streak,
          xp: xp,
          xpToday: xpToday,
          xpGoal: xpGoal,
          finished: finished,
          nextStudy: nextStudy,
          percentCorrect: percentCorrect,
        );

  factory LearnState.fromJson(Map<String, dynamic> j) {
    final study = isBookStudy(_str(_map(j['study'])?['id']))
        ? _map(j['study'])
        : null;
    final top = _map(j['top']);
    final finished = _map(j['finished']);
    final next = _map(finished?['next']);
    final review = _map(j['review']);
    // The server names a lesson after the part of the book it is in, so several
    // in a row are called the same. The lesson itself has a title of its own.
    final titles = leerpadTitles[_str(study?['id'])] ?? const <int, String>{};
    final serverTitle = _str(top?['title']);
    final topDay = top?['day'] is num ? _int(top?['day']) : null;
    final topIsLesson = _list(j['nodes'])
        .map(LearnNode.fromJson)
        .any(
          (n) =>
              n.kind == 'lesson' && n.day == topDay && n.title == serverTitle,
        );
    return LearnState(
      suggestions: _list(
        j['suggestions'],
      ).map(LearnStudyCard.fromJson).where((s) => isBookStudy(s.id)).toList(),
      study: study == null ? null : LearnStudyCard.fromJson(study),
      totalMinutes: _int(study?['totalMinutes']),
      nodes: [
        for (final node in _list(j['nodes']).map(LearnNode.fromJson))
          node.kind == 'lesson' && titles.containsKey(node.day)
              ? node.copyWith(title: titles[node.day])
              : node,
      ],
      currentId: j['currentId'] as String?,
      topEyebrow: _str(top?['eyebrow']),
      topTitle: (topIsLesson ? titles[topDay] : null) ?? testName(serverTitle),
      topDay: topDay,
      lessonsDone: _int(j['lessonsDone']),
      reviewCount: _int(review?['count']),
      reviewCost: _int(review?['cost']),
      energy: LearnEnergy.fromJson(_map(j['energy'])),
      streak: _int(j['streak']),
      xp: _int(j['xp']),
      xpToday: _int(j['xpToday']),
      xpGoal: _int(j['xpGoal']),
      finished: finished != null,
      nextStudy: next == null || !isBookStudy(_str(next['id']))
          ? null
          : LearnStudyCard.fromJson(next),
      percentCorrect: finished?['percentCorrect'] is num
          ? _int(finished?['percentCorrect'])
          : null,
    );
  }
}

class LearnOption {
  const LearnOption(this.id, this.text);

  final String id;
  final String text;
}

class LearnExercise {
  const LearnExercise({
    required this.id,
    required this.type,
    required this.prompt,
    required this.statement,
    required this.options,
  });

  final String id;

  /// mc | tf | word | order
  final String type;
  final String prompt;
  final String statement;
  final List<LearnOption> options;

  factory LearnExercise.fromJson(Map<String, dynamic> j) => LearnExercise(
    id: _str(j['id']),
    type: _str(j['type']),
    prompt: _str(j['prompt']),
    statement: _str(j['statement']),
    options: _list(
      j['options'],
    ).map((o) => LearnOption(_str(o['id']), _str(o['text']))).toList(),
  );
}

class LearnSession {
  const LearnSession({
    required this.id,
    required this.kind,
    required this.exercises,
    required this.answered,
  });

  final String id;
  final String kind;
  final List<LearnExercise> exercises;

  /// Keys of the exercises already answered, when a round is picked up again.
  final Set<String> answered;

  /// The exercises still to do. The server stores keys without `.` and `$`.
  List<LearnExercise> get open => exercises
      .where((e) => !answered.contains(e.id.replaceAll(RegExp(r'[.$]'), '_')))
      .toList();

  factory LearnSession.fromJson(Map<String, dynamic> j) => LearnSession(
    id: _str(j['id']),
    kind: _str(j['kind']),
    exercises: _list(j['exercises']).map(LearnExercise.fromJson).toList(),
    answered: (j['answered'] as List? ?? const []).whereType<String>().toSet(),
  );
}

class LearnFeedback {
  const LearnFeedback({
    required this.correct,
    required this.answer,
    required this.explanation,
    required this.reference,
  });

  final bool correct;
  final List<String> answer;
  final String? explanation;
  final String? reference;

  factory LearnFeedback.fromJson(Map<String, dynamic> j) => LearnFeedback(
    correct: j['correct'] == true,
    answer: (j['answer'] as List? ?? const []).whereType<String>().toList(),
    explanation: j['explanation'] as String?,
    reference: j['reference'] as String?,
  );
}

class LearnResult {
  const LearnResult({
    required this.kind,
    required this.score,
    required this.total,
    required this.passed,
    required this.passMark,
    required this.xp,
    required this.xpTotal,
    required this.openedTitle,
    required this.openedSubtitle,
  });

  final String kind;
  final int score;
  final int total;
  final bool passed;
  final int passMark;
  final int xp;
  final int xpTotal;
  final String? openedTitle;
  final String? openedSubtitle;

  factory LearnResult.fromJson(Map<String, dynamic> j) {
    final opened = _map(j['opened']);
    return LearnResult(
      kind: _str(j['kind']),
      score: _int(j['score']),
      total: _int(j['total']),
      passed: j['passed'] != false,
      passMark: _int(j['passMark']),
      xp: _int(j['xp']),
      xpTotal: _int(j['xpTotal']),
      openedTitle: opened?['title'] as String?,
      openedSubtitle: opened?['subtitle'] as String?,
    );
  }
}
