import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../feedback/data/review_prompt.dart';
import '../../../learn/present/learn_ui.dart';
import '../../../learn/present/round_screen.dart';
import 'lesson_providers.dart';
import '../../../../i18n/i18n.dart';

/// The quiz step of a lesson: the same exercises and the same feel as the
/// practice rounds and the part test on the path. The lesson's foot can always
/// skip it.
class LessonQuizStep extends ConsumerStatefulWidget {
  const LessonQuizStep({
    super.key,
    required this.lessonRef,
    required this.score,
    required this.total,
    required this.onDone,
  });

  final LessonRef lessonRef;

  /// The score from an earlier go, or null when there is none.
  final int? score;
  final int? total;

  final void Function(int score, int total) onDone;

  @override
  ConsumerState<LessonQuizStep> createState() => _LessonQuizStepState();
}

class _LessonQuizStepState extends ConsumerState<LessonQuizStep> {
  /// Decided once, on arriving: a quiz finished just now keeps its own end
  /// screen.
  late bool _done = widget.score != null && widget.total != null;

  void _finished(int score, int total) {
    widget.onDone(score, total);
    // A passed quiz counts towards the rating gate. Recorded only; the native
    // sheet is fired later, on a calm screen.
    if (total > 0 && score / total >= ReviewPromptThresholds.quizPassRatio) {
      unawaited(
        ref
            .read(reviewPromptProvider.notifier)
            .recordSuccess(ReviewSignal.quizPassed),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    if (_done) {
      return LearnCentered(
        foot: [
          LearnButton(
            label: tr('study.lesson.step_quiz.nog-een-keer'),
            kind: LearnBtnKind.secondary,
            onPressed: () => setState(() => _done = false),
          ),
        ],
        children: [
          Text(
            tr('study.lesson.step_quiz.quiz-gemaakt'),
            textAlign: TextAlign.center,
            style: AppTheme.screenTitle.copyWith(fontSize: 26),
          ),
          LearnTiles([
            LearnTile(
              value: '${widget.score}/${widget.total}',
              label: tr('study.lesson.step_quiz.goed'),
              accent: true,
            ),
          ]),
        ],
      );
    }
    return RoundScreen(
      kind: 'lesson',
      studyId: widget.lessonRef.studyId,
      reference: widget.lessonRef.day,
      onDone: _finished,
    );
  }
}
