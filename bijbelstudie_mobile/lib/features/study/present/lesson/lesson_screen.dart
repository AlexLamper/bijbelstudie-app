import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../learn/data/learn_repository.dart';
import '../../../learn/present/energy_screen.dart';
import '../../../../core/notifications/notification_scheduler.dart';
import '../../../../core/notifications/permission_moment.dart';
import '../../../../core/notifications/retention_store.dart';
import '../../../../core/sound/app_sound.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/ui/lucide_icon.dart';
import '../../../../core/ui/app_widgets.dart';
import '../../../../core/ui/skeleton.dart';
import '../../../ai/present/ai_assistant_pane.dart';
import '../../../leerpad/present/stop_lesson_sheet.dart';
import '../../../dashboard/data/dashboard_repository.dart';
import '../../../dashboard/present/dashboard_providers.dart';
import '../../../profile/present/reward_celebration.dart';
import '../../../feedback/data/review_prompt.dart';
import '../../../progress_tree/present/level_up_celebration.dart';
import '../../../progress_tree/present/progress_tree_providers.dart';
import '../../../settings/data/reading_settings.dart';
import '../../../studies/data/enrollment_models.dart';
import '../../../studies/data/enrollment_repository.dart';
import '../../../studies/present/studies_providers.dart';
import '../../data/chapter_study_repository.dart';
import '../../data/lesson_repository.dart';
import '../../domain/chapter_study_models.dart';
import '../../domain/lesson_models.dart';
import 'lesson_complete_card.dart';
import 'lesson_providers.dart';
import 'lesson_settings_sheet.dart';
import 'lesson_steps.dart';
import 'step_context.dart';
import 'step_depth.dart';
import 'step_quiz.dart';
import '../../../../i18n/i18n.dart';

/// One lesson, start to finish.
///
/// Full-screen and outside the tab shell on purpose: a lesson is a sitting, and
/// a bottom bar inviting you elsewhere works against that. The way out is the
/// X, which asks first if you are mid-lesson.
///
/// The server decides which steps exist ([LessonPayload.steps]) and this screen
/// renders them in that order - it never reorders, skips or adds one, and never
/// sends back a key the server did not define. That is why a study with no
/// authored intro simply opens on the first step the server did send.
///
/// Bijbelse context used to be the exception: a screen the client inserted
/// itself wherever it found photographs or a book summary to put on it. The
/// server owns that step now, so the rail, the counter and the Vorige/Volgende
/// walk are all just [LessonPayload.steps].
class LessonScreen extends ConsumerStatefulWidget {
  const LessonScreen({
    super.key,
    required this.studyId,
    required this.day,
    this.initialStep,
    this.chapter,
  });

  final String studyId;
  final int day;

  /// From `?stap=`, when resuming. Ignored when the lesson has no such step.
  final String? initialStep;

  /// Set for a single-chapter study ("Losse studie"), already loaded by
  /// [ChapterLessonScreen]. The lesson then comes from it rather than from the
  /// lessons endpoint, the header names the chapter, the navigator offers the
  /// neighbouring chapters, closing goes back to where the reader came from,
  /// and every write carries `entry: 'chapter'` so no resume cursor moves.
  final ChapterStudy? chapter;

  @override
  ConsumerState<LessonScreen> createState() => _LessonScreenState();
}

class _LessonScreenState extends ConsumerState<LessonScreen> {
  LessonCursor? _cursor;
  bool _busy = false;

  /// The commentary the Verdieping step shows. Seeded from the payload, then
  /// owned by the reader: it lives here rather than in the step so a pick
  /// survives walking to another step and back.
  String? _commentaryId;

  LessonRef get _ref => LessonRef(widget.studyId, widget.day);

  bool get _chapterMode => widget.chapter != null;

  /// `entry` on every write: `chapter` in chapter mode, absent otherwise.
  String? get _entry => _chapterMode ? 'chapter' : null;

  /// Seed the cursor from the saved state the first time both the lesson and
  /// its state have arrived.
  void _seed(LessonPayload lesson, LessonState state) {
    if (_cursor != null) return;

    // A finished lesson opened again starts a fresh run with a clean rail; an
    // unfinished one resumes where it was left. See [LessonCursor.seed].
    final cursor = LessonCursor.seed(
      lesson: lesson,
      state: state,
      initialStep: widget.initialStep,
    );
    _cursor = cursor;
    _commentaryId = lesson.commentaryId;

    // The translation every surface of this lesson reads from. Seeded in a
    // microtask because [_seed] runs from build and a provider must not be
    // written during one.
    Future.microtask(() {
      if (!mounted) return;
      ref
          .read(openLessonTranslationsProvider.notifier)
          .seed(view: cursor.viewTranslation, study: _studyTranslation);
    });

    // The website writes the cursor on open, not on first move, so "waar was
    // ik" is right even for a reader who opens a lesson and puts the phone
    // down. Fire and forget: a failed cursor write must not block the lesson.
    Future.microtask(() => _bestEffort(currentStep: cursor.step));

    // Opening a lesson reads its chapter, in both modes, exactly as the
    // website's StudyFlowShell records it: marked read and "verder lezen"
    // updated, but `awardXp: false`, because finishing the lesson already pays
    // for this reading and a chapter must never be paid twice.
    final passage = lesson.passage;
    Future.microtask(
      () => ref
          .read(dashboardRepositoryProvider)
          .recordRead(
            book: passage.book,
            chapter: passage.chapter,
            version: cursor.viewTranslation,
            awardXp: false,
          ),
    );
  }

  /// A write whose failure the reader should never see: the step they are on,
  /// the panel they opened, the translation they switched to. Losing one costs
  /// a little resumption accuracy, so it is not worth an error state.
  void _bestEffort({
    StudyStep? currentStep,
    StudyStep? completeStep,
    String? viewTranslation,
    String? depthPanel,
  }) {
    // Every caller has something to say in practice; an empty patch would only
    // cost a request.
    if (currentStep == null &&
        completeStep == null &&
        viewTranslation == null &&
        depthPanel == null) {
      return;
    }
    // A finished step moves the study's position, which is what tomorrow's
    // morning notification names; throttled, so a sitting costs a fetch or
    // two rather than one per step.
    final rescheduler = completeStep == null
        ? null
        : ref.read(notificationReschedulerProvider);
    unawaited(
      ref
          .read(lessonRepositoryProvider)
          .patch(
            widget.studyId,
            widget.day,
            currentStep: currentStep,
            completeStep: completeStep,
            viewTranslation: viewTranslation,
            depthPanel: depthPanel,
            entry: _entry,
          )
          .then(
            (_) => rescheduler?.requestReschedule(throttle: true),
            onError: (_, _) {},
          ),
    );
  }

  /// What the study itself is set to read, as far as this screen knows: the
  /// enrollment's translation, or - signed-out, or while the enrollment list
  /// is being refetched after a write - the reader's last one.
  String get _studyTranslation =>
      ref.read(studyEnrollmentProvider(widget.studyId))?.translation ??
      ref.read(readingSettingsProvider).lastVersionId;

  /// The one way the translation changes mid-lesson, from the chips on Lezen
  /// and from either picker in the settings sheet.
  ///
  /// [alsoStudy] carries the change into the enrollment as well; without it
  /// the pick is this lesson's alone, which is the point of the two sections
  /// in the sheet.
  void _setTranslation(String id, {bool alsoStudy = false}) {
    if (_cursor == null) return;
    setState(() => _cursor = _cursor!.copyWith(viewTranslation: id));
    final choices = ref.read(openLessonTranslationsProvider.notifier);
    if (alsoStudy) {
      choices.setStudy(id);
      unawaited(_updateStudyTranslation(id));
    } else {
      choices.setView(id);
    }
    _bestEffort(viewTranslation: id);
  }

  void _goToStep(StudyStep step) {
    setState(() => _cursor = _cursor!.copyWith(step: step));
    _bestEffort(currentStep: step);
  }

  /// A tap on the rail. Leaving a step that way counts it as done, exactly as
  /// Volgende does - otherwise the segment the reader was just on, lit only
  /// because it was current, goes grey the moment they tap away from it.
  void _jumpToStep(StudyStep step) {
    final cursor = _cursor!;
    if (step == cursor.step) return;
    setState(
      () => _cursor = cursor.copyWith(
        step: step,
        completed: {...cursor.completed, cursor.step},
      ),
    );
    _bestEffort(completeStep: cursor.step, currentStep: step);
  }

  Future<void> _next(LessonPayload lesson, List<StudyStep> steps) async {
    final cursor = _cursor!;
    final index = steps.indexOf(cursor.step);
    final isLast = index >= steps.length - 1;

    if (!isLast) {
      final next = steps[index + 1];
      setState(
        () => _cursor = cursor.copyWith(
          step: next,
          completed: {...cursor.completed, cursor.step},
        ),
      );
      AppSound.play(AppSfx.next);
      _bestEffort(completeStep: cursor.step, currentStep: next);
      return;
    }

    await _finish(lesson);
  }

  /// The completing write. Sent once, from the last step only - it is the
  /// branch that grants XP, keeps the reflection as a note and rolls the
  /// enrollment on.
  Future<void> _finish(LessonPayload lesson) async {
    final cursor = _cursor!;
    setState(() => _busy = true);
    try {
      final result = await ref
          .read(lessonRepositoryProvider)
          .complete(
            widget.studyId,
            widget.day,
            completeStep: cursor.step,
            reflectionText: cursor.reflectionText,
            entry: _entry,
          );

      // The catalogue, the detail screen and the dashboard all read these.
      unawaited(ref.read(treeStateProvider.notifier).refresh());
      ref.invalidate(serverStudyLessonsProvider);
      ref.invalidate(studyEnrollmentsProvider);
      // Moves the path on, also when it is waiting underneath this screen.
      ref.invalidate(learnStateProvider);
      if (_chapterMode) ref.invalidate(chapterStudyProvider);

      // Retention: mirror the completion locally, advance the server streak
      // (its only caller), and re-derive the notification ladder so any nudge
      // for "today" is cancelled now that today is done.
      final retention = ref.read(retentionStoreProvider.notifier);
      final firstEver = !ref.read(retentionStoreProvider).firstLessonDone;
      await retention.markCompleted();
      await retention.markFirstLessonDone();
      unawaited(
        ref.read(dashboardRepositoryProvider).bumpStreak().then((r) {
          if (r != null) {
            retention.reconcileServerStreak(r.streak);
            if (mounted) ref.invalidate(dashboardProvider);
          }
        }, onError: (_, __) {}),
      );
      ref.read(notificationReschedulerProvider).requestReschedule();

      // A finished lesson is the app working as promised, so it counts towards
      // the rating gate. Silent on purpose: nothing is shown here, and the
      // native sheet is left to `ReviewPromptHost` to fire later on a calm
      // screen rather than over the celebration the reader just earned.
      unawaited(
        ref
            .read(reviewPromptProvider.notifier)
            .recordSuccess(ReviewSignal.lessonCompleted),
      );

      if (!mounted) return;
      AppSound.play(AppSfx.complete);
      setState(() {
        _busy = false;
        _cursor = cursor.copyWith(
          completed: {...cursor.completed, cursor.step},
          summary:
              result.completion ??
              const CompletionSummary(recorded: true, studyCompleted: false),
        );
      });

      // A level-up is celebrated here, before anything else asks for
      // attention.
      await _celebrateLevelUp();
      if (!mounted) return;

      // The permission prompt is earned here, once, after the first finished
      // lesson (RETENTION_PLAN §4.6).
      if (firstEver) {
        await maybeAskForNotifications(
          context,
          ref,
          PermissionMoment.firstLesson,
        );
      }
      // A just-earned milestone is celebrated in-app rather than as a push.
      if (!mounted) return;
      // The id is the one `celebrateNextMilestone` takes next (it picks the
      // first pending); read before it marks it celebrated.
      final pending = await NotificationScheduler.pendingMilestones(ref);
      if (!mounted) return;
      final milestone = await NotificationScheduler.celebrateNextMilestone(
        ref,
        foregrounded: true,
      );
      if (milestone != null && mounted) {
        await _celebrate(
          pending.isEmpty ? null : pending.first,
          milestone.title,
          milestone.body,
        );
      }
    } on LessonException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  /// The level-up moment, when this lesson's XP crossed a level.
  ///
  /// The same dialog the profile avatar fires - the app's one celebration for a
  /// level-up - shown here because this is where the XP was earned. It marks the level seen, so the avatar will not celebrate it again
  /// later; a level-up earned elsewhere and not yet seen is covered too. The
  /// summary card underneath shows the resulting level.
  Future<void> _celebrateLevelUp() async {
    // Let the summary paint first, so the dialog opens over it rather than
    // over the last step.
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    final tree = ref.read(treeStateProvider).value;
    final level = ref.read(pendingLevelUpProvider);
    if (tree == null || level == null) return;
    await showLevelUpCelebration(
      context,
      ref,
      level: level,
      reducedMotion: tree.reducedMotion,
    );
  }

  /// The reward moment: a full-screen celebration whose medal flies into the
  /// Profiel tab. [id] is `streak-<n>` or `badge-<id>`.
  Future<void> _celebrate(String? id, String title, String body) {
    final weekDays = ref.read(dashboardProvider).value?.weekDays ?? const [];
    return showRewardCelebration(
      context,
      rewardDataForMilestone(
        id,
        fallbackTitle: title,
        fallbackBody: body,
        weekDays: weekDays,
      ),
    );
  }

  void _previous(List<StudyStep> steps) {
    final index = steps.indexOf(_cursor!.step);
    if (index <= 0) return;
    _goToStep(steps[index - 1]);
  }

  /// Leaving mid-lesson loses nothing - every step is saved as it happens - but
  /// readers do not know that, so say so rather than just dropping them out.
  Future<void> _close(LessonPayload? lesson) async {
    final cursor = _cursor;
    final mustConfirm = lesson != null && cursor != null && !cursor.isFinished;

    if (mustConfirm) {
      final leave = await showStopLessonSheet(
        context,
        title: tr('study.lesson.lesson_screen.les-verlaten'),
        body: tr('study.lesson.lesson_screen.je-voortgang-is-bewaard-je-kunt'),
      );
      if (!leave) return;
    }

    if (!mounted) return;
    ref.invalidate(learnStateProvider);
    if (_chapterMode) {
      // Back to wherever the chapter was chosen: the reader, a study, the
      // picker. Opened from a deep link there is nothing to pop to, and the
      // reader is where a single chapter belongs.
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/read');
      }
      return;
    }
    context.go('/studies');
  }

  @override
  Widget build(BuildContext context) {
    final chapter = widget.chapter;
    final lessonAsync = chapter != null
        ? AsyncValue<LessonPayload>.data(chapter.lesson)
        : ref.watch(lessonProvider(_ref));
    final stateAsync = ref.watch(lessonStateProvider(_ref));

    final lesson = lessonAsync.value;
    final state = stateAsync.value;
    if (lesson != null && state != null) _seed(lesson, state);

    return Scaffold(
      backgroundColor: AppTheme.paper,
      // No SafeArea here on purpose: [_TopBar] and [_Footer] paint their own
      // `paperRaised` full-bleed into the status-bar and home-indicator insets
      // and add the system padding inside themselves. Wrapping the body
      // instead left a strip of scaffold `paper` above the bar and below the
      // footer - two bands of the wrong colour framing every lesson. The
      // skeleton has no bar of its own, so that branch keeps a SafeArea.
      body: lessonAsync.when(
        loading: () => const SafeArea(
          child: Padding(
            padding: EdgeInsets.all(16),
            child: SkeletonCardColumn(count: 3),
          ),
        ),
        error: (error, _) => _error(error),
        data: (data) {
          final cursor = _cursor;
          if (cursor == null) {
            return const SafeArea(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: SkeletonCardColumn(count: 3),
              ),
            );
          }
          return _shell(data, cursor);
        },
      ),
    );
  }

  Widget _error(Object error) {
    final needsEnrollment = error is LessonException && error.needsEnrollment;
    if (error is LessonException && error.personalLimit) {
      return Column(
        children: [
          _TopBar(
            title: tr('study.lesson.lesson_screen.les'),
            subtitle: null,
            onClose: () => _close(null),
            onTapTitle: null,
            onOpenAssistant: null,
            onOpenSettings: null,
          ),
          const Expanded(child: LessonLimitState()),
        ],
      );
    }
    return Column(
      children: [
        _TopBar(
          title: tr('study.lesson.lesson_screen.les'),
          subtitle: null,
          onClose: () => _close(null),
          onTapTitle: null,
          onOpenAssistant: null,
          onOpenSettings: null,
        ),
        Expanded(
          child: AppEmptyState(
            icon: needsEnrollment
                ? Icons.lock_outline
                : Icons.wifi_off_outlined,
            title: needsEnrollment ? tr('study.lesson.lesson_screen.nog-niet-gestart') : tr('study.lesson.lesson_screen.les-niet-geladen'),
            description: error is LessonException
                ? error.message
                : tr('study.lesson.lesson_screen.controleer-je-verbinding-en-probeer-het'),
            action: SiteButton(
              label: needsEnrollment ? tr('study.lesson.lesson_screen.naar-de-studie') : tr('study.lesson.lesson_screen.opnieuw-proberen'),
              expand: false,
              onPressed: needsEnrollment
                  ? () => context.go('/studies/${widget.studyId}')
                  : () => ref.invalidate(lessonProvider(_ref)),
            ),
          ),
        ),
      ],
    );
  }

  Widget _shell(LessonPayload lesson, LessonCursor cursor) {
    final steps = lesson.steps;
    if (steps.isEmpty) {
      return _error(LessonException(tr('study.lesson.lesson_screen.deze-les-heeft-nog-geen-stappen')));
    }
    // The step under the cursor can only disappear if a refetched payload
    // stopped sending it; opening on the first step beats rendering nothing.
    final cursorIndex = steps.indexOf(cursor.step);
    final index = cursorIndex >= 0 ? cursorIndex : 0;
    final isLast = index >= steps.length - 1;

    if (cursor.isFinished) {
      // No top bar on the finished state: the card carries the
      // close and the assistant itself.
      return LessonCompleteCard(
        lesson: lesson,
        summary: cursor.summary!,
        quizScore: cursor.quizScore,
        quizTotal: cursor.quizTotal,
        practicesDone: cursor.practicesDone.length,
        onClose: () => _close(lesson),
        onOpenAssistant: _openAssistant,
        chapter: widget.chapter,
      );
    }

    return Column(
      children: [
        _TopBar(
          title: widget.chapter != null
              ? tr('study.lesson.lesson_screen.losse-studie', {'label': widget.chapter!.ref.label})
              : lesson.title,
          subtitle: widget.chapter != null
              ? tr('study.lesson.lesson_screen.stap-van', {'index': index + 1, 'steps': steps.length})
              : tr('study.lesson.lesson_screen.les-van-stap-van', {'day': lesson.day, 'lessonsTotal': lesson.lessonsTotal, 'index': index + 1, 'steps': steps.length}),
          onClose: () => _close(lesson),
          onTapTitle: widget.chapter != null
              ? () => _openChapterNavigator(widget.chapter!)
              : () => _openNavigator(lesson),
          onOpenAssistant: _openAssistant,
          onOpenSettings: () => _openSettings(lesson),
        ),
        _StepRail(
          steps: steps,
          current: steps[index],
          completed: cursor.completed,
          onTap: (step) {
            // Forward jumps are only allowed into ground already covered,
            // otherwise the rail becomes a way to skip the reading.
            final target = steps.indexOf(step);
            if (cursor.previouslyCompleted ||
                cursor.completed.contains(step) ||
                target <= index) {
              _jumpToStep(step);
            }
          },
        ),
        Expanded(child: _stepBody(lesson, cursor)),
        _Footer(
          stepLabel: steps[index].label,
          canGoBack: index > 0,
          isLast: isLast,
          busy: _busy,
          // An unfinished quiz owns the teal button; the foot only skips.
          skip: steps[index] == StudyStep.quiz && cursor.quizScore == null,
          onPrevious: () => _previous(steps),
          onNext: () => _next(lesson, steps),
        ),
      ],
    );
  }

  Widget _stepBody(LessonPayload lesson, LessonCursor cursor) {
    switch (cursor.step) {
      case StudyStep.intro:
        return LessonIntroStep(lesson: lesson);
      case StudyStep.context:
        return LessonContextStep(lesson: lesson);
      case StudyStep.word:
        return LessonWordStep(
          lesson: lesson,
          translation: cursor.viewTranslation,
          // A view preference for this lesson only - the enrollment's own
          // translation is deliberately left alone.
          onTranslationChanged: _setTranslation,
        );
      case StudyStep.depth:
        return LessonDepthStep(
          lesson: lesson,
          panel: cursor.depthPanel,
          translation: cursor.viewTranslation,
          commentaryId: _commentaryId ?? lesson.commentaryId,
          onPanelChanged: (panel) {
            setState(() => _cursor = cursor.copyWith(depthPanel: panel));
            _bestEffort(depthPanel: panel);
          },
          // The pane persists the choice itself; this only stops the payload's
          // id from being re-applied over it on the next build.
          onCommentaryChanged: (id) => setState(() => _commentaryId = id),
        );
      case StudyStep.reflection:
        return LessonReflectionStep(
          lesson: lesson,
          initialText: cursor.reflectionText,
          practicesDone: cursor.practicesDone,
          onChanged: (text) =>
              _cursor = _cursor!.copyWith(reflectionText: text),
          onPracticesChanged: (done) =>
              setState(() => _cursor = _cursor!.copyWith(practicesDone: done)),
        );
      case StudyStep.quiz:
        return LessonQuizStep(
          lessonRef: _ref,
          score: cursor.quizScore,
          total: cursor.quizTotal,
          onDone: (score, total) => setState(
            () =>
                _cursor = _cursor!.copyWith(quizScore: score, quizTotal: total),
          ),
        );
      case StudyStep.done:
        return const SizedBox.shrink();
    }
  }

  /// Translation and type size, from any step.
  ///
  /// The translation chips on Lezen stay where they are - they are useful
  /// exactly where the passage is - but they were the only way to change it,
  /// and they are invisible from every other step. Both surfaces write the
  /// same lesson-scoped `viewTranslation`, so they cannot disagree.
  Future<void> _openSettings(LessonPayload lesson) {
    // Refreshed from the enrollment on every open, so the sheet shows what the
    // study is set to now rather than what it was when the lesson opened.
    ref
        .read(openLessonTranslationsProvider.notifier)
        .seed(view: _cursor!.viewTranslation, study: _studyTranslation);
    return showLessonSettingsSheet(
      context,
      lesson: lesson,
      onTranslationChanged: (id) => _setTranslation(id),
      // Reflects immediately in the passage already on screen, exactly like
      // the lesson-scoped chips - a reader who just fixed their translation
      // should not have to leave and reopen the lesson to see it.
      onStudyTranslationChanged: (id) => _setTranslation(id, alsoStudy: true),
      commentaryId: _commentaryId ?? lesson.commentaryId,
      onCommentaryChanged: (id) => setState(() => _commentaryId = id),
    );
  }

  /// Changes the enrollment's own translation - the same setting the startup
  /// sheet collects - so a reader stuck reading the wrong one is never forced
  /// back out to the study detail screen to fix it.
  ///
  /// Writes through the same call the startup/settings sheet uses
  /// ([EnrollmentRepository.updateSettings]), carrying the enrollment's other
  /// settings forward unchanged, and mirrors [readingSettingsProvider] exactly
  /// like [showStudySettingsSheet] does - it is the reader's translation now,
  /// not just this study's.
  Future<void> _updateStudyTranslation(String translationId) async {
    final enrollment = ref.read(studyEnrollmentProvider(widget.studyId));
    // No enrollment in hand - signed out, or the list is being refetched after
    // the write just before this one. The study-wide call needs the
    // enrollment's other settings to carry them forward, so it is skipped;
    // the reader's own last translation is still worth recording.
    if (enrollment == null) {
      await ref
          .read(readingSettingsProvider.notifier)
          .setLastVersion(translationId);
      return;
    }
    if (enrollment.translation == translationId) return;

    try {
      await ref
          .read(enrollmentRepositoryProvider)
          .updateSettings(
            widget.studyId,
            EnrollmentSettings(
              rhythm: enrollment.rhythm,
              depth: enrollment.depth,
              translation: translationId,
              reminderDays: enrollment.reminderDays,
            ),
          );
      ref.invalidate(studyEnrollmentsProvider);
      await ref
          .read(readingSettingsProvider.notifier)
          .setLastVersion(translationId);
    } on EnrollmentException catch (_) {
      // Best-effort, same as the lesson-scoped writes above: losing this
      // costs a re-tap of the picker, not worth an error state mid-lesson.
    }
  }

  /// The assistant, on every step and inline on none.
  ///
  /// A pane sitting in the middle of a step invites the reader to stop reading
  /// and start chatting; a button that opens a screen of its own does not, and
  /// is there when a question actually comes up. The pane is the reader's own -
  /// same quota, same chapter context - so nothing about asking changes here.
  Future<void> _openAssistant() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: AppTheme.paperRaised,
      builder: (sheetContext) {
        // The composer must stay above the keyboard, so the sheet gives back
        // exactly the height the keyboard took.
        final media = MediaQuery.of(sheetContext);
        final height = (media.size.height - media.viewInsets.bottom) * 0.92;
        return Padding(
          padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
          child: SizedBox(
            height: height,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                  child: Row(
                    children: [
                      LucideIcon(
                        LucideIcons.bot,
                        size: 18,
                        color: AppTheme.inkMuted,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(tr('study.lesson.lesson_screen.ai-assistent'), style: AppTheme.bodyStrong),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(sheetContext).pop(),
                        icon: LucideIcon(
                          LucideIcons.x,
                          size: 20,
                          color: AppTheme.inkMuted,
                        ),
                        tooltip: tr('study.lesson.lesson_screen.sluiten'),
                      ),
                    ],
                  ),
                ),
                const Expanded(child: AiAssistantPane(surface: 'lesson_ai')),
              ],
            ),
          ),
        );
      },
    );
  }

  /// Chapter mode's navigator: the chapters either side, across book
  /// boundaries, and the whole book as a study. A chapter picked out of a book
  /// has no lesson list to walk.
  Future<void> _openChapterNavigator(ChapterStudy chapter) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: AppTheme.paperRaised,
      builder: (sheetContext) {
        void go(String route) {
          Navigator.of(sheetContext).pop();
          context.replace(route);
        }

        return SafeArea(
          top: false,
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            children: [
              Eyebrow(tr('study.lesson.lesson_screen.losse-studie-2')),
              const SizedBox(height: 10),
              if (chapter.previous != null)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: LucideIcon(
                    LucideIcons.chevronLeft,
                    size: 20,
                    color: AppTheme.inkMuted,
                  ),
                  title: Text(tr('study.lesson.lesson_screen.vorig-hoofdstuk'), style: AppTheme.bodyStrong),
                  subtitle: Text(
                    chapter.previous!.label,
                    style: AppTheme.caption,
                  ),
                  onTap: () => go(chapter.previous!.route),
                ),
              if (chapter.next != null)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: LucideIcon(
                    LucideIcons.chevronRight,
                    size: 20,
                    color: AppTheme.inkMuted,
                  ),
                  title: Text(tr('study.lesson.lesson_screen.volgend-hoofdstuk'), style: AppTheme.bodyStrong),
                  subtitle: Text(chapter.next!.label, style: AppTheme.caption),
                  onTap: () => go(chapter.next!.route),
                ),
              if (!chapter.isWholeBook)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: LucideIcon(
                    LucideIcons.graduationCap,
                    size: 20,
                    color: AppTheme.inkMuted,
                  ),
                  title: Text(
                    chapter.enrolled
                        ? tr('study.lesson.lesson_screen.naar-de-studie-2', {'bookName': chapter.ref.bookName})
                        : tr('study.lesson.lesson_screen.heel-als-studie-volgen', {'bookName': chapter.ref.bookName}),
                    style: AppTheme.bodyStrong,
                  ),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    context.push('/studies/${chapter.followStudyId}');
                  },
                ),
            ],
          ),
        );
      },
    );
  }

  /// Jump to another lesson in the same study. Locked ahead of where the reader
  /// has got to, so the navigator cannot be used to skip the study.
  Future<void> _openNavigator(LessonPayload lesson) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: AppTheme.paperRaised,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        top: false,
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          children: [
            Eyebrow(tr('study.lesson.lesson_screen.de-lessen')),
            const SizedBox(height: 10),
            for (final entry in lesson.outline)
              _NavigatorRow(
                entry: entry,
                isCurrent: entry.day == lesson.day,
                locked: !entry.completed && entry.day > lesson.day,
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  context.replace('/studie/${widget.studyId}/${entry.day}');
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.title,
    required this.subtitle,
    required this.onClose,
    required this.onTapTitle,
    required this.onOpenAssistant,
    required this.onOpenSettings,
  });

  final String title;
  final String? subtitle;
  final VoidCallback onClose;
  final VoidCallback? onTapTitle;

  /// Null only where there is no lesson to ask about.
  final VoidCallback? onOpenAssistant;

  /// Null on the error bar, where there is no lesson to configure either.
  final VoidCallback? onOpenSettings;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return ColoredBox(
      color: AppTheme.paperRaised,
      // Inside the colour, so the bar's colour runs to the top of the
      // screen and the controls still clear the status bar.
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Row(
            children: [
              IconButton(
                onPressed: onClose,
                icon: LucideIcon(
                  LucideIcons.x,
                  size: 24,
                  color: AppTheme.inkMuted,
                ),
                tooltip: tr('study.lesson.lesson_screen.les-sluiten'),
              ),
              Expanded(
                child: InkWell(
                  onTap: onTapTitle,
                  borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(
                      children: [
                        Text(
                          title,
                          style: AppTheme.bodyStrong,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                        ),
                        if (subtitle != null)
                          Text(
                            subtitle!,
                            style: AppTheme.metaLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              if (onOpenSettings != null)
                IconButton(
                  onPressed: onOpenSettings,
                  icon: LucideIcon(
                    LucideIcons.aLargeSmall,
                    size: 23,
                    color: AppTheme.inkMuted,
                  ),
                  tooltip: tr('study.lesson.lesson_screen.vertaling-en-weergave'),
                ),
              if (onOpenAssistant != null)
                IconButton(
                  onPressed: onOpenAssistant,
                  icon: LucideIcon(
                    LucideIcons.bot,
                    size: 21,
                    color: AppTheme.inkMuted,
                  ),
                  tooltip: tr('study.lesson.lesson_screen.vraag-de-ai-assistent'),
                ),
              // With nothing on the right, the close button alone would pull
              // the title off centre, so its width is made up here. With a
              // button there the two sides already match, and a spacer would
              // only push that button in from the edge the content under the
              // bar is aligned to.
              if (onOpenSettings == null && onOpenAssistant == null)
                const SizedBox(width: 48),
            ],
          ),
        ),
      ),
    );
  }
}

/// The segmented progress bar over the lesson's steps.
class _StepRail extends StatelessWidget {
  const _StepRail({
    required this.steps,
    required this.current,
    required this.completed,
    required this.onTap,
  });

  final List<StudyStep> steps;
  final StudyStep current;
  final Set<StudyStep> completed;
  final ValueChanged<StudyStep> onTap;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
      decoration: BoxDecoration(
        color: AppTheme.paperRaised,
        border: Border(bottom: BorderSide(color: AppTheme.rule)),
      ),
      child: Row(
        children: [
          for (final step in steps) ...[
            Expanded(
              child: InkWell(
                onTap: () => onTap(step),
                child: Column(
                  children: [
                    AnimatedContainer(
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 450),
                      curve: Curves.easeOutCubic,
                      height: 8,
                      decoration: BoxDecoration(
                        color: completed.contains(step) || step == current
                            ? AppTheme.teal
                            : AppTheme.rule,
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      step.label,
                      style: AppTheme.overline.copyWith(
                        color: step == current
                            ? AppTheme.tealStrong
                            : AppTheme.inkFaint,
                      ),
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.fade,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ),
            if (step != steps.last) const SizedBox(width: 6),
          ],
        ],
      ),
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer({
    required this.stepLabel,
    required this.canGoBack,
    required this.isLast,
    required this.busy,
    required this.skip,
    required this.onPrevious,
    required this.onNext,
  });

  final String stepLabel;
  final bool canGoBack;
  final bool isLast;
  final bool busy;
  final bool skip;
  final VoidCallback onPrevious;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.paperRaised,
        border: Border(top: BorderSide(color: AppTheme.rule)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 10, 20, 12),
          child: Row(
            children: [
              IconButton(
                onPressed: canGoBack && !busy ? onPrevious : null,
                icon: LucideIcon(
                  LucideIcons.arrowLeft,
                  size: 21,
                  color: canGoBack && !busy
                      ? AppTheme.inkMuted
                      : AppTheme.ruleStrong,
                ),
                tooltip: tr('study.lesson.lesson_screen.vorige-stap'),
              ),
              Expanded(
                child: Text(
                  stepLabel,
                  style: AppTheme.metaLabel,
                  textAlign: TextAlign.center,
                ),
              ),
              SizedBox(
                width: 150,
                child: skip
                    ? SiteOutlineButton(
                        label: tr('study.lesson.lesson_screen.overslaan'),
                        height: 44,
                        onPressed: busy ? null : onNext,
                      )
                    : SiteButton(
                        label: isLast ? tr('study.lesson.lesson_screen.les-afronden') : tr('study.lesson.lesson_screen.volgende'),
                        trailingIcon: isLast
                            ? Icons.check
                            : Icons.arrow_forward,
                        height: 44,
                        loading: busy,
                        onPressed: busy ? null : onNext,
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavigatorRow extends StatelessWidget {
  const _NavigatorRow({
    required this.entry,
    required this.isCurrent,
    required this.locked,
    required this.onTap,
  });

  final LessonOutlineEntry entry;
  final bool isCurrent;
  final bool locked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return RuleListTile(
      onTap: locked ? null : onTap,
      child: Row(
        children: [
          Container(
            width: 26,
            height: 26,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: entry.completed
                  ? AppTheme.positiveFill
                  : isCurrent
                  ? AppTheme.teal
                  : AppTheme.paperSunken,
            ),
            child: entry.completed
                ? const LucideIcon(
                    LucideIcons.check,
                    size: 14,
                    strokeWidth: 3.2,
                    color: Colors.white,
                  )
                : locked
                ? LucideIcon(
                    LucideIcons.lock,
                    size: 13,
                    color: AppTheme.inkFaint,
                  )
                : Text(
                    '${entry.day}',
                    textScaler: TextScaler.noScaling,
                    style: AppTheme.caption.copyWith(
                      fontSize: 12,
                      height: 1,
                      fontWeight: FontWeight.w700,
                      color: isCurrent ? Colors.white : AppTheme.inkMuted,
                    ),
                  ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.title,
                  style: AppTheme.bodyStrong.copyWith(
                    color: locked ? AppTheme.inkMuted : AppTheme.ink,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(refLabel(entry.reference), style: AppTheme.caption),
              ],
            ),
          ),
          if (isCurrent) SiteBadge.teal(tr('study.lesson.lesson_screen.nu')),
        ],
      ),
    );
  }
}

/// `/studie/hoofdstuk/:book/:chapter`: loads the chapter study, then hands the
/// lesson to [LessonScreen] in chapter mode. No enrollment is needed or made.
class ChapterLessonScreen extends ConsumerWidget {
  const ChapterLessonScreen({
    super.key,
    required this.chapterKey,
    this.initialStep,
  });

  /// Null when the route's parameters did not parse.
  final ChapterStudyKey? chapterKey;
  final String? initialStep;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    AppTheme.dependOn(context);
    final key = chapterKey;
    if (key == null) {
      return _ChapterError(
        message: tr('study.lesson.lesson_screen.dit-hoofdstuk-bestaat-niet'),
        onRetry: null,
      );
    }
    return ref
        .watch(chapterStudyProvider(key))
        .when(
          loading: () => Scaffold(
            backgroundColor: AppTheme.paper,
            body: const SafeArea(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: SkeletonCardColumn(count: 3),
              ),
            ),
          ),
          error: (error, _) => _ChapterError(
            message: error is LessonException
                ? error.message
                : tr('study.lesson.lesson_screen.controleer-je-verbinding-en-probeer-het'),
            onRetry: () => ref.invalidate(chapterStudyProvider(key)),
            personalLimit: error is LessonException && error.personalLimit,
          ),
          data: (chapter) => LessonScreen(
            key: ValueKey('chapter:${chapter.studyId}:${chapter.lessonDay}'),
            studyId: chapter.studyId,
            day: chapter.lessonDay,
            initialStep: initialStep,
            chapter: chapter,
          ),
        );
  }
}

class _ChapterError extends StatelessWidget {
  const _ChapterError({
    required this.message,
    required this.onRetry,
    this.personalLimit = false,
  });

  final String message;
  final VoidCallback? onRetry;

  /// A new lesson refused by the personal studies limit: the paywall, not a retry.
  final bool personalLimit;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    void close() {
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/read');
      }
    }

    return Scaffold(
      backgroundColor: AppTheme.paper,
      body: Column(
        children: [
          _TopBar(
            title: tr('study.lesson.lesson_screen.losse-studie-2'),
            subtitle: null,
            onClose: close,
            onTapTitle: null,
            onOpenAssistant: null,
            onOpenSettings: null,
          ),
          if (personalLimit)
            const Expanded(child: LessonLimitState())
          else
            Expanded(
              child: AppEmptyState(
                icon: Icons.wifi_off_outlined,
                title: tr('study.lesson.lesson_screen.hoofdstuk-niet-geladen'),
                description: message,
                action: SiteButton(
                  label: onRetry != null ? tr('study.lesson.lesson_screen.opnieuw-proberen') : tr('study.lesson.lesson_screen.terug'),
                  expand: false,
                  onPressed: onRetry ?? close,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// In place of a lesson the reader has no energy left to start: the server
/// decides (`lib/lessonAllowance.ts`). A lesson already begun always opens, so
/// this only ever stands in for a new one.
class LessonLimitState extends StatelessWidget {
  const LessonLimitState({super.key});

  @override
  Widget build(BuildContext context) {
    return EnergyView(
      onClose: () {
        if (context.canPop()) {
          context.pop();
        } else {
          context.go('/studies');
        }
      },
    );
  }
}
