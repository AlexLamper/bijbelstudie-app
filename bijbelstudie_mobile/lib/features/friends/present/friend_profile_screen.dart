import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/notifications/permission_moment.dart'
    show maybeAskAfterFriendAction;
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_button.dart';
import '../../../core/ui/app_widgets.dart';
import '../../../core/ui/lucide_icon.dart';
import '../data/friend_models.dart';
import '../data/friends_failure.dart';
import '../data/friends_repository.dart';
import '../domain/public_profile_url.dart';
import 'friend_block_action.dart';
import 'friend_post_card.dart' show FriendAvatar;
import 'friend_tap_target.dart';
import 'friends_kit.dart';
import 'friends_providers.dart';
import '../../../i18n/format.dart';
import '../../../i18n/i18n.dart';

// ---------------------------------------------------------------- the copy
//
// The Dutch of this screen, kept in one place for the same reason
// `components/friends/profileCopy.ts` exists on the website: these lines are
// the product's promise about who sees what, they are asserted in
// `test/vriendenkring_profile_test.dart`, and the two clients have to agree
// word for word. The strings below are that file's, reused.
//
// House rule, and the one that matters most here: nothing may tell a reader
// *why* a profile is missing. `GET /friends/:userId` answers the same 404 for
// a block in either direction, a deleted account, a malformed id and the
// reader's own id, and no copy on this screen may let a visitor tell those
// apart.

/// The meta line under a friend's name. Same as a kring row.
final String kProfileReadsAlong = tr('friends.friend_profile_screen.leest-mee');
final String kProfileBefriend = tr('friends.friend_profile_screen.vrienden-worden');
final String kProfileBefriending = tr('friends.friend_profile_screen.versturen');
final String kProfileRequestSent =
    tr('friends.friend_profile_screen.verzoek-verstuurd-zodra-het-geaccepteerd-is');
final String kProfileRemove = tr('friends.friend_profile_screen.uit-je-kring-halen');
final String kProfileBlock = tr('friends.friend_profile_screen.blokkeren');
final String kProfileRemoveBody =
    tr('friends.friend_profile_screen.jullie-zien-elkaars-berichten-niet-meer');
final String kProfileRemoveAction = tr('friends.friend_profile_screen.verwijderen');
final String kProfileMutualsHint = tr('friends.friend_profile_screen.vrienden-die-jullie-delen');

/// Any failure that is not a 404. The feature degrades quietly everywhere.
final String kProfileUnavailable = tr('friends.friend_profile_screen.dit-profiel-kan-nu-niet-geladen');

/// The 404, which is deliberately one sentence for four different causes.
/// It names none of them, and it must stay that way.
final String kProfileMissingTitle = tr('friends.friend_profile_screen.dit-profiel-is-niet-beschikbaar');
final String kProfileMissingBody = tr('friends.friend_profile_screen.je-kunt-deze-pagina-nu-niet');

/// "12 vrienden". A count is public; the list is not.
String friendCountLabel(int count) => count == 1 ? tr('friends.friend_profile_screen.1-vriend') : tr('friends.friend_profile_screen.vrienden', {'count': count});

/// "Vrienden sinds maart 2026", or null when there is no usable date.
String? friendsSinceLabel(DateTime? when) {
  if (when == null) return null;
  return tr('friends.friend_profile_screen.vrienden-sinds', {'month': monthName(when.month), 'year': when.year});
}

/// The tail under a capped mutuals list - the server names twelve and
/// `mutualCount` carries the real total, so the rest get a line.
String? moreMutualsLabel(int hidden) {
  if (hidden < 1) return null;
  return hidden == 1 ? tr('friends.friend_profile_screen.en-nog-1-ander') : tr('friends.friend_profile_screen.en-nog-anderen', {'hidden': hidden});
}

/// "3 gezamenlijke vrienden" for a profile, whose count lives on the view and
/// not on the person.
///
/// Routed through [FriendSummary.mutualLabel] rather than formatting a count
/// here, so "0 gezamenlijke vrienden" stays unsayable on this screen too.
String? profileMutualLabel(FriendProfileView view) => FriendSummary(
  userId: view.user.userId,
  name: view.user.name,
  mutualCount: view.mutualCount,
).mutualLabel;

/// The heading over their own kring, which only a friend is shown.
String theirKringTitle(String name) => tr('friends.friend_profile_screen.vrienden-van', {'name': name});

/// Their kring is empty, which is only ever said when the reader IS a friend
/// and so may see the list. See [theirKringState].
String noOtherFriendsLabel(String name) => tr('friends.friend_profile_screen.buiten-jou-heeft-nog-geen-vrienden', {'name': name});

/// The way on to `/gebruiker/<id>`, shown only when that page exists.
String publicProfileLabel(String name) => tr('friends.friend_profile_screen.bekijk-het-profiel-van', {'name': name});

/// The confirm title, the same sentence a kring row asks.
String removeConfirmTitle(String name) => tr('friends.friend_profile_screen.uit-je-kring-halen-2', {'name': name});

// ------------------------------------------------- the null / empty verdict

/// What a profile should do with [FriendProfileView.friends].
enum FriendKringState {
  /// `null` - "niet voor jou te zien". No section at all.
  hidden,

  /// `[]` - a friend whose only friend is the reader. Gets its own line.
  empty,

  /// People to name.
  list,
}

/// The one place the `null` / `[]` distinction is decided, so no renderer has
/// to get it right twice (`theirKringState` in `lib/friends/client.ts`):
///
/// - `null` is "not yours to see" - the reader is not a friend - and the whole
///   section is [FriendKringState.hidden]. An empty-list state there would
///   read as "they have no friends", which is a claim the server never made
///   and the UI must not make either;
/// - `[]` is a friend whose only friend is the reader (their kring comes back
///   with the reader filtered out), which is true, is theirs to know, and gets
///   the [FriendKringState.empty] line;
/// - anything else is the [FriendKringState.list].
FriendKringState theirKringState(List<FriendSummary>? friends) {
  if (friends == null) return FriendKringState.hidden;
  return friends.isEmpty ? FriendKringState.empty : FriendKringState.list;
}

// ------------------------------------------------------------- the screen

/// `/vriendenkring/:userId` - one person, from `GET /api/v1/friends/:userId`.
///
/// The better link target than the public profile page: that one is opt-in and
/// 404s for everyone who did not switch it on, while this answers for anyone
/// the reader is allowed to look at. It links on to that page only when
/// [FriendSummary.publicProfile] says that page is there.
///
/// What is shown is graded by the server, not here: a non-friend's `streak`
/// and `friendsSince` come back zeroed, so those lines are left off
/// rather than printed as zeros, and `friends` is null rather than empty.
class FriendProfileScreen extends ConsumerStatefulWidget {
  const FriendProfileScreen({super.key, required this.userId});

  final String userId;

  @override
  ConsumerState<FriendProfileScreen> createState() => _FriendProfileScreenState();
}

class _FriendProfileScreenState extends ConsumerState<FriendProfileScreen> {
  bool _busy = false;
  bool _invited = false;

  Future<void> _reload() async {
    ref.invalidate(friendProfileProvider(widget.userId));
    try {
      await ref.read(friendProfileProvider(widget.userId).future);
    } catch (_) {}
  }

  Future<void> _invite() async {
    if (_busy) return;
    setState(() => _busy = true);
    final result = await ref
        .read(friendsRepositoryProvider)
        .invite(userId: widget.userId, source: 'link');
    if (!mounted) return;
    setState(() {
      _busy = false;
      _invited = result.ok;
    });
    if (!result.ok) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(result.message)));
      return;
    }
    ref.invalidate(friendsRequestsProvider);
    ref.invalidate(friendSuggestionsProvider);
    // Inviting someone who already asked makes you friends on the spot, so the
    // profile is re-read rather than assumed to be pending.
    await _reload();
    if (!mounted) return;
    // Sending a verzoek is the other half of the earned moment for the social
    // notifications (see `permission_moment.dart`). Once, after the reload, so
    // the sheet does not open over a screen that is still settling.
    await maybeAskAfterFriendAction(context, ref);
  }

  Future<void> _remove(String name) async {
    final confirmed = await askFriendsConfirm(
      context,
      title: removeConfirmTitle(name),
      body: kProfileRemoveBody,
      action: kProfileRemoveAction,
    );
    if (!confirmed || !mounted) return;

    setState(() => _busy = true);
    final ok = await ref.read(friendsRepositoryProvider).removeFriend(widget.userId);
    if (!mounted) return;
    setState(() => _busy = false);
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('friends.friend_profile_screen.dat-lukte-niet-probeer-het-zo'))),
      );
      return;
    }
    ref.invalidate(friendsKringProvider);
    ref.invalidate(friendsFeedProvider);
    await _reload();
  }

  /// Harder than removing, and said so before it happens. After a block the
  /// endpoint answers 404 for this person, which is the right landing: the
  /// same page a stranger gets, so nothing leaks either way.
  Future<void> _block(String name) async {
    setState(() => _busy = true);
    final ok = await confirmAndBlockFriend(
      context,
      ref,
      userId: widget.userId,
      name: name,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) await _reload();
  }

  Future<void> _openPublicProfile() async {
    final uri = Uri.tryParse(publicProfileUrl(widget.userId));
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final async = ref.watch(friendProfileProvider(widget.userId));
    final view = async.value;

    // The error is read before the loading flag: an `AsyncError` still reports
    // `isLoading`, and a failure that renders as a spinner never finishes.
    Widget body;
    if (view == null && async.hasError) {
      final failure = async.error;
      final missing =
          failure is FriendsException && failure.kind == FriendsFailure.notFound;
      body = _ProfileNotice(
        title: missing ? kProfileMissingTitle : tr('friends.friend_profile_screen.even-niet-beschikbaar'),
        body: missing ? kProfileMissingBody : kProfileUnavailable,
        onRetry: missing ? null : _reload,
      );
    } else if (view == null) {
      body = const Center(child: AppLoader());
    } else {
      body = _ProfileBody(
        view: view,
        busy: _busy,
        invited: _invited,
        onInvite: _invite,
        onRemove: _remove,
        onBlock: _block,
        onOpenPublicProfile: _openPublicProfile,
      );
    }

    final title = view?.user.name.trim() ?? '';
    return Scaffold(
      appBar: FriendsHeader(title: title.isEmpty ? tr('friends.friend_profile_screen.vriendenkring') : title),
      body: RefreshIndicator(
        color: AppTheme.teal,
        onRefresh: _reload,
        child: ListView(
          padding: EdgeInsets.fromLTRB(20, 8, 20, 40 + MediaQuery.paddingOf(context).bottom),
          physics: const AlwaysScrollableScrollPhysics(),
          children: [body],
        ),
      ),
    );
  }
}

/// A 404 or a bad moment, in a card. The 404's wording says nothing about the
/// cause, because the server deliberately does not either.
class _ProfileNotice extends StatelessWidget {
  const _ProfileNotice({required this.title, required this.body, this.onRetry});

  final String title;
  final String body;
  final Future<void> Function()? onRetry;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: Column(
        children: [
          const FriendsArt('house', size: 112, awake: false),
          const SizedBox(height: 10),
          Text(title, textAlign: TextAlign.center, style: AppTheme.h3),
          const SizedBox(height: 4),
          Text(body, textAlign: TextAlign.center, style: AppTheme.meta),
          if (onRetry != null) ...[
            const SizedBox(height: 14),
            AppButton(
              label: tr('friends.friend_profile_screen.opnieuw-proberen'),
              kind: AppButtonKind.secondary,
              leadingWidget: LucideIcon(LucideIcons.refreshCw, size: 18, color: AppTheme.ink),
              onPressed: onRetry,
            ),
          ],
        ],
      ),
    );
  }
}

class _ProfileBody extends StatelessWidget {
  const _ProfileBody({
    required this.view,
    required this.busy,
    required this.invited,
    required this.onInvite,
    required this.onRemove,
    required this.onBlock,
    required this.onOpenPublicProfile,
  });

  final FriendProfileView view;
  final bool busy;
  final bool invited;
  final Future<void> Function() onInvite;
  final Future<void> Function(String name) onRemove;
  final Future<void> Function(String name) onBlock;
  final Future<void> Function() onOpenPublicProfile;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final person = view.user;
    final name = person.name.trim().isEmpty ? tr('friends.friend_profile_screen.een-lezer') : person.name.trim();
    final since = view.isFriend ? friendsSinceLabel(person.friendsSince) : null;
    final mutual = profileMutualLabel(view);
    final hiddenMutuals = moreMutualsLabel(view.hiddenMutualCount);
    final kringState = theirKringState(view.visibleFriends);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppCard(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FriendAvatar(name: person.name, image: person.image, size: 64),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(name, maxLines: 2, style: AppTheme.h2),
                        // A non-friend's numbers are zeroed server-side, so the
                        // line is left off rather than printed as zeros.
                        if (view.isFriend)
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  kProfileReadsAlong,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTheme.meta,
                                ),
                              ),
                              if (person.streak > 0) ...[
                                const SizedBox(width: 10),
                                FriendFlame(days: person.streak),
                              ],
                            ],
                          ),
                        Text(friendCountLabel(view.friendCount), style: AppTheme.meta),
                        if (since != null) Text(since, style: AppTheme.meta),
                      ],
                    ),
                  ),
                  if (view.isFriend)
                    // Into the corner of the card.
                    Transform.translate(
                      offset: const Offset(10, -8),
                      child: PopupMenuButton<String>(
                        enabled: !busy,
                        padding: EdgeInsets.zero,
                        position: PopupMenuPosition.under,
                        color: AppTheme.surface,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: BorderSide(color: AppTheme.rule),
                        ),
                        icon: LucideIcon(LucideIcons.ellipsis, size: 20, color: AppTheme.inkMuted),
                        tooltip: tr('friends.friend_profile_screen.meer'),
                        onSelected: (value) {
                          if (value == 'remove') onRemove(name);
                          if (value == 'block') onBlock(name);
                        },
                        itemBuilder: (context) => [
                          _menuItem('remove', LucideIcons.userMinus, kProfileRemove),
                          _menuItem('block', LucideIcons.ban, kProfileBlock, danger: true),
                        ],
                      ),
                    ),
                ],
              ),
              if (!view.isFriend && !invited) ...[
                const SizedBox(height: 14),
                AppButton(
                  label: busy ? kProfileBefriending : kProfileBefriend,
                  onPressed: busy ? null : onInvite,
                ),
              ],
              if (!view.isFriend && invited) ...[
                const SizedBox(height: 12),
                Text(kProfileRequestSent, style: AppTheme.meta),
              ],
              // The one place the public profile page is still worth linking: a
              // deliberate way on to it, shown only when its owner opted in.
              if (person.hasPublicProfile) ...[
                const SizedBox(height: 16),
                Divider(height: 1, thickness: 1, color: AppTheme.rule),
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.centerLeft,
                  child: InkWell(
                    onTap: onOpenPublicProfile,
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(child: Text(publicProfileLabel(name), style: AppTheme.link)),
                          const SizedBox(width: 6),
                          LucideIcon(
                            LucideIcons.externalLink,
                            size: 15,
                            color: AppTheme.tealStrong,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),

        if (mutual != null) ...[
          const SizedBox(height: 22),
          FriendsHeading(mutual, description: kProfileMutualsHint),
          const SizedBox(height: 10),
          if (view.mutuals.isNotEmpty) _PersonList(people: view.mutuals),
          if (hiddenMutuals != null) ...[
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Text(hiddenMutuals, style: AppTheme.meta),
            ),
          ],
        ],

        // `null` is "not yours to see" and gets nothing at all; `[]` is a
        // friend whose only friend is the reader. [theirKringState] owns the
        // call, so this widget never compares against an empty list itself.
        if (kringState != FriendKringState.hidden) ...[
          const SizedBox(height: 22),
          FriendsHeading(theirKringTitle(name)),
          const SizedBox(height: 10),
          if (kringState == FriendKringState.list)
            _PersonList(people: view.visibleFriends!)
          else
            AppCard(
              padding: const EdgeInsets.all(20),
              child: Text(noOtherFriendsLabel(name), style: AppTheme.meta),
            ),
        ],
      ],
    );
  }

  PopupMenuItem<String> _menuItem(String value, String icon, String label, {bool danger = false}) =>
      PopupMenuItem(
        value: value,
        height: 46,
        child: Row(
          children: [
            LucideIcon(icon, size: 19, color: danger ? AppTheme.danger : AppTheme.inkMuted),
            const SizedBox(width: 12),
            Flexible(
              child: Text(
                label,
                style: friendNameStyle.copyWith(
                  fontWeight: FontWeight.w600,
                  color: danger ? AppTheme.danger : AppTheme.ink,
                ),
              ),
            ),
          ],
        ),
      );
}

/// A card of names and faces, each one a way on to that person's own profile.
/// Nothing else: a mutual friend or a friend-of-a-friend is not the subject of
/// this page.
class _PersonList extends StatelessWidget {
  const _PersonList({required this.people});

  final List<FriendSummary> people;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return FriendsRows(
      children: [
        for (final person in people)
          FriendTapTarget(
            onTap: () => openFriendProfile(context, person.userId),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  FriendAvatar(name: person.name, image: person.image, size: 40),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      person.name.trim().isEmpty ? tr('friends.friend_profile_screen.een-lezer') : person.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: friendNameStyle,
                    ),
                  ),
                  LucideIcon(LucideIcons.chevronRight, size: 20, color: AppTheme.inkMuted),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Opens `/vriendenkring/<userId>`, the one way in to [FriendProfileScreen].
///
/// Every name and face in the kring goes through here, so a byline is a link
/// everywhere or nowhere. An empty id is not a route: a post whose author came
/// back without one simply does not open.
void openFriendProfile(BuildContext context, String userId) {
  final id = userId.trim();
  if (id.isEmpty) return;
  GoRouter.of(context).push('/vriendenkring/${Uri.encodeComponent(id)}');
}

/// The same, from inside a bottom sheet: the sheet closes first, so the
/// profile does not open behind it.
///
/// The router is looked up before the pop, because the sheet's own context is
/// no use once its route is gone.
void openFriendProfileFromSheet(BuildContext context, String userId) {
  final id = userId.trim();
  if (id.isEmpty) return;
  final router = GoRouter.of(context);
  Navigator.of(context).pop();
  router.push('/vriendenkring/${Uri.encodeComponent(id)}');
}
