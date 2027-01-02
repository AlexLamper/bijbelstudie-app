import 'package:dio/dio.dart';
import '../../../i18n/content.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/config/app_config.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_button.dart';
import '../../../core/ui/lucide_icon.dart';
import '../../../core/ui/skeleton.dart';
import '../../auth/data/auth_repository.dart';
import '../../auth/domain/display_name.dart';
import '../../auth/present/auth_controller.dart';
import '../../dashboard/present/dashboard_providers.dart';
import '../../learn/present/path_art/path_art_view.dart';
import '../../progress_tree/present/progress_tree_providers.dart';
import '../../notes/present/notes_providers.dart';
import '../../onboarding/present/tour_controller.dart';
import '../data/profile_model.dart';
import '../data/profile_repository.dart';
import '../domain/profile_stats.dart';
import 'profile_activity_feed.dart';
import 'profile_avatar_editor.dart';
import 'profile_menu_sheet.dart';
import 'profile_provider.dart';
import 'profile_ui.dart';
import 'reward_art.dart';
import '../../premium/domain/store_copy.dart';
import '../../premium/present/pro_access_provider.dart';
import '../../premium/present/paywall_route.dart';
import '../../referral/data/referral_repository.dart';
import '../../referral/present/invite_section.dart';
import 'profile_stats_provider.dart';
import '../../../i18n/i18n.dart';

/// Profiel: who you are, what you have read, and what you have done with it.
///
/// The plain navigation this screen used to list lives in the hamburger sheet
/// now ([showProfileMenuSheet]); the screen itself carries the account's own
/// numbers - streak, books, notities, badges - and the activity they produced.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(profileProvider);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        bottom: false,
        child: profileAsync.when(
          loading: () => const _ProfileSkeleton(),
          error: (error, __) => _signedOut(error)
              // A dead session is not a network failure: "opnieuw proberen"
              // would just fail again, so offer the only thing that helps.
              ? Center(
                  child: ProfileMessage(
                    art: 'house',
                    title: tr('profile.profile_screen.je-bent-uitgelogd'),
                    body: tr('profile.profile_screen.log-opnieuw-in-om-je-profiel'),
                    action: AppButton(
                      label: tr('profile.profile_screen.inloggen'),
                      expand: false,
                      onPressed: () => context.go('/login'),
                    ),
                  ),
                )
              : ProfileLoadError(
                  title: tr('profile.profile_screen.profiel-niet-geladen'),
                  onRetry: () => ref.invalidate(profileProvider),
                ),
          data: (profile) => RefreshIndicator(
            color: AppTheme.teal,
            backgroundColor: AppTheme.paperRaised,
            onRefresh: () => _refresh(ref),
            child: _ProfileBody(profile: profile),
          ),
        ),
      ),
    );
  }

  /// True when the profile request came back as "no valid session" rather than
  /// as a transport failure.
  static bool _signedOut(Object error) =>
      error is DioException && error.response?.statusCode == 401;

  /// Pull-to-refresh: every request the body reads from is repeated together,
  /// and the spinner stays up until the last one lands rather than the first.
  ///
  /// Failures are swallowed here on purpose. Each provider keeps its own error
  /// state and the widget reading it already shows that; a rejected future
  /// would only surface again as an unhandled exception from the indicator.
  static Future<void> _refresh(WidgetRef ref) async {
    Future<void> quiet(Future<Object?> request) async {
      try {
        await request;
      } catch (_) {}
    }

    await Future.wait<void>([
      quiet(ref.refresh(profileProvider.future)),
      quiet(ref.refresh(dashboardProvider.future)),
      quiet(ref.refresh(notesListProvider.future)),
      quiet(ref.refresh(highlightsListProvider.future)),
      quiet(ref.refresh(bookmarksProvider.future)),
      quiet(ref.refresh(referralOverviewProvider.future)),
      // This refresh keeps what is on screen if the fetch fails.
      ref.read(treeStateProvider.notifier).refresh(),
    ]);
  }
}

class _ProfileBody extends ConsumerWidget {
  const _ProfileBody({required this.profile});

  final ProfileModel profile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    AppTheme.dependOn(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
      // Always scrollable, so the pull-to-refresh around it works on a body
      // that happens to be shorter than the screen.
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4),
          child: _HeaderBar(profile: profile),
        ),
        // Invisible: fires an owed level-up celebration from the Profiel tab.
        const LevelUpCelebrationHost(),
        Padding(
          padding: const EdgeInsets.only(left: 4, top: 14),
          child: _ProfileHeader(profile: profile),
        ),
        const SizedBox(height: 22),
        const _StatTiles(),
        const SizedBox(height: 16),
        const _BadgesCard(),
        const SizedBox(height: 8),
        if (content.dutchExtras) const _LibraryTile(),

        // Brings its own header and spacing, and renders nothing when the
        // invite data is unavailable.
        const InviteSection(),

        const SizedBox(height: 22),
        ProfileSectionHeading(tr('profile.profile_screen.activiteit')),
        const SizedBox(height: 10),
        ProfileActivityFeed(profile: profile),

        const SizedBox(height: 20),
        // Provenance, not decoration: App Store review checks it on scripture
        // apps (guideline 5.2), so a blanket "publiek domein" that is no longer
        // true of everything shipped is worse than saying nothing. Two sources
        // are licensed rather than public domain - the NBG-vertaling 1951 and
        // KingComments - and both are named here for that reason.
        Text(
          tr('profile.profile_screen.de-meeste-vertalingen-en-commentaren-in'),
          style: AppTheme.small,
        ),

        const SizedBox(height: 20),
        AppButton(
          label: tr('profile.profile_screen.uitloggen'),
          kind: AppButtonKind.secondary,
          leadingWidget: LucideIcon(
            LucideIcons.logOut,
            size: 17,
            color: AppTheme.ink,
          ),
          onPressed: () async {
            await ref.read(authControllerProvider.notifier).logout();
            if (context.mounted) context.go('/login');
          },
        ),
        const SizedBox(height: 6),
        // Guideline 5.1.1(v): deletion must be reachable without leaving the
        // app, so it stays on the screen itself rather than in the menu sheet.
        _DangerTextButton(
          label: tr('profile.profile_screen.account-verwijderen'),
          onPressed: () => _confirmDelete(context, ref),
        ),
      ],
    );
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        AppTheme.dependOn(dialogContext);
        return ProfileDialogFrame(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(tr('profile.profile_screen.account-verwijderen'), style: AppTheme.h2),
              for (final line in [
                tr('profile.profile_screen.je-account-voortgang-notities-markeringen-bladwi'),
                tr('profile.profile_screen.log-je-daarna-opnieuw-in-met', {'googleOf': StoreCopy.isPlay ? tr('profile.profile_screen.google') : tr('profile.profile_screen.google-of-apple')}),
                tr('profile.profile_screen.heb-je-een-abonnement-via-zeg', {'storeInSentence': StoreCopy.storeInSentence, 'manageLocation': StoreCopy.manageLocation, 'appleStaat': StoreCopy.isPlay ? tr('profile.profile_screen.het-stopt-niet-vanzelf-als-je') : tr('profile.profile_screen.apple-staat-niet-toe-dat-een')}),
              ]) ...[
                const SizedBox(height: 10),
                Text(line, style: AppTheme.body),
              ],
              const SizedBox(height: 18),
              AppButton(
                label: tr('profile.profile_screen.definitief-verwijderen'),
                kind: AppButtonKind.danger,
                onPressed: () => Navigator.of(dialogContext).pop(true),
              ),
              const SizedBox(height: 4),
              AppButton(
                label: tr('profile.profile_screen.annuleren'),
                kind: AppButtonKind.text,
                onPressed: () => Navigator.of(dialogContext).pop(false),
              ),
            ],
          ),
        );
      },
    );

    if (confirmed != true) return;

    try {
      await ref.read(profileRepositoryProvider).deleteAccount();
    } catch (e) {
      if (!context.mounted) return;
      // The server says why when it refuses (a protected admin account, a
      // rate limit); a bare "mislukt" hid that and read as a broken button.
      final body = e is DioException ? e.response?.data : null;
      final message = body is Map
          ? AuthRepository.authErrorMessage(body, tr('profile.profile_screen.verwijderen-mislukt'))
          : tr('profile.profile_screen.verwijderen-mislukt-probeer-het-opnieuw');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
      return;
    }
    // The account is gone. Signing out is best-effort from here: the server
    // already revoked every token, so a failing sign-out call must not keep
    // the screen on an account that no longer exists.
    try {
      await ref.read(authControllerProvider.notifier).logout();
    } catch (_) {}
    if (context.mounted) context.go('/login');
  }
}

/// The way into the Bibliotheek (`/bronnen`).
class _LibraryTile extends StatelessWidget {
  const _LibraryTile();

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return AppTile(
      padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
      onTap: () => context.go('/bronnen'),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppTheme.paperSunkenStrong,
              borderRadius: BorderRadius.circular(AppTheme.radiusMd),
            ),
            child: LucideIcon(
              LucideIcons.library,
              size: 20,
              color: AppTheme.inkMuted,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr('profile.profile_screen.bibliotheek'),
                  style: AppTheme.body.copyWith(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    height: 1.45,
                    color: AppTheme.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  tr('profile.profile_screen.belijdenis-catechismus-formulieren-en-de-kerkord'),
                  style: AppTheme.small,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          LucideIcon(
            LucideIcons.chevronRight,
            size: 18,
            color: AppTheme.inkMuted,
          ),
        ],
      ),
    );
  }
}

/// A text button in red, for what cannot be undone.
class _DangerTextButton extends StatelessWidget {
  const _DangerTextButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        minimumSize: const Size.fromHeight(44),
        foregroundColor: AppTheme.danger,
        textStyle: AppTheme.buttonLabel.copyWith(fontSize: 15, height: 1.25),
      ),
      child: Text(label),
    );
  }
}

/// The heading above a section on Profiel, indented 4 so it sits over the
/// card's text rather than over its border.
class ProfileSectionHeading extends StatelessWidget {
  const ProfileSectionHeading(this.title, {super.key});

  final String title;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(title, style: AppTheme.h2),
    );
  }
}

/// The top bar: the section label on the left, the three controls that lead
/// somewhere real on the right - share the app, settings, the rest of the menu.
class _HeaderBar extends ConsumerWidget {
  const _HeaderBar({required this.profile});

  final ProfileModel profile;

  /// What the share button hands out: the product, not the reader. The personal
  /// invite link is its own card further down ([InviteSection]) and gives away
  /// a week of Pro, which is not what a bare share button should do.
  ///
  /// The text names what the app does - lezen, uitleg, aantekeningen, studies -
  /// instead of claiming the sender loves it. A testimonial someone else wrote
  /// is the one thing nobody forwards.
  ///
  /// It links to [AppConfig.appLinkUrl], not the bare site: now that the app is
  /// in Google Play as well, `/app` puts the recipient in their own store
  /// instead of on a page that asks which phone they have.
  Future<void> _shareApp(BuildContext context) async {
    final box = context.findRenderObject() as RenderBox?;
    final origin = box != null ? box.localToGlobal(Offset.zero) & box.size : null;
    try {
      await Share.share(
        tr('profile.profile_screen.met-bijbelstudie-lees-je-de-bijbel', {'appLinkUrl': AppConfig.appLinkUrl}),
        sharePositionOrigin: origin,
      );
    } on Exception {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr('profile.profile_screen.delen-is-niet-gelukt'))),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    AppTheme.dependOn(context);
    return SizedBox(
      height: 44,
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                tr('profile.profile_screen.profiel'),
                semanticsLabel: tr('profile.profile_screen.profiel-2'),
                style: AppTheme.small.copyWith(
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.2,
                  color: AppTheme.inkFaint,
                ),
              ),
            ),
          ),
          Builder(
            builder: (shareContext) => ProfileIconButton(
              label: tr('profile.profile_screen.deel-de-app'),
              icon: LucideIcons.share,
              onTap: () => _shareApp(shareContext),
            ),
          ),
          const SizedBox(width: 4),
          ProfileIconButton(
            label: tr('profile.profile_screen.instellingen'),
            icon: LucideIcons.settings,
            onTap: () => context.push('/settings'),
          ),
          const SizedBox(width: 4),
          // The last glyph ends where the cards do.
          Transform.translate(
            offset: const Offset(8, 0),
            child: ProfileIconButton(
              label: tr('profile.profile_screen.menu'),
              icon: LucideIcons.menu,
              iconSize: 23,
              onTap: () => showProfileMenuSheet(context, ref, profile),
            ),
          ),
        ],
      ),
    );
  }
}

/// Name and status chips on the left, the avatar on the right.
///
/// No e-mail address: it is not something the reader needs to be told, it is
/// the longest string on the screen, and for an Apple Hide-My-Email account it
/// is noise. The two chips under the name say the things that do change.
class _ProfileHeader extends ConsumerWidget {
  const _ProfileHeader({required this.profile});

  final ProfileModel profile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = displayFirstName(profile.name, profile.email) == null
        ? tr('profile.profile_screen.gebruiker')
        : profile.name.trim();
    final stats = ref.watch(profileStatsProvider).value;
    final isPro = profile.isPro || ref.watch(hasProProvider);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          // Up 4, so the name's capitals line up with the top of the photo.
          child: Transform.translate(
            offset: const Offset(0, -4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        name,
                        style: AppTheme.h1.copyWith(
                          fontSize: 29,
                          letterSpacing: -.6,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    _RenameButton(profile: profile),
                  ],
                ),
                const SizedBox(height: 5),
                Wrap(
                  spacing: 5,
                  runSpacing: 5,
                  children: [
                    if (isPro)
                      // Opens the subscriber's status and the manage-
                      // subscription link; /premium never shows them prices.
                      _StatusChip(
                        onTap: () => context.push('/premium'),
                        padding: const EdgeInsets.symmetric(horizontal: 7),
                        children: [
                          _ChipWord(
                            tr('profile.profile_screen.pro'),
                            bold: true,
                            color: _ChipColor.pro,
                          ),
                          _ChipWord(
                            profile.isProFromWeb
                                ? tr('profile.profile_screen.via-web')
                                // The reverse trial: Pro for the first three
                                // active days, nothing bought.
                                : profile.isProFromTrial
                                    ? tr('profile.profile_screen.proefdagen')
                                    : tr('profile.profile_screen.actief'),
                          ),
                        ],
                      )
                    else
                      // Guideline 3.1.1: only a non-subscriber is offered the
                      // purchase route. The tour anchor sits on this chip
                      // alone - on the row it used to be on, the spotlight also
                      // took in the streak chip beside it.
                      TourAnchor(
                        id: TourAnchorIds.profilePro,
                        child: _StatusChip(
                          onTap: () =>
                              openPaywall(context, source: 'app_profile'),
                          padding: const EdgeInsets.symmetric(horizontal: 7),
                          children: [
                            _ChipWord(tr('profile.profile_screen.pro'), bold: true, color: _ChipColor.pro),
                            _ChipWord(tr('profile.profile_screen.bekijk')),
                          ],
                        ),
                      ),
                    if (stats != null)
                      _StatusChip(
                        onTap: () => context.go('/dashboard'),
                        padding: const EdgeInsets.fromLTRB(5, 0, 7, 0),
                        children: [
                          const RewardFlame(size: 11, plain: true),
                          _ChipWord(
                            '${stats.streak} '
                            '${stats.streak == 1 ? tr('profile.profile_screen.dag') : tr('profile.profile_screen.dagen')}',
                            bold: true,
                            color: _ChipColor.ink,
                          ),
                          _ChipWord(tr('profile.profile_screen.reeks')),
                        ],
                      ),
                    // The vriesdagen, beside the reeks they protect. Without a
                    // number here the bank was invisible until one was spent -
                    // or until a reeks ended that one should have saved.
                    if (stats != null && stats.freezes > 0)
                      _StatusChip(
                        onTap: () => context.go('/dashboard'),
                        padding: const EdgeInsets.fromLTRB(5, 0, 7, 0),
                        children: [
                          LucideIcon(
                            LucideIcons.snowflake,
                            size: 11,
                            strokeWidth: 2.4,
                            color: AppTheme.frost,
                          ),
                          _ChipWord(
                            '${stats.freezes}',
                            bold: true,
                            color: _ChipColor.ink,
                          ),
                          _ChipWord(
                            stats.freezes == 1 ? tr('profile.profile_screen.vriesdag') : tr('profile.profile_screen.vriesdagen'),
                          ),
                        ],
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 12),
        // The reader's own photo; tapping it opens the upload flow.
        ProfileAvatarEditor(profile: profile, size: 96),
      ],
    );
  }
}

/// Which of the three inks a word in a chip takes.
enum _ChipColor { pro, ink, muted }

/// One word inside a [_StatusChip]. Two sizes of nothing: every word is 10, and
/// only the weight and the colour change, so the chips stay 20 high whatever
/// goes in them.
class _ChipWord extends StatelessWidget {
  const _ChipWord(this.text, {this.bold = false, this.color = _ChipColor.muted});

  final String text;
  final bool bold;
  final _ChipColor color;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Text(
      text,
      style: TextStyle(
        fontFamily: AppTheme.sansFontName,
        fontSize: 10,
        height: 1,
        fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
        letterSpacing: color == _ChipColor.pro ? 0.4 : null,
        color: switch (color) {
          _ChipColor.pro => AppTheme.tealStrong,
          _ChipColor.ink => AppTheme.ink,
          _ChipColor.muted => AppTheme.inkMuted,
        },
      ),
    );
  }
}

/// A 20-high pill under the name. Small enough that it reads as a label rather
/// than a button, so the whole chip is the tap target instead of carrying one.
class _StatusChip extends StatelessWidget {
  const _StatusChip({
    required this.children,
    required this.padding,
    this.onTap,
  });

  final List<Widget> children;
  final EdgeInsets padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final chip = Container(
      height: 20,
      padding: padding,
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(AppTheme.radiusPill),
        border: Border.all(color: AppTheme.ruleStrong),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const SizedBox(width: 3),
            children[i],
          ],
        ],
      ),
    );
    if (onTap == null) return chip;
    return InkWell(
      borderRadius: BorderRadius.circular(AppTheme.radiusPill),
      onTap: onTap,
      child: chip,
    );
  }
}

/// The rename control, beside the name it changes.
///
/// A pencil next to the name rather than on the avatar: the avatar carries its
/// own camera badge for the photo (see [ProfileAvatarEditor]).
class _RenameButton extends ConsumerWidget {
  const _RenameButton({required this.profile});

  final ProfileModel profile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    AppTheme.dependOn(context);
    return ProfileIconButton(
      label: tr('profile.profile_screen.naam-wijzigen'),
      icon: LucideIcons.pencil,
      iconSize: 16,
      size: 36,
      color: AppTheme.inkMuted,
      onTap: () => showProfileNameDialog(context, ref, profile),
    );
  }
}

/// The three figures worth the top of the screen: books opened, days in the app
/// this year, and the streak.
///
/// It used to be four tiles, two of which (Bladwijzers, Notities) only repeated
/// what the Notities tab in the tab bar already leads to. Three leaves each tile
/// wide enough for a two-line label and a number at a readable size.
class _StatTiles extends ConsumerWidget {
  const _StatTiles();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(profileStatsProvider).value;
    final streak = stats?.streak;

    // IntrinsicHeight, not `CrossAxisAlignment.stretch`: inside a ListView the
    // Row has no bounded height to stretch into, and the tiles still have to
    // end level when one label wraps.
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _StatTile(
              label: tr('profile.profile_screen.bijbelboeken'),
              value: stats?.booksRead.toString(),
              unit: '/${ProfileStats.canonBooks}',
              unitGap: 1,
              onTap: () => context.push('/profile/bijbel'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _StatTile(
              label: tr('profile.profile_screen.dagen-in-de-app-dit-jaar'),
              // Null on a server that predates the field: the device only sees
              // the last 7 days, so there is nothing honest to fall back on.
              value: stats?.activeDaysThisYear?.toString(),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _StatTile(
              label: tr('profile.profile_screen.leesreeks'),
              flame: true,
              value: streak?.toString(),
              unit: streak == 1 ? tr('profile.profile_screen.dag') : tr('profile.profile_screen.dagen'),
              unitGap: 4,
              onTap: () => context.go('/dashboard'),
            ),
          ),
        ],
      ),
    );
  }
}

/// One figure: its label up top, the number under it.
class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.label,
    required this.value,
    this.unit,
    this.unitGap = 4,
    this.flame = false,
    this.onTap,
  });

  final String label;

  /// Null while the figure has not loaded, or when the server cannot give it.
  final String? value;
  final String? unit;
  final double unitGap;
  final bool flame;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return AppTile(
      radius: 14,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Two lines, always reserved: the three numbers stay level whether a
          // label wraps or not.
          SizedBox(
            height: 25,
            child: Text(
              label.toUpperCase(),
              semanticsLabel: label,
              style: AppTheme.small.copyWith(
                fontSize: 9,
                fontWeight: FontWeight.w600,
                letterSpacing: .7,
                height: 1.35,
                color: AppTheme.inkFaint,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(height: 12),
          // The flame stays outside the baseline row: a painted widget has no
          // baseline and crashes the layout under IntrinsicHeight.
          Row(
            children: [
              if (flame) ...[
                const SizedBox(height: 21, child: RewardFlame(size: 22)),
                const SizedBox(width: 5),
              ],
              Flexible(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Flexible(
                      child: Text(
                        value ?? '-',
                        style: AppTheme.statNumber.copyWith(
                          fontSize: 21,
                          letterSpacing: -.6,
                          height: 1,
                          color: AppTheme.ink,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (unit != null && value != null) ...[
                      SizedBox(width: unitGap),
                      Text(
                        unit!,
                        style: AppTheme.small.copyWith(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          height: 1,
                          color: AppTheme.inkFaint,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The front of the rewards: how many, the last four coins and the way in to
/// the rest ([BadgesScreen] at `/profile/badges`).
class _BadgesCard extends ConsumerWidget {
  const _BadgesCard();

  /// How many coins are drawn before the rest become "+n".
  static const _shown = 4;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    AppTheme.dependOn(context);
    final badges = ref.watch(profileBadgesProvider);
    if (badges.isEmpty) return const _BadgesSkeleton();

    // Granted oldest first, shown newest first.
    final earned = badges.where((badge) => badge.unlocked).toList();
    final newest = earned.reversed.take(_shown).toList();
    final more = earned.length - newest.length;
    final left = badges.length - earned.length;

    return AppTile(
      padding: const EdgeInsets.all(16),
      onTap: () => context.push('/profile/badges'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(child: Text(tr('profile.profile_screen.beloningen'), style: AppTheme.h3)),
              const SizedBox(width: 8),
              Text(tr('profile.profile_screen.van', {'earned': earned.length, 'badges': badges.length}), style: AppTheme.meta),
            ],
          ),
          if (earned.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(
                children: [
                  const ArtPicture('chestClosed', size: 56, ground: false),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      tr('profile.profile_screen.je-eerste-beloning-komt-zodra-je'),
                      style: AppTheme.body,
                    ),
                  ),
                ],
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.only(top: 14, bottom: 12),
              child: LayoutBuilder(
                builder: (context, box) {
                  // Five across the card, whatever its width; fewer start left.
                  const slots = _shown + 1;
                  final size = ((box.maxWidth - 4 * 4) / slots).clamp(40.0, 56.0);
                  final gap = ((box.maxWidth - slots * size) / (slots - 1)).clamp(4.0, 24.0);
                  return Row(
                    children: [
                      for (var i = 0; i < newest.length; i++) ...[
                        if (i > 0) SizedBox(width: gap),
                        RewardMedal(
                          art: newest[i].definition.art,
                          size: size,
                          artSize: size * 40 / 56,
                        ),
                      ],
                      if (more > 0) ...[
                        SizedBox(width: gap),
                        RewardMedal.more(more, size: size),
                      ],
                    ],
                  );
                },
              ),
            ),
          Row(
            children: [
              Expanded(
                child: Text(
                  earned.isEmpty
                      ? tr('profile.profile_screen.nog-geen-beloning-verdiend')
                      : left == 0
                      ? tr('profile.profile_screen.je-hebt-ze-allemaal')
                      : tr('profile.profile_screen.nog-te-verdienen', {'left': left}),
                  style: AppTheme.meta,
                ),
              ),
              Text(tr('profile.profile_screen.alle-beloningen'), style: AppTheme.link),
            ],
          ),
        ],
      ),
    );
  }
}

class _BadgesSkeleton extends StatelessWidget {
  const _BadgesSkeleton();

  @override
  Widget build(BuildContext context) {
    return const SkeletonCard(
      padding: EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Skeleton(height: 16, width: 110),
              Skeleton(height: 13, width: 64),
            ],
          ),
          SizedBox(height: 14),
          Row(
            children: [
              Skeleton.circle(56),
              SizedBox(width: 8),
              Skeleton.circle(56),
              SizedBox(width: 8),
              Skeleton.circle(56),
              SizedBox(width: 8),
              Skeleton.circle(56),
            ],
          ),
          SizedBox(height: 16),
          Skeleton(height: 13, width: 130),
        ],
      ),
    );
  }
}

class _ProfileSkeleton extends StatelessWidget {
  const _ProfileSkeleton();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 64, 20, 40),
      children: [
        const Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Skeleton(height: 26, width: 170),
                  SizedBox(height: 9),
                  Skeleton(height: 20, width: 150, radius: 999),
                ],
              ),
            ),
            SizedBox(width: 12),
            Skeleton.circle(96),
          ],
        ),
        const SizedBox(height: 22),
        const Row(
          children: [
            Expanded(
              child: SkeletonCard(height: 82, child: SizedBox.shrink()),
            ),
            SizedBox(width: 10),
            Expanded(
              child: SkeletonCard(height: 82, child: SizedBox.shrink()),
            ),
            SizedBox(width: 10),
            Expanded(
              child: SkeletonCard(height: 82, child: SizedBox.shrink()),
            ),
          ],
        ),
        const SizedBox(height: 22),
        const _BadgesSkeleton(),
        const SizedBox(height: 22),
        const Skeleton(height: 18, width: 100),
        const SizedBox(height: 10),
        const SkeletonCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Skeleton.circle(34),
                  SizedBox(width: 10),
                  Expanded(child: Skeleton(height: 12, width: 160)),
                ],
              ),
              SizedBox(height: 14),
              SkeletonText(lines: 3, lineHeight: 11),
            ],
          ),
        ),
      ],
    );
  }
}
