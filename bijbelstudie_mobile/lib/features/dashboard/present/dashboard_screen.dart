import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/notifications/retention_store.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_widgets.dart';
import '../../../core/ui/skeleton.dart';
import '../../bible/present/bible_providers.dart';
import '../../friends/present/friends_providers.dart';
import '../../learn/present/study_banner_surface.dart';
import '../../onboarding/present/tour_controller.dart';
import '../../study/present/study_pane_controller.dart';
import '../../daily_goal/present/daily_goal_first_ask.dart';
import '../data/daily_verse_store.dart';
import '../data/dashboard_models.dart';
import '../data/resume_models.dart';
import 'bible_progress_card.dart';
import 'continue_study_card.dart';
import 'daily_verse_card.dart';
import 'dashboard_providers.dart';
import '../../ranking/present/ranking_card.dart';
import 'friends_section.dart';
import 'resume_providers.dart';
import 'widgets/home_header_actions.dart';
import 'widgets/home_streak_button.dart';
import '../../../i18n/i18n.dart';

/// `/dashboard`, folded into one column: header, one main card, the tekst van
/// de dag, then "Je Bijbel", de Bibliotheek en "Bij je vrienden".
///
/// The verse card is the point of the screen and has to be fully in view
/// without scrolling, so at most one card sits above it and that card is
/// compact. Aanbevolen studies, the book map and "Deze week" moved off this
/// tab - the book map lives on `/profile/bijbel`, the week strip in the streak
/// detail sheet.
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dashboard = ref.watch(dashboardProvider);

    // The server streak is authoritative; feed it to the local mirror so a
    // later "streak broke" guess can be corrected (RETENTION_PLAN §2).
    ref.listen(dashboardProvider, (_, next) {
      final data = next.value;
      if (data != null) {
        ref.read(retentionStoreProvider.notifier).reconcileServerStreak(data.streak);
      }
    });

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      // The greeting header paints its own `scheme.surface` block full-bleed to
      // the very top of the screen (see `_DashboardBody`'s header `Container`,
      // which adds the status-bar inset itself), so only the loading / error
      // states - which have no header of their own - keep the top SafeArea.
      body: dashboard.when(
        loading: () => const DashboardSkeleton(),
        error: (error, _) => SafeArea(
          child: AppEmptyState(
            icon: Icons.cloud_off_outlined,
            title: tr('dashboard.dashboard_screen.dashboard-niet-geladen'),
            description: '$error',
            action: SiteButton(
              label: tr('dashboard.dashboard_screen.opnieuw-proberen'),
              expand: false,
              onPressed: () => ref.invalidate(dashboardProvider),
            ),
          ),
        ),
        data: (data) => SafeArea(
          top: false,
          bottom: false,
          child: RefreshIndicator(
            color: AppTheme.teal,
            onRefresh: () async {
              ref.invalidate(dashboardProvider);
              await ref.read(friendsFeedProvider.notifier).refresh();
            },
            child: _DashboardBody(data: data),
          ),
        ),
      ),
    );
  }
}

class _DashboardBody extends ConsumerWidget {
  const _DashboardBody({required this.data});

  final DashboardData data;

  void _openChapter(
    BuildContext context,
    WidgetRef ref, {
    required String book,
    required int chapter,
    String version = 'statenvertaling',
  }) {
    ref
        .read(readerLocationProvider.notifier)
        .openChapter(versionId: version, book: book, chapter: chapter);
    // The split screen remembers which half the reader left it on, so someone
    // who was last in "Studie" would land there instead of on the verse they
    // just asked to read. Naming a chapter is a request to read it.
    ref.read(studyPaneProvider.notifier).showReader();
    context.go('/study');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasArchivedVerse =
        ref.watch(dailyVerseStoreProvider).history.isNotEmpty;

    final studyResume = watchResume(
      ref,
      server: data.resume,
      lastRead: data.lastRead,
      readChapters: data.readChapters,
    ).primary.kind;
    // A chapter to read further is not offered here; only a running study is.
    final hasResume =
        studyResume == ResumeKind.study || studyResume == ResumeKind.other;

    return ListView(
      padding: EdgeInsets.zero,
      children: [
        // Paints full-bleed under the status bar; the outer Scaffold has no
        // top SafeArea for this branch.
        Container(
          decoration: BoxDecoration(
            color: AppTheme.surface,
            border: Border(bottom: BorderSide(color: AppTheme.rule)),
          ),
          padding: EdgeInsets.fromLTRB(
            20,
            MediaQuery.of(context).padding.top + 10,
            12,
            8,
          ),
          child: Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      greetingFor(data.name, email: data.email),
                      maxLines: 1,
                      style: AppTheme.h1.copyWith(fontSize: 22),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              const HomeStreakButton(),
              const SizedBox(width: 4),
              const FriendsCircleButton(),
            ],
          ),
        ),

        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // "Waar je gebleven was" (when a study is running) and the verse
              // card: together "je startpunt", which is what the tour's first
              // step points at.
              TourAnchor(
                id: TourAnchorIds.dashboardHero,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (hasResume) ...[
                      // Room for the banner's 3D edge below it.
                      Padding(
                        padding: const EdgeInsets.only(bottom: StudyBannerSurface.edge),
                        child: ContinueStudyCard(
                          resume: data.resume,
                          lastRead: data.lastRead,
                          readChapters: data.readChapters,
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],

                    // The card renders today's verse, or - offline - the
                    // newest one in its local archive, which is why the
                    // archive is consulted here too.
                    const DailyGoalFirstAsk(),
                    if (data.dailyVerse != null || hasArchivedVerse)
                      DailyVerseCard(
                        verse: data.dailyVerse,
                        onOpenChapter: (book, chapter) => _openChapter(
                          context,
                          ref,
                          book: book,
                          chapter: chapter,
                        ),
                      ),
                  ],
                ),
              ),

              const SizedBox(height: 14),
              BibleProgressCard(readChapters: data.readChapters),

              const SizedBox(height: 17),
              const RankingCard(),

              const SizedBox(height: 22),
              const FriendsSection(),
            ],
          ),
        ),
      ],
    );
  }
}
