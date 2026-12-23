import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/sound/app_sound.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_widgets.dart';
import '../../bible/present/reader_settings_sheet.dart';
import '../../learn/data/learn_repository.dart';
import '../../feedback/present/question_report.dart';
import '../../learn/present/answer_feedback.dart';
import '../../learn/present/learn_ui.dart';
import '../../studies/data/enrollment_models.dart';
import '../../study/data/lesson_repository.dart';
import '../../study/domain/lesson_models.dart';
import '../../study/present/lesson/lesson_providers.dart';
import '../../study/present/lesson/lesson_screen.dart';
import '../data/leerpad_data.dart';
import '../domain/leerpad_models.dart';
import 'leerpad_finish.dart';
import 'leerpad_journey.dart';
import 'leerpad_map.dart';
import 'leerpad_questions.dart';
import 'leerpad_widgets.dart';
import 'stop_lesson_sheet.dart';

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
    final course = ref.watch(leerpadCourseProvider(studyId));
    final lesson = course.value?.lessons[day];

    // The classic screen already has the right answer for every refusal (no
    // energy, not started, offline), and for content that will not parse.
    if (opened.hasError && !opened.hasValue ||
        course.hasError ||
        (course.hasValue && lesson == null)) {
      return LessonScreen(studyId: studyId, day: day);
    }
    if (!opened.hasValue || lesson == null) {
      return Scaffold(
        backgroundColor: AppTheme.paper,
        body: const Center(child: AppLoader()),
      );
    }
    return LeerpadRunner(
      studyId: studyId,
      day: day,
      book: lesson.book,
      lesson: lesson,
      lastStep: opened.requireValue.steps.lastOrNull ?? StudyStep.reflection,
    );
  }
}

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
    this.initialIndex = 0,
  });

  final String studyId;
  final int day;
  final String book;
  final LeerpadLesson lesson;

  /// The server's last step of this lesson, sent with the completing write.
  final StudyStep lastStep;

  @visibleForTesting
  final int initialIndex;

  @override
  ConsumerState<LeerpadRunner> createState() => _LeerpadRunnerState();
}

class _LeerpadRunnerState extends ConsumerState<LeerpadRunner> {
  late final List<LeerpadStep> _queue = [...widget.lesson.steps];
  late final int _questions = widget.lesson.steps
      .where((s) => s.questionId != null)
      .length;
  late int _index = widget.initialIndex;
  final _missed = <String>{};
  final _scroll = ScrollController();
  final _reflection = TextEditingController();

  bool? _result;
  String? _picked;
  bool _stepDone = false;

  /// Right answers in a row.
  int _combo = 0;
  final _check = ValueNotifier<VoidCallback?>(null);
  bool _saving = false;
  CompletionSummary? _summary;
  int? _streak;

  LeerpadStep get _step => _queue[_index];

  @override
  void dispose() {
    _scroll.dispose();
    _reflection.dispose();
    _check.dispose();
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
    setState(() {
      _index++;
      _result = null;
      _picked = null;
      _stepDone = false;
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  Future<void> _finish() async {
    if (_saving) return;
    setState(() => _saving = true);
    final text = _reflection.text.trim();
    try {
      final result = await ref
          .read(lessonRepositoryProvider)
          .complete(
            widget.studyId,
            widget.day,
            completeStep: widget.lastStep,
            reflectionText: text.isEmpty ? null : text,
          );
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
          action: SnackBarAction(label: 'Opnieuw', onPressed: _finish),
        ),
      );
    }
  }

  Future<void> _close() async {
    if (_index == 0) {
      Navigator.of(context).pop();
      return;
    }
    final leave = await showStopLessonSheet(
      context,
      title: 'Les stoppen?',
      body: 'Je begint de volgende keer weer vooraan.',
    );
    if (leave && mounted) Navigator.of(context).pop();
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
        nextLabel: 'Verder op je pad',
        onDone: () => Navigator.of(context).pop(),
      );
    }

    final step = _step;
    return PopScope(
      canPop: _index == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: Scaffold(
        backgroundColor: AppTheme.paper,
        body: SafeArea(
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
                        onDone: _next,
                      )
                    : _page(step),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header(LeerpadStep step) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 4, 6, 6),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Les stoppen',
            icon: Icon(Icons.close_rounded, color: AppTheme.inkMuted),
            onPressed: AppHaptics.tap(_close),
          ),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: TweenAnimationBuilder<double>(
                tween: Tween(
                  end: (_index + (_result == null ? 0.4 : 1)) / _queue.length,
                ),
                duration: const Duration(milliseconds: 450),
                curve: Curves.easeOutCubic,
                builder: (_, value, _) => LinearProgressIndicator(
                  value: value,
                  minHeight: 10,
                  color: AppTheme.teal,
                  backgroundColor: AppTheme.rule,
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Lettertype en grootte',
            icon: Icon(Icons.text_fields_rounded, color: AppTheme.inkMuted),
            onPressed: AppHaptics.tap(
              () => showReaderSettingsSheet(context, ref),
            ),
          ),
        ],
      ),
    );
  }

  QuestionReport _report(LeerpadStep step) {
    final ids = [
      for (final s in widget.lesson.steps)
        if (s.questionId != null) s.questionId!,
    ];
    final number = ids.indexOf(step.questionId!) + 1;
    final retry = _queue.indexOf(step) < _index;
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
        ? 'Opslaan...'
        : (_index + 1 >= _queue.length ? 'Les afronden' : 'Doorgaan');
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            controller: _scroll,
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
            child: Column(
              key: ValueKey(_index),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (step is! MapStep) ...[
                  LearnEyebrow(step.stage),
                  const SizedBox(height: 8),
                ],
                WrongShake(
                  wrong: _result == false,
                  child: CheckSlot(action: _check, child: _body(step)),
                ),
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
                label: 'Controleer',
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
          ),
      ],
    );
  }

  Widget _body(LeerpadStep step) => switch (step) {
    InfoStep s => _Info(step: s),
    OutlineStep s => _Outline(step: s, chapter: widget.lesson.chapter),
    ReadStep s => _Read(step: s),
    ReflectStep s => _Reflect(step: s, controller: _reflection),
    MapStep s => MapStepView(
      step: s,
      book: widget.book,
      chapter: widget.lesson.chapter,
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

class _Title extends StatelessWidget {
  const _Title(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Text(
      text,
      style: AppTheme.screenTitle.copyWith(fontSize: 24, height: 1.2),
    );
  }
}

class _Info extends StatelessWidget {
  const _Info({required this.step});

  final InfoStep step;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Title(step.title),
        if (step.body.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(
            step.body,
            style: AppTheme.bodyLead.copyWith(fontSize: 17, height: 1.55),
          ),
        ],
        if (step.facts.isNotEmpty) ...[
          const SizedBox(height: 18),
          LearnCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Column(
              children: [
                for (final (i, fact) in step.facts.indexed) ...[
                  if (i > 0) Divider(height: 1, color: AppTheme.rule),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    child: Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: AppTheme.paperSunken,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            leerpadIcon(fact.icon),
                            size: 21,
                            color: AppTheme.inkMuted,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                fact.label,
                                style: AppTheme.caption.copyWith(
                                  color: AppTheme.inkMuted,
                                ),
                              ),
                              const SizedBox(height: 1),
                              Text(
                                fact.value,
                                style: AppTheme.bodyStrong.copyWith(
                                  fontSize: 16,
                                  height: 1.3,
                                ),
                              ),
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
          Text(
            step.source!,
            style: AppTheme.caption.copyWith(color: AppTheme.inkFaint),
          ),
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
        _Title(widget.step.title),
        if (widget.step.body.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(
            widget.step.body,
            style: AppTheme.bodyLead.copyWith(height: 1.5),
          ),
        ],
        const SizedBox(height: 18),
        SizedBox(
          height: 46,
          child: Row(
            children: [
              for (final (i, part) in parts.indexed) ...[
                if (i > 0) const SizedBox(width: 4),
                Expanded(
                  flex: _length(part.range) + 1,
                  child: GestureDetector(
                    onTap: () => _tap(i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: i == _open
                            ? AppTheme.inkMuted
                            : AppTheme.paperSunkenStrong,
                        borderRadius: BorderRadius.horizontal(
                          left: Radius.circular(i == 0 ? 14 : 5),
                          right: Radius.circular(
                            i == parts.length - 1 ? 14 : 5,
                          ),
                        ),
                      ),
                      child: Text(
                        part.range,
                        maxLines: 1,
                        style: AppTheme.bodyStrong.copyWith(
                          color: i == _open
                              ? AppTheme.surface
                              : AppTheme.inkMuted,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Hoofdstukken',
          style: AppTheme.caption.copyWith(color: AppTheme.inkFaint),
        ),
        const SizedBox(height: 14),
        for (final (i, part) in parts.indexed) _part(i, part, parts.length),
      ],
    );
  }

  Widget _part(int i, LeerpadPart part, int count) {
    final open = i == _open;
    final here = i == widget.step.current;
    return Semantics(
      button: true,
      selected: open,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _tap(i),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Column(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: open
                          ? AppTheme.inkMuted
                          : AppTheme.paperSunkenStrong,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      leerpadIcon(part.icon),
                      size: 22,
                      color: open ? AppTheme.surface : AppTheme.inkMuted,
                    ),
                  ),
                  Expanded(
                    child: Container(
                      width: 3,
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      color: i == count - 1
                          ? Colors.transparent
                          : AppTheme.rule,
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 3, bottom: 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        part.title,
                        style: AppTheme.bodyStrong.copyWith(fontSize: 17),
                      ),
                      const SizedBox(height: 2),
                      Wrap(
                        spacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            'Hoofdstuk ${part.range.replaceAll('-', ' t/m ')}',
                            style: AppTheme.caption.copyWith(
                              color: AppTheme.inkMuted,
                            ),
                          ),
                          if (here)
                            Text(
                              'Je bent hier: hoofdstuk ${widget.chapter}',
                              style: AppTheme.caption.copyWith(
                                color: AppTheme.ink,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                        ],
                      ),
                      AnimatedSize(
                        duration: const Duration(milliseconds: 220),
                        alignment: Alignment.topCenter,
                        child: open && part.desc.isNotEmpty
                            ? Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Text(
                                  part.desc,
                                  style: AppTheme.bodyLead.copyWith(
                                    fontSize: 15,
                                    height: 1.45,
                                  ),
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
        const _Title('Lees zelf'),
        const SizedBox(height: 10),
        Text(step.wise, style: AppTheme.bodyLead.copyWith(height: 1.5)),
        const SizedBox(height: 16),
        const ReaderControls(),
        for (final p in step.passages) ...[
          const SizedBox(height: 12),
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
        _Title(step.q),
        const SizedBox(height: 16),
        TextField(
          controller: controller,
          minLines: 4,
          maxLines: 8,
          maxLength: 2000,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            hintText: 'Schrijf op wat je bijblijft (mag ook leeg blijven)',
            counterText: '',
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Wat je opschrijft vind je terug bij Notities.',
          style: AppTheme.caption.copyWith(color: AppTheme.inkMuted),
        ),
      ],
    );
  }
}
