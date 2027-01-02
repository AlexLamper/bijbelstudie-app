import 'package:flutter/material.dart';
import '../../i18n/content.dart';
import '../../features/leerpad/data/leerpad_data.dart';
import '../../features/leerpad/present/leerpad_lesson_screen.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/preview_config.dart';
import '../notifications/notification_service.dart';
import 'deep_link_routes.dart';
import '../theme/app_theme.dart';
import '../ui/app_widgets.dart';
import '../ui/lucide_icon.dart';

import '../../features/friends/present/friend_profile_screen.dart';
import '../../features/friends/present/friends_screen.dart';
import '../../features/admin/present/admin_screen.dart';
import '../../features/premium/present/paywall_funnel_screen.dart';
import '../../features/premium/present/paywall_route.dart';
import '../../features/study/present/lesson/lesson_screen.dart';
import '../../features/study/domain/chapter_study_models.dart';
import '../../features/auth/present/auth_controller.dart';
import '../../features/auth/present/splash_screen.dart';
import '../../features/onboarding/present/tour_controller.dart';
import '../../features/onboarding/present/setup_flow_screen.dart';
import '../../features/onboarding/present/tour_screen.dart';
import '../../features/auth/present/login_screen.dart';
import '../../features/auth/present/register_screen.dart';
import '../../features/bible/present/read_screen.dart';
import '../../features/bible/present/reader_chrome.dart';
import '../../features/bronnen/present/bronnen_screen.dart';
import '../../features/bronnen/present/section_reader_screen.dart';
import '../../features/bronnen/present/work_screen.dart';
import '../../features/commentary/present/commentary_screen.dart';
import '../../features/dashboard/present/dashboard_screen.dart';
import '../../features/music/present/music_overlay.dart';
import '../../features/notes/present/notes_screen.dart';
import '../../features/premium/present/premium_screen.dart';
import '../../features/premium/present/trial_recap_screen.dart';
import '../../features/premium/present/pro_access_provider.dart';
import '../../features/premium/present/pro_celebration_screen.dart';
import '../../features/premium/present/pro_promo_trigger.dart';
import '../../features/profile/present/badges_screen.dart';
import '../../features/profile/present/favorite_verses_screen.dart';
import '../../features/profile/present/bible_progress_screen.dart';
import '../../features/profile/present/profile_screen.dart';
import '../../features/profile/present/profile_tab_beacon.dart';
import '../../features/ranking/present/ranking_screen.dart';
import '../../features/search/present/search_screen.dart';
import '../../features/learn/present/learn_screen.dart';
import '../../features/learn/present/round_screen.dart';
import '../../features/settings/present/settings_screen.dart';
import '../../features/studies/present/book_overview_screen.dart';
import '../../features/studies/present/study_detail_screen.dart';
import '../../features/study/present/study_pane_controller.dart';
import '../../features/study/present/study_screen.dart';
import '../../i18n/i18n.dart';

/// Bottom tabs, mirroring the website's sidebar
/// (`components/layout/app-sidebar.tsx`): Dashboard, Bijbelstudie, Studies,
/// Notities, Profiel - the five that fit a phone bar. The Bibliotheek
/// (`/bronnen`) has no tab of its own: it is entered from a card on Start
/// (and from the Profiel menu), and it lights Start while open.
/// Groepen is hidden for the MVP: no tab, no links, and `/groups`
/// redirects to the dashboard so a stale deep link cannot strand anyone.
class MainScaffold extends ConsumerWidget {
  const MainScaffold({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final currentIndex = _calculateSelectedIndex(context);

    // The reader hides the tab bar while the user scrolls down through the
    // chapter. Only the reader may: every other tab reads `true` regardless of
    // what the provider holds, so a missed reset can never strand a screen
    // without a way out.
    //
    // "The reader" is two routes, not one. `/read` is the standalone reader,
    // but the reader people actually use is the left pane of `/study`, and
    // matching `/read` alone meant the top bar (owned by ReadScreen, which does
    // not care about the route) slid away there while the tab bar stayed put.
    // `/study` only counts while its reader pane is the one showing, so the
    // study materials keep their tab bar; `/studies` is excluded on purpose -
    // `startsWith('/study')` would swallow it.
    final path = GoRouterState.of(context).uri.path;
    final inStudyReader =
        (path == '/study' || path.startsWith('/study/')) &&
        !ref.watch(studyPaneProvider.select((pane) => pane.showMaterials));
    final inReader = path.startsWith('/read') || inStudyReader;
    final chromeVisible = !inReader || ref.watch(readerChromeVisibleProvider);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      // Background music's pill and bubble float above every tab.
      body: ProPromoTrigger(
        child: MusicOverlay(
          inReader: inReader,
          readerChromeVisible: chromeVisible,
          child: child,
        ),
      ),
      bottomNavigationBar: ReaderChromeReveal(
        visible: chromeVisible,
        axisAlignment: 1,
        child: Container(
          decoration: BoxDecoration(
            color: scheme.surface,
            border: Border(top: BorderSide(color: scheme.outline)),
          ),
          child: SafeArea(
            top: false,
            child: SizedBox(
              height: 64,
              child: Row(
                children: [
                  for (var i = 0; i < _items.length; i++)
                    Expanded(
                      child: _NavItem(
                        item: _items[i],
                        active: currentIndex == i,
                        onTap: () {
                          // A tick only when the tab actually changes; re-tapping
                          // the current tab is a no-op and should feel like one.
                          if (currentIndex != i) AppHaptics.selection();
                          context.go(_items[i].route);
                        },
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // Start, Bijbel and Notities wear the website's Lucide icons (House,
  // BookMarked, NotebookPen from components/shell/nav.ts); the others keep
  // their Material outlined/"_rounded" pair.
  static final List<_NavItemData> _items = [
    _NavItemData(
      Icons.home_outlined,
      Icons.home_rounded,
      tr('core.router.app_router.start'),
      '/dashboard',
      'nav-dashboard',
      lucide: LucideIcons.house,
    ),
    _NavItemData(
      Icons.menu_book_outlined,
      Icons.menu_book_rounded,
      tr('core.router.app_router.bijbel'),
      '/study',
      TourAnchorIds.navStudy,
      lucide: LucideIcons.bookMarked,
    ),
    _NavItemData(
      Icons.school_outlined,
      Icons.school_rounded,
      tr('core.router.app_router.studie'),
      '/studies',
      TourAnchorIds.navStudies,
      lucide: LucideIcons.graduationCap,
    ),
    _NavItemData(
      Icons.edit_note_outlined,
      Icons.edit_note_rounded,
      tr('core.router.app_router.notities'),
      '/notes',
      TourAnchorIds.navNotes,
      lucide: LucideIcons.notebookPen,
    ),
    _NavItemData(
      Icons.person_outline,
      Icons.person_rounded,
      tr('core.router.app_router.profiel'),
      '/profile',
      TourAnchorIds.navProfile,
    ),
  ];

  static int _calculateSelectedIndex(BuildContext context) {
    final location = GoRouterState.of(context).uri.path;

    // Longest route first, or `/studies` would match `/study` and light up the
    // Bijbel tab instead of Studies.
    final byLength = List<int>.generate(_items.length, (i) => i)
      ..sort((a, b) => _items[b].route.length.compareTo(_items[a].route.length));
    for (final i in byLength) {
      final route = _items[i].route;
      if (location == route || location.startsWith('$route/')) return i;
    }
    // Sections without their own tab still highlight where they belong.
    if (location.startsWith('/read') || location.startsWith('/commentary')) return 1;
    // The Bibliotheek has no tab of its own. Its card sits on Start and the
    // Profiel row is the second way in, so Start is what stays lit - it is far
    // the busier of the two doors. (That is the `return 0` below; spelled out
    // here because it is a decision, not a fall-through.)
    if (location.startsWith('/bronnen')) return 0;
    if (location.startsWith('/search')) return 1;
    return 0;
  }
}

class _NavItemData {
  const _NavItemData(
    this.icon,
    this.activeIcon,
    this.label,
    this.route,
    this.tourAnchorId, {
    this.lucide,
  });

  final IconData icon;
  final IconData activeIcon;

  /// A [LucideIcons] path string; when set it replaces [icon]/[activeIcon].
  final String? lucide;
  final String label;
  final String route;

  /// See [TourAnchorIds]. Every tab carries one even where no step points at
  /// it yet, so adding a step is a change to the step list alone.
  final String tourAnchorId;
}

/// The active tab is teal, matching every other active affordance on the site.
class _NavItem extends StatelessWidget {
  const _NavItem({required this.item, required this.active, required this.onTap});

  final _NavItemData item;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final color = active ? AppTheme.teal : AppTheme.inkMuted;
    return Semantics(
      button: true,
      selected: active,
      label: item.label,
      // Outside the InkWell so a press anywhere in the cell, not just on the
      // icon and label, sinks the tab.
      child: Pressable(
        scale: 0.92,
        child: InkWell(
          onTap: onTap,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // The tour's spotlight is cut around whatever this wraps. It sits
              // on the icon alone rather than on the whole tab cell: a cell is a
              // fifth of the bar wide and the full bar high, so spotlighting it
              // highlighted mostly empty space and the neighbouring tabs' margins.
              TourAnchor(
                id: item.tourAnchorId,
                child: item.route == '/profile'
                    ? ProfileTabBeacon(
                        active: active,
                        child: LucideIcon(
                          LucideIcons.user,
                          size: 23,
                          color: color,
                          strokeWidth: 1.9,
                        ),
                      )
                    : item.lucide != null
                    ? LucideIcon(
                        item.lucide!,
                        size: item.route == '/studies' ? 24 : 23,
                        color: color,
                        // Thin, active or not (besluit Alex).
                        strokeWidth: 1.9,
                      )
                    : Icon(
                        active ? item.activeIcon : item.icon,
                        size: 23,
                        color: color,
                      ),
              ),
              const SizedBox(height: 5),
              Text(
                item.label,
                style: TextStyle(
                  fontFamily: AppTheme.sansFontName,
                  fontSize: 11,
                  height: 1,
                  fontWeight: active ? FontWeight.w700 : FontWeight.w600,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The "into the app" transition: the screen fades up from a hair under full
/// size, so arriving from the splash reads as a move inward rather than a cut.
/// Used for the three routes the splash can hand off to.
Page<void> _diveInPage(GoRouterState state, Widget child) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    transitionDuration: const Duration(milliseconds: 440),
    reverseTransitionDuration: const Duration(milliseconds: 200),
    transitionsBuilder: (context, animation, _, child) {
      final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
      return FadeTransition(
        opacity: curved,
        child: Transform.scale(scale: 0.96 + 0.04 * curved.value, child: child),
      );
    },
    child: child,
  );
}

final routerProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    // Design-preview mode skips splash/onboarding/login and lands on the
    // dashboard so the styling can be reviewed straight away.
    initialLocation: PreviewConfig.enabled ? '/dashboard' : '/',
    // A tap on a bijbelstudie.io link arrives here as a location, not as a
    // launcher start. Translate the website path to the app route, and on a
    // cold start park it until the splash has resolved the session - landing
    // straight on a chapter with no account is how a deep link reads broken.
    redirect: (context, state) {
      if (!content.dutchExtras && state.uri.path.startsWith('/bronnen')) return '/dashboard';
      if (!content.hasCommentaries && state.uri.path == '/commentary') return '/study';
      final target = DeepLinkRoutes.appRouteFor(state.uri);
      if (target == null) return null;
      if (!DeepLinkRoutes.splashDone) {
        DeepLinkRoutes.hold(target);
        return '/';
      }
      return target == state.uri.toString() ? null : target;
    },
    routes: [
      GoRoute(path: '/', builder: (context, state) => const SplashScreen()),
      GoRoute(
        // The welcome screen is gone; old routes land on Inloggen.
        path: '/onboarding',
        redirect: (context, state) => '/login',
      ),
      GoRoute(
        path: '/login',
        pageBuilder: (context, state) => _diveInPage(
          state,
          LoginScreen(sessionExpired: state.uri.queryParameters['expired'] == '1'),
        ),
      ),
      GoRoute(path: '/register', builder: (context, state) => const RegisterScreen()),
      // Post-registration setup and the guided tour - see
      // `resolvePostAuthRoute` for who is sent here and when. Both sit outside
      // the shell (full screen, no bottom nav) like `/onboarding`; `/tour` is
      // also reachable later via push from Profiel, hence no bottom nav there
      // either even on a replay.
      GoRoute(path: '/setup', builder: (context, state) => const SetupFlowScreen()),
      GoRoute(path: '/tour', builder: (context, state) => const TourScreen()),
      ShellRoute(
        builder: (context, state, child) => MainScaffold(child: child),
        routes: [
          GoRoute(
            path: '/dashboard',
            pageBuilder: (context, state) => _diveInPage(state, const DashboardScreen()),
          ),
          GoRoute(path: '/study', builder: (context, state) => const StudyScreen()),
          GoRoute(path: '/studies', builder: (context, state) => const LearnScreen()),
          GoRoute(path: '/notes', builder: (context, state) => const NotesScreen()),
          GoRoute(path: '/profile', builder: (context, state) => const ProfileScreen()),
          // A screen that is gone; older notifications and links still open it.
          GoRoute(path: '/profile/boom', redirect: (context, state) => '/profile'),
          // The badge cabinet, reached from the card on Profiel. Nested rather
          // than a tab: it is the account's own collection, not a section.
          GoRoute(
            path: '/profile/badges',
            builder: (context, state) => const BadgesScreen(),
          ),
          // The hearted teksten van de dag, from the card on Profiel. Local
          // to the device, like the archive they are hearted from.
          GoRoute(
            path: '/profile/favorieten',
            builder: (context, state) => const FavoriteVersesScreen(),
          ),
          // "Bijbelvoortgang": every book and chapter read, from the
          // Bijbelboeken tile on Profiel and the book map on Start.
          GoRoute(
            path: '/profile/bijbel',
            builder: (context, state) => const BibleProgressScreen(),
          ),
          // Bibliotheek: belijdenis, catechismus, formulieren en de kerkorde,
          // read in the app. Entered from the card on Start, or the Profiel
          // menu. A work and its reader sit outside the shell (below) with a
          // back arrow.
          GoRoute(path: '/bronnen', builder: (context, state) => const BronnenScreen()),
          // The ranking, from its card on Start (which stays lit).
          GoRoute(path: '/ranglijst', builder: (context, state) => const RankingScreen()),
          // Groepen is out for the MVP. The route stays as a redirect so any
          // persisted route or old deep link resolves instead of hitting the
          // not-found page.
          GoRoute(path: '/groups', redirect: (context, state) => '/dashboard'),
          // Vriendenkring: the feed behind the Start tab's header button and
          // "Alles bekijken". In the shell so the bottom nav stays, with Start
          // lit - it is a corner of Start, not a tab of its own.
          GoRoute(
            path: '/vriendenkring',
            builder: (context, state) => const FriendsScreen(),
          ),
          // One person, mirroring the website's `/vriendenkring/[userId]`.
          // In the shell beside the kring itself, because it is the same
          // corner of Start: every name and face in the feed, the kring and
          // the verzoeken opens this.
          //
          // There is no opt-in to wait for - `GET /friends/:userId` answers
          // for anyone the reader may look at and 404s for exactly the people
          // they may not - so a name is always a link, and the screen itself
          // decides what the 404 says.
          GoRoute(
            path: '/vriendenkring/:userId',
            builder: (context, state) =>
                FriendProfileScreen(userId: state.pathParameters['userId'] ?? ''),
          ),
          GoRoute(path: '/read', builder: (context, state) => const ReadScreen()),
          GoRoute(path: '/commentary', builder: (context, state) => const CommentaryScreen()),
          // ?book= carries the caller's current book so the "alleen dit boek"
          // scope is right; ?scope=book preselects it.
          GoRoute(
            path: '/search',
            builder: (context, state) => SearchScreen(
              initialBook: state.uri.queryParameters['book'],
              scopeToBook: state.uri.queryParameters['scope'] == 'book',
            ),
          ),
        ],
      ),
      GoRoute(path: '/groups/:id', redirect: (context, state) => '/dashboard'),
      // One Bronnen work, then its reader: full screen like a lesson, a
      // sitting with a back arrow rather than a tab bar. Slugs and section ids
      // are stable on the server (they are cache keys too).
      GoRoute(
        path: '/bronnen/:slug',
        builder: (context, state) => BronWorkScreen(slug: state.pathParameters['slug']!),
      ),
      GoRoute(
        path: '/bronnen/:slug/:sectionId',
        builder: (context, state) => BronSectionReaderScreen(
          slug: state.pathParameters['slug']!,
          sectionId: state.pathParameters['sectionId']!,
        ),
      ),
      // Outside the shell: a study is configured and then left for the reader,
      // so it gets a back arrow rather than a tab bar.
      // Before `/studies/:id`, or go_router matches "boeken" as a study id.
      GoRoute(
        path: '/studies/boeken',
        builder: (context, state) => const BookOverviewScreen(),
      ),
      // "Bijbel in een jaar" (the leesplan) was removed. Its paths stay as
      // redirects so a persisted route, an old deep link or an already
      // scheduled notification lands on a real screen instead of the
      // not-found page: the website's old page path goes to Bijbelstudies,
      // like the website's own redirect; the app's plan screens go to Start,
      // where the plan lived. `/studies/bijbel-in-een-jaar` must stay before
      // `/studies/:id`, or go_router reads it as a study id.
      GoRoute(path: '/studies/bijbel-in-een-jaar', redirect: (context, state) => '/studies'),
      GoRoute(path: '/leesplan', redirect: (context, state) => '/dashboard'),
      GoRoute(path: '/leesplan/instellen', redirect: (context, state) => '/dashboard'),
      GoRoute(path: '/leesplan/lezen', redirect: (context, state) => '/dashboard'),
      GoRoute(
        path: '/studies/:id',
        builder: (context, state) => StudyDetailScreen(studyId: state.pathParameters['id']!),
      ),
      // The pre-sell: goal, then problem and proof, then what that means for
      // this reader. Ends by replacing itself with /premium, so the price is
      // still the one App Store-reviewed screen and backing out of it leaves
      // rather than walking the pitch backwards.
      //
      // Paywall guard: a subscriber never sits through the pitch. They are
      // sent straight to /premium, which shows a subscriber their Pro status
      // (and the manage-subscription link) instead of plans and prices.
      GoRoute(
        path: '/pro-intro',
        redirect: (context, state) => ref.read(hasProProvider)
            ? Uri(
                path: '/premium',
                queryParameters: state.uri.queryParameters.isEmpty
                    ? null
                    : state.uri.queryParameters,
              ).toString()
            : null,
        builder: (context, state) =>
            PaywallFunnelScreen(
              source: state.uri.queryParameters['source'],
              // `?skipGoal=1`: the goal was already asked (the setup wizard),
              // so the pitch opens on the demo rather than asking it again.
              skipGoal: state.uri.queryParameters['skipGoal'] == '1',
            ),
      ),
      GoRoute(
        path: '/premium',
        // ?source= records which surface sent the user to the paywall.
        // ?gate= is set when the reader was blocked on one specific thing and
        // was sent straight here, skipping the pitch (see `openPaywall`); the
        // paywall then names that reason above the price. Unknown or absent
        // leaves the screen exactly as a browsing reader sees it.
        // ?onboarding=1: the paywall step at the end of the setup wizard;
        // leaving it or buying goes on to the tour instead of back.
        builder: (context, state) => PremiumScreen(
          source: state.uri.queryParameters['source'],
          gate: PaywallGate.fromId(state.uri.queryParameters['gate']),
          onboarding: state.uri.queryParameters['onboarding'] == '1',
        ),
      ),
      // "Je Pro-dagen zitten erop": once, on the first open after the reverse
      // trial ended. Pushed by `ProPromoTrigger`; the upgrade button replaces
      // it with `/premium`.
      GoRoute(
        path: '/pro-recap',
        builder: (context, state) => const TrialRecapScreen(),
      ),
      // The post-purchase celebration. Reached only by `pushReplacement` from
      // the paywall, so it takes the paywall's place in the stack.
      GoRoute(
        path: '/pro-welkom',
        pageBuilder: (context, state) => CustomTransitionPage<void>(
          key: state.pageKey,
          // ?then=tour: bought during onboarding, so "Aan de slag" goes on to
          // the tour. Only this one value is honoured - never a free path.
          child: ProCelebrationScreen(
            next: state.uri.queryParameters['then'] == 'tour' ? '/tour' : null,
          ),
          transitionDuration: const Duration(milliseconds: 380),
          transitionsBuilder: (context, animation, secondaryAnimation, child) =>
              FadeTransition(
                opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
                child: child,
              ),
        ),
      ),
      // One lesson of a guided study, full screen and outside the tab shell:
      // a lesson is a sitting, and a bottom bar inviting you elsewhere works
      // against it. `?stap=` resumes on the step the reader left off on.
      // One chapter studied on its own ("Losse studie"): the book study's lesson
      // for that chapter, opened without an enrollment. Registered before
      // `/studie/:studyId/:day` so "hoofdstuk" can never be read as a study id.
      // `:book` is a slug or a Dutch book name; `?stap=` as below.
      GoRoute(
        path: '/studie/hoofdstuk/:book/:chapter',
        builder: (context, state) {
          final key = ChapterStudyKey.parse(
            state.pathParameters['book'],
            state.pathParameters['chapter'],
          );
          final step = state.uri.queryParameters['stap'];
          // The interactive lesson, like on the path; `?uitleg=1` asks for the
          // classic one.
          return state.uri.queryParameters['uitleg'] == '1'
              ? ChapterLessonScreen(chapterKey: key, initialStep: step)
              : GuideSignalOnOpen(
                  key: ValueKey('leerpad:$key'),
                  signal: GuideSignal.chapterLessonOpened,
                  child: LeerpadChapterScreen(
                    chapterKey: key,
                    initialStep: step,
                  ),
                );
        },
      ),
      // A practice round, a part test or the herhaling (features/learn).
      GoRoute(
        path: '/studie/ronde',
        builder: (context, state) {
          final query = state.uri.queryParameters;
          return RoundScreen(
            kind: query['kind'] ?? 'review',
            studyId: query['studie'],
            reference: int.tryParse(query['ref'] ?? ''),
          );
        },
      ),
      GoRoute(
        path: '/studie/:studyId/:day',
        builder: (context, state) {
          final studyId = state.pathParameters['studyId']!;
          final day = int.tryParse(state.pathParameters['day'] ?? '') ?? 1;
          // A chapter with an interactive lesson opens that; "Uitleg" on the
          // path asks for the classic one with its commentary.
          if (hasLeerpadLesson(studyId, day) &&
              state.uri.queryParameters['uitleg'] != '1') {
            return LeerpadLessonScreen(
              key: ValueKey('leerpad:$studyId:$day'),
              studyId: studyId,
              day: day,
            );
          }
          return LessonScreen(
            // Keyed by lesson because every lesson-to-lesson move - "Verder
            // met les N", the lesson navigator - is a `context.replace`, and
            // go_router reuses the page for a replace. Without the key the
            // screen kept the previous lesson's state: after finishing les 1
            // the completion card stayed up over les 2's payload, and its
            // "Verder met les 2" replaced /2 with /2 - a tap with no reaction.
            key: ValueKey('lesson:$studyId:$day'),
            studyId: studyId,
            day: day,
            initialStep: state.uri.queryParameters['stap'],
          );
        },
      ),
      GoRoute(path: '/settings', builder: (context, state) => const SettingsScreen()),
      // Beheer. The screen hides itself for a non-admin and every call it
      // makes is re-checked server-side, so the route needs no redirect guard.
      GoRoute(path: '/admin', builder: (context, state) => const AdminScreen()),
      // `/home` was this app's post-login destination before the tab shell
      // landed and the target became `/dashboard`. App review 1.0(5) was
      // rejected because four call sites still pointed here and every one of
      // them dead-ended on the error page. The call sites are fixed; this
      // redirect stays so a stale deep link or a persisted route can never
      // reproduce it.
      GoRoute(path: '/home', redirect: (context, state) => '/dashboard'),
    ],
    // Never strand the user on go_router's default error page: its only
    // affordance is a link to `/`, which bounces through the splash screen and
    // can land straight back here. Apple's reviewer read that loop as the app
    // being unresponsive.
    errorBuilder: (context, state) => _RouteNotFound(location: state.uri.path),
  );
  // Let a tapped notification deep-link through this router (and flush a route
  // a cold-start tap left pending).
  NotificationService.attachRouter(router);
  return router;
});

/// Wires [ApiClient.onSessionExpired] to actually sign the user out.
///
/// `ApiClient` clears the stored tokens itself the moment a refresh fails, but
/// nothing used to be listening: the in-memory auth state stayed "signed in"
/// and the user kept looking at an app that worked, while every authenticated
/// request 401'd and every note, highlight, bookmark or reading position
/// written from then on was silently queued as if it were an offline blip.
/// `main.dart` reads this provider once, before the splash screen can make
/// its first authenticated request, so the hook is always set in time.
final sessionExpiryWiringProvider = Provider<void>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  final router = ref.watch(routerProvider);
  apiClient.onSessionExpired = () {
    ref.read(authControllerProvider.notifier).signOutExpiredSession();
    router.go('/login?expired=1');
  };
});

class _RouteNotFound extends StatelessWidget {
  const _RouteNotFound({required this.location});

  final String location;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Scaffold(
      backgroundColor: AppTheme.paper,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(tr('core.router.app_router.deze-pagina-bestaat-niet'), style: AppTheme.displayLarge),
                const SizedBox(height: 14),
                Text(
                  tr('core.router.app_router.we-konden-niet-vinden-ga-terug', {'location': location}),
                  textAlign: TextAlign.center,
                  style: AppTheme.bodyLead,
                ),
                const SizedBox(height: 32),
                SiteButton(
                  label: tr('core.router.app_router.naar-dashboard'),
                  trailingIcon: Icons.arrow_forward,
                  onPressed: () => context.go('/dashboard'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
