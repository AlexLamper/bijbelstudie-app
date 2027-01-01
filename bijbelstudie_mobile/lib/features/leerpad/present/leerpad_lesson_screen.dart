import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/sound/app_sound.dart';
import '../../../core/notifications/notification_scheduler.dart';
import '../../../core/notifications/retention_store.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_widgets.dart';
import '../../../core/ui/lucide_icon.dart';
import '../../learn/data/learn_repository.dart';
import '../../feedback/present/question_report.dart';
import '../../learn/present/answer_feedback.dart';
import '../../learn/present/learn_ui.dart';
import '../../learn/present/path_art/art_for.dart';
import '../../learn/present/path_art/path_art_view.dart';
import '../../progress_tree/present/progress_tree_providers.dart';
import '../../studies/data/enrollment_models.dart';
import '../../studies/present/studies_providers.dart';
import '../../study/data/chapter_study_repository.dart';
import '../../study/data/lesson_repository.dart';
import '../../study/domain/chapter_study_models.dart';
import '../../study/domain/lesson_models.dart';
import '../../study/present/lesson/lesson_providers.dart';
import '../../study/present/lesson/lesson_screen.dart';
import '../data/insights.dart';
import '../data/leerpad_data.dart';
import '../data/lesson_place_store.dart';
import '../domain/leerpad_models.dart';
import 'leerpad_finish.dart';
import 'leerpad_journey.dart';
import 'leerpad_map.dart';
import 'leerpad_questions.dart';
import 'leerpad_reader_panel.dart';
import 'leerpad_widgets.dart';
import 'lesson_insights.dart';
import 'lesson_notes.dart';
import 'stop_lesson_sheet.dart';
import '../../../i18n/i18n.dart';

/// One interactive lesson of "Mijn pad".
///
/// The content is bundled; opening and finishing go through the same server
/// calls as the classic lesson, so energy, XP, the streak and the next step on
/// the path are the ones the reader already has.
class LeerpadLessonScreen extends ConsumerWidget {
  const LeerpadLessonScreen({
    super.key,
    required this.studyId,
    required this.day,
  });

  final String studyId;
  final int day;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    AppTheme.dependOn(context);
    // Asks the server to open the lesson; this is where the energy rule lives.
    final opened = ref.watch(lessonProvider(LessonRef(studyId, day)));
    // The classic screen already has the right answer for every refusal (no
    // energy, not started, offline), and for content that will not parse.
    LessonScreen classic() => LessonScreen(studyId: studyId, day: day);
    if (opened.hasError && !opened.hasValue) return classic();
    if (!opened.hasValue) return const _Opening();
    return _Lesson(
      studyId: studyId,
      day: day,
      lastStep: opened.requireValue.steps.lastOrNull ?? StudyStep.reflection,
      classic: classic,
    );
  }
}

/// One chapter studied on its own, beside the path: the same lesson, opened
/// without following the book. The path stays where it is; the chapter counts
/// for the book and never pays XP twice.
class LeerpadChapterScreen extends ConsumerWidget {
  const LeerpadChapterScreen({
    super.key,
    required this.chapterKey,
    this.initialStep,
  });

  /// Null when the route's parameters did not parse.
  final ChapterStudyKey? chapterKey;

  /// Only for the classic lesson, when this chapter has no other.
  final String? initialStep;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    AppTheme.dependOn(context);
    ChapterLessonScreen classic() =>
        ChapterLessonScreen(chapterKey: chapterKey, initialStep: initialStep);
    final key = chapterKey;
    if (key == null) return classic();
    final opened = ref.watch(chapterStudyProvider(key));
    if (opened.hasError && !opened.hasValue) return classic();
    if (!opened.hasValue) return const _Opening();
    final chapter = opened.requireValue;
    if (!hasLeerpadLesson(chapter.studyId, chapter.lessonDay)) return classic();
    return _Lesson(
      studyId: chapter.studyId,
      day: chapter.lessonDay,
      lastStep: chapter.lesson.steps.lastOrNull ?? StudyStep.reflection,
      single: true,
      classic: classic,
    );
  }
}

class _Opening extends StatelessWidget {
  const _Opening();

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppTheme.paper,
    body: const Center(child: AppLoader()),
  );
}

/// The lesson the server opened, once its content and the place the reader
/// left it at are there.
class _Lesson extends ConsumerWidget {
  const _Lesson({
    required this.studyId,
    required this.day,
    required this.lastStep,
    required this.classic,
    this.single = false,
  });

  final String studyId;
  final int day;
  final StudyStep lastStep;
  final bool single;
  final Widget Function() classic;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final course = ref.watch(leerpadCourseProvider(studyId));
    final lesson = course.value?.lessons[day];
    if (course.hasError || (course.hasValue && lesson == null)) {
      return classic();
    }
    final place = ref.watch(_placeProvider((studyId, day)));
    if (lesson == null || !place.hasValue) return const _Opening();
    final left = place.requireValue;
    return LeerpadRunner(
      studyId: studyId,
      day: day,
      book: lesson.book,
      lesson: lesson,
      lastStep: lastStep,
      single: single,
      place: left != null && left.fits(lesson) ? left : null,
    );
  }
}

/// Read once per visit: the runner keeps the place from there.
final _placeProvider = FutureProvider.autoDispose
    .family<LessonPlace?, (String, int)>(
      (ref, lesson) =>
          ref.read(lessonPlaceStoreProvider).read(lesson.$1, lesson.$2),
    );

/// Plays the steps of a lesson. A question that was missed comes back once at
/// the end of its run of questions.
class LeerpadRunner extends ConsumerStatefulWidget {
  const LeerpadRunner({
    super.key,
    required this.studyId,
    required this.day,
    required this.book,
    required this.lesson,
    required this.lastStep,
    this.single = false,
    this.place,
    this.initialIndex = 0,
  });

  final String studyId;
  final int day;
  final String book;
  final LeerpadLesson lesson;

  /// The server's last step of this lesson, sent with the completing write.
  final StudyStep lastStep;

  /// One chapter on its own, not a step on the path.
  final bool single;

  /// Where the reader left this lesson; it has been checked to fit.
  final LessonPlace? place;

  @visibleForTesting
  final int initialIndex;

  @override
  ConsumerState<LeerpadRunner> createState() => _LeerpadRunnerState();
}

class _LeerpadRunnerState extends ConsumerState<LeerpadRunner> {
  late final List<LeerpadStep> _queue = [
    if (widget.place case final place?)
      for (final i in place.queue) widget.lesson.steps[i]
    else
      ...widget.lesson.steps,
  ];
  late final int _questions = widget.lesson.steps
      .where((s) => s.questionId != null)
      .length;
  late int _index = widget.place?.index ?? widget.initialIndex;
  late final _missed = {...?widget.place?.missed};
  final _scroll = ScrollController();
  late final _reflection = TextEditingController(
    text: widget.place?.reflection,
  );
  late final _notes = LessonNotes(widget.place?.notes ?? const []);

  /// How far the storyline is, while that is the step.
  late int _scene = widget.place?.scene ?? 0;
  late int _beats = widget.place?.beats ?? 1;
  late Map<String, int> _answers = widget.place?.picked ?? const {};
  Timer? _typing;

  bool? _result;
  String? _picked;
  bool _stepDone = false;

  /// Right answers in a row.
  int _combo = 0;
  final _check = ValueNotifier<VoidCallback?>(null);

  /// "Volgende plaats" of the map step, while there is one to go to.
  final _nextPlace = ValueNotifier<VoidCallback?>(null);
  bool _saving = false;
  CompletionSummary? _summary;
  int? _streak;

  LeerpadStep get _step => _queue[_index];

  @override
  void initState() {
    super.initState();
    _notes.addListener(_keepPlace);
    _reflection.addListener(() {
      _typing?.cancel();
      _typing = Timer(const Duration(milliseconds: 600), _keepPlace);
    });
  }

  /// Written after every step, so nothing is lost when the app is closed.
  void _keepPlace() {
    if (!mounted || _summary != null) return;
    final places = ref.read(lessonPlacesProvider.notifier);
    final begun =
        _index > 0 ||
        _result != null ||
        _scene > 0 ||
        _beats > 1 ||
        _notes.value.isNotEmpty ||
        _reflection.text.trim().isNotEmpty;
    if (!begun) return;
    final steps = widget.lesson.steps;
    // An answered question is behind the reader.
    final next = _result != null && _index + 1 < _queue.length;
    unawaited(
      places.save(
        widget.studyId,
        widget.day,
        LessonPlace(
          lesson: LessonPlace.fingerprint(widget.lesson),
          queue: [for (final step in _queue) steps.indexOf(step)],
          index: next ? _index + 1 : _index,
          missed: {..._missed},
          scene: _scene,
          beats: _beats,
          picked: _answers,
          reflection: _reflection.text,
          notes: _notes.value,
        ),
      ),
    );
  }

  /// The verses on screen now, for a note.
  String get _reference => switch (_step) {
    JourneyStep s => s.scenes[_scene.clamp(0, s.scenes.length - 1)].ref,
    ReadStep s when s.passages.isNotEmpty => s.passages.first.label,
    InfoStep s when s.passages.isNotEmpty => s.passages.first.label,
    final s =>
      s.answerPassage?.label ?? '${widget.book} ${widget.lesson.chapter}',
  };

  @override
  void dispose() {
    _typing?.cancel();
    _notes.dispose();
    _scroll.dispose();
    _reflection.dispose();
    _check.dispose();
    _nextPlace.dispose();
    super.dispose();
  }

  void _checked(bool correct) {
    final id = _step.questionId!;
    _combo = correct ? _combo + 1 : 0;
    answerFeel(correct, combo: _combo);
    setState(() {
      _result = correct;
      if (!correct && _missed.add(id)) _queue.insert(_returnIndex(), _step);
    });
    _keepPlace();
  }

  /// After the last question of the lesson, so the reader sees the others in
  /// between and Verdieping still closes the lesson.
  int _returnIndex() {
    final last = _queue.lastIndexWhere((s) => s.questionId != null);
    return (last < _index ? _index : last) + 1;
  }

  void _next() {
    if (_index + 1 >= _queue.length) {
      _finish();
      return;
    }
    AppSound.play(AppSfx.next);
    _check.value = null;
    _nextPlace.value = null;
    setState(() {
      _index++;
      _result = null;
      _picked = null;
      _stepDone = false;
      _scene = 0;
      _beats = 1;
      _answers = const {};
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
    _keepPlace();
  }

  Future<void> _finish() async {
    if (_saving) return;
    setState(() => _saving = true);
    final lessons = ref.read(lessonRepositoryProvider);
    try {
      final text = await _noteText(lessons);
      final result = await lessons.complete(
        widget.studyId,
        widget.day,
        completeStep: widget.lastStep,
        reflectionText: text.isEmpty ? null : text,
        // The server then leaves the path of a followed book alone.
        entry: widget.single ? 'chapter' : null,
      );
      _typing?.cancel();
      unawaited(
        ref
            .read(lessonPlacesProvider.notifier)
            .forget(widget.studyId, widget.day),
      );
      ref.invalidate(serverStudyLessonsProvider);
      // The first lesson of the day also pays the reeks, which this answer does
      // not carry; so the total is read from the server.
      unawaited(ref.read(treeStateProvider.notifier).refresh());
      // The path behind this screen: re-read now, so the next lesson is open
      // the moment the reader is back.
      int? streak;
      try {
        ref.invalidate(learnStateProvider);
        streak =
            (await ref
                    .read(learnStateProvider.future)
                    .timeout(const Duration(seconds: 6)))
                .streak;
      } catch (_) {
        // Only the flame on the closing screen depends on it.
      }
      // Tonight's reminder knows that today is done.
      final retention = ref.read(retentionStoreProvider.notifier);
      await retention.markCompleted();
      if (streak != null) await retention.reconcileServerStreak(streak);
      ref.read(notificationReschedulerProvider).requestReschedule();
      if (!mounted) return;
      setState(() {
        _saving = false;
        _streak = streak;
        _summary =
            result.completion ??
            const CompletionSummary(recorded: false, studyCompleted: false);
      });
    } on LessonException catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message),
          action: SnackBarAction(label: tr('leerpad.leerpad_lesson_screen.opnieuw'), onPressed: _finish),
        ),
      );
    }
  }

  /// What goes into the note of this lesson. The server keeps one per lesson
  /// and overwrites it, so what an earlier time left there goes along.
  Future<String> _noteText(LessonRepository lessons) async {
    final own = lessonNoteText(
      reflection: _reflection.text,
      notes: _notes.value,
    );
    if (own.isEmpty) return own;
    var before = '';
    try {
      final state = await lessons
          .getState(widget.studyId, widget.day)
          .timeout(const Duration(seconds: 6));
      if (state.isCompleted) before = state.reflectionText;
    } catch (_) {
      // Finishing matters more than an older note.
    }
    return lessonNoteText(
      reflection: _reflection.text,
      notes: _notes.value,
      before: before,
    );
  }

  /// Back to where the lesson was opened. A tapped notification or a link
  /// opens it as the only page: popping that one leaves a black screen, so
  /// then it is the path.
  void _leave() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/studies');
    }
  }

  Future<void> _close() async {
    if (_index == 0 && _scene == 0 && _beats == 1 && _notes.value.isEmpty) {
      _leave();
      return;
    }
    _keepPlace();
    final leave = await showStopLessonSheet(
      context,
      title: tr('leerpad.leerpad_lesson_screen.les-stoppen'),
      body: tr('leerpad.leerpad_lesson_screen.we-bewaren-je-plek-de-volgende'),
    );
    if (leave && mounted) _leave();
  }

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final summary = _summary;
    if (summary != null) {
      return LessonFinishView(
        title: widget.lesson.title,
        xp: summary.xpAwarded,
        correct: _questions - _missed.length,
        total: _questions,
        streak: _streak,
        nextLabel: widget.single ? tr('leerpad.leerpad_lesson_screen.klaar') : tr('leerpad.leerpad_lesson_screen.verder-op-je-pad'),
        notes: _notes.value.length,
        onDone: _leave,
      );
    }

    final step = _step;
    return PopScope(
      canPop: _index == 0 && _notes.value.isEmpty && context.canPop(),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: Scaffold(
        backgroundColor: AppTheme.paper,
        body: LessonNotesScope(
          notes: _notes,
          child: LessonInsightsScope(
            book: widget.book,
            insights:
                ref
                    .watch(studyInsightsProvider(widget.studyId))
                    .value?[widget.day] ??
                const [],
            child: SafeArea(
              bottom: _result == null,
              child: Column(
                children: [
                  _header(step),
                  Expanded(
                    child: step is JourneyStep
                        ? JourneyView(
                            key: ValueKey(_index),
                            step: step,
                            book: widget.book,
                            chapter: widget.lesson.chapter,
                            studyId: widget.studyId,
                            day: widget.day,
                            initialScene: _scene,
                            initialBeats: _beats,
                            initialPicked: _answers,
                            onPlace: (scene, beats, picked) {
                              _scene = scene;
                              _beats = beats;
                              _answers = picked;
                              _keepPlace();
                            },
                            onDone: _next,
                          )
                        : _page(step),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _header(LeerpadStep step) {
    final done = (_index + (_result == null ? 0.4 : 1)) / _queue.length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 14, 10, 4),
      child: Row(
        children: [
          LesIconButton(
            icon: LucideIcons.x,
            size: 24,
            tooltip: tr('leerpad.leerpad_lesson_screen.les-stoppen-2'),
            onPressed: _close,
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Semantics(
              label: tr('leerpad.leerpad_lesson_screen.voortgang-van-de-les'),
              value: '${(done * 100).round()}%',
              child: _LessonBar(value: done),
            ),
          ),
          const SizedBox(width: 4),
          LessonNotesButton(
            notes: _notes,
            onPressed: () => showLessonNoteSheet(
              context,
              notes: _notes,
              reference: _reference,
            ),
          ),
          LesIconButton(
            icon: LucideIcons.aLargeSmall,
            size: 23,
            tooltip: tr('leerpad.leerpad_lesson_screen.leesinstellingen'),
            onPressed: () => showLessonReaderPanel(context),
          ),
        ],
      ),
    );
  }

  /// The drawing beside a text: the chapter's own, or for verses from another
  /// book that book's - a letter gets its writer.
  String _artFor(InfoStep step) {
    final own =
        artForChapter(widget.book, widget.lesson.chapter)?.names.firstOrNull ??
        'lamp';
    final other = step.passages.where((p) => p.book != widget.book).firstOrNull;
    if (other == null) return own;
    final names =
        artForChapter(other.book, other.chapter)?.names ?? const <String>[];
    if (names.contains('letter')) return 'letter';
    return names.where((n) => n != own).firstOrNull ?? own;
  }

  QuestionReport _report(LeerpadStep step) {
    final ids = [
      for (final s in widget.lesson.steps)
        if (s.questionId != null) s.questionId!,
    ];
    final number = ids.indexOf(step.questionId!) + 1;
    final retry = _queue.indexOf(step) < _index;
    // i18n-off: this goes to the team, not to the reader.
    final (question, options, correct) = switch (step) {
      ChoiceStep s => (s.q, s.options, s.options[s.answer]),
      OrderStep s => (s.q, s.items, s.items.join(' > ')),
      MatchStep s => (
        'Wat hoort bij elkaar?',
        [for (final p in s.pairs) '${p.$1} = ${p.$2}'],
        s.pairs.map((p) => '${p.$1} = ${p.$2}').join('; '),
      ),
      _ => (step.stage, const <String>[], null),
    };
    return QuestionReport(
      page:
          'app - les - ${widget.studyId} - dag ${widget.day} - '
          'vraag $number/$_questions',
      location: [
        'Studie: ${widget.studyId} (${widget.book})',
        'Les: dag ${widget.day}, hoofdstuk ${widget.lesson.chapter} - '
            '${widget.lesson.title}',
        'Vraag: $number van $_questions${retry ? ' (tweede poging)' : ''}',
        'Vraag-id: ${step.questionId}',
    // i18n-on
      ],
      question: question,
      options: options,
      correct: correct,
      picked: _picked,
      explanation: step.explanation,
    );
  }

  Widget _page(LeerpadStep step) {
    final isQuestion = step.questionId != null;
    final ready = switch (step) {
      MapStep s => _stepDone || s.tasks.isEmpty,
      _ => true,
    };
    final label = _saving
        ? tr('leerpad.leerpad_lesson_screen.opslaan')
        : (_index + 1 >= _queue.length ? tr('leerpad.leerpad_lesson_screen.les-afronden') : tr('leerpad.leerpad_lesson_screen.doorgaan'));
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            controller: _scroll,
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 16),
            child: Column(
              key: ValueKey(_index),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // An info step carries it beside its drawing, the map counts
                // its places there.
                if (step is! MapStep && step is! InfoStep)
                  LesEyebrow(
                    step.stage,
                    kind: switch (step) {
                      ChoiceStep s => s.kind,
                      OrderStep _ => tr('leerpad.leerpad_lesson_screen.volgorde'),
                      MatchStep _ => tr('leerpad.leerpad_lesson_screen.koppelen'),
                      _ => null,
                    },
                  ),
                WrongShake(
                  wrong: _result == false,
                  child: CheckSlot(action: _check, child: _body(step)),
                ),
                const LessonPanelRoom(),
              ],
            ),
          ),
        ),
        if (_result != null)
          AnswerPanel(
            key: ValueKey('panel$_index'),
            correct: _result!,
            seed: _index,
            combo: _combo,
            rightAnswer: step is ChoiceStep ? step.options[step.answer] : null,
            explanation: step.explanation,
            link: step.answerPassage == null
                ? null
                : PassageChip(passage: step.answerPassage!),
            report: isQuestion ? _report(step) : null,
            buttonLabel: label,
            onNext: _saving ? null : _next,
          )
        else if (isQuestion)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            child: ValueListenableBuilder<VoidCallback?>(
              valueListenable: _check,
              builder: (_, check, _) => LearnButton(
                label: tr('leerpad.leerpad_lesson_screen.controleer'),
                kind: check == null ? LearnBtnKind.off : LearnBtnKind.primary,
                onPressed: check,
              ),
            ),
          )
        else if (ready)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            child: LearnButton(
              label: label,
              trailing: Icons.arrow_forward_rounded,
              onPressed: _saving ? null : _next,
            ),
          )
        else
          ValueListenableBuilder<VoidCallback?>(
            valueListenable: _nextPlace,
            builder: (_, next, _) => next == null
                ? const SizedBox.shrink()
                : Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                    child: LearnButton(
                      label: tr('leerpad.leerpad_lesson_screen.volgende-plaats'),
                      kind: LearnBtnKind.secondary,
                      onPressed: next,
                    ),
                  ),
          ),
      ],
    );
  }

  Widget _body(LeerpadStep step) => switch (step) {
    InfoStep s => _Info(step: s, art: _artFor(s)),
    OutlineStep s => _Outline(step: s, chapter: widget.lesson.chapter),
    ReadStep s => _Read(step: s),
    ReflectStep s => _Reflect(step: s, controller: _reflection),
    MapStep s => MapStepView(
      step: s,
      book: widget.book,
      chapter: widget.lesson.chapter,
      nextPlace: _nextPlace,
      onDone: () {
        if (mounted) setState(() => _stepDone = true);
      },
    ),
    OrderStep s => OrderView(
      step: s,
      locked: _result != null,
      onChecked: _checked,
      onPicked: (value) => _picked = value,
    ),
    ChoiceStep s => ChoiceView(
      step: s,
      locked: _result != null,
      onChecked: _checked,
      onPicked: (value) => _picked = value,
    ),
    MatchStep s => MatchView(
      step: s,
      locked: _result != null,
      onChecked: _checked,
      onPicked: (value) => _picked = value,
    ),
    // Has its own page, see [build].
    JourneyStep _ => const SizedBox.shrink(),
  };
}

/// How far the lesson is: `.bar`, 10 high.
class _LessonBar extends StatelessWidget {
  const _LessonBar({required this.value});

  final double value;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(99),
      child: Container(
        height: 10,
        color: AppTheme.rule,
        alignment: Alignment.centerLeft,
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: value.clamp(0.0, 1.0)),
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 450),
          curve: Curves.easeOutCubic,
          builder: (_, t, _) => FractionallySizedBox(
            widthFactor: t,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: AppTheme.teal,
                borderRadius: BorderRadius.circular(99),
              ),
              child: const SizedBox.expand(),
            ),
          ),
        ),
      ),
    );
  }
}

class _Info extends StatelessWidget {
  const _Info({required this.step, required this.art});

  final InfoStep step;

  /// A key of `artPainters`.
  final String art;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    LesEyebrow(step.stage),
                    const SizedBox(height: 3),
                    Text(step.title, style: LesText.title),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            // The drawing hangs 4 above and 8 below its row.
            SizedBox(
              width: 92,
              height: 80,
              child: OverflowBox(
                alignment: const Alignment(0, -1 / 3),
                minHeight: 92,
                maxHeight: 92,
                child: ArtPicture(art, size: 92),
              ),
            ),
          ],
        ),
        if (step.body.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(step.body, style: LesText.p),
        ],
        if (step.facts.isNotEmpty) ...[
          const SizedBox(height: 14),
          LearnCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
            child: Column(
              children: [
                for (final (i, fact) in step.facts.indexed) ...[
                  if (i > 0) Divider(height: 1, color: AppTheme.rule),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: AppTheme.paperSunken,
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: LucideIcon(
                            leerpadIcon(fact.icon),
                            size: 19,
                            color: AppTheme.inkMuted,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(fact.label, style: LesText.strong),
                              Text(fact.value, style: LesText.meta),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
        for (final p in step.passages) ...[
          const SizedBox(height: 14),
          PassageCard(passage: p),
        ],
        if (step.source != null) ...[
          const SizedBox(height: 14),
          Text(step.source!, style: LesText.small),
        ],
      ],
    );
  }
}

/// The book as a road of parts. One bar shows how long each part is; tapping a
/// part opens it.
class _Outline extends StatefulWidget {
  const _Outline({required this.step, required this.chapter});

  final OutlineStep step;
  final int chapter;

  @override
  State<_Outline> createState() => _OutlineState();
}

class _OutlineState extends State<_Outline> {
  late int _open = widget.step.current;

  static int _length(String range) {
    final n = RegExp(
      r'\d+',
    ).allMatches(range).map((m) => int.parse(m.group(0)!)).toList();
    return n.length < 2 ? 1 : (n[1] - n[0] + 1).clamp(1, 200);
  }

  void _tap(int i) {
    AppHaptics.selection();
    setState(() => _open = i);
  }

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final parts = widget.step.parts;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 3),
        Text(widget.step.title, style: LesText.title),
        if (widget.step.body.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(widget.step.body, style: LesText.p),
        ],
        const SizedBox(height: 14),
        Row(
          children: [
            for (final (i, part) in parts.indexed) ...[
              if (i > 0) const SizedBox(width: 4),
              Expanded(
                flex: _length(part.range) + 1,
                child: Semantics(
                  button: true,
                  selected: i == _open,
                  label: _chapters(part),
                  excludeSemantics: true,
                  child: GestureDetector(
                    onTap: () => _tap(i),
                    child: AnimatedContainer(
                      duration: _fade(context),
                      height: 38,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: i == _open ? AppTheme.teal : AppTheme.rule,
                        borderRadius: BorderRadius.horizontal(
                          left: Radius.circular(i == 0 ? 12 : 5),
                          right: Radius.circular(
                            i == parts.length - 1 ? 12 : 5,
                          ),
                        ),
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          part.range,
                          maxLines: 1,
                          style: LesText.strong.copyWith(
                            fontSize: 13.5,
                            color: _on(i),
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 4),
        Text(tr('leerpad.leerpad_lesson_screen.hoofdstukken'), style: LesText.small),
        const SizedBox(height: 12),
        for (final (i, part) in parts.indexed) _part(i, part, parts.length),
      ],
    );
  }

  static String _chapters(LeerpadPart part) =>
      tr('leerpad.leerpad_lesson_screen.hoofdstuk', {'replaceAll': part.range.replaceAll('-', ' t/m ')});

  Color _on(int i) => i == _open ? Colors.white : AppTheme.inkMuted;

  static Duration _fade(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context)
      ? Duration.zero
      : const Duration(milliseconds: 220);

  Widget _part(int i, LeerpadPart part, int count) {
    final open = i == _open;
    final here = i == widget.step.current;
    return Semantics(
      button: true,
      expanded: open,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _tap(i),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Column(
                children: [
                  AnimatedContainer(
                    duration: _fade(context),
                    width: 38,
                    height: 38,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: open ? AppTheme.teal : AppTheme.rule,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      '${i + 1}',
                      textScaler: TextScaler.noScaling,
                      style: LesText.strong.copyWith(height: 1, color: _on(i)),
                    ),
                  ),
                  Expanded(
                    child: Container(
                      width: 3,
                      margin: const EdgeInsets.symmetric(vertical: 3),
                      decoration: BoxDecoration(
                        color: i == count - 1
                            ? Colors.transparent
                            : AppTheme.rule,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(part.title, style: LesText.strong),
                          ),
                          // Quiet grey text without a shape of its own: it
                          // tells where you are, it is nothing to tap.
                          if (here) ...[
                            const SizedBox(width: 8),
                            Text(
                              tr('leerpad.leerpad_lesson_screen.je-bent-hier-hoofdstuk', {'chapter': widget.chapter}),
                              style: LesText.small.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ],
                      ),
                      Text(_chapters(part), style: LesText.meta),
                      AnimatedSize(
                        duration: _fade(context),
                        curve: Curves.ease,
                        alignment: Alignment.topCenter,
                        child: open && part.desc.isNotEmpty
                            ? Padding(
                                padding: const EdgeInsets.only(top: 3),
                                child: Text(
                                  part.desc,
                                  style: LesText.p.copyWith(fontSize: 14.5),
                                ),
                              )
                            : const SizedBox(width: double.infinity),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Read extends StatelessWidget {
  const _Read({required this.step});

  final ReadStep step;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 3),
        Text(tr('leerpad.leerpad_lesson_screen.lees-zelf'), style: LesText.title),
        const SizedBox(height: 6),
        Text(step.wise, style: LesText.p),
        for (final (i, p) in step.passages.indexed) ...[
          SizedBox(height: i == 0 ? 12 : 14),
          PassageCard(passage: p),
        ],
      ],
    );
  }
}

class _Reflect extends StatelessWidget {
  const _Reflect({required this.step, required this.controller});

  final ReflectStep step;
  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 4),
        Text(step.q, style: LesText.question),
        const SizedBox(height: 14),
        TextField(
          controller: controller,
          minLines: 5,
          maxLines: 8,
          maxLength: 2000,
          textCapitalization: TextCapitalization.sentences,
          style: LesText.p.copyWith(color: AppTheme.ink),
          decoration: InputDecoration(
            hintText: tr('leerpad.leerpad_lesson_screen.schrijf-op-wat-je-bijblijft-mag'),
            hintStyle: LesText.p.copyWith(color: AppTheme.inkFaint),
            hintMaxLines: 2,
            counterText: '',
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 12,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          tr('leerpad.leerpad_lesson_screen.wat-je-opschrijft-vind-je-terug'),
          style: LesText.small,
        ),
      ],
    );
  }
}
