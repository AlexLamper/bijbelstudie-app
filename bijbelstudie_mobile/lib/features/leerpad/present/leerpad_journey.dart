import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/pressable.dart';
import '../../feedback/present/question_report.dart';
import '../../learn/present/answer_feedback.dart';
import '../../learn/present/learn_ui.dart';
import '../domain/leerpad_models.dart';
import 'leerpad_map.dart';
import 'leerpad_widgets.dart';

/// The chapter as a walk. The map on top travels along; below it the scene
/// unfolds one beat per tap, with now and then a question back at the reader.
class JourneyView extends StatefulWidget {
  const JourneyView({
    super.key,
    required this.step,
    required this.book,
    required this.chapter,
    required this.onDone,
    this.studyId,
    this.day,
    this.initialScene = 0,
    this.initialBeats = 1,
  });

  final JourneyStep step;
  final String book;
  final int chapter;
  final VoidCallback onDone;

  /// Only for a report about one of the questions.
  final String? studyId;
  final int? day;

  @visibleForTesting
  final int initialScene;
  @visibleForTesting
  final int initialBeats;

  @override
  State<JourneyView> createState() => _JourneyViewState();
}

class _JourneyViewState extends State<JourneyView> {
  final _scroll = ScrollController();
  late int _scene = widget.initialScene;
  late int _beats = widget.initialBeats;

  /// What was picked, by "scene.beat".
  final _picked = <String, int>{};

  List<LeerpadScene> get _scenes => widget.step.scenes;
  LeerpadScene get _now => _scenes[_scene];
  bool get _waiting =>
      _now.beats[_beats - 1] is AskBeat &&
      !_picked.containsKey('$_scene.${_beats - 1}');

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _toEnd() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!_scroll.hasClients) return;
    final end = _scroll.position.maxScrollExtent;
    if (MediaQuery.disableAnimationsOf(context)) {
      _scroll.jumpTo(end);
    } else {
      _scroll.animateTo(
        end,
        duration: const Duration(milliseconds: 380),
        curve: Curves.easeOutCubic,
      );
    }
  });

  void _advance() {
    if (_waiting) return;
    if (_beats < _now.beats.length) {
      setState(() => _beats++);
      _toEnd();
    } else if (_scene < _scenes.length - 1) {
      setState(() {
        _scene++;
        _beats = 1;
      });
      if (_scroll.hasClients) _scroll.jumpTo(0);
    } else {
      widget.onDone();
    }
  }

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final sceneDone = _beats >= _now.beats.length;
    final last = _scene == _scenes.length - 1;
    final walked = [
      for (var i = 0; i <= _scene; i++)
        if (_scenes[i].place != null) _scenes[i].place!,
    ];
    return Column(
      children: [
        _Trail(scenes: _scenes, current: _scene),
        Expanded(
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: _waiting || sceneDone ? null : AppHaptics.tap(_advance),
            child: ListView(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
              children: [
                LearnEyebrow(_now.ref),
                const SizedBox(height: 4),
                Text(
                  _now.title,
                  style: AppTheme.screenTitle.copyWith(
                    fontSize: 23,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 14),
                _picture(walked),
                for (var i = 0; i < _beats; i++)
                  _Appear(
                    key: ValueKey('$_scene.$i'),
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: _beat(_now.beats[i], '$_scene.$i'),
                    ),
                  ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
          child: LearnButton(
            label: _waiting
                ? 'Kies eerst een antwoord'
                : !sceneDone
                ? 'Verder'
                : last
                ? 'Verhaal uit'
                : 'Naar: ${_scenes[_scene + 1].title}',
            kind: _waiting ? LearnBtnKind.off : LearnBtnKind.primary,
            trailing: _waiting ? null : Icons.arrow_forward_rounded,
            onPressed: _waiting ? null : _advance,
          ),
        ),
      ],
    );
  }

  /// One picture per scene at most: the map when the story travels, the
  /// photograph when seeing the place helps, or nothing.
  Widget _picture(List<String> walked) {
    final place = _now.place;
    if (place == null || _now.visual == SceneVisual.none) {
      return const SizedBox.shrink();
    }
    // Several places at once need the room to stay apart.
    final many = _now.mapPlaces.length > 1;
    final height = (MediaQuery.sizeOf(context).height * (many ? 0.42 : 0.27))
        .clamp(many ? 300.0 : 170.0, many ? 370.0 : 240.0);
    final map = Container(
      height: height,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.rule),
      ),
      child: JourneyMap(
        key: ValueKey('map$_scene'),
        walked: walked,
        others: _now.mapPlaces,
        book: widget.book,
        chapter: widget.chapter,
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: _now.visual == SceneVisual.photo
          ? PlacePhoto(
              key: ValueKey('photo$_scene'),
              book: widget.book,
              chapter: widget.chapter,
              place: place,
              height: height,
              orElse: map,
            )
          : map,
    );
  }

  QuestionReport _report(AskBeat beat, int? picked) {
    final number = _now.beats.indexOf(beat) + 1;
    final study = widget.studyId ?? widget.book;
    final day = widget.day == null ? '' : 'dag ${widget.day}, ';
    return QuestionReport(
      page:
          'app - verhaallijn - $study - ${day}hoofdstuk ${widget.chapter} - '
          'deel ${_scene + 1}',
      location: [
        'Studie: $study (${widget.book})',
        'Les: ${day}hoofdstuk ${widget.chapter}, verhaallijn',
        'Deel ${_scene + 1} van ${_scenes.length}: ${_now.title} (${_now.ref})',
        'Tussenvraag, stap $number van dit deel',
      ],
      question: beat.q,
      options: beat.options,
      correct: beat.options[beat.answer],
      picked: picked == null ? null : beat.options[picked],
      explanation: beat.reply,
    );
  }

  Widget _beat(LeerpadBeat beat, String key) => switch (beat) {
    TextBeat b => Text(
      b.text,
      style: AppTheme.bodyLead.copyWith(
        fontSize: 17,
        height: 1.55,
        color: AppTheme.ink,
      ),
    ),
    VerseBeat b => PassageCard(passage: b.passage),
    AskBeat b => _Ask(
      beat: b,
      picked: _picked[key],
      report: _report(b, _picked[key]),
      onPick: (i) {
        answerFeel(i == b.answer);
        setState(() => _picked[key] = i);
        _toEnd();
      },
    ),
  };
}

/// The scenes as stops on a road.
class _Trail extends StatelessWidget {
  const _Trail({required this.scenes, required this.current});

  final List<LeerpadScene> scenes;
  final int current;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Semantics(
      label: 'Deel ${current + 1} van ${scenes.length}',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
        child: Row(
          children: [
            for (var i = 0; i < scenes.length; i++) ...[
              if (i > 0)
                Expanded(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 400),
                    height: 3,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    decoration: BoxDecoration(
                      color: i <= current ? AppTheme.teal : AppTheme.rule,
                      borderRadius: BorderRadius.circular(9),
                    ),
                  ),
                ),
              AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                width: i == current ? 38 : 28,
                height: i == current ? 38 : 28,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: i <= current ? AppTheme.teal : AppTheme.surface,
                  border: Border.all(
                    color: i <= current ? AppTheme.teal : AppTheme.ruleStrong,
                    width: 1.5,
                  ),
                ),
                child: Icon(
                  i < current
                      ? Icons.check_rounded
                      : leerpadIcon(scenes[i].icon),
                  size: i == current ? 20 : 15,
                  color: i <= current ? Colors.white : AppTheme.inkFaint,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Ask extends StatelessWidget {
  const _Ask({
    required this.beat,
    required this.picked,
    required this.onPick,
    required this.report,
  });

  final AskBeat beat;
  final int? picked;
  final ValueChanged<int> onPick;
  final QuestionReport report;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return LearnCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(beat.q, style: AppTheme.bodyStrong.copyWith(fontSize: 16)),
          const SizedBox(height: 12),
          for (var i = 0; i < beat.options.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _option(i),
            ),
          if (picked != null) ...[
            const SizedBox(height: 4),
            Row(
              children: [
                Icon(
                  picked == beat.answer
                      ? Icons.check_circle_rounded
                      : Icons.cancel_rounded,
                  size: 20,
                  color: picked == beat.answer
                      ? AppTheme.positive
                      : AppTheme.destructive,
                ),
                const SizedBox(width: 8),
                Text(
                  picked == beat.answer ? 'Goed!' : 'Net niet',
                  style: AppTheme.bodyStrong.copyWith(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: picked == beat.answer
                        ? AppTheme.positive
                        : AppTheme.destructive,
                  ),
                ),
                const Spacer(),
                QuestionFlagButton(report: report),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              beat.reply,
              style: AppTheme.bodyLead.copyWith(
                fontSize: 15,
                color: AppTheme.inkMuted,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _option(int i) {
    final done = picked != null;
    final right = done && i == beat.answer;
    final mine = i == picked;
    return Pressable(
      enabled: !done,
      scale: 0.98,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: done ? null : () => onPick(i),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          decoration: BoxDecoration(
            color: right
                ? AppTheme.positiveTint
                : (done && mine ? AppTheme.destructiveTint : AppTheme.surface),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: right
                  ? AppTheme.positive
                  : (done && mine ? AppTheme.destructive : AppTheme.ruleStrong),
              width: right || mine ? 2 : 1,
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  beat.options[i],
                  style: AppTheme.bodyStrong.copyWith(
                    fontSize: 15,
                    color: done && !right && !mine
                        ? AppTheme.inkFaint
                        : AppTheme.ink,
                  ),
                ),
              ),
              if (right)
                Icon(Icons.check_rounded, size: 18, color: AppTheme.positive)
              else if (done && mine)
                Icon(
                  Icons.close_rounded,
                  size: 18,
                  color: AppTheme.destructive,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Slides a new beat in from below.
class _Appear extends StatelessWidget {
  const _Appear({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
      builder: (_, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, 18 * (1 - t)),
          child: child,
        ),
      ),
      child: child,
    );
  }
}
