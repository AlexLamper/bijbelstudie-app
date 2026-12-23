import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/sound/app_sound.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_widgets.dart';
import '../../../core/ui/lucide_icon.dart';
import '../../bible/domain/verse_reference.dart';
import '../../bible/present/bible_providers.dart';
import '../../bible/present/read_screen.dart';
import '../data/learn_models.dart';
import '../data/learn_repository.dart';
import '../../feedback/present/question_report.dart';
import 'answer_feedback.dart';
import 'energy_screen.dart';
import 'learn_ui.dart';

class _Turn {
  const _Turn(this.exercise, {this.retry = false});

  final LearnExercise exercise;
  final bool retry;
}

/// A practice round, a part test or the herhaling.
class RoundScreen extends ConsumerStatefulWidget {
  const RoundScreen({
    super.key,
    required this.kind,
    this.studyId,
    this.reference,
    this.onDone,
  });

  /// lesson | practice | test | review
  final String kind;
  final String? studyId;

  /// The lesson day for a practice round, the part for a test.
  final int? reference;

  /// The quiz step inside a lesson: no screen of its own, it starts by itself,
  /// and the lesson's foot moves on. Called with the score when it is done.
  final void Function(int score, int total)? onDone;

  @override
  ConsumerState<RoundScreen> createState() => _RoundScreenState();
}

class _RoundScreenState extends ConsumerState<RoundScreen> {
  LearnSession? _session;
  final List<_Turn> _queue = [];
  int _position = 0;
  String? _choice;
  List<LearnOption> _order = [];
  LearnFeedback? _feedback;
  LearnResult? _result;
  int _moreDue = 0;
  bool _busy = false;

  /// Right answers in a row.
  int _combo = 0;
  bool _outOfEnergy = false;
  String? _error;

  /// The result of finish, already requested while the last verdict is on
  /// screen. Consumed (and cleared) by [_finish].
  Future<(LearnResult, int)>? _early;

  bool get _isReview => widget.kind == 'review';
  bool get _embedded => widget.onDone != null;
  _Turn? get _turn => _position < _queue.length ? _queue[_position] : null;

  @override
  void initState() {
    super.initState();
    // A herhaling and a lesson's quiz have no intro screen.
    if (_isReview || _embedded) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _start());
    }
  }

  void _leave() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/studies');
    }
  }

  void _resetTurn() {
    final exercise = _turn?.exercise;
    _choice = null;
    _feedback = null;
    _order = exercise?.type == 'order' ? [...exercise!.options] : [];
  }

  /// Runs one server call with the busy flag and the error line around it.
  Future<void> _run(Future<void> Function() work) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await work();
    } on LearnException catch (e) {
      if (mounted) {
        setState(() {
          if (e.energyEmpty) {
            _outOfEnergy = true;
          } else {
            _error = e.message;
          }
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _start() => _run(() async {
    _early = null;
    final repo = ref.read(learnRepositoryProvider);
    final session = await repo.start(
      widget.kind,
      widget.studyId,
      widget.reference,
    );
    if (!mounted) return;
    setState(() {
      _session = session;
      _result = null;
      _position = 0;
      _combo = 0;
      _queue
        ..clear()
        ..addAll(session.open.map(_Turn.new));
      _resetTurn();
    });
    if (_queue.isEmpty) await _finish(session.id);
  });

  Future<(LearnResult, int)> _fetchEnd(String id) async {
    final repo = ref.read(learnRepositoryProvider);
    final result = await repo.finish(id);
    var due = 0;
    if (result.kind == 'review') {
      due = (await repo.state()).reviewCount;
    }
    return (result, due);
  }

  Future<void> _finish(String id) async {
    // Reuse the finish call that was started while the last verdict showed.
    // A failed early call is dropped, so a retry asks the server afresh.
    final pending = _early;
    _early = null;
    final (result, due) = await (pending ?? _fetchEnd(id));
    if (!mounted) return;
    AppSound.play(AppSfx.complete);
    ref.invalidate(learnStateProvider);
    if (result.kind == 'lesson')
      widget.onDone?.call(result.score, result.total);
    setState(() {
      _result = result;
      _moreDue = due;
    });
  }

  Future<void> _answer(Object value) => _run(() async {
    final session = _session;
    final turn = _turn;
    if (session == null || turn == null || _feedback != null) return;
    final feedback = await ref
        .read(learnRepositoryProvider)
        .answer(session.id, turn.exercise.id, value);
    if (!mounted) return;
    _combo = feedback.correct ? _combo + 1 : 0;
    answerFeel(feedback.correct, combo: _combo);
    setState(() {
      _feedback = feedback;
      // In a quiz or practice round a wrong one comes back once, at the end.
      if (!feedback.correct && !turn.retry && _requeues(session)) {
        _queue.add(_Turn(turn.exercise, retry: true));
      }
    });
    // Last question: ask the server to finish now, off the critical path, so
    // "Verder" shows the result without another wait. Scoring is unchanged,
    // the answer is already recorded.
    if (_position + 1 >= _queue.length && _early == null) {
      final early = _fetchEnd(session.id);
      early.ignore();
      _early = early;
    }
  });

  static bool _requeues(LearnSession session) =>
      session.kind == 'practice' || session.kind == 'lesson';

  Future<void> _next() => _run(() async {
    if (_position + 1 < _queue.length) {
      setState(() {
        _position++;
        _resetTurn();
      });
      return;
    }
    await _finish(_session!.id);
  });

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    if (_embedded) {
      return ColoredBox(color: AppTheme.surface, child: _body());
    }
    return Scaffold(
      backgroundColor: AppTheme.surface,
      body: SafeArea(
        // The verdict panel brings its own room down there.
        bottom: _feedback == null || _result != null,
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: IconButton(
                onPressed: _leave,
                icon: const Icon(Icons.close),
                tooltip: 'Sluiten',
              ),
            ),
            Expanded(child: _body()),
          ],
        ),
      ),
    );
  }

  Widget get _errorLine => Text(
    _error!,
    textAlign: TextAlign.center,
    style: AppTheme.caption.copyWith(color: AppTheme.destructive),
  );

  Widget _body() {
    if (_outOfEnergy && !_embedded) return EnergyView(onClose: _leave);
    final result = _result;
    if (result != null) return _end(result);
    final session = _session;
    // Right after the tap the round is already on screen, as a skeleton.
    if (session == null && _busy && _error == null) {
      return const LearnQuestionSkeleton();
    }
    if (session == null) return _intro();
    final turn = _turn;
    if (turn == null) {
      return LearnCentered(
        foot: [
          if (_error != null && !_embedded)
            LearnButton(
              label: 'Terug naar mijn pad',
              trailing: Icons.arrow_forward_rounded,
              onPressed: _leave,
            ),
        ],
        children: [_error != null ? _errorLine : const AppLoader()],
      );
    }
    return _question(session, turn);
  }

  Widget _intro() {
    if (_isReview || _embedded) {
      return LearnCentered(
        foot: [
          if (_error != null)
            LearnButton(
              label: _embedded ? 'Opnieuw proberen' : 'Terug naar mijn pad',
              leading: _embedded ? Icons.replay_rounded : null,
              trailing: _embedded ? null : Icons.arrow_forward_rounded,
              onPressed: _embedded ? _start : _leave,
            ),
        ],
        children: [_error != null ? _errorLine : const AppLoader()],
      );
    }
    final test = widget.kind == 'test';
    final state = ref.watch(learnStateProvider).value;
    final node = state?.nodes
        .where((n) => n.id == '${test ? 't' : 'p'}${widget.reference}')
        .firstOrNull;
    return LearnCentered(
      foot: [
        LearnButton(
          label: _busy
              ? 'Vragen klaarzetten...'
              : (test ? 'Start de toets' : 'Start  +10 XP'),
          leading: _busy ? null : Icons.play_arrow_rounded,
          onPressed: _busy ? null : _start,
        ),
        LearnButton(
          label: test ? 'Later' : 'Nu niet',
          kind: LearnBtnKind.text,
          onPressed: _leave,
        ),
      ],
      children: [
        LearnMedallion(
          LucideIcon(
            test ? LucideIcons.crown : LucideIcons.brain,
            size: 28,
            color: AppTheme.inkMuted,
          ),
        ),
        Text(
          node?.title ?? (test ? 'Tussentoets' : 'Oefenen'),
          textAlign: TextAlign.center,
          style: AppTheme.screenTitle.copyWith(fontSize: 26),
        ),
        Text(
          test
              ? 'Vragen over de lessen van dit deel. Heb je er 8 van de 10 goed, dan ga je door.'
              : 'Korte vragen over wat je net las. Zo blijft het hangen.',
          textAlign: TextAlign.center,
          style: AppTheme.bodyMuted.copyWith(height: 1.5),
        ),
        if (test)
          LearnCard(
            child: Text(
              'Niet gehaald? Dan oefen je je fouten en probeer je het opnieuw. Je verliest niets.',
              style: AppTheme.bodyMuted.copyWith(height: 1.5),
            ),
          ),
        if (_error != null) _errorLine,
      ],
    );
  }

  Widget _question(LearnSession session, _Turn turn) {
    final ex = turn.exercise;
    final total = session.exercises.length;
    final firstLeft = _queue.skip(_position + 1).where((t) => !t.retry).length;
    final number = (total - firstLeft).clamp(1, total);
    final eyebrow = session.kind == 'review'
        ? 'Herhalen - $number van $total'
        : 'Vraag $number van $total${ex.type == 'tf' ? ' - juist of onjuist' : ''}';
    final feedback = _feedback;

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value:
                      (_position + (feedback == null ? 0.4 : 1)) /
                      _queue.length,
                  minHeight: 8,
                  color: AppTheme.teal,
                  backgroundColor: AppTheme.rule,
                ),
              ),
              const SizedBox(height: 16),
              if (turn.retry)
                Row(
                  children: [
                    LucideIcon(
                      LucideIcons.refreshCw,
                      size: 14,
                      color: AppTheme.flame,
                    ),
                    const SizedBox(width: 6),
                    LearnEyebrow('Nog een keer', color: AppTheme.flame),
                  ],
                )
              else
                LearnEyebrow(eyebrow),
              const SizedBox(height: 8),
              Text(
                ex.prompt,
                style: AppTheme.screenTitle.copyWith(
                  fontSize: 21,
                  height: 1.25,
                ),
              ),
              const SizedBox(height: 16),
              WrongShake(
                key: ValueKey('shake$_position'),
                wrong: feedback?.correct == false,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: _exercise(ex),
                ),
              ),
              if (_error != null) ...[const SizedBox(height: 10), _errorLine],
            ],
          ),
        ),
        if (feedback != null)
          _verdict(session, turn, feedback)
        else
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
            child: _action(ex),
          ),
      ],
    );
  }

  Widget _action(LearnExercise ex) {
    // Juist of onjuist answers on the tap itself.
    if (ex.type == 'tf') return const SizedBox.shrink();
    if (ex.type == 'order') {
      return LearnButton(
        label: 'Controleer',
        onPressed: _busy
            ? null
            : () => _answer(_order.map((o) => o.id).toList()),
      );
    }
    final choice = _choice;
    return LearnButton(
      label: choice == null ? 'Kies een antwoord' : 'Controleer',
      kind: choice == null ? LearnBtnKind.off : LearnBtnKind.primary,
      onPressed: choice == null || _busy ? null : () => _answer(choice),
    );
  }

  Border _edge(String id, {bool picked = false}) {
    final feedback = _feedback;
    if (feedback != null && feedback.answer.contains(id))
      return Border.all(color: AppTheme.positive, width: 2);
    if (feedback != null && picked)
      return Border.all(color: AppTheme.destructive, width: 2);
    if (picked) return Border.all(color: AppTheme.teal, width: 2);
    return Border.all(color: AppTheme.rule);
  }

  Widget _option(LearnExercise ex, LearnOption option) {
    final picked = _choice == option.id;
    final feedback = _feedback;
    final right = feedback?.answer.contains(option.id) ?? false;
    final wrong = feedback != null && picked && !right;
    final note = wrong
        ? 'Jouw antwoord'
        : (right && ex.type == 'tf' && !picked ? 'Goede antwoord' : null);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Semantics(
        button: true,
        selected: picked,
        child: GestureDetector(
          onTap: feedback != null
              ? null
              : () {
                  AppHaptics.selection();
                  setState(() => _choice = option.id);
                },
          child: Container(
            constraints: const BoxConstraints(minHeight: 56),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: picked && feedback == null
                  ? AppTheme.tealTint
                  : AppTheme.surface,
              borderRadius: BorderRadius.circular(14),
              border: _edge(option.id, picked: picked),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        option.text,
                        style: AppTheme.bodyStrong.copyWith(fontSize: 15),
                      ),
                      if (note != null)
                        Text(
                          note,
                          style: AppTheme.caption.copyWith(
                            color: AppTheme.inkMuted,
                          ),
                        ),
                    ],
                  ),
                ),
                if (wrong)
                  Icon(Icons.close, size: 20, color: AppTheme.destructive)
                else if (right || picked)
                  Icon(Icons.check, size: 20, color: AppTheme.tealStrong),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _exercise(LearnExercise ex) {
    switch (ex.type) {
      case 'tf':
        return [
          LearnCard(
            child: Text(
              'Antwoord: ${ex.statement}',
              style: AppTheme.bodyStrong.copyWith(fontSize: 15),
            ),
          ),
          const SizedBox(height: 10),
          if (_feedback != null)
            for (final option in ex.options) _option(ex, option)
          else
            Row(
              children: [
                for (var i = 0; i < ex.options.length; i++) ...[
                  if (i > 0) const SizedBox(width: 10),
                  Expanded(child: _bigChoice(ex.options[i])),
                ],
              ],
            ),
        ];
      case 'word':
        final parts = ex.statement.split('_____');
        final serif = TextStyle(
          fontFamily: AppTheme.serifFontName,
          fontSize: 18,
          height: 1.75,
          color: AppTheme.ink,
        );
        final chosen = ex.options
            .where((o) => o.id == _choice)
            .firstOrNull
            ?.text;
        return [
          LearnCard(
            padding: const EdgeInsets.all(18),
            child: Text.rich(
              TextSpan(
                style: serif,
                children: [
                  TextSpan(text: parts.first),
                  TextSpan(
                    text: chosen == null ? ' ________ ' : ' $chosen ',
                    style: serif.copyWith(
                      decoration: chosen == null
                          ? null
                          : TextDecoration.underline,
                      decorationColor: AppTheme.teal,
                      decorationThickness: 2,
                      color: chosen == null ? AppTheme.teal : AppTheme.ink,
                    ),
                  ),
                  if (parts.length > 1) TextSpan(text: parts[1]),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final option in ex.options)
                GestureDetector(
                  onTap: _feedback != null
                      ? null
                      : () => setState(() => _choice = option.id),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: _choice == option.id && _feedback == null
                          ? AppTheme.tealTint
                          : AppTheme.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: _edge(option.id, picked: _choice == option.id),
                    ),
                    child: Text(
                      option.text,
                      style: serif.copyWith(
                        fontSize: 16,
                        height: 1.3,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ];
      case 'order':
        return [
          Text('Sleep de regels op hun plek.', style: AppTheme.bodyMuted),
          const SizedBox(height: 10),
          ReorderableListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            proxyDecorator: (child, _, _) =>
                Material(color: Colors.transparent, child: child),
            itemCount: _order.length,
            // ignore: deprecated_member_use
            onReorder: (from, to) => setState(() {
              final item = _order.removeAt(from);
              _order.insert(to > from ? to - 1 : to, item);
            }),
            itemBuilder: (context, i) {
              final item = _order[i];
              final feedback = _feedback;
              final ok =
                  feedback != null &&
                  i < feedback.answer.length &&
                  feedback.answer[i] == item.id;
              final row = Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 56),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: feedback == null
                        ? Border.all(color: AppTheme.rule)
                        : Border.all(
                            color: ok
                                ? AppTheme.positive
                                : AppTheme.destructive,
                            width: 2,
                          ),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 14,
                        backgroundColor: AppTheme.paperSunkenStrong,
                        child: Text(
                          '${i + 1}',
                          style: AppTheme.bodyStrong.copyWith(
                            color: AppTheme.inkMuted,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(item.text, style: AppTheme.bodyStrong),
                      ),
                      LucideIcon(
                        LucideIcons.gripHorizontal,
                        size: 18,
                        color: AppTheme.inkFaint,
                      ),
                    ],
                  ),
                ),
              );
              return ReorderableDragStartListener(
                key: ValueKey(item.id),
                index: i,
                enabled: feedback == null,
                child: row,
              );
            },
          ),
        ];
      default:
        return [for (final option in ex.options) _option(ex, option)];
    }
  }

  Widget _bigChoice(LearnOption option) {
    return Semantics(
      button: true,
      child: Material(
        color: AppTheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: AppTheme.rule, width: 2),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: _busy
              ? null
              : () {
                  setState(() => _choice = option.id);
                  _answer(option.id);
                },
          child: SizedBox(
            height: 120,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  option.id == 'true' ? Icons.check : Icons.close,
                  size: 30,
                  color: AppTheme.tealStrong,
                ),
                const SizedBox(height: 8),
                Text(
                  option.text,
                  style: AppTheme.bodyStrong.copyWith(fontSize: 17),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _verdict(LearnSession session, _Turn turn, LearnFeedback feedback) {
    final ex = turn.exercise;
    final text = [
      feedback.explanation,
      feedback.reference,
    ].whereType<String>().where((s) => s.isNotEmpty).join(' - ');
    final passage = VerseReference.parse(feedback.reference);
    // An order question shows its answer in the list itself.
    final right = ex.type == 'order'
        ? null
        : ex.options
              .where((o) => feedback.answer.contains(o.id))
              .firstOrNull
              ?.text;
    return AnswerPanel(
      key: ValueKey('panel$_position'),
      correct: feedback.correct,
      seed: _position,
      combo: _combo,
      rightAnswer: right,
      explanation: text,
      link: feedback.correct || passage == null
          ? null
          : TextButton.icon(
              style: TextButton.styleFrom(padding: EdgeInsets.zero),
              onPressed: () {
                ref
                    .read(pendingVerseAnchorProvider.notifier)
                    .set(passage.verse ?? 1);
                ref
                    .read(readerLocationProvider.notifier)
                    .openChapter(
                      book: passage.book,
                      chapter: passage.chapter,
                    );
                context.go('/read');
              },
              icon: LucideIcon(
                LucideIcons.bookOpen,
                size: 18,
                color: AppTheme.tealStrong,
              ),
              label: const Text('Lees het vers'),
            ),
      note: feedback.correct || session.kind == 'test'
          ? null
          // A requeued one comes back in this round: nothing to announce.
          : _requeues(session) && !turn.retry
          ? null
          : 'Deze vraag komt morgen terug.',
      report: _report(session, turn, feedback),
      buttonLabel: 'Doorgaan',
      onNext: _busy ? null : _next,
    );
  }

  QuestionReport _report(
    LearnSession session,
    _Turn turn,
    LearnFeedback feedback,
  ) {
    final ex = turn.exercise;
    String? textOf(String? id) =>
        ex.options.where((o) => o.id == id).firstOrNull?.text;
    final total = session.exercises.length;
    final firstLeft = _queue.skip(_position + 1).where((t) => !t.retry).length;
    final number = (total - firstLeft).clamp(1, total);
    final study = ref.exists(learnStateProvider)
        ? ref.read(learnStateProvider).value?.study
        : null;
    final title = study != null && study.id == widget.studyId
        ? ' (${study.title})'
        : '';
    final kind = switch (session.kind) {
      'lesson' => 'Lesquiz',
      'practice' => 'Oefenronde',
      'test' => 'Tussentoets',
      'review' => 'Herhaling',
      final other => other,
    };
    final reference = widget.reference == null
        ? ''
        : '${session.kind == 'test' ? 'deel' : 'dag'} ${widget.reference}';
    final ordered = ex.type == 'order';
    return QuestionReport(
      page: [
        'app',
        kind,
        if (widget.studyId != null) widget.studyId!,
        if (reference.isNotEmpty) reference,
        'vraag $number/$total',
      ].join(' - '),
      location: [
        if (widget.studyId != null) 'Studie: ${widget.studyId}$title',
        'Onderdeel: $kind${reference.isEmpty ? '' : ', $reference'}',
        'Vraag: $number van $total${turn.retry ? ' (tweede poging)' : ''}',
        'Vraag-id: ${ex.id}',
      ],
      question: [ex.prompt, ex.statement].where((s) => s.isNotEmpty).join(' - '),
      options: [for (final o in ex.options) o.text],
      correct: feedback.answer
          .map((id) => textOf(id) ?? id)
          .join(ordered ? ' > ' : ', '),
      picked: ordered
          ? _order.map((o) => o.text).join(' > ')
          : textOf(_choice),
      explanation: [
        feedback.explanation,
        feedback.reference,
      ].whereType<String>().where((s) => s.isNotEmpty).join(' - '),
    );
  }

  Widget _title(String text) => Text(
    text,
    textAlign: TextAlign.center,
    style: AppTheme.screenTitle.copyWith(fontSize: 26),
  );

  Widget _end(LearnResult result) {
    final wrong = result.total - result.score;
    LearnMedallion medal(String icon) =>
        LearnMedallion(LucideIcon(icon, size: 28, color: AppTheme.inkMuted));
    Widget note(String text) => LearnCard(
      child: Text(text, style: AppTheme.bodyMuted.copyWith(height: 1.5)),
    );

    if (result.kind == 'lesson') {
      return LearnCentered(
        foot: [
          LearnButton(
            label: 'Nog een keer',
            leading: Icons.replay_rounded,
            kind: LearnBtnKind.text,
            onPressed: _start,
          ),
        ],
        children: [
          const LearnMedallion(Icon(Icons.check, size: 28)),
          _title(wrong == 0 ? 'Alles goed!' : 'Quiz klaar'),
          LearnTiles([
            LearnTile(
              value: '${result.score}/${result.total}',
              label: 'goed',
              accent: true,
            ),
          ]),
          if (wrong > 0)
            note(
              '${wrong == 1 ? '1 vraag komt morgen terug' : '$wrong vragen komen morgen terug'} in je herhaling.',
            ),
        ],
      );
    }
    if (result.kind == 'review') {
      return LearnCentered(
        foot: [
          LearnButton(
            label: 'Terug naar mijn pad',
            trailing: Icons.arrow_forward_rounded,
            onPressed: _leave,
          ),
          if (_moreDue > 0)
            LearnButton(
              label: 'Nog een ronde',
              leading: Icons.replay_rounded,
              kind: LearnBtnKind.secondary,
              onPressed: _start,
            ),
        ],
        children: [
          medal(LucideIcons.refreshCw),
          _title('Herhaling klaar'),
          Text(
            'Wat je goed had, zie je over 3 dagen nog een keer. Daarna na 7 en 21 dagen.',
            textAlign: TextAlign.center,
            style: AppTheme.bodyMuted.copyWith(height: 1.5),
          ),
        ],
      );
    }
    if (result.kind == 'test' && !result.passed) {
      return LearnCentered(
        foot: [
          LearnButton(
            label: 'Opnieuw proberen',
            leading: Icons.replay_rounded,
            onPressed: _start,
          ),
          LearnButton(
            label: 'Terug naar mijn pad',
            kind: LearnBtnKind.text,
            onPressed: _leave,
          ),
        ],
        children: [
          medal(LucideIcons.crown),
          _title('Nog net niet'),
          LearnTiles([
            LearnTile(
              value: '${result.score}/${result.total}',
              label: 'goed',
              accent: true,
            ),
            LearnTile(value: '${result.passMark}', label: 'nodig'),
          ]),
          note(
            'Je fouten komen terug in je herhaling. Probeer het gerust opnieuw, je verliest niets.',
          ),
          if (_error != null) _errorLine,
        ],
      );
    }
    final test = result.kind == 'test';
    return LearnCentered(
      foot: [
        LearnButton(
          label: 'Verder',
          trailing: Icons.arrow_forward_rounded,
          onPressed: _leave,
        ),
      ],
      children: [
        medal(test ? LucideIcons.crown : LucideIcons.brain),
        _title(test ? 'Deel ${widget.reference} gehaald' : 'Goed geoefend'),
        LearnTiles([
          if (test) ...[
            LearnTile(
              value: '${result.score}/${result.total}',
              label: 'goed',
              accent: true,
            ),
            LearnTile(value: '+${result.xp}', label: 'XP'),
          ] else ...[
            LearnTile(value: '+${result.xp}', label: 'XP'),
            LearnTile(
              value: '${result.score}/${result.total}',
              label: 'goed',
              accent: true,
            ),
            LearnTile(value: '${result.xpTotal}', label: 'XP totaal'),
          ],
        ]),
        if (test && result.openedTitle != null)
          LearnCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const LearnEyebrow('Nu open'),
                const SizedBox(height: 4),
                Text(
                  result.openedTitle!,
                  style: AppTheme.bodyStrong.copyWith(fontSize: 16),
                ),
                Text(
                  result.openedSubtitle ?? '',
                  style: AppTheme.caption.copyWith(color: AppTheme.inkMuted),
                ),
              ],
            ),
          ),
        if (!test && wrong > 0)
          note(
            '${wrong == 1 ? '1 vraag komt morgen terug' : '$wrong vragen komen morgen terug'} in je herhaling.',
          ),
      ],
    );
  }
}
