import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/sound/app_sound.dart';
import '../../../core/theme/app_theme.dart';
import '../../feedback/present/question_report.dart';
import 'learn_ui.dart';
import '../../../core/ui/haptics.dart';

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

const _praise = [
  'Goed zo!',
  'Helemaal goed!',
  'Mooi!',
  'Precies!',
  'Sterk!',
  'Uitstekend!',
];
const _comfort = ['Net niet', 'Nog niet goed', 'Bijna', 'Helaas'];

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
    final colour = correct ? AppTheme.positive : AppTheme.destructive;
    // The app's red is made for a light ground; as text on the dark tint it
    // needs lifting to stay readable.
    final dark = AppTheme.paper.computeLuminance() < 0.3;
    final ink = dark && !correct
        ? Color.lerp(colour, Colors.white, 0.55)!
        : colour;
    final words = correct ? _praise : _comfort;
    final explanation = this.explanation?.trim() ?? '';
    final body = AppTheme.bodyLead.copyWith(
      fontSize: 15,
      height: 1.45,
      color: AppTheme.ink,
    );

    final panel = Container(
      width: double.infinity,
      decoration: BoxDecoration(
        // A wrong answer stays on the app's own white: a red ground is harsh
        // and sits badly on the grey behind it. The mark says enough.
        color: correct ? AppTheme.positiveTint : AppTheme.surface,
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
        18,
        20,
        16 + MediaQuery.paddingOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _VerdictMark(correct: correct, colour: colour),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  words[seed.abs() % words.length],
                  style: AppTheme.screenTitle.copyWith(
                    fontSize: 21,
                    height: 1.2,
                    color: ink,
                  ),
                ),
              ),
              if (correct && combo >= answerComboFrom) _Combo(combo),
              if (report != null) QuestionFlagButton(report: report!),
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
                    const SizedBox(height: 12),
                    Text(
                      'Goede antwoord',
                      style: AppTheme.caption.copyWith(
                        color: AppTheme.inkMuted,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      rightAnswer!,
                      style: AppTheme.bodyStrong.copyWith(
                        fontSize: 16,
                        height: 1.35,
                      ),
                    ),
                  ],
                  if (explanation.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(explanation, style: body),
                  ],
                  if (link != null) ...[const SizedBox(height: 10), link!],
                  if (note != null) ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Icon(
                          Icons.replay_rounded,
                          size: 16,
                          color: AppTheme.inkMuted,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            note!,
                            style: AppTheme.caption.copyWith(
                              color: AppTheme.inkMuted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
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
              curve: Curves.easeOutCubic,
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
            ? _Sparks(t, [AppTheme.positive, AppTheme.teal, AppTheme.flame])
            : null,
        child: Transform.scale(
          scale: Curves.elasticOut.transform(t).clamp(0.0, 1.3),
          child: child,
        ),
      ),
      child: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(color: colour, shape: BoxShape.circle),
        child: Icon(
          correct ? Icons.check_rounded : Icons.close_rounded,
          size: 27,
          color: Colors.white,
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
      curve: const Interval(0.25, 1, curve: Curves.elasticOut),
      builder: (_, t, child) => Transform.scale(scale: t, child: child),
      child: Container(
        padding: const EdgeInsets.fromLTRB(8, 6, 12, 6),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(99),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.local_fire_department, size: 18, color: AppTheme.flame),
            const SizedBox(width: 4),
            Text(
              '$count op rij',
              style: AppTheme.bodyStrong.copyWith(fontWeight: FontWeight.w700),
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
