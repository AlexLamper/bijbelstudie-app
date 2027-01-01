import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/notifications/retention_store.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/ui/app_widgets.dart';
import '../../../../core/ui/app_button.dart';
import '../../../../core/ui/lucide_icon.dart';
import '../../../../core/ui/server_image.dart';
import '../../../studies/present/studies_providers.dart';
import '../../../learn/present/learn_sheets.dart';
import '../../../learn/present/learn_ui.dart';
import '../../../progress_tree/domain/level_curve.dart' show positionForXp;
import '../../../progress_tree/domain/tree_state.dart';
import '../../../progress_tree/present/level_medal.dart';
import '../../../progress_tree/present/progress_tree_providers.dart';
import '../../../profile/domain/profile_stats.dart' show BadgeCatalog;
import '../../domain/chapter_study_models.dart';
import '../../domain/lesson_models.dart';
import '../../../../i18n/i18n.dart';

/// The Dutch label for a raw badge id straight from `xp.newBadges` /
/// `xp.badges` (`CompletionSummary.fromJson`).
///
/// The server hands back ids (`lib/gamification.ts`), not display text - the
/// same ids [BadgeCatalog] already knows how to name for the badges screen.
/// An id this build does not recognise still gets a plain Dutch line rather
/// than the id itself: a coded string on a celebration screen would only add
/// to a reader's doubt about whether the achievement is real.
String _newBadgeLabel(String id) =>
    BadgeCatalog.serverBadges[id]?.label ?? tr('study.lesson.lesson_complete_card.nieuwe-beloning');

/// What a finished lesson looks like: what it earned, where the level stands
/// now, and the way on.
///
/// Rendered in place of the step body rather than as a dialog - finishing is
/// part of the lesson, and a modal over it reads as an interruption of
/// something that is actually over. The level-up dialog is the one exception,
/// and the shell fires that, not this card: the card shows the level as it now
/// stands and what this lesson added, and leaves the celebrating to it.
///
/// The sections settle in from the top down while the level ring fills, so the
/// page reads as something that just happened. All of that is off when motion is reduced.
class LessonCompleteCard extends ConsumerWidget {
  const LessonCompleteCard({
    super.key,
    required this.lesson,
    required this.summary,
    this.quizScore,
    this.quizTotal,
    this.practicesDone = 0,
    this.onClose,
    this.onOpenAssistant,
    this.chapter,
  });

  final LessonPayload lesson;

  /// Set for a single-chapter study: "Hoofdstuk bestudeerd", no study
  /// progress figures, and the way on is the next chapter, the whole book as a
  /// study, or back to reading.
  final ChapterStudy? chapter;
  final CompletionSummary summary;
  final int? quizScore;
  final int? quizTotal;

  /// How many practices the reader ticked on Toepassing. Named on the note
  /// card because they are the half of that step the note does not carry.
  final int practicesDone;

  /// Leaves the lesson. The finished state has no top bar of its own, so the
  /// card carries the close itself.
  final VoidCallback? onClose;

  /// Opens the AI assistant, kept reachable from the finished state because
  /// the top bar that used to carry it is gone.
  final VoidCallback? onOpenAssistant;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    AppTheme.dependOn(context);
    // False when the ledger already held this lesson: read again, or finished
    // once before with the response lost. Nothing was earned this time either
    // way, and the card must not pretend otherwise.
    final repeat = !summary.recorded;

    // The ledger already held this lesson when `recorded` is false, so the
    // count must not be inflated by one for a lesson being redone.
    final alreadyCounted = lesson.outline
        .where((entry) => entry.completed)
        .any((entry) => entry.day == lesson.day);
    final done =
        lesson.outline.where((entry) => entry.completed).length +
        (alreadyCounted ? 0 : 1);
    final tree = ref.watch(treeStateProvider).value;
    final still =
        tree?.reducedMotion == true ||
        MediaQuery.maybeDisableAnimationsOf(context) == true;

    // The streak as it stands after this lesson. The retention store mirrored
    // the completion before this card was built and adopts the server's count
    // once the bump comes back; the level state carries the server's count as
    // fetched before the lesson. The higher of the two is the fresher, and
    // neither runs ahead of the truth by more than the lesson just finished.
    final streak = math.max(
      ref.watch(retentionStoreProvider).localStreak,
      tree?.streak ?? 0,
    );

    final chapter = this.chapter;
    // A lesson of a study ends here; only a single chapter goes on below.
    if (chapter == null) {
      return _LessonDone(
        lesson: lesson,
        summary: summary,
        quizScore: quizScore,
        quizTotal: quizTotal,
        done: done,
        streak: streak,
        onClose: onClose,
      );
    }
    // The chapter after this one: what the server says, else what the chapter
    // study already knew when it opened.
    final nextChapterRoute =
        summary.chapterNextBook != null && summary.chapterNextChapter != null
        ? chapterStudyRoute(summary.chapterNextBook!, summary.chapterNextChapter!)
        : chapter.next?.route;

    final eyebrow = repeat ? tr('study.lesson.lesson_complete_card.hoofdstuk-opnieuw-bestudeerd') : tr('study.lesson.lesson_complete_card.hoofdstuk-bestudeerd');
    final accentText = AppTheme.tealStrong;

    final gained = repeat ? 0 : summary.xpAwarded;
    final grew = gained > 0;
    final levelledUp = grew && summary.levelledUp;

    final headline = _headline(
      level: tree?.level,
      repeat: repeat,
      levelledUp: levelledUp,
      lessonTitle: chapter.ref.label,
    );

    final detail = StringBuffer(
      tr('study.lesson.lesson_complete_card.gelezen-in', {'reference': lesson.passage.reference, 'estimatedMinutes': formatStudyMinutes(lesson.estimatedMinutes)}),
    );
    if (tree != null && !repeat) {
      detail.write(
        tr('study.lesson.lesson_complete_card.nog-xp-tot-niveau', {'xpToNextLevel': tree.xpToNextLevel, 'level': tree.level + 1}),
      );
    }
    detail.write(
      chapter.isWholeBook
          ? tr('study.lesson.lesson_complete_card.heeft-een-hoofdstuk-dus-je-hebt', {'bookName': chapter.ref.bookName})
          : tr('study.lesson.lesson_complete_card.telt-mee-voor-de-studie', {'bookName': chapter.ref.bookName}),
    );

    final sections = <Widget>[
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
        child: Column(
          children: [
            Text(
              eyebrow.toUpperCase(),
              textAlign: TextAlign.center,
              style: AppTheme.groupLabel.copyWith(
                fontSize: 11.5,
                color: accentText,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              headline,
              textAlign: TextAlign.center,
              style: AppTheme.h1,
            ),
            const SizedBox(height: 8),
            Text(
              detail.toString(),
              textAlign: TextAlign.center,
              style: AppTheme.bodyMuted.copyWith(height: 1.55),
            ),
          ],
        ),
      ),

      // Three (or four) figures between two rules: what this lesson earned,
      // the streak it kept alive, and where it leaves the study.
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 0),
        child: Container(
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(color: AppTheme.rule),
              bottom: BorderSide(color: AppTheme.rule),
            ),
          ),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Figure(
                  value: grew ? '+$gained' : '-',
                  label: repeat ? tr('study.lesson.lesson_complete_card.telde-al-mee') : tr('study.lesson.lesson_complete_card.xp'),
                  color: accentText,
                ),
                if (quizScore != null && quizTotal != null)
                  _Figure(
                    value: '$quizScore/$quizTotal',
                    label: quizScoreLabel(quizScore!, quizTotal!),
                    divided: true,
                  ),
                if (streak > 0)
                  _Figure(
                    value: '$streak',
                    label: streak == 1 ? tr('study.lesson.lesson_complete_card.dag-op-rij') : tr('study.lesson.lesson_complete_card.dagen-op-rij'),
                    divided: true,
                  ),
              ],
            ),
          ),
        ),
      ),

      // Everything below is state the mock does not show but the screen still
      // has to be able to say: badges earned, the toepassing that was saved,
      // and what the next lesson actually is.
      if (summary.levelledUp || summary.newBadges.isNotEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
          child: Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              if (summary.levelledUp) SiteBadge.vermilion(tr('study.lesson.lesson_complete_card.nieuw-niveau')),
              for (final badge in summary.newBadges)
                SiteBadge.teal(_newBadgeLabel(badge)),
            ],
          ),
        ),

      if (summary.noteId != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
          child: AppTile(
            padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
            onTap: () => context.go('/notes'),
            child: Row(
              children: [
                LucideIcon(
                  LucideIcons.notebookPen,
                  size: 19,
                  color: AppTheme.inkMuted,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tr('study.lesson.lesson_complete_card.je-toepassing-is-bewaard-als-notitie'),
                        style: AppTheme.bodyStrong,
                      ),
                      if (practicesDone > 0)
                        Text(
                          practicesDone == 1
                              ? tr('study.lesson.lesson_complete_card.plus-een-voornemen-voor-deze-week')
                              : tr('study.lesson.lesson_complete_card.plus-voornemens-voor-deze-week', {'practicesDone': practicesDone}),
                          style: AppTheme.caption,
                        ),
                    ],
                  ),
                ),
                LucideIcon(
                  LucideIcons.chevronRight,
                  size: 18,
                  color: AppTheme.inkFaint,
                ),
              ],
            ),
          ),
        ),

    ];

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              _DoneControls(onClose: onClose, onOpenAssistant: onOpenAssistant),
              if (tree != null)
                _Entrance(
                  order: 0,
                  animate: !still,
                  // The medal comes toward the reader; everything under it rises.
                  scale: true,
                  child: _LevelHero(state: tree, gained: gained, still: still),
                ),
              for (var i = 0; i < sections.length; i++)
                _Entrance(
                  order: tree != null ? i + 1 : i,
                  animate: !still,
                  child: sections[i],
                ),
              const SizedBox(height: 24),
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ...[
                  if (nextChapterRoute != null)
                    SiteButton(
                      label: tr('study.lesson.lesson_complete_card.volgend-hoofdstuk-bestuderen'),
                      height: 50,
                      onPressed: () => context.replace(nextChapterRoute),
                    ),
                  if (!chapter.isWholeBook) ...[
                    const SizedBox(height: 10),
                    SiteOutlineButton(
                      label: chapter.enrolled
                          ? tr('study.lesson.lesson_complete_card.naar-de-studie', {'bookName': chapter.ref.bookName})
                          : tr('study.lesson.lesson_complete_card.heel-als-studie-volgen', {'bookName': chapter.ref.bookName}),
                      height: 46,
                      onPressed: () => context.push('/studies/${chapter.followStudyId}'),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Semantics(
                    button: true,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: onClose,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Text(
                          tr('study.lesson.lesson_complete_card.terug-naar-lezen'),
                          textAlign: TextAlign.center,
                          style: AppTheme.bodyStrong.copyWith(
                            color: AppTheme.inkMuted,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// The one line that says what just happened.
  static String _headline({
    required int? level,
    required bool repeat,
    required bool levelledUp,
    required String lessonTitle,
  }) {
    if (level == null) return lessonTitle;
    if (repeat) return tr('study.lesson.lesson_complete_card.deze-les-telde-al-mee');
    if (levelledUp) return tr('study.lesson.lesson_complete_card.je-bent-nu-niveau', {'level': level});
    return lessonTitle;
  }
}

/// "Les 1 van 8 afgerond": the whole screen, four figures and the way back to
/// the path. "Verder" shows the leesreeks first.
class _LessonDone extends ConsumerWidget {
  const _LessonDone({
    required this.lesson,
    required this.summary,
    required this.quizScore,
    required this.quizTotal,
    required this.done,
    required this.streak,
    required this.onClose,
  });

  final LessonPayload lesson;
  final CompletionSummary summary;
  final int? quizScore;
  final int? quizTotal;
  final int done;
  final int streak;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    AppTheme.dependOn(context);
    final total = lesson.lessonsTotal;
    final lessons = done.clamp(0, total);
    final minutes = summary.minutesSpent;
    final hasQuiz = quizScore != null && quizTotal != null && quizTotal! > 0;

    final study = ref.watch(curatedStudyProvider(lesson.studyId)).value;
    final cover = study?.image.trim() ?? '';
    final width = MediaQuery.sizeOf(context).width;
    final coverHeight = math.min(300.0, width * 0.72);

    Widget tile(Widget top, String label) => Expanded(
      child: LearnCard(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 16),
        child: Column(
          children: [
            top,
            const SizedBox(height: 4),
            Text(
              label,
              textAlign: TextAlign.center,
              style: AppTheme.caption.copyWith(fontSize: 12, color: AppTheme.inkMuted),
            ),
          ],
        ),
      ),
    );
    Widget number(String value) => Text(
      value,
      style: AppTheme.statNumber.copyWith(fontSize: 26, color: AppTheme.ink),
    );

    final cleanCover = Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AppTheme.tealFill, AppTheme.lightTeal],
        ),
      ),
    );

    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // The study's own picture, edge to edge, with the check
                // sitting small on its lower edge.
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    // Explicit full width: inside a Stack the child gets loose
                    // constraints, so without it the picture keeps its own
                    // (narrower) size instead of spanning the screen.
                    SizedBox(
                      width: double.infinity,
                      height: coverHeight,
                      child: cover.isEmpty
                          ? cleanCover
                          : ServerImage(imagePath: cover, fallback: cleanCover),
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: -28,
                      child: Center(
                        child: Container(
                          width: 56,
                          height: 56,
                          decoration: BoxDecoration(
                            color: AppTheme.teal,
                            shape: BoxShape.circle,
                            border: Border.all(color: AppTheme.surface, width: 4),
                          ),
                          child: const LucideIcon(
                            LucideIcons.check,
                            size: 26,
                            strokeWidth: 3.2,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 44),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      LearnEyebrow(
                        summary.studyCompleted ? tr('study.lesson.lesson_complete_card.studie-afgerond') : tr('study.lesson.lesson_complete_card.les-van-afgerond', {'day': lesson.day, 'total': total}),
                        center: true,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        lesson.title,
                        textAlign: TextAlign.center,
                        style: AppTheme.h1,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        tr('study.lesson.lesson_complete_card.gelezen', {'reference': lesson.passage.reference, 'minuten': minutes != null && minutes > 0 ? tr('study.lesson.lesson_complete_card.in', {'minutes': minutes, 'minuten': minutes == 1 ? tr('study.lesson.lesson_complete_card.minuut') : tr('study.lesson.lesson_complete_card.minuten')}) : ''}),
                        textAlign: TextAlign.center,
                        style: AppTheme.bodyMuted,
                      ),
                      if (summary.levelledUp || summary.newBadges.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            if (summary.levelledUp) SiteBadge.vermilion(tr('study.lesson.lesson_complete_card.nieuw-niveau')),
                            for (final badge in summary.newBadges) SiteBadge.teal(_newBadgeLabel(badge)),
                          ],
                        ),
                      ],
                      const SizedBox(height: 20),
                      // Same plain tiles for all three: no colour per figure.
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          tile(number(summary.xpAwarded > 0 ? '+${summary.xpAwarded}' : '0'), tr('study.lesson.lesson_complete_card.xp-verdiend')),
                          const SizedBox(width: 10),
                          if (streak > 0) ...[
                            tile(
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  LucideIcon(LucideIcons.flame, size: 24, color: AppTheme.flame),
                                  const SizedBox(width: 4),
                                  number('$streak'),
                                ],
                              ),
                              streak == 1 ? tr('study.lesson.lesson_complete_card.dag-op-rij') : tr('study.lesson.lesson_complete_card.dagen-op-rij'),
                            ),
                            const SizedBox(width: 10),
                          ],
                          tile(
                            number(hasQuiz ? '$quizScore/$quizTotal' : '$lessons/$total'),
                            hasQuiz ? tr('study.lesson.lesson_complete_card.goed') : tr('study.lesson.lesson_complete_card.lessen-af'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      LearnCard(
                        child: Column(
                          children: [
                            Row(
                              children: [
                                Expanded(child: Text(lesson.studyTitle, style: AppTheme.bodyStrong)),
                                const SizedBox(width: 8),
                                Text(
                                  tr('study.lesson.lesson_complete_card.van-lessen', {'lessons': lessons, 'total': total}),
                                  style: AppTheme.caption.copyWith(color: AppTheme.inkMuted),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            SiteProgressBar(value: total == 0 ? 0 : lessons / total),
                          ],
                        ),
                      ),
                      if (summary.noteId != null)
                        TextButton.icon(
                          onPressed: () => context.go('/notes'),
                          icon: LucideIcon(
                            LucideIcons.notebookPen,
                            size: 17,
                            color: AppTheme.tealStrong,
                          ),
                          label: Text(tr('study.lesson.lesson_complete_card.je-antwoord-staat-bij-je-notities')),
                        ),
                      const SizedBox(height: 12),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                LearnButton(
                  label: tr('study.lesson.lesson_complete_card.verder'),
                  trailing: Icons.arrow_forward,
                  onPressed: () async {
                    if (streak > 0) await showReeksSheet(context, ref);
                    onClose?.call();
                  },
                ),
                const SizedBox(height: 6),
                LearnButton(label: tr('study.lesson.lesson_complete_card.terug-naar-mijn-pad'), kind: LearnBtnKind.text, onPressed: onClose),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// One column of the figure strip.
class _Figure extends StatelessWidget {
  const _Figure({
    required this.value,
    required this.label,
    this.color,
    this.divided = false,
  });

  final String value;
  final String label;
  final Color? color;

  /// Every column but the first carries the rule that separates it.
  final bool divided;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);

    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 4),
        decoration: divided
            ? BoxDecoration(
                border: Border(left: BorderSide(color: AppTheme.rule)),
              )
            : null,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              value,
              textAlign: TextAlign.center,
              maxLines: 1,
              style: AppTheme.statNumber.copyWith(
                fontSize: 21,
                color: color ?? AppTheme.ink,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTheme.caption.copyWith(color: AppTheme.inkFaint),
            ),
          ],
        ),
      ),
    );
  }
}

/// The level at the end of a chapter: a medal whose ring fills from where the
/// reader stood before this lesson's XP to where they stand now. After a
/// level-up it fills the old level first and goes on in the new one.
class _LevelHero extends StatelessWidget {
  const _LevelHero({required this.state, required this.gained, required this.still});

  /// Already includes this lesson's XP: the grant lands before this builds.
  final TreeState state;
  final int gained;
  final bool still;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final now = state.level + state.progress.clamp(0.0, 1.0);
    final before = gained > 0 ? math.min(now, positionForXp(state.xp - gained)) : now;

    return Column(
      children: [
        const SizedBox(height: 8),
        // The begin only counts on the first build, so XP that lands later on
        // this screen moves the ring on instead of replaying it.
        TweenAnimationBuilder<double>(
          tween: Tween(begin: still ? now : before, end: now),
          duration: still ? Duration.zero : const Duration(milliseconds: 1200),
          curve: Curves.easeInOutCubic,
          builder: (_, at, _) {
            final level = math.min(at.floor(), state.level);
            return LevelMedal(level: level, progress: at - level);
          },
        ),
        const SizedBox(height: 10),
        ExcludeSemantics(
          child: Text(
            tr('study.lesson.lesson_complete_card.niveau'),
            style: AppTheme.caption.copyWith(color: AppTheme.inkMuted),
          ),
        ),
      ],
    );
  }
}

/// Close and AI assistant, in the place of the lesson's top bar.
class _DoneControls extends StatelessWidget {
  const _DoneControls({this.onClose, this.onOpenAssistant});

  final VoidCallback? onClose;
  final VoidCallback? onOpenAssistant;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
        child: Row(
          children: [
            if (onClose != null)
              IconButton(
                tooltip: tr('study.lesson.lesson_complete_card.les-sluiten'),
                icon: LucideIcon(
                  LucideIcons.x,
                  size: 24,
                  color: AppTheme.inkMuted,
                ),
                onPressed: onClose,
              ),
            const Spacer(),
            if (onOpenAssistant != null)
              IconButton(
                tooltip: tr('study.lesson.lesson_complete_card.ai-assistent'),
                icon: LucideIcon(
                  LucideIcons.bot,
                  size: 21,
                  color: AppTheme.inkMuted,
                ),
                onPressed: onOpenAssistant,
              ),
          ],
        ),
      ),
    );
  }
}

/// Fade-and-rise entrance, staggered by [order] so the page settles from the
/// top down rather than appearing all at once. With [scale] the child comes
/// forward a hair instead of rising. Off when motion is reduced: the child is
/// simply there.
class _Entrance extends StatelessWidget {
  const _Entrance({
    required this.order,
    required this.animate,
    required this.child,
    this.scale = false,
  });

  final int order;
  final bool animate;
  final bool scale;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!animate) return child;
    final start = math.min(order * 0.1, 0.55);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 1000),
      curve: Interval(
        start,
        math.min(start + 0.45, 1),
        curve: Curves.easeOutCubic,
      ),
      child: child,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: scale
            ? Transform.scale(scale: 0.96 + 0.04 * t, child: child)
            : Transform.translate(
                offset: Offset(0, 14 * (1 - t)),
                child: child,
              ),
      ),
    );
  }
}
