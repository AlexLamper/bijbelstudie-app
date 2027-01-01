import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/sound/app_sound.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/lucide_icon.dart';
import '../../feedback/present/question_report.dart';
import 'learn_ui.dart';
import 'streak_flame.dart';
import '../../../core/ui/haptics.dart';
import '../../../i18n/i18n.dart';

/// How an answer lands, the same in the interactive lessons, the practice
/// rounds, the part tests and the herhaling: a sound, a vibration, and a panel
/// that rises from the bottom with the verdict and the way on.

/// Right answers in a row before the panel makes something of it.
const answerComboFrom = 3;

/// Sound and vibration for a checked answer: one firm tick for right, two
/// short heavy ones for wrong, so the two can be told apart without looking.
/// [combo] is how many were right in a row, this one included.
void answerFeel(bool correct, {int combo = 0}) {
  final hot = correct && combo >= answerComboFrom;
  AppSound.play(hot ? AppSfx.combo : (correct ? AppSfx.correct : AppSfx.wrong));
  if (correct) {
    unawaited(Haptics.mediumImpact());
    if (hot) {
      Timer(
        const Duration(milliseconds: 120),
        () => unawaited(Haptics.lightImpact()),
      );
    }
    return;
  }
  unawaited(Haptics.heavyImpact());
  Timer(
    const Duration(milliseconds: 110),
    () => unawaited(Haptics.heavyImpact()),
  );
}

/// Where a question puts its "Controleer": in the screen's own foot, at the
/// spot the verdict panel rises from. Without one above it, a question draws
/// the button itself.
class CheckSlot extends InheritedWidget {
  const CheckSlot({super.key, required this.action, required super.child});

  /// The check of the question on screen; null while it is not complete.
  final ValueNotifier<VoidCallback?> action;

  static ValueNotifier<VoidCallback?>? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CheckSlot>()?.action;

  @override
  bool updateShouldNotify(CheckSlot old) => old.action != action;
}

final _praise = [
  tr('learn.answer_feedback.goed-zo'),
  tr('learn.answer_feedback.helemaal-goed'),
  tr('learn.answer_feedback.mooi'),
  tr('learn.answer_feedback.precies'),
  tr('learn.answer_feedback.sterk'),
  tr('learn.answer_feedback.uitstekend'),
];
final _comfort = [tr('learn.answer_feedback.net-niet'), tr('learn.answer_feedback.nog-niet-goed'), tr('learn.answer_feedback.bijna'), tr('learn.answer_feedback.helaas')];

/// The verdict, full width at the bottom of the screen, with "Doorgaan" in it.
class AnswerPanel extends StatelessWidget {
  const AnswerPanel({
    super.key,
    required this.correct,
    required this.seed,
    required this.buttonLabel,
    required this.onNext,
    this.combo = 0,
    this.rightAnswer,
    this.explanation,
    this.link,
    this.note,
    this.report,
  });

  final bool correct;

  /// Picks the headline: another question gives another one, a rebuild does
  /// not.
  final int seed;
  final int combo;

  /// What it should have been, named in full after a wrong answer.
  final String? rightAnswer;
  final String? explanation;
  final Widget? link;

  /// "Deze vraag komt morgen terug."
  final String? note;

  /// What the flag sends; without it there is no flag.
  final QuestionReport? report;
  final String buttonLabel;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final still = MediaQuery.disableAnimationsOf(context);
    final words = correct ? _praise : _comfort;
    final explanation = this.explanation?.trim() ?? '';

    final panel = Container(
      width: double.infinity,
      decoration: BoxDecoration(
        // A wrong answer stays on the app's own white: the mark says enough.
        color: correct
            ? Color.alphaBlend(AppTheme.positiveTint, AppTheme.surface)
            : AppTheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1F111827),
            blurRadius: 24,
            offset: Offset(0, -4),
          ),
        ],
      ),
      // The tint runs on under the home indicator; the button stays above it.
      padding: EdgeInsets.fromLTRB(
        20,
        16,
        20,
        16 + MediaQuery.paddingOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _VerdictMark(
                correct: correct,
                colour: correct
                    ? AppTheme.positiveFill
                    : AppTheme.lightDestructive,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  words[seed.abs() % words.length],
                  style: AppTheme.h1.copyWith(
                    fontSize: 20,
                    height: 1.25,
                    color: correct ? AppTheme.positiveInk : AppTheme.danger,
                  ),
                ),
              ),
              if (correct && combo >= answerComboFrom) _Combo(combo),
              if (report != null)
                Transform.translate(
                  offset: const Offset(8, 0),
                  child: QuestionFlagButton(report: report!),
                ),
            ],
          ),
          // A long explanation scrolls here, so the button never leaves the
          // screen and the answers above stay in sight.
          ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.3,
            ),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!correct && rightAnswer != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      tr('learn.answer_feedback.goede-antwoord'),
                      style: AppTheme.small.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      rightAnswer!,
                      style: AppTheme.h3.copyWith(fontSize: 15),
                    ),
                  ],
                  if (explanation.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      explanation,
                      style: AppTheme.body.copyWith(
                        fontSize: 15,
                        height: 1.5,
                        color: AppTheme.ink,
                      ),
                    ),
                  ],
                  if (link != null) ...[const SizedBox(height: 10), link!],
                  if (note != null) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        LucideIcon(
                          LucideIcons.rotateCcw,
                          size: 15,
                          color: AppTheme.inkMuted,
                        ),
                        const SizedBox(width: 6),
                        Expanded(child: Text(note!, style: AppTheme.small)),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          LearnButton(
            label: buttonLabel,
            trailing: Icons.arrow_forward_rounded,
            onPressed: onNext,
          ),
        ],
      ),
    );

    return Semantics(
      liveRegion: true,
      child: still
          ? panel
          : TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 320),
              curve: const Cubic(.33, 1, .68, 1),
              // Not clipped: the shadow falls on the question above it.
              builder: (_, t, child) => Align(
                alignment: Alignment.topCenter,
                heightFactor: t,
                child: child,
              ),
              child: panel,
            ),
    );
  }
}

/// The round mark: springs in, and a right one throws a few sparks.
class _VerdictMark extends StatelessWidget {
  const _VerdictMark({required this.correct, required this.colour});

  final bool correct;
  final Color colour;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 720),
      builder: (_, t, child) => CustomPaint(
        painter: correct
            ? _Sparks(t, const [
                AppTheme.lightPositive,
                AppTheme.lightTeal,
                AppTheme.lightFlame,
              ])
            : null,
        child: Transform.scale(
          scale: const LearnSpring().transform(t),
          child: child,
        ),
      ),
      child: Container(
        width: 38,
        height: 38,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: colour, shape: BoxShape.circle),
        child: LucideIcon(
          correct ? LucideIcons.check : LucideIcons.x,
          size: 23,
          color: Colors.white,
          strokeWidth: 3,
        ),
      ),
    );
  }
}

class _Sparks extends CustomPainter {
  const _Sparks(this.t, this.colours);

  final double t;
  final List<Color> colours;

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0 || t >= 1) return;
    final centre = size.center(Offset.zero);
    final out = Curves.easeOutCubic.transform(t);
    for (var i = 0; i < 9; i++) {
      final angle = i * 2 * math.pi / 9 - math.pi / 2;
      final reach = size.width / 2 + (i.isEven ? 20 : 13) * out;
      canvas.drawCircle(
        centre + Offset(math.cos(angle), math.sin(angle)) * reach,
        (i.isEven ? 3.2 : 2.4) * (1 - t),
        Paint()..color = colours[i % colours.length],
      );
    }
  }

  @override
  bool shouldRepaint(_Sparks old) => old.t != t;
}

/// "5 op rij", with the flame the app already uses for a streak.
class _Combo extends StatelessWidget {
  const _Combo(this.count);

  final int count;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 900),
      // .225 s after the mark.
      curve: const Interval(0.25, 1, curve: LearnSpring()),
      builder: (_, t, child) => Transform.scale(scale: t, child: child),
      child: Container(
        padding: const EdgeInsets.fromLTRB(7, 5, 11, 5),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(99),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const StreakFlame(size: 19),
            const SizedBox(width: 4),
            Text(
              tr('learn.answer_feedback.op-rij', {'count': count}),
              style: AppTheme.body.copyWith(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppTheme.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Shakes its child when [wrong] turns true, the way a head says no.
class WrongShake extends StatelessWidget {
  const WrongShake({super.key, required this.wrong, required this.child});

  final bool wrong;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(end: wrong ? 1 : 0),
      duration: wrong && !MediaQuery.disableAnimationsOf(context)
          ? const Duration(milliseconds: 420)
          : Duration.zero,
      builder: (_, t, child) => Transform.translate(
        offset: Offset(math.sin(t * math.pi * 6) * 7 * (1 - t), 0),
        child: child,
      ),
      child: child,
    );
  }
}
