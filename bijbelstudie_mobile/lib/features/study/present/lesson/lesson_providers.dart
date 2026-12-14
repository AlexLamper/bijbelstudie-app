import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../studies/data/enrollment_models.dart';
import '../../data/lesson_repository.dart';
import '../../domain/lesson_models.dart';

/// Which lesson is on screen. A value type so the providers below can be a
/// family keyed on it and still dedupe correctly.
class LessonRef {
  const LessonRef(this.studyId, this.day);

  final String studyId;
  final int day;

  @override
  bool operator ==(Object other) =>
      other is LessonRef && other.studyId == studyId && other.day == day;

  @override
  int get hashCode => Object.hash(studyId, day);
}

/// The lesson content: steps, passage, prose, commentary id.
final lessonProvider = FutureProvider.autoDispose
    .family<LessonPayload, LessonRef>((ref, lesson) {
      return ref
          .watch(lessonRepositoryProvider)
          .getLesson(lesson.studyId, lesson.day);
    });

/// The reader's saved position in this lesson, loaded once when it opens.
///
/// After that the shell owns the live copy: every write returns the updated
/// state, so re-reading this provider mid-lesson would only race the writes.
final lessonStateProvider = FutureProvider.autoDispose
    .family<LessonState, LessonRef>((ref, lesson) {
      return ref
          .watch(lessonRepositoryProvider)
          .getState(lesson.studyId, lesson.day);
    });

/// Which translation the open lesson is being read in, and which one its
/// enrollment is set to.
///
/// The settings sheet is a route of its own: its builder runs once, with the
/// values the lesson had at the moment it opened. Keeping its own copies of
/// them is what made switching translations feel broken - changing the
/// study-wide pick left the per-lesson chips lit on the one before it, so the
/// sheet looked like it had snapped back, and reopening it after the write
/// showed the old translation again whenever the enrollment list was still
/// being refetched. Every surface that shows or sets a translation mid-lesson
/// reads this instead, so there is one answer to "what am I reading".
///
/// [view] is the lesson-scoped translation (the server's `viewTranslation`);
/// [study] is the enrollment's own. Setting the study-wide one moves the view
/// with it, exactly as the lesson shell does - a reader who has just corrected
/// their translation expects to see that passage, not the old one.
class OpenLessonTranslations extends Notifier<LessonTranslationChoice> {
  @override
  LessonTranslationChoice build() => const LessonTranslationChoice();

  void seed({required String view, String? study}) =>
      state = LessonTranslationChoice(view: view, study: study);

  void setView(String id) =>
      state = LessonTranslationChoice(view: id, study: state.study);

  void setStudy(String id) =>
      state = LessonTranslationChoice(view: id, study: id);
}

/// The pair [OpenLessonTranslations] holds. Null before a lesson has seeded it.
class LessonTranslationChoice {
  const LessonTranslationChoice({this.view, this.study});

  final String? view;
  final String? study;

  @override
  bool operator ==(Object other) =>
      other is LessonTranslationChoice &&
      other.view == view &&
      other.study == study;

  @override
  int get hashCode => Object.hash(view, study);
}

final openLessonTranslationsProvider =
    NotifierProvider<OpenLessonTranslations, LessonTranslationChoice>(
      OpenLessonTranslations.new,
    );

/// Where the reader is inside the lesson, and what they have written so far.
///
/// Held here rather than in the screen's State so the step body, the step rail
/// and the footer all read one truth, and so a rebuild from a translation
/// switch cannot lose the current step.
class LessonCursor {
  const LessonCursor({
    required this.step,
    required this.completed,
    required this.viewTranslation,
    required this.depthPanel,
    required this.reflectionText,
    this.practicesDone = const {},
    this.quizScore,
    this.quizTotal,
    this.previouslyCompleted = false,
    this.summary,
  });

  /// Where a lesson opens: ALWAYS on its first step.
  ///
  /// The saved server cursor (`currentStep`) and the `?stap=` deep link used to
  /// decide the start, which dropped readers onto a later step (Toepassing)
  /// when a stale cursor from an earlier sitting was still on record. A fresh
  /// open now ignores both; resuming only exists inside one open session, where
  /// the screen's own cursor survives rebuilds. [initialStep] stays in the
  /// signature for the routes that still pass it, and is deliberately unused.
  ///
  /// The steps the server has as done are still lit in the rail. A lesson the
  /// server has on record as *finished* opens as a new run with nothing lit;
  /// [previouslyCompleted] keeps every step open to jump to.
  factory LessonCursor.seed({
    required LessonPayload lesson,
    required LessonState state,
    String? initialStep,
  }) {
    final steps = lesson.steps;
    final redo = state.isCompleted;
    final start = steps.isNotEmpty ? steps.first : StudyStep.intro;

    return LessonCursor(
      step: start,
      completed: redo
          ? const {}
          : state.stepsCompleted.where(steps.contains).toSet(),
      previouslyCompleted: redo,
      viewTranslation: state.viewTranslation ?? lesson.translation,
      depthPanel: state.depthPanel ?? 'media',
      reflectionText: state.reflectionText,
      // Ticks survive a redo: they record what the reader did with the
      // passage, not how far they got through the lesson.
      practicesDone: state.practicesDone.toSet(),
      quizScore: state.quizScore,
      quizTotal: state.quizTotal,
    );
  }

  final StudyStep step;

  /// The steps walked in *this* run. Never seeded from a finished lesson.
  final Set<StudyStep> completed;

  /// The server already had this lesson as finished when it was opened: the
  /// reader is going through it again. Every step is fair to jump to, and the
  /// completing write will come back as already recorded.
  final bool previouslyCompleted;

  /// The translation being read right now - the lesson's own, until switched.
  final String viewTranslation;

  /// Which pane Verdieping is showing: `original` for the grondtekst, anything
  /// else for the uitleg. The server's older values (`media`, `notes`) name
  /// panels that no longer live there and simply read as the uitleg.
  final String depthPanel;

  final String reflectionText;

  /// The practices ticked on Toepassing, by their exact text. Held here rather
  /// than in the step so a tick survives walking away and back.
  final Set<String> practicesDone;

  /// The last score on this lesson's quiz, null while it has never been done.
  final int? quizScore;
  final int? quizTotal;

  /// Set once the lesson is finished; the shell then shows the summary card
  /// instead of a step.
  final CompletionSummary? summary;

  bool get isFinished => summary != null;

  LessonCursor copyWith({
    StudyStep? step,
    Set<StudyStep>? completed,
    String? viewTranslation,
    String? depthPanel,
    String? reflectionText,
    Set<String>? practicesDone,
    int? quizScore,
    int? quizTotal,
    CompletionSummary? summary,
  }) {
    return LessonCursor(
      step: step ?? this.step,
      completed: completed ?? this.completed,
      previouslyCompleted: previouslyCompleted,
      viewTranslation: viewTranslation ?? this.viewTranslation,
      depthPanel: depthPanel ?? this.depthPanel,
      reflectionText: reflectionText ?? this.reflectionText,
      practicesDone: practicesDone ?? this.practicesDone,
      quizScore: quizScore ?? this.quizScore,
      quizTotal: quizTotal ?? this.quizTotal,
      summary: summary ?? this.summary,
    );
  }
}
