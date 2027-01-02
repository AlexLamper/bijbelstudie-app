import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/sound/app_sound.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_button.dart';
import '../../../core/ui/app_widgets.dart';
import '../../../core/ui/lucide_icon.dart';
import '../../bible/domain/verse_reference.dart';
import '../../bible/present/bible_providers.dart';
import '../../bible/present/read_screen.dart';
import '../data/learn_models.dart';
import '../data/learn_repository.dart';
import '../../feedback/present/question_report.dart';
import '../../progress_tree/present/progress_tree_providers.dart';
import 'answer_feedback.dart';
import 'energy_screen.dart';
import 'learn_ui.dart';
import '../../../i18n/i18n.dart';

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
    // A round pays XP and may move the reeks: level, badges and ranking follow.
    unawaited(ref.read(treeStateProvider.notifier).refresh());
    if (result.kind == 'lesson') {
      widget.onDone?.call(result.score, result.total);
    }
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
      return ColoredBox(color: AppTheme.paper, child: _body());
    }
    final asking =
        _turn != null && _result == null && _session != null && !_outOfEnergy;
    return Scaffold(
      backgroundColor: _outOfEnergy ? AppTheme.surface : AppTheme.paper,
      body: SafeArea(
        // The verdict panel brings its own room down there.
        bottom: _feedback == null || _result != null,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 10, 20, 4),
              child: Row(
                children: [
                  LearnIconButton(
                    icon: LucideIcons.x,
                    label: tr('learn.round_screen.sluiten'),
                    onTap: _leave,
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: asking ? _progress() : const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
            Expanded(child: _body()),
          ],
        ),
      ),
    );
  }

  /// How far the round is; an open question already counts for a bit.
  Widget _progress() {
    final share =
        (_position + (_feedback == null ? 0.4 : 1)) / _queue.length;
    return Semantics(
      label: tr('learn.round_screen.voortgang-van-de-ronde'),
      value: '${(share * 100).round()}%',
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: share),
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 450),
        curve: const Cubic(.33, 1, .68, 1),
        builder: (_, value, _) => ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: LinearProgressIndicator(
            value: value,
            minHeight: 10,
            color: AppTheme.lightTeal,
            backgroundColor: AppTheme.rule,
          ),
        ),
      ),
    );
  }

  Widget get _errorLine => Text(
    _error!,
    textAlign: TextAlign.center,
    style: AppTheme.meta.copyWith(color: AppTheme.danger),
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
              label: tr('learn.round_screen.terug-naar-mijn-pad'),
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
              label: _embedded ? tr('learn.round_screen.opnieuw-proberen') : tr('learn.round_screen.terug-naar-mijn-pad'),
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
              ? tr('learn.round_screen.vragen-klaarzetten')
              : (test ? tr('learn.round_screen.begin-30-xp') : tr('learn.round_screen.start-10-xp')),
          leadingWidget: _busy ? null : const LearnPlay(),
          onPressed: _busy ? null : _start,
        ),
        LearnButton(
          label: test ? tr('learn.round_screen.later') : tr('learn.round_screen.nu-niet'),
          kind: LearnBtnKind.text,
          size: AppButtonSize.medium,
          onPressed: _leave,
        ),
      ],
      children: [
        LearnMedallion(_mark(test ? LucideIcons.crown : LucideIcons.brain)),
        Column(
          children: [
            Text(
              test ? testTitle : (node?.title ?? tr('learn.round_screen.oefenen')),
              textAlign: TextAlign.center,
              style: AppTheme.h1,
            ),
            const SizedBox(height: 6),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 310),
              child: _muted(
                test
                    ? tr('learn.round_screen.tien-vragen-over-deel-heb-je', {'reference': widget.reference})
                    : tr('learn.round_screen.korte-vragen-over-wat-je-net'),
              ),
            ),
          ],
        ),
        if (test)
          LearnCard(
            child: Text(
              tr('learn.round_screen.nog-geen-8-goed-dan-oefen'),
              style: AppTheme.body,
            ),
          ),
        if (_error != null) _errorLine,
      ],
    );
  }

  Widget _mark(String icon) => LucideIcon(
    icon,
    size: icon == LucideIcons.refreshCw ? 30 : 32,
    color: Colors.white,
  );

  Widget _muted(String text) => Text(
    text,
    textAlign: TextAlign.center,
    style: AppTheme.body.copyWith(
      fontSize: 15,
      height: 1.5,
      color: AppTheme.inkMuted,
    ),
  );

  Widget _question(LearnSession session, _Turn turn) {
    final ex = turn.exercise;
    final total = session.exercises.length;
    final firstLeft = _queue.skip(_position + 1).where((t) => !t.retry).length;
    final number = (total - firstLeft).clamp(1, total);
    final eyebrow = session.kind == 'review'
        ? tr('learn.round_screen.herhalen-van', {'number': number, 'total': total})
        : tr('learn.round_screen.vraag-van', {'number': number, 'total': total, 'juistOf': ex.type == 'tf' ? tr('learn.round_screen.juist-of-onjuist') : ''});
    final feedback = _feedback;

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 16),
            children: [
              if (_embedded) ...[_progress(), const SizedBox(height: 14)],
              if (turn.retry)
                Row(
                  children: [
                    LucideIcon(
                      LucideIcons.refreshCw,
                      size: 13,
                      color: AppTheme.vermilionStrong,
                      strokeWidth: 2.6,
                    ),
                    const SizedBox(width: 6),
                    LearnEyebrow(
                      tr('learn.round_screen.nog-een-keer'),
                      color: AppTheme.vermilionStrong,
                    ),
                  ],
                )
              else
                LearnEyebrow(eyebrow),
              const SizedBox(height: 4),
              Text(
                ex.prompt,
                style: AppTheme.h1.copyWith(
                  fontSize: 19,
                  height: 1.28,
                  letterSpacing: -.3,
                ),
              ),
              const SizedBox(height: 12),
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
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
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
        label: tr('learn.round_screen.controleer'),
        onPressed: _busy
            ? null
            : () => _answer(_order.map((o) => o.id).toList()),
      );
    }
    final choice = _choice;
    return LearnButton(
      label: choice == null ? tr('learn.round_screen.kies-een-antwoord') : tr('learn.round_screen.controleer'),
      kind: choice == null ? LearnBtnKind.off : LearnBtnKind.primary,
      onPressed: choice == null || _busy ? null : () => _answer(choice),
    );
  }

  /// The colour round a choice: green for right, red for wrong, the app's green
  /// for picked.
  Color _line(String id, {bool picked = false}) {
    final feedback = _feedback;
    if (feedback != null && feedback.answer.contains(id)) {
      return AppTheme.positiveFill;
    }
    if (feedback != null && picked) return AppTheme.danger;
    return picked ? AppTheme.lightTeal : AppTheme.rule;
  }

  /// A choice on its edge, in the state it is in.
  Widget _raised({
    required Color line,
    required bool thick,
    required bool picked,
    required bool faded,
    required VoidCallback? onTap,
    required Widget child,
    double radius = 16,
    double minHeight = 53,
    EdgeInsets padding = const EdgeInsets.symmetric(
      horizontal: 14,
      vertical: 10,
    ),
  }) => AnimatedOpacity(
    opacity: faded ? .55 : 1,
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 180),
    child: PressDown(
      edge: line,
      radius: BorderRadius.circular(radius),
      depth: 3,
      pressedScale: 1,
      enabled: onTap != null,
      onTap: onTap,
      child: Container(
        constraints: BoxConstraints(minHeight: minHeight - 3),
        padding: thick ? padding.subtract(const EdgeInsets.all(1)) : padding,
        decoration: BoxDecoration(
          color: picked && _feedback == null
              ? Color.alphaBlend(AppTheme.tealFaint, AppTheme.surface)
              : AppTheme.surface,
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(color: line, width: thick ? 2 : 1),
        ),
        child: child,
      ),
    ),
  );

  /// The round mark in front of a choice.
  Widget _badge({String? icon, String text = '', Color? fill, Color? ink}) =>
      Container(
        width: 26,
        height: 26,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: fill ?? AppTheme.paperSunken,
          shape: BoxShape.circle,
        ),
        child: icon != null
            ? LucideIcon(icon, size: 15, color: Colors.white, strokeWidth: 3.2)
            : Text(
                text,
                textScaler: TextScaler.noScaling,
                style: AppTheme.small.copyWith(
                  height: 1,
                  fontWeight: FontWeight.w700,
                  color: ink ?? AppTheme.inkMuted,
                ),
              ),
      );

  Widget _option(LearnExercise ex, LearnOption option) {
    final picked = _choice == option.id;
    final feedback = _feedback;
    final right = feedback?.answer.contains(option.id) ?? false;
    final wrong = feedback != null && picked && !right;
    final note = ex.type != 'tf'
        ? null
        : wrong
        ? tr('learn.round_screen.jouw-antwoord')
        : (right && !picked ? tr('learn.round_screen.goede-antwoord') : null);
    final letter = ex.type == 'tf'
        ? null
        : String.fromCharCode(65 + ex.options.indexOf(option));
    final Widget? mark = right
        ? _badge(icon: LucideIcons.check, fill: AppTheme.positiveFill)
        : wrong
        ? _badge(icon: LucideIcons.x, fill: AppTheme.lightDestructive)
        : letter == null
        ? null
        : _badge(
            text: letter,
            fill: picked ? AppTheme.lightTeal : null,
            ink: picked ? Colors.white : null,
          );
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Semantics(
        button: feedback == null,
        selected: picked,
        child: _raised(
          line: _line(option.id, picked: picked),
          thick: picked || right,
          picked: picked,
          faded: feedback != null && !right && !wrong,
          onTap: feedback != null
              ? null
              : () {
                  AppHaptics.selection();
                  setState(() => _choice = option.id);
                },
          child: Row(
            children: [
              if (mark != null) ...[
                ExcludeSemantics(child: mark),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(option.text, style: _choiceText),
                    if (note != null) Text(note, style: AppTheme.small),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  TextStyle get _choiceText => AppTheme.body.copyWith(
    fontSize: 15,
    height: 1.35,
    fontWeight: FontWeight.w600,
    color: AppTheme.ink,
  );

  List<Widget> _exercise(LearnExercise ex) {
    switch (ex.type) {
      case 'tf':
        return [
          LearnCard(
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
            child: Text(
              tr('learn.round_screen.antwoord', {'statement': ex.statement}),
              style: _choiceText.copyWith(height: 1.4),
            ),
          ),
          const SizedBox(height: 11),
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
                Semantics(
                  button: _feedback == null,
                  selected: _choice == option.id,
                  child: IntrinsicWidth(
                    child: _raised(
                      line: _line(option.id, picked: _choice == option.id),
                      thick:
                          _choice == option.id ||
                          (_feedback?.answer.contains(option.id) ?? false),
                      picked: _choice == option.id,
                      faded:
                          _feedback != null &&
                          _choice != option.id &&
                          !_feedback!.answer.contains(option.id),
                      radius: 12,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
                      ),
                      onTap: _feedback != null
                          ? null
                          : () {
                              AppHaptics.selection();
                              setState(() => _choice = option.id);
                            },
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
                ),
            ],
          ),
        ];
      case 'order':
        return [
          if (_feedback == null) ...[
            Transform.translate(
              offset: const Offset(0, -6),
              child: Text(tr('learn.round_screen.sleep-de-regels-op-hun-plek'), style: AppTheme.meta),
            ),
            const SizedBox(height: 4),
          ],
          ReorderableListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            // Lifted: the green edge and a soft shadow.
            proxyDecorator: (child, _, _) => Material(
              color: Colors.transparent,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x2E111827),
                      blurRadius: 22,
                      offset: Offset(0, 6),
                    ),
                  ],
                ),
                child: child,
              ),
            ),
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
              final line = feedback == null
                  ? AppTheme.rule
                  : ok
                  ? AppTheme.positiveFill
                  : AppTheme.danger;
              final row = Semantics(
                label: tr('learn.round_screen.plaats', {'i': i + 1, 'text': item.text}),
                excludeSemantics: true,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 3),
                    constraints: const BoxConstraints(minHeight: 50),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 13,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: line,
                        width: feedback == null ? 1 : 2,
                      ),
                      boxShadow: [
                        BoxShadow(color: line, offset: const Offset(0, 3)),
                      ],
                    ),
                    child: Row(
                      children: [
                        _badge(
                          text: '${i + 1}',
                          fill: AppTheme.rule,
                          ink: AppTheme.ink,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            item.text,
                            style: AppTheme.body.copyWith(
                              height: 1.3,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.ink,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        if (feedback == null)
                          LucideIcon(
                            LucideIcons.gripHorizontal,
                            size: 18,
                            color: AppTheme.inkFaint,
                          )
                        else
                          _badge(
                            icon: ok ? LucideIcons.check : LucideIcons.x,
                            fill: ok
                                ? AppTheme.positiveFill
                                : AppTheme.lightDestructive,
                          ),
                      ],
                    ),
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
    return AppTile(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
      onTap: _busy
          ? null
          : () {
              setState(() => _choice = option.id);
              _answer(option.id);
            },
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          LucideIcon(
            option.id == 'true' ? LucideIcons.check : LucideIcons.x,
            size: 28,
            color: AppTheme.tealStrong,
            strokeWidth: 2.6,
          ),
          const SizedBox(height: 6),
          Text(option.text, style: AppTheme.h3),
        ],
      ),
    );
  }

  Widget _verdict(LearnSession session, _Turn turn, LearnFeedback feedback) {
    final ex = turn.exercise;
    final text = [
      feedback.explanation,
      if (feedback.reference case final reference?) refLabel(reference),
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
          : LearnButton(
              label: tr('learn.round_screen.lees-het-vers'),
              kind: LearnBtnKind.secondary,
              size: AppButtonSize.small,
              expand: false,
              leadingWidget: LucideIcon(
                LucideIcons.bookOpen,
                size: 16,
                color: AppTheme.ink,
              ),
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
            ),
      note: feedback.correct || session.kind == 'test'
          ? null
          // A requeued one comes back in this round: nothing to announce.
          : _requeues(session) && !turn.retry
          ? null
          : tr('learn.round_screen.deze-vraag-komt-morgen-terug'),
      report: _report(session, turn, feedback),
      buttonLabel: tr('learn.round_screen.doorgaan'),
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
    // i18n-off: this goes to the team, not to the reader.
    final kind = switch (session.kind) {
      'lesson' => 'Lesquiz',
      'practice' => 'Oefenronde',
      'test' => testTitle,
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
    // i18n-on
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
    style: AppTheme.h1,
  );

  Widget _end(LearnResult result) {
    final wrong = result.total - result.score;
    LearnMedallion medal(String icon) =>
        LearnMedallion(_mark(icon), spring: true);
    Widget note(String text) => LearnCard(
      child: Text(text, style: AppTheme.body),
    );

    if (result.kind == 'lesson') {
      return LearnCentered(
        foot: [
          LearnButton(
            label: tr('learn.round_screen.nog-een-keer'),
            leading: Icons.replay_rounded,
            kind: LearnBtnKind.text,
            onPressed: _start,
          ),
        ],
        children: [
          medal(LucideIcons.check),
          _title(wrong == 0 ? tr('learn.round_screen.alles-goed') : tr('learn.round_screen.quiz-klaar')),
          LearnTiles([
            LearnTile(
              value: '${result.score}/${result.total}',
              label: tr('learn.round_screen.goed'),
              accent: true,
            ),
          ]),
          if (wrong > 0)
            note(
              tr('learn.round_screen.in-je-herhaling', {'n1Vraag': wrong == 1 ? tr('learn.round_screen.1-vraag-komt-morgen-terug') : tr('learn.round_screen.vragen-komen-morgen-terug', {'wrong': wrong})}),
            ),
        ],
      );
    }
    if (result.kind == 'review') {
      return LearnCentered(
        foot: [
          LearnButton(
            label: tr('learn.round_screen.terug-naar-mijn-pad'),
            trailing: Icons.arrow_forward_rounded,
            onPressed: _leave,
          ),
          if (_moreDue > 0)
            LearnButton(
              label: tr('learn.round_screen.nog-een-ronde'),
              leading: Icons.replay_rounded,
              kind: LearnBtnKind.secondary,
              onPressed: _start,
            ),
        ],
        children: [
          medal(LucideIcons.refreshCw),
          _title(tr('learn.round_screen.herhaling-klaar')),
          _muted(
            tr('learn.round_screen.wat-je-goed-had-zie-je'),
          ),
        ],
      );
    }
    if (result.kind == 'test' && !result.passed) {
      return LearnCentered(
        foot: [
          LearnButton(
            label: tr('learn.round_screen.opnieuw-proberen'),
            leading: Icons.replay_rounded,
            onPressed: _start,
          ),
          LearnButton(
            label: tr('learn.round_screen.terug-naar-mijn-pad'),
            kind: LearnBtnKind.text,
            onPressed: _leave,
          ),
        ],
        children: [
          medal(LucideIcons.crown),
          _title(tr('learn.round_screen.nog-net-niet')),
          LearnTiles([
            LearnTile(
              value: '${result.score}/${result.total}',
              label: tr('learn.round_screen.goed'),
              accent: true,
            ),
            LearnTile(value: '${result.passMark}', label: tr('learn.round_screen.nodig')),
          ]),
          note(
            tr('learn.round_screen.je-fouten-komen-terug-in-je'),
          ),
          if (_error != null) _errorLine,
        ],
      );
    }
    final test = result.kind == 'test';
    return LearnCentered(
      foot: [
        LearnButton(
          label: tr('learn.round_screen.verder'),
          trailing: Icons.arrow_forward_rounded,
          onPressed: _leave,
        ),
      ],
      children: [
        medal(test ? LucideIcons.crown : LucideIcons.brain),
        _title(test ? tr('learn.round_screen.deel-gehaald', {'reference': widget.reference}) : tr('learn.round_screen.goed-geoefend')),
        LearnTiles([
          if (test) ...[
            LearnTile(
              value: '${result.score}/${result.total}',
              label: tr('learn.round_screen.goed'),
              accent: true,
            ),
            LearnTile(value: '+${result.xp}', label: tr('learn.round_screen.xp')),
          ] else ...[
            LearnTile(value: '+${result.xp}', label: tr('learn.round_screen.xp')),
            LearnTile(
              value: '${result.score}/${result.total}',
              label: tr('learn.round_screen.goed'),
              accent: true,
            ),
            LearnTile(value: '${result.xpTotal}', label: tr('learn.round_screen.xp-totaal')),
          ],
        ]),
        if (test && result.openedTitle != null)
          LearnCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                LearnEyebrow(tr('learn.round_screen.nu-open')),
                const SizedBox(height: 2),
                Text(result.openedTitle!, style: AppTheme.h3),
                Text(result.openedSubtitle ?? '', style: AppTheme.meta),
              ],
            ),
          ),
        if (!test && wrong > 0)
          note(
            tr('learn.round_screen.in-je-herhaling', {'n1Vraag': wrong == 1 ? tr('learn.round_screen.1-vraag-komt-morgen-terug') : tr('learn.round_screen.vragen-komen-morgen-terug', {'wrong': wrong})}),
          ),
      ],
    );
  }
}
