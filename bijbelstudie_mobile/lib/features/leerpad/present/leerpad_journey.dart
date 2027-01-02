import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/lucide_icon.dart';
import '../../../core/ui/pressable.dart';
import '../../feedback/present/question_report.dart';
import '../../learn/present/answer_feedback.dart';
import '../../learn/present/learn_ui.dart';
import '../domain/leerpad_models.dart';
import 'leerpad_map.dart';
import 'leerpad_questions.dart';
import 'leerpad_reader_panel.dart';
import 'leerpad_widgets.dart';
import '../../../i18n/i18n.dart';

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
    this.initialPicked = const {},
    this.onPlace,
  });

  final JourneyStep step;
  final String book;
  final int chapter;
  final VoidCallback onDone;

  /// Only for a report about one of the questions.
  final String? studyId;
  final int? day;

  /// Where the reader left off, when the lesson was begun before.
  final int initialScene;
  final int initialBeats;

  /// What was picked then, by "scene.beat".
  final Map<String, int> initialPicked;

  /// Told after every step, so the lesson can keep the place.
  final void Function(int scene, int beats, Map<String, int> picked)? onPlace;

  @override
  State<JourneyView> createState() => _JourneyViewState();
}

class _JourneyViewState extends State<JourneyView> {
  final _scroll = ScrollController();
  late int _scene = widget.initialScene.clamp(0, _scenes.length - 1);
  late int _beats = widget.initialBeats.clamp(1, _now.beats.length);

  /// What was picked, by "scene.beat".
  late final _picked = {...widget.initialPicked};

  List<LeerpadScene> get _scenes => widget.step.scenes;
  LeerpadScene get _now => _scenes[_scene];
  bool get _waiting =>
      _now.beats[_beats - 1] is AskBeat &&
      !_picked.containsKey('$_scene.${_beats - 1}');

  @override
  void initState() {
    super.initState();
    // Back in the middle of a scene: what was read last is at the bottom.
    if (_beats > 1) _toEnd(still: true);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _place() => widget.onPlace?.call(_scene, _beats, {..._picked});

  void _toEnd({bool still = false}) =>
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_scroll.hasClients) return;
        final end = _scroll.position.maxScrollExtent;
        if (still || MediaQuery.disableAnimationsOf(context)) {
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
      _place();
    } else if (_scene < _scenes.length - 1) {
      setState(() {
        _scene++;
        _beats = 1;
      });
      if (_scroll.hasClients) _scroll.jumpTo(0);
      _place();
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
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 16),
              children: [
                LesEyebrow(refLabel(_now.ref)),
                const SizedBox(height: 2),
                Text(_now.title, style: LesText.question),
                const SizedBox(height: 10),
                _picture(walked),
                for (var i = 0; i < _beats; i++)
                  _Appear(
                    key: ValueKey('$_scene.$i'),
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 11),
                      child: _beat(_now.beats[i], '$_scene.$i'),
                    ),
                  ),
                const LessonPanelRoom(),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
          child: LearnButton(
            label: _waiting
                ? tr('leerpad.leerpad_journey.kies-eerst-een-antwoord')
                : !sceneDone
                ? tr('leerpad.leerpad_journey.verder')
                : last
                ? tr('leerpad.leerpad_journey.verhaal-uit')
                : tr('leerpad.leerpad_journey.naar', {'title': _scenes[_scene + 1].title}),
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
    final height = (MediaQuery.sizeOf(context).height * 0.285).clamp(
      many ? 220.0 : 170.0,
      240.0,
    );
    final map = Container(
      height: height,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(16)),
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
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
      padding: const EdgeInsets.only(bottom: 14),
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
    // i18n-off: this goes to the team, not to the reader.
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
    // i18n-on
      ],
      question: beat.q,
      options: beat.options,
      correct: beat.options[beat.answer],
      picked: picked == null ? null : beat.options[picked],
      explanation: beat.reply,
    );
  }

  Widget _beat(LeerpadBeat beat, String key) => switch (beat) {
    TextBeat b => Text(b.text, style: LesText.p.copyWith(color: AppTheme.ink)),
    VerseBeat b => PassageCard(
      passage: b.passage,
      padding: const EdgeInsets.fromLTRB(15, 4, 15, 13),
    ),
    AskBeat b => _Ask(
      beat: b,
      picked: _picked[key],
      report: _report(b, _picked[key]),
      onPick: (i) {
        answerFeel(i == b.answer);
        setState(() => _picked[key] = i);
        _toEnd();
        _place();
      },
    ),
  };
}

/// The scenes as stops on a road: thin line icons in small rings of one size.
/// What is behind you is filled with a check, where you are is outlined in
/// green, the rest is grey.
class _Trail extends StatelessWidget {
  const _Trail({required this.scenes, required this.current});

  final List<LeerpadScene> scenes;
  final int current;

  static const _stop = 28.0;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final still = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      label: tr('leerpad.leerpad_journey.deel-van', {'current': current + 1, 'scenes': scenes.length}),
      excludeSemantics: true,
      child: Container(
        height: 48,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(
          children: [
            for (var i = 0; i < scenes.length; i++) ...[
              if (i > 0)
                Expanded(
                  child: AnimatedContainer(
                    duration: Duration(milliseconds: still ? 0 : 400),
                    height: 2,
                    margin: const EdgeInsets.symmetric(horizontal: 6),
                    decoration: BoxDecoration(
                      color: i <= current ? AppTheme.teal : AppTheme.rule,
                      borderRadius: BorderRadius.circular(9),
                    ),
                  ),
                ),
              AnimatedContainer(
                duration: Duration(milliseconds: still ? 0 : 300),
                width: _stop,
                height: _stop,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: i < current ? AppTheme.teal : AppTheme.surface,
                  border: Border.all(
                    color: i <= current ? AppTheme.teal : AppTheme.ruleStrong,
                    width: i == current ? 1.75 : 1,
                  ),
                ),
                child: LucideIcon(
                  i < current ? LucideIcons.check : leerpadIcon(scenes[i].icon),
                  size: 14,
                  strokeWidth: i < current ? 2.5 : 1.75,
                  color: i < current
                      ? Colors.white
                      : i == current
                      ? AppTheme.tealStrong
                      : AppTheme.inkFaint,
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
    final picked = this.picked;
    final right = picked == beat.answer;
    return LearnCard(
      padding: const EdgeInsets.fromLTRB(14, 13, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(beat.q, style: LesText.strong.copyWith(fontSize: 16)),
          const SizedBox(height: 10),
          for (var i = 0; i < beat.options.length; i++)
            Padding(
              padding: EdgeInsets.only(
                bottom: i == beat.options.length - 1 ? 0 : 6,
              ),
              child: AnswerOption(
                place: i,
                text: beat.options[i],
                picked: i == picked,
                right: i == beat.answer,
                checked: picked != null,
                minHeight: 46,
                // [answerFeel] already answers the tap.
                tick: false,
                onTap: () => onPick(i),
              ),
            ),
          if (picked != null) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                LesMark(right: right),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    right ? tr('leerpad.leerpad_journey.goed') : tr('leerpad.leerpad_journey.net-niet'),
                    style: LesText.strong.copyWith(
                      fontSize: 16,
                      color: right ? AppTheme.positiveInk : AppTheme.danger,
                    ),
                  ),
                ),
                QuestionFlagButton(report: report),
              ],
            ),
            const SizedBox(height: 4),
            Text(beat.reply, style: LesText.p),
          ],
        ],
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
