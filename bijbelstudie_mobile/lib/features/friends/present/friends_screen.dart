import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/config/app_config.dart';
import '../../../core/ui/app_widgets.dart';
import '../../referral/data/referral_repository.dart';
import '../data/friend_models.dart';
import '../data/friends_repository.dart';
import 'contacts/connect_contacts_button.dart';
import 'contacts/contact_discovery_providers.dart';
import 'contacts/contact_invite_section.dart';
import 'friend_block_action.dart';
import 'friend_comments_sheet.dart';
import 'friend_feed_timeline.dart';
import 'friend_post_card.dart';
import 'friend_profile_screen.dart';
import 'friend_report_sheet.dart';
import 'friend_rows.dart';
import 'friend_suggestions_section.dart';
import 'friend_tap_target.dart';
import 'friends_entry_providers.dart';
import 'friends_error_card.dart';
import 'friends_kring_tab.dart';
import 'friends_people_tab.dart';
import 'friends_providers.dart';

/// `/vriendenkring` - one scrolling page, modelled on YouVersion: "Mensen die
/// je misschien kent" with "Verbind Contacten" in it, then the feed. Any
/// verzoeken waiting for an answer go above all of it. The kring itself (and the
/// blocked list) is the second tab, "Je vrienden"; the third, "Ontdek", is the
/// people list with a name search ([FriendsPeopleTab]).
///
/// While the contacts are not connected and there is no kring yet
/// ([friendsContactsGateProvider]), the page is only the invitation to connect
/// them, with the code-or-link route under it for whoever would rather not.
///
/// Reached from the Start tab's header button and from "Alles bekijken" under
/// "Bij je vrienden"; it has no tab of its own.
class FriendsScreen extends ConsumerStatefulWidget {
  const FriendsScreen({super.key});

  @override
  ConsumerState<FriendsScreen> createState() => _FriendsScreenState();
}

class _FriendsScreenState extends ConsumerState<FriendsScreen> {
  AppLifecycleListener? _lifecycle;
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    // Opening the screen is what "gezien" means, so the badge and the dot on
    // Start clear here rather than on any tap that happens to land in the feed.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(friendsFeedProvider.notifier).markSeen();
      final people = ref.read(friendSuggestionsProvider).value?.suggestions ?? const [];
      ref
          .read(friendsEntrySeenProvider.notifier)
          .markOpened(suggestionIds: people.map((person) => person.userId));
    });
    // Access granted or taken away in the Settings app shows up on return.
    _lifecycle = AppLifecycleListener(
      onResume: () => ref.invalidate(contactsConnectedProvider),
    );
  }

  @override
  void dispose() {
    _lifecycle?.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    await ref.read(friendsFeedProvider.notifier).refresh();
    ref.invalidate(friendsKringProvider);
    ref.invalidate(friendsRequestsProvider);
    ref.invalidate(friendsSettingsProvider);
    ref.invalidate(friendSuggestionsProvider);
    ref.invalidate(friendsPeopleProvider);
    ref.invalidate(contactsConnectedProvider);
  }

  /// "Verbind Contacten": straight to the OS prompt, with the disclosure
  /// printed on the card the reader just tapped.
  ///
  /// There is no page in between any more. The ordering Play asks for still
  /// holds, because the disclosure is *on* that card and the controller still
  /// refuses to touch the address book until this call has written down that
  /// it was accepted.
  Future<void> _connectContacts() async {
    await startContactsMatch(context, ref);
    if (!mounted) return;
    ref.invalidate(contactsConnectedProvider);
  }

  @override
  Widget build(BuildContext context) {
    // Suggestions that arrive while the screen is open count as seen.
    ref.listen(friendSuggestionsProvider, (_, next) {
      final people = next.value?.suggestions;
      if (people == null || people.isEmpty) return;
      ref
          .read(friendsEntrySeenProvider.notifier)
          .markSuggestionsSeen(people.map((person) => person.userId));
    });
    // A finished match can change who is suggested and who is in the kring.
    ref.listen(contactDiscoveryProvider.select((state) => state.stage), (previous, next) {
      if (next != ContactDiscoveryStage.matched || previous == next) return;
      ref.invalidate(friendSuggestionsProvider);
      ref.invalidate(friendsKringProvider);
      ref.invalidate(friendsRequestsProvider);
    });

    final gated = ref.watch(friendsContactsGateProvider);
    final requestsAsync = ref.watch(friendsRequestsProvider);

    // Gated (no contacts, no kring) the Overzicht page is only the invitation,
    // but the tabs stay: Ontdek is exactly what a reader with nobody yet needs.
    final tab = _tab;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Vriendenkring'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(52),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: Align(
              alignment: Alignment.centerLeft,
              child: AppSegmentedControl(
                labels: const ['Overzicht', 'Je vrienden', 'Ontdek'],
                selectedIndex: tab,
                onChanged: (index) => setState(() => _tab = index),
              ),
            ),
          ),
        ),
      ),
      body: RefreshIndicator(
        color: AppTheme.teal,
        onRefresh: _refresh,
        child: tab == 2
            ? const FriendsPeopleTab()
            : tab == 1
            ? const _KringTab()
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  // Waiting requests first: under the suggestions they were
                  // off screen and easy to miss.
                  _IncomingRequests(async: requestsAsync),
                  _FriendsStrip(onAll: () => setState(() => _tab = 1)),
                  _PeopleYouMayKnow(
                    onConnect: _connectContacts,
                    onDiscover: () => setState(() => _tab = 2),
                  ),
                  if (gated) ...[
                    Text(
                      'Liever zonder je contacten? Nodig iemand uit met je link of code.',
                      style: AppTheme.caption.copyWith(fontSize: 13),
                    ),
                    const SizedBox(height: 10),
                    const InviteFriendsCard(),
                  ] else ...[
                    const _Feed(),
                  ],
                ],
              ),
      ),
    );
  }
}

/// "Je vrienden": the kring as one white card with a horizontal row of faces
/// and an "Alles" link to the Je vrienden tab. Nothing while the kring is
/// empty or not loaded (the sections below carry those states).
class _FriendsStrip extends ConsumerWidget {
  const _FriendsStrip({required this.onAll});

  final VoidCallback onAll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    AppTheme.dependOn(context);
    final friends = ref.watch(friendsKringProvider).value?.friends ?? const <FriendSummary>[];
    if (friends.isEmpty) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: Text('Je vrienden', style: AppTheme.displayBase),
                ),
              ),
              TextButton(
                onPressed: onAll,
                style: TextButton.styleFrom(
                  minimumSize: const Size(44, 44),
                  foregroundColor: AppTheme.isDark ? AppTheme.teal : AppTheme.tealStrong,
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Alles', style: TextStyle(fontWeight: FontWeight.w600)),
                    Icon(Icons.chevron_right, size: 18),
                  ],
                ),
              ),
            ],
          ),
          AppCard(
            padding: EdgeInsets.zero,
            child: SizedBox(
              height: 100,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                itemCount: friends.length,
                separatorBuilder: (_, __) => const SizedBox(width: 16),
                itemBuilder: (context, i) {
                  final friend = friends[i];
                  final name = friend.name.trim().isEmpty ? 'Vriend' : friend.name.trim();
                  return SizedBox(
                    width: 56,
                    child: FriendTapTarget(
                      onTap: () => openFriendProfile(context, friend.userId),
                      child: Column(
                        children: [
                          FriendAvatar(name: friend.name, image: friend.image, size: 56),
                          const SizedBox(height: 8),
                          Text(
                            name.split(' ').first,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTheme.bodyStrong.copyWith(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: scheme.onSurface,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// "Mensen die je misschien kent", the top of the page when no request waits.
///
/// With contact matching on and the contacts not connected, "Verbind
/// Contacten" sits right under the title, so it is in view the moment the
/// screen opens. Once they are connected the rows take its place, with a quiet
/// way to look through the address book again.
class _PeopleYouMayKnow extends ConsumerWidget {
  const _PeopleYouMayKnow({required this.onConnect, required this.onDiscover});

  final VoidCallback onConnect;

  /// Switches to the Ontdek tab.
  final VoidCallback onDiscover;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    AppTheme.dependOn(context);
    final offeredAsync = ref.watch(contactDiscoveryOfferedProvider);
    final offered = offeredAsync.value == true;
    final connected = ref.watch(contactsConnectedProvider).value;

    // Contact matching off (the build or the server), or not known yet: the
    // friends-of-friends list, with a real loading, empty and error state.
    if (!offered || connected == null) {
      // The build wants contact matching but the pepper endpoint did not hand
      // one out (503 while `FRIENDS_CONTACT_PEPPER` is unset, or unreachable):
      // say so instead of leaving the entry point out without a word.
      final contactsDown = AppConfig.contactMatchingEnabled && offeredAsync.value == false;
      return Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SectionHeader(
              title: 'Mensen die je misschien kent',
              description: 'Vrienden van de mensen in je kring.',
            ),
            if (contactsDown) ...[
              const SizedBox(height: 12),
              Text(
                'Contacten zoeken is nu niet beschikbaar.',
                style: AppTheme.caption.copyWith(fontSize: 13),
              ),
              const SizedBox(height: 10),
            ],
            FriendSuggestionsSection(showHeader: false, onDiscover: onDiscover),
          ],
        ),
      );
    }

    // Connected and still nobody in the kring: the whole point of connecting
    // is to see people, so they come first and in full - who in the address
    // book is here, who is one step away, and who to invite.
    final kring = ref.watch(friendsKringProvider).value;
    if (connected && kring != null && kring.friends.isEmpty) {
      return _FirstFriends(onRescan: onConnect);
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(
            title: 'Mensen die je misschien kent',
            // Short on purpose now that the card under it carries the
            // disclosure: two paragraphs of explaining read as a warning.
            description: connected
                ? 'Uit je contacten en uit de kring van je vrienden.'
                : 'Zie wie je al kent. Je kiest zelf wie je uitnodigt.',
          ),
          const SizedBox(height: 12),
          if (!connected) ConnectContactsButton(onPressed: onConnect),
          FriendSuggestionsSection(showHeader: false, onDiscover: onDiscover),
          if (connected) _RescanButton(onPressed: onConnect),
        ],
      ),
    );
  }
}

/// "Contacten opnieuw doorzoeken". Tapping it accepts the disclosure as this
/// build words it, so for a reader who connected under older wording the
/// current lines are printed right under it.
class _RescanButton extends ConsumerWidget {
  const _RescanButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(contactsDisclosureCurrentProvider).value ?? true;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextButton.icon(
          onPressed: onPressed,
          icon: const Icon(Icons.refresh, size: 18),
          label: const Text('Contacten opnieuw doorzoeken'),
        ),
        if (!current)
          const Padding(
            padding: EdgeInsets.fromLTRB(8, 0, 8, 6),
            child: ContactsDisclosureLines(),
          ),
      ],
    );
  }
}

/// The top of Vriendenkring for a reader who connected their contacts and has
/// no friends yet: "In je contacten", "Mensen die je misschien kent" and
/// "Nodig uit", the same three sections the contacts screen ends on.
class _FirstFriends extends ConsumerWidget {
  const _FirstFriends({required this.onRescan});

  final VoidCallback onRescan;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    AppTheme.dependOn(context);
    final contacts = ref.watch(contactSuggestionsProvider).value ?? const <FriendSummary>[];
    final alertsOn = ref.watch(friendsSettingsProvider).value?.contactJoinAlerts ?? true;

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionHeader(
            title: 'In je contacten',
            description: 'Wie je kent en BijbelStudie al gebruikt.',
          ),
          const SizedBox(height: 10),
          if (contacts.isEmpty)
            AppCard(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              child: Text(
                alertsOn
                    ? 'Nog niemand uit je contacten gevonden. Komt er iemand bij die vindbaar '
                          'is, dan krijg je een melding.'
                    : 'Nog niemand uit je contacten gevonden.',
                style: AppTheme.caption.copyWith(fontSize: 13, height: 1.45),
              ),
            )
          else
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (var i = 0; i < contacts.length; i++) ...[
                    if (i > 0) Divider(height: 1, thickness: 1, color: AppTheme.rule),
                    FriendSuggestionRow(person: contacts[i].asContactMatch()),
                  ],
                ],
              ),
            ),
          _RescanButton(onPressed: onRescan),
          SecondCircleSection(exclude: {for (final person in contacts) person.userId}),
          const SizedBox(height: 24),
          const ContactInviteSection(),
        ],
      ),
    );
  }
}

/// Verzoeken waiting for an answer. Nothing at all when there are none, and
/// nothing on a failure either: the feed below already reports the connection.
class _IncomingRequests extends StatelessWidget {
  const _IncomingRequests({required this.async});

  final AsyncValue<FriendRequestsResponse> async;

  @override
  Widget build(BuildContext context) {
    final incoming = async.value?.incoming ?? const <FriendRequestView>[];
    if (incoming.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(title: 'Verzoeken (${incoming.length})'),
          const SizedBox(height: 10),
          _RequestGroup(rows: incoming, incoming: true),
        ],
      ),
    );
  }
}

class _RequestGroup extends StatelessWidget {
  const _RequestGroup({required this.rows, required this.incoming});

  final List<FriendRequestView> rows;
  final bool incoming;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) Divider(height: 1, thickness: 1, color: AppTheme.rule),
            FriendRequestRow(request: rows[i], incoming: incoming),
          ],
        ],
      ),
    );
  }
}

/// The "Je vrienden" tab; the list itself lives in [FriendsKringTab].
class _KringTab extends StatelessWidget {
  const _KringTab();

  @override
  Widget build(BuildContext context) {
    return FriendsKringTab(
      outgoing: (rows) => _RequestGroup(rows: rows, incoming: false),
      blocked: const _BlockedSection(),
    );
  }
}

/// The feed: the posts, or what to say when there are none.
class _Feed extends ConsumerWidget {
  const _Feed();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(friendsFeedProvider);
    final hasKring = (ref.watch(friendsKringProvider).value?.friends.length ?? 0) > 0;
    final feed = async.value;
    // The error is checked before the loading flag on purpose: an `AsyncError`
    // still reports `isLoading`, and a failure that renders as a spinner is a
    // screen that never finishes.
    //
    // A failed request is also not an empty kring: the invitation card would
    // tell the reader they have no friends, which we do not know. A quiet
    // failure is the exception - it falls through to the ordinary states.
    final failed = feed == null && async.hasError;
    if (failed && !FriendsErrorCard.isQuiet(async.error)) {
      return FriendsErrorCard(
        failure: async.error!,
        onRetry: () => ref.read(friendsFeedProvider.notifier).refresh(),
      );
    }
    if (feed == null && !failed && async.isLoading) {
      return const Padding(padding: EdgeInsets.all(32), child: AppLoader());
    }
    final posts = feed?.posts ?? const <FriendPost>[];
    if (posts.isNotEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FriendFeedTimeline(posts: posts),
          if (feed != null && feed.hasMore) ...[
            const SizedBox(height: 14),
            _LoadMoreButton(
              feed: feed,
              onLoadMore: () => ref.read(friendsFeedProvider.notifier).loadMore(),
            ),
          ],
        ],
      );
    }
    if (hasKring || (feed?.hasFriends ?? false)) {
      return AppCard(
        padding: const EdgeInsets.all(20),
        child: Text(
          'Nog niets te zien in je kring. Zodra iemand een studie afrondt of '
          'een tekst bewaart, staat het hier.',
          textAlign: TextAlign.center,
          style: AppTheme.caption.copyWith(fontSize: 13.5),
        ),
      );
    }
    return const InviteFriendsCard();
  }
}

/// "Meer laden" under the feed: one more `before=` page of 20.
///
/// A button rather than silent infinite scroll, because the server sends no
/// total - the reader is told there may be more, not promised a number - and
/// because a page that does not arrive can then say so in place.
class _LoadMoreButton extends StatelessWidget {
  const _LoadMoreButton({required this.feed, required this.onLoadMore});

  final FriendsFeed feed;
  final Future<void> Function() onLoadMore;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SiteOutlineButton(
          label: feed.loadingMore
              ? 'Laden...'
              : feed.loadMoreFailed
              ? 'Opnieuw proberen'
              : 'Meer laden',
          icon: feed.loadMoreFailed ? Icons.refresh : null,
          height: 44,
          onPressed: feed.loadingMore ? null : onLoadMore,
        ),
        if (feed.loadMoreFailed) ...[
          const SizedBox(height: 8),
          Text(
            'Die oudere berichten kwamen niet binnen.',
            textAlign: TextAlign.center,
            style: AppTheme.caption.copyWith(fontSize: 12.5),
          ),
        ],
      ],
    );
  }
}

/// "Geblokkeerd", under the kring, and only when there is something in it.
///
/// The list rides along on `GET /friends/settings`. It is silent on a failure
/// on purpose: a reader who blocked nobody - which is nearly everybody -
/// should not be told that a list they never asked for did not load, and the
/// kring above it already reports the state of the connection.
class _BlockedSection extends ConsumerWidget {
  const _BlockedSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final blocked = ref.watch(friendsSettingsProvider).value?.blocked ?? const <BlockedUser>[];
    if (blocked.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 24),
        const SectionHeader(title: 'Geblokkeerd'),
        const SizedBox(height: 6),
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text(
            'Jullie zien elkaars berichten en verzoeken niet, aan beide kanten.',
            style: AppTheme.caption.copyWith(fontSize: 12.5),
          ),
        ),
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (var i = 0; i < blocked.length; i++) ...[
                if (i > 0) Divider(height: 1, thickness: 1, color: AppTheme.rule),
                BlockedUserRow(user: blocked[i]),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// The feed itself: [FriendPostCard]s wired to [friendsFeedProvider], so the
/// Start tab's two newest posts and the whole Vriendenkring list behave the
/// same under a heart or a reaction.
class FriendPostList extends ConsumerWidget {
  const FriendPostList({super.key, required this.posts, this.spacing = 12});

  final List<FriendPost> posts;
  final double spacing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < posts.length; i++) ...[
          if (i > 0) SizedBox(height: spacing),
          FriendPostCard(
            post: posts[i],
            onAuthorTap: () => openFriendProfile(context, posts[i].authorId),
            onLike: () => ref.read(friendsFeedProvider.notifier).toggleLike(posts[i].id),
            onComment: () => showFriendCommentsSheet(context, post: posts[i]),
            onMore: () => showFriendPostMoreSheet(
              context,
              post: posts[i],
              // The real melding, with the post it is about: the generic
              // feedback sheet this used to open sends no post id at all.
              onReport: () => showFriendReportSheet(
                context,
                postId: posts[i].id,
                authorName: posts[i].authorName,
              ),
              onBlock: () => confirmAndBlockFriend(
                context,
                ref,
                userId: posts[i].authorId,
                name: posts[i].authorName,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// "Lees samen met vrienden" - the card a reader without a kring sees, on
/// Start and on Vriendenkring both.
///
/// Two ways in, neither of which needs the address book yet: share the invite
/// link, or type the code a friend gave you. The link is the referral link
/// that already exists, so one code does both jobs and the reader never has to
/// know which is which.
class InviteFriendsCard extends ConsumerStatefulWidget {
  const InviteFriendsCard({super.key});

  @override
  ConsumerState<InviteFriendsCard> createState() => _InviteFriendsCardState();
}

class _InviteFriendsCardState extends ConsumerState<InviteFriendsCard> {
  final _codeController = TextEditingController();
  bool _busy = false;
  String? _message;

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _join() async {
    final code = _codeController.text.trim();
    if (code.isEmpty || _busy) return;
    setState(() => _busy = true);
    final result = await ref.read(friendsRepositoryProvider).invite(code: code);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _message = result.message;
    });
    if (result.ok) {
      _codeController.clear();
      ref.invalidate(friendsRequestsProvider);
      ref.invalidate(friendsKringProvider);
      await ref.read(friendsFeedProvider.notifier).refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final scheme = Theme.of(context).colorScheme;
    final overview = ref.watch(referralOverviewProvider).value;

    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const IconChip(icon: Icons.people_outline, size: 40, iconSize: 20),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Lees samen met vrienden',
                      style: AppTheme.bodyStrong.copyWith(
                        fontSize: 15,
                        color: scheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Zie waar zij lezen en moedig elkaar aan.',
                      style: AppTheme.caption.copyWith(fontSize: 13),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SiteButton(
            label: 'Vrienden uitnodigen',
            icon: Icons.ios_share,
            onPressed: overview == null ? null : () => Share.share(overview.shareText),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _codeController,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(hintText: 'Code van een vriend'),
                  onSubmitted: (_) => _join(),
                ),
              ),
              const SizedBox(width: 8),
              SiteButton(
                label: 'Toevoegen',
                expand: false,
                height: 44,
                loading: _busy,
                onPressed: _join,
              ),
            ],
          ),
          if (_message != null) ...[
            const SizedBox(height: 8),
            Text(_message!, style: AppTheme.caption.copyWith(fontSize: 12.5)),
          ],
        ],
      ),
    );
  }
}
