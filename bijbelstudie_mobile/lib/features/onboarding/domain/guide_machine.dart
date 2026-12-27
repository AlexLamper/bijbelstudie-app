/// The onboarding guide as a pure state machine.
///
/// The guide replaced a spotlight tour that *described* the app: seven cards,
/// each pointing at a widget with a paragraph beside it. People skimmed it and
/// still did not know what the app could do. The guide has the reader *do* the
/// things that matter most, on the real screens, right after setup:
///
/// 1. [GuideStepId.mark]  - long-press a verse, pick a colour, write a note;
/// 2. [GuideStepId.swipe] - swipe from the Bible text to Studie, the one
///    swipe the app has between screens (the main tabs do not swipe);
/// 3. [GuideStepId.ask]   - ask the assistant about the chapter;
/// 4. [GuideStepId.study] - open the commentary, grondtekst or
///    cross-references for a verse;
///
/// and then, on the Studie tab, how to study one chapter on its own:
///
/// 5. [GuideStepId.choose]  - open the choice screen from the green banner;
/// 6. [GuideStepId.single]  - switch it to "Eén hoofdstuk";
/// 7. [GuideStepId.chapter] - pick a chapter;
/// 8. [GuideStepId.lesson]  - start its lesson, which ends the guide.
///
/// These four follow the reader: whoever is already further (no study chosen
/// yet, so the choice screen is all there is) has the steps before it done.
///
/// A step only advances on the real action, reported as a [GuideSignal] by the
/// widget where it happened. Nothing here touches Flutter, storage or the
/// network, so the whole flow is unit-testable; `tour_controller.dart` wraps
/// it with the side effects.
///
/// The guide must never trap anyone, so every failure counts: a highlight the
/// server refused, a note that could not be saved, an assistant that could
/// not answer - each completes its task as a *fallback* and the guide moves
/// on. The Overslaan link is always there as well.
library;

enum GuideStepId {
  mark('mark'),
  swipe('swipe'),
  ask('ask'),
  study('study'),
  choose('choose'),
  single('single'),
  chapter('chapter'),
  lesson('lesson');

  const GuideStepId(this.id);

  /// The id in storage and in analytics (`guide_step_*.step`).
  final String id;

  static GuideStepId? fromId(String raw) {
    for (final step in values) {
      if (step.id == raw) return step;
    }
    return null;
  }
}

/// One thing the reader has to do. A step is done when all of its tasks are.
enum GuideTask {
  longPress,
  pickColour,
  writeNote,
  swipeToStudy,
  openAssistant,
  askQuestion,
  openStudy,
}

/// What the app reports back. Sent whether or not the guide is running - a
/// signal outside the guide is a no-op, apart from keeping [GuideState.surface]
/// honest for the one-time tips.
enum GuideSignal {
  /// The verse action sheet opened (a verse was long-pressed).
  verseSheetOpened,

  /// The verse sheet and anything it led to (note editor, grondtekst,
  /// cross-references) have all closed again.
  verseSheetClosed,
  noteEditorOpened,
  noteEditorClosed,
  highlightSaved,
  highlightFailed,
  noteSaved,
  noteFailed,

  /// `/study` flipped from the Bible text to the materials pane, by a swipe or
  /// by the switch in the title row.
  studyPaneShown,

  /// The materials pane is on its Assistent tab.
  assistantShown,
  aiAsked,
  aiAnswered,

  /// The assistant could not answer: no network, a daily limit, an error, or
  /// it is unavailable altogether.
  aiFailed,
  commentaryOpened,
  originalOpened,
  crossRefsOpened,

  /// "Wat wil je studeren?" is on screen on the Studie tab.
  choiceOpened,

  /// The choice screen was switched to "Eén hoofdstuk".
  singleChosen,

  /// The sheet that tells about a whole book.
  bookSheetOpened,
  bookSheetClosed,

  /// The sheet with the chapters of one book.
  chapterSheetOpened,
  chapterSheetClosed,

  /// The card of one chapter: a chapter was picked.
  chapterCardOpened,
  chapterCardClosed,

  /// The lesson of one chapter on its own opened.
  chapterLessonOpened,
}

/// What is covering the bottom of the screen right now, so the guide can keep
/// its card out of the way.
enum GuideSurface { none, sheet, noteEditor, book, chapters, chapterCard }

enum GuideOutcome { done, fallback, skipped }

class GuideStep {
  const GuideStep({
    required this.id,
    required this.tasks,
    this.onStudyPane = false,
    this.onLearn = false,
    this.auto = false,
    this.tip = true,
  });

  final GuideStepId id;

  /// Empty for the steps on the Studie tab, which are one action each.
  final List<GuideTask> tasks;

  /// Which side of `/study` the step starts on: false for the Bible text,
  /// true for the materials (Commentaar ... Assistent).
  final bool onStudyPane;

  /// The step happens on the Studie tab instead of the Bijbel tab.
  final bool onLearn;

  /// Goes on by itself once done, without Volgende: the action already took
  /// the reader to where the next step is.
  final bool auto;

  /// Comes back as a tip when it was not done.
  final bool tip;
}

/// The guide, in order. First the four on the Bijbel tab: the Pro features,
/// used for real, plus the basic navigation gesture. The swipe sits second
/// because it is how the reader gets to the assistant. Then the four on the
/// Studie tab, which together are one lesson: so only one of them has a tip.
const List<GuideStep> kGuideSteps = [
  GuideStep(
    id: GuideStepId.mark,
    tasks: [GuideTask.longPress, GuideTask.pickColour, GuideTask.writeNote],
    onStudyPane: false,
  ),
  GuideStep(
    id: GuideStepId.swipe,
    tasks: [GuideTask.swipeToStudy],
    onStudyPane: false,
  ),
  GuideStep(
    id: GuideStepId.ask,
    tasks: [GuideTask.openAssistant, GuideTask.askQuestion],
    onStudyPane: true,
  ),
  GuideStep(
    id: GuideStepId.study,
    tasks: [GuideTask.longPress, GuideTask.openStudy],
    onStudyPane: false,
  ),
  GuideStep(id: GuideStepId.choose, tasks: [], onLearn: true, auto: true, tip: false),
  GuideStep(id: GuideStepId.single, tasks: [], onLearn: true, auto: true, tip: false),
  GuideStep(id: GuideStepId.chapter, tasks: [], onLearn: true),
  GuideStep(id: GuideStepId.lesson, tasks: [], onLearn: true, auto: true, tip: false),
];

class GuideState {
  const GuideState({
    this.active = false,
    this.replay = false,
    this.index = 0,
    this.done = const {},
    this.stepDone = false,
    this.fallback = false,
    this.asking = false,
    this.outcomes = const {},
    this.finishing = false,
    this.sheetOpen = false,
    this.editorOpen = false,
    this.learnSheets = const {},
    this.verse,
  });

  /// True from the first step until the guide ends. Other
  /// surfaces (the Pro promo, the rating prompt, the reader's auto-hiding
  /// bars) stand back while it is.
  final bool active;

  /// Started again from Profiel rather than straight after setup.
  final bool replay;

  final int index;

  /// Tasks of the current step that are done.
  final Set<GuideTask> done;

  /// Every task of the current step is done; the card shows its "gelukt"
  /// state and waits for Volgende, so nobody is pulled away from an answer
  /// they are still reading.
  final bool stepDone;

  /// The current step was completed by a failure rather than the real thing.
  final bool fallback;

  /// A question to the assistant is on its way.
  final bool asking;

  final Map<GuideStepId, GuideOutcome> outcomes;

  /// Past the last step with at least one step done: the guide's reward is
  /// due. Transient - the controller claims it and ends the guide at once
  /// (there is no closing card any more, Dec 2026).
  final bool finishing;

  final bool sheetOpen;
  final bool editorOpen;

  /// The sheets of the Studie tab that are open: [GuideSurface.book],
  /// [GuideSurface.chapters] or [GuideSurface.chapterCard]. A set, because one
  /// makes way for the next and the first closes after the second opened.
  final Set<GuideSurface> learnSheets;

  /// The verse last long-pressed, so the assistant step can offer a question
  /// about that verse.
  final int? verse;

  GuideStep? get step =>
      active && !finishing && index >= 0 && index < kGuideSteps.length ? kGuideSteps[index] : null;

  GuideSurface get surface {
    if (editorOpen) return GuideSurface.noteEditor;
    if (sheetOpen) return GuideSurface.sheet;
    for (final sheet in const [
      GuideSurface.chapterCard,
      GuideSurface.chapters,
      GuideSurface.book,
    ]) {
      if (learnSheets.contains(sheet)) return sheet;
    }
    return GuideSurface.none;
  }

  int get completedCount =>
      outcomes.values.where((outcome) => outcome != GuideOutcome.skipped).length;

  int get skippedCount =>
      outcomes.values.where((outcome) => outcome == GuideOutcome.skipped).length;

  /// Steps that were skipped or never reached. These come back once each, as
  /// a tip, the first time the reader is on their screen again.
  List<GuideStepId> get unfinished => [
    for (final step in kGuideSteps)
      if (step.tip &&
          (outcomes[step.id] == null || outcomes[step.id] == GuideOutcome.skipped))
        step.id,
  ];

  GuideState copyWith({
    bool? active,
    int? index,
    Set<GuideTask>? done,
    bool? stepDone,
    bool? fallback,
    bool? asking,
    Map<GuideStepId, GuideOutcome>? outcomes,
    bool? finishing,
    bool? sheetOpen,
    bool? editorOpen,
    Set<GuideSurface>? learnSheets,
    int? verse,
  }) {
    return GuideState(
      active: active ?? this.active,
      replay: replay,
      index: index ?? this.index,
      done: done ?? this.done,
      stepDone: stepDone ?? this.stepDone,
      fallback: fallback ?? this.fallback,
      asking: asking ?? this.asking,
      outcomes: outcomes ?? this.outcomes,
      finishing: finishing ?? this.finishing,
      sheetOpen: sheetOpen ?? this.sheetOpen,
      editorOpen: editorOpen ?? this.editorOpen,
      learnSheets: learnSheets ?? this.learnSheets,
      verse: verse ?? this.verse,
    );
  }
}

class GuideMachine {
  const GuideMachine._();

  static GuideState start({bool replay = false}) =>
      GuideState(active: true, replay: replay);

  /// Applies one signal. Only tasks of the current step can be completed, and
  /// a step that is already done stays done until Volgende.
  static GuideState signal(GuideState state, GuideSignal signal, {int? verse}) {
    var next = _surface(state, signal, verse: verse);
    final step = next.step;
    if (step == null) return next;
    if (step.onLearn) return _walk(next, _reachedBy(signal));
    if (next.stepDone) return next;

    final tasks = _tasksFor(signal);
    if (signal == GuideSignal.aiAsked) next = next.copyWith(asking: true);
    if (signal == GuideSignal.aiAnswered || signal == GuideSignal.aiFailed) {
      next = next.copyWith(asking: false);
    }
    if (tasks.isEmpty) return next;

    final done = {...next.done, ...tasks.where(step.tasks.contains)};
    if (done.length == next.done.length) return next;

    final failed = signal == GuideSignal.highlightFailed ||
        signal == GuideSignal.noteFailed ||
        signal == GuideSignal.aiFailed;
    final fallback = next.fallback || failed;
    final complete = step.tasks.every(done.contains);
    return next.copyWith(done: done, fallback: fallback, stepDone: complete);
  }

  /// Volgende on a finished step.
  static GuideState next(GuideState state) {
    final step = state.step;
    if (step == null || !state.stepDone) return state;
    return _advance(
      state,
      step.id,
      state.fallback ? GuideOutcome.fallback : GuideOutcome.done,
    );
  }

  /// Overslaan: the current step is left for a tip and the guide goes on.
  static GuideState skip(GuideState state) {
    final step = state.step;
    if (step == null) return state;
    return _advance(state, step.id, GuideOutcome.skipped);
  }

  /// Stopped outright, or past the last step.
  static GuideState end(GuideState state) => GuideState(
    sheetOpen: state.sheetOpen,
    editorOpen: state.editorOpen,
    learnSheets: state.learnSheets,
  );

  /// The step on the Studie tab that [signal] completes.
  static GuideStepId? _reachedBy(GuideSignal signal) => switch (signal) {
    GuideSignal.choiceOpened => GuideStepId.choose,
    GuideSignal.singleChosen => GuideStepId.single,
    GuideSignal.chapterCardOpened => GuideStepId.chapter,
    GuideSignal.chapterLessonOpened => GuideStepId.lesson,
    _ => null,
  };

  /// Completes the steps up to and including [reached]. A chapter found
  /// without the switch, or a lesson started before Volgende, is the same
  /// thing learnt.
  static GuideState _walk(GuideState state, GuideStepId? reached) {
    if (reached == null) return state;
    final target = kGuideSteps.indexWhere((step) => step.id == reached);
    var next = state;
    while (next.step != null && next.index <= target) {
      final step = next.step!;
      if (next.index == target && !step.auto) {
        return next.stepDone ? next : next.copyWith(stepDone: true);
      }
      next = _advance(next, step.id, GuideOutcome.done);
    }
    return next;
  }

  static GuideState _advance(GuideState state, GuideStepId id, GuideOutcome outcome) {
    final outcomes = {...state.outcomes, id: outcome};
    final index = state.index + 1;
    final reset = GuideState(
      active: true,
      replay: state.replay,
      index: index,
      outcomes: outcomes,
      sheetOpen: state.sheetOpen,
      editorOpen: state.editorOpen,
      learnSheets: state.learnSheets,
      verse: state.verse,
    );
    if (index < kGuideSteps.length) return reset;
    // Past the last step. A reward is for doing something: a guide that was
    // skipped from start to end simply closes.
    final didSomething = outcomes.values.any((o) => o != GuideOutcome.skipped);
    if (!didSomething) return end(reset).copyWith(outcomes: outcomes);
    return reset.copyWith(finishing: true);
  }

  static GuideState _surface(GuideState state, GuideSignal signal, {int? verse}) {
    switch (signal) {
      case GuideSignal.verseSheetOpened:
        return state.copyWith(sheetOpen: true, verse: verse);
      case GuideSignal.verseSheetClosed:
        return state.copyWith(sheetOpen: false, editorOpen: false);
      case GuideSignal.noteEditorOpened:
        return state.copyWith(editorOpen: true);
      case GuideSignal.noteEditorClosed:
        return state.copyWith(editorOpen: false);
      case GuideSignal.bookSheetOpened:
        return _learnSheet(state, GuideSurface.book, open: true);
      case GuideSignal.bookSheetClosed:
        return _learnSheet(state, GuideSurface.book, open: false);
      case GuideSignal.chapterSheetOpened:
        return _learnSheet(state, GuideSurface.chapters, open: true);
      case GuideSignal.chapterSheetClosed:
        return _learnSheet(state, GuideSurface.chapters, open: false);
      case GuideSignal.chapterCardOpened:
        return _learnSheet(state, GuideSurface.chapterCard, open: true);
      case GuideSignal.chapterCardClosed:
        return _learnSheet(state, GuideSurface.chapterCard, open: false);
      default:
        return state;
    }
  }

  static GuideState _learnSheet(GuideState state, GuideSurface sheet, {required bool open}) =>
      state.copyWith(
        learnSheets: open
            ? {...state.learnSheets, sheet}
            : state.learnSheets.difference({sheet}),
      );

  static List<GuideTask> _tasksFor(GuideSignal signal) {
    switch (signal) {
      case GuideSignal.verseSheetOpened:
        return const [GuideTask.longPress];
      case GuideSignal.highlightSaved:
      case GuideSignal.highlightFailed:
        return const [GuideTask.longPress, GuideTask.pickColour];
      case GuideSignal.noteSaved:
      case GuideSignal.noteFailed:
        return const [GuideTask.writeNote];
      case GuideSignal.studyPaneShown:
        return const [GuideTask.swipeToStudy];
      case GuideSignal.assistantShown:
        return const [GuideTask.openAssistant];
      case GuideSignal.aiAnswered:
      case GuideSignal.aiFailed:
        return const [GuideTask.openAssistant, GuideTask.askQuestion];
      case GuideSignal.commentaryOpened:
      case GuideSignal.originalOpened:
      case GuideSignal.crossRefsOpened:
        return const [GuideTask.longPress, GuideTask.openStudy];
      case GuideSignal.verseSheetClosed:
      case GuideSignal.noteEditorOpened:
      case GuideSignal.noteEditorClosed:
      case GuideSignal.aiAsked:
      // The Studie tab's steps have no tasks: see [_walk].
      case GuideSignal.choiceOpened:
      case GuideSignal.singleChosen:
      case GuideSignal.bookSheetOpened:
      case GuideSignal.bookSheetClosed:
      case GuideSignal.chapterSheetOpened:
      case GuideSignal.chapterSheetClosed:
      case GuideSignal.chapterCardOpened:
      case GuideSignal.chapterCardClosed:
      case GuideSignal.chapterLessonOpened:
        return const [];
    }
  }
}
