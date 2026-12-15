import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/analytics/analytics.dart';
import '../../../../core/notifications/retention_store.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/ui/app_widgets.dart';
import '../../../../core/ui/lucide_icon.dart';
import '../../../../core/ui/server_image.dart';
import '../../../studies/present/studies_providers.dart';
import '../../../learn/present/learn_sheets.dart';
import '../../../learn/present/learn_ui.dart';
import '../../../progress_tree/domain/catalog.dart';
import '../../../progress_tree/domain/growth.dart' show levelForXp, positionForXp, taper;
import '../../../progress_tree/domain/tree_state.dart';
import '../../../progress_tree/present/progress_tree_avatar.dart';
import '../../../progress_tree/present/progress_tree_providers.dart';
import '../../../progress_tree/present/tree_analytics.dart';
import '../../../progress_tree/present/tree_view.dart';
import '../../../profile/domain/profile_stats.dart' show BadgeCatalog;
import '../../domain/chapter_study_models.dart';
import '../../domain/lesson_models.dart';

/// The Dutch label for a raw badge id straight from `xp.newBadges` /
/// `xp.badges` (`CompletionSummary.fromJson`).
///
/// The server hands back ids (`lib/gamification.ts`), not display text - the
/// same ids [BadgeCatalog] already knows how to name for the badges screen.
/// An id this build does not recognise still gets a plain Dutch line rather
/// than the id itself: a coded string on a celebration screen would only add
/// to a reader's doubt about whether the achievement is real.
String _newBadgeLabel(String id) =>
    BadgeCatalog.serverBadges[id]?.label ?? 'Nieuwe beloning';

/// What a finished lesson looks like: what it did to the reader's tree, what
/// it earned, and the way on.
///
/// Rendered in place of the step body rather than as a dialog - finishing is
/// part of the lesson, and a modal over it reads as an interruption of
/// something that is actually over. The level-up dialog is the one exception,
/// and the shell fires that, not this card: the card shows the tree as it now
/// stands and what this lesson added, and leaves the celebrating to it.
///
/// The sections settle in from the top down, the tree growing its newest tips
/// as they do, so the page reads as something that just happened rather than
/// a report of it. All of that is off when motion is reduced.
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

  /// Leaves the lesson. The finished state has no top bar of its own - the
  /// hero runs to the top of the screen - so the close sits on the hero.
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

    final hasTree =
        tree != null &&
        !tree.disabled &&
        tree.seed.isNotEmpty;
    final still =
        tree?.reducedMotion == true ||
        MediaQuery.maybeDisableAnimationsOf(context) == true;

    // The streak as it stands after this lesson. The retention store mirrored
    // the completion before this card was built and adopts the server's count
    // once the bump comes back; the tree state carries the server's count as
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

    final eyebrow = repeat ? 'Hoofdstuk opnieuw bestudeerd' : 'Hoofdstuk bestudeerd';
    final accentText = AppTheme.tealStrong;

    // Where the tree's level bar stands now, and where it stood before this
    // lesson's XP landed. Exact while the level held; after a level-up the new
    // level started from nothing, so the bar is all growth.
    final gained = repeat ? 0 : summary.xpAwarded;
    final grew = gained > 0;
    final levelledUp = grew && summary.levelledUp;
    final unlocked = levelledUp && tree != null
        ? itemsUnlockedAtLevel(tree.level)
        : const <CatalogItem>[];

    final headline = _headline(
      tree: tree,
      hasTree: hasTree,
      repeat: repeat,
      levelledUp: levelledUp,
      grew: grew,
      lessonTitle: chapter.ref.label,
    );

    final detail = StringBuffer(
      '${lesson.passage.reference} gelezen in '
      '${formatStudyMinutes(lesson.estimatedMinutes)}.',
    );
    if (hasTree && !repeat) {
      detail.write(
        ' Nog ${tree.xpToNextLevel} XP tot niveau ${tree.level + 1}.',
      );
    }
    if (unlocked.isNotEmpty) {
      detail.write(
        ' Nieuw ontgrendeld: ${unlocked.map((i) => i.name).join(', ')}.',
      );
    }
    detail.write(
      chapter.isWholeBook
          ? ' ${chapter.ref.bookName} heeft één hoofdstuk, dus je hebt het hele boek bestudeerd.'
          : ' Telt mee voor de studie ${chapter.ref.bookName}.',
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
              style: AppTheme.screenTitle.copyWith(fontSize: 27, height: 1.2),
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
                  label: repeat ? 'telde al mee' : 'XP',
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
                    label: streak == 1 ? 'dag op rij' : 'dagen op rij',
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
              if (summary.levelledUp) SiteBadge.vermilion('Nieuw niveau'),
              for (final badge in summary.newBadges)
                SiteBadge.teal(_newBadgeLabel(badge)),
            ],
          ),
        ),

      if (summary.noteId != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
          child: AppCard(
            color: AppTheme.tealTint,
            borderColor: AppTheme.teal,
            padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
            onTap: () => context.go('/notes'),
            child: Row(
              children: [
                Icon(
                  Icons.edit_note_outlined,
                  size: 18,
                  color: AppTheme.tealStrong,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Je toepassing is bewaard als notitie',
                        style: AppTheme.bodyStrong.copyWith(
                          color: AppTheme.tealStrong,
                        ),
                      ),
                      if (practicesDone > 0)
                        Text(
                          practicesDone == 1
                              ? 'Plus één voornemen voor deze week'
                              : 'Plus $practicesDone voornemens voor deze week',
                          style: AppTheme.caption.copyWith(
                            color: AppTheme.tealStrong,
                          ),
                        ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right, size: 18, color: AppTheme.tealStrong),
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
              if (hasTree)
                _Entrance(
                  order: 0,
                  animate: !still,
                  // The tree comes toward the reader; everything under it rises.
                  scale: true,
                  child: _ProgressTreeHero(
                    tree: tree,
                    summary: summary,
                    repeat: repeat,
                    still: still,
                    onClose: onClose,
                    onOpenAssistant: onOpenAssistant,
                  ),
                ),
              for (var i = 0; i < sections.length; i++)
                _Entrance(
                  order: hasTree ? i + 1 : i,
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
                      label: 'Volgend hoofdstuk bestuderen',
                      height: 50,
                      onPressed: () => context.replace(nextChapterRoute),
                    ),
                  if (!chapter.isWholeBook) ...[
                    const SizedBox(height: 10),
                    SiteOutlineButton(
                      label: chapter.enrolled
                          ? 'Naar de studie ${chapter.ref.bookName}'
                          : 'Heel ${chapter.ref.bookName} als studie volgen',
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
                          'Terug naar lezen',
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

  /// The one line that says what just happened. The tree is the subject
  /// whenever there is one and it grew; otherwise the lesson is.
  static String _headline({
    required TreeState? tree,
    required bool hasTree,
    required bool repeat,
    required bool levelledUp,
    required bool grew,
    required String lessonTitle,
  }) {
    if (!hasTree) return lessonTitle;
    if (repeat) return 'Deze les telde al mee';
    if (levelledUp) return 'Je boom groeide naar niveau ${tree!.level}';
    if (grew) return 'Je boom groeide';
    return 'Je voortgang';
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
          colors: [AppTheme.tealStrong, AppTheme.teal],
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
                          child: const Icon(Icons.check_rounded, size: 30, color: Colors.white),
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
                        summary.studyCompleted ? 'Studie afgerond' : 'Les ${lesson.day} van $total afgerond',
                        center: true,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        lesson.title,
                        textAlign: TextAlign.center,
                        style: AppTheme.screenTitle.copyWith(fontSize: 28, height: 1.2),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${lesson.passage.reference} gelezen'
                        '${minutes != null && minutes > 0 ? ' in $minutes ${minutes == 1 ? 'minuut' : 'minuten'}' : ''}.',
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
                            if (summary.levelledUp) SiteBadge.vermilion('Nieuw niveau'),
                            for (final badge in summary.newBadges) SiteBadge.teal(_newBadgeLabel(badge)),
                          ],
                        ),
                      ],
                      const SizedBox(height: 20),
                      // Same plain tiles for all three: no colour per figure.
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          tile(number(summary.xpAwarded > 0 ? '+${summary.xpAwarded}' : '0'), 'XP verdiend'),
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
                              streak == 1 ? 'dag op rij' : 'dagen op rij',
                            ),
                            const SizedBox(width: 10),
                          ],
                          tile(
                            number(hasQuiz ? '$quizScore/$quizTotal' : '$lessons/$total'),
                            hasQuiz ? 'goed' : 'lessen af',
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
                                  '$lessons van $total lessen',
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
                          icon: const Icon(Icons.edit_note_outlined, size: 18),
                          label: const Text('Je antwoord staat bij je notities'),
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
                  label: 'Verder',
                  trailing: Icons.arrow_forward,
                  onPressed: () async {
                    if (streak > 0) await showReeksSheet(context, ref);
                    onClose?.call();
                  },
                ),
                const SizedBox(height: 6),
                LearnButton(label: 'Terug naar mijn pad', kind: LearnBtnKind.text, onPressed: onClose),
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

/// The tree at the end of a lesson, full width and 300 tall.
///
/// The XP grant has already reached the tree state through the animation bus
/// by the time this builds, so the tree drawn is the result. When the lesson
/// grew the tree, it grows from where it stood before this lesson's XP to
/// where it stands now (growth v2, PROGRESS_TREE_GROWTH_PLAN.md §9.2): within a
/// level the young wood lengthens and the camera eases out a little; across a
/// level-up the new wood grows out of its parent's tip. So the change is seen
/// happening rather than found done. The website's `LessonTreeMoment`.
///
/// It used to be a bordered card inset in the page with a headline and an XP
/// bar under it. Run to the edges instead, the tree is the screen, and the
/// numbers it was captioned with read better as the figure strip below.
class _ProgressTreeHero extends ConsumerStatefulWidget {
  const _ProgressTreeHero({
    required this.tree,
    required this.summary,
    required this.repeat,
    required this.still,
    this.onClose,
    this.onOpenAssistant,
  });

  final TreeState tree;
  final CompletionSummary summary;
  final bool repeat;
  final bool still;
  final VoidCallback? onClose;
  final VoidCallback? onOpenAssistant;

  @override
  ConsumerState<_ProgressTreeHero> createState() => _ProgressTreeHeroState();
}

class _ProgressTreeHeroState extends ConsumerState<_ProgressTreeHero> {
  static const double _height = 300;

  /// Where the tree stood before this lesson's XP. Captured once: a later
  /// grant on the same screen (a streak, a note) must not replay the growth
  /// under the reader; it only moves the target.
  TreeFrom? _from;

  @override
  void initState() {
    super.initState();
    // The in-level growth moment (PROGRESS_TREE_GROWTH_PLAN.md §9.2, §13): where
    // the tree stood before this lesson's XP and where it stands now. Once per
    // finished lesson, and only when it actually grew the tree.
    final gained = widget.repeat ? 0 : widget.summary.xpAwarded;
    if (gained > 0) {
      final tree = widget.tree;
      final xpBefore = math.max(0, tree.xp - gained);
      final levelBefore = levelForXp(xpBefore);
      _from = TreeFrom(level: levelBefore, frac: positionForXp(xpBefore) - levelBefore);
      final before = taper(positionForXp(tree.xp - gained), tree.floor);
      trackTree(ref, AnalyticsEvents.treeGrowthMoment, {
        'fromPos': before.toStringAsFixed(3),
        'toPos': tree.position.toStringAsFixed(3),
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final tree = widget.tree;
    final still = widget.still;
    final onClose = widget.onClose;
    final onOpenAssistant = widget.onOpenAssistant;
    // kGoldRing rather than the design's #CA9A16: the same gold already rings
    // the avatar on Profiel and Mijn voortgang, and two golds a tab apart is
    // worse than one that is a shade off.
    final gold = tree.avatar.ring == TreeRing.goud;
    final accent = gold ? kGoldRing : AppTheme.teal;

    return SizedBox(
      height: _height,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ColoredBox(color: AppTheme.tealSoft),
          Semantics(
            image: true,
            label: 'Je voortgang, niveau ${tree.level}, ${tree.stage.name}',
            child: GestureDetector(
              // The same place the profile avatar leads: the tree in full.
              onTap: () => context.push('/profile/boom'),
              // From the position before the grant to the one after it, over
              // `tween.growMs` (1200 ms) within a level; under reduced motion
              // the end state shows at once.
              child: TreeView(
                seed: tree.seed,
                level: tree.level,
                frac: tree.progress,
                floor: tree.floor,
                from: _from,
                health: tree.health,
                species: tree.avatar.species,
                scene: tree.avatar.scene,
                animal: tree.avatar.animal,
                reducedMotion: still,
              ),
            ),
          ),
          Positioned(
            left: 16,
            bottom: 16,
            child: Row(
              children: [
                _Pill(text: 'Niveau ${tree.level}', background: accent),
                const SizedBox(width: 8),
                _Pill(
                  text: tree.stage.name,
                  background: const Color(0x8C111827),
                ),
              ],
            ),
          ),
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: Row(
                children: [
                  if (onClose != null)
                    _HeroButton(
                      icon: Icons.close,
                      label: 'Les sluiten',
                      onTap: onClose,
                    ),
                  const Spacer(),
                  if (onOpenAssistant != null)
                    _HeroButton(
                      icon: Icons.smart_toy_outlined,
                      label: 'AI-assistent',
                      onTap: onOpenAssistant,
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A control floating over the tree: a translucent white disc, so it reads on
/// a painted scene without a border of its own.
class _HeroButton extends StatelessWidget {
  const _HeroButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);

    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          width: 34,
          height: 34,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.7),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 17, color: AppTheme.lightInkSoft),
        ),
      ),
    );
  }
}

/// Fade-and-rise entrance, staggered by [order] so the page settles from the
/// tree down rather than appearing all at once - the level-up sequence's
/// ease-out push, at a fraction of the distance. With [scale] the child comes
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

/// A label over the tree image. White on its own colour, never on a theme
/// surface, so it reads the same over the painted scene in both modes.
class _Pill extends StatelessWidget {
  const _Pill({required this.text, required this.background});

  final String text;
  final Color background;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      constraints: const BoxConstraints(maxWidth: 200),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppTheme.radiusPill),
      ),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTheme.caption.copyWith(
          color: Colors.white,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
