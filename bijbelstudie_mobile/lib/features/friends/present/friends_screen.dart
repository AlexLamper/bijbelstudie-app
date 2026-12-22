import 'dart:math' as math;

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
import 'friend_feed_timeline.dart';
import 'friend_post_card.dart';
import 'friend_profile_screen.dart';
import 'friend_rows.dart';
import 'friend_suggestions_section.dart';
import 'friend_tap_target.dart';
import 'friends_entry_providers.dart';
import 'friends_error_card.dart';
import 'friends_kring_tab.dart';
import 'friends_people_tab.dart';
import 'friends_providers.dart';

/// `/vriendenkring` - one scrolling page: the faces of the kring, "Mensen die
/// je misschien kent" with the way to connect the contacts, then the feed. Any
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

  /// Ontdek was opened with the search icon.
  bool _searching = false;

  void _show(int tab, {bool searching = false}) => setState(() {
    _tab = tab;
    _searching = searching;
  });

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
        centerTitle: true,
        title: Text(
          'Vriendenkring',
          style: AppTheme.screenTitle.copyWith(fontSize: 19),
        ),
        actions: [
          if (tab != 2)
            IconButton(
              tooltip: 'Zoek mensen',
              icon: const Icon(Icons.search, size: 24),
              onPressed: () => _show(2, searching: true),
            ),
          const SizedBox(width: 4),
        ],
        bottom: _UnderlinedTabs(
          labels: const ['Overzicht', 'Je vrienden', 'Ontdek'],
          selected: tab,
          onChanged: _show,
        ),
      ),
      body: RefreshIndicator(
        color: AppTheme.teal,
        onRefresh: _refresh,
        child: tab == 2
            ? FriendsPeopleTab(autofocus: _searching)
            : tab == 1
            ? _KringTab(onDiscover: () => _show(2))
            : ListView(
                padding: const EdgeInsets.only(bottom: 40),
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  _FriendsRow(onAdd: () => _show(2)),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Waiting requests first: under the suggestions they
                        // were off screen and easy to miss.
                        _IncomingRequests(async: requestsAsync),
                        _PeopleYouMayKnow(
                          onConnect: _connectContacts,
                          onDiscover: () => _show(2),
                        ),
                        if (gated) ...[
                          Text(
                            'Liever zonder je contacten? Nodig iemand uit met je link of code.',
                            style: AppTheme.caption.copyWith(fontSize: 13),
                          ),
                          const SizedBox(height: 10),
                          const InviteFriendsCard(),
                        ] else
                          const _Feed(),
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

/// Three equal tabs over the full width; the line glides to the open one.
class _UnderlinedTabs extends StatelessWidget implements PreferredSizeWidget {
  const _UnderlinedTabs({
    required this.labels,
    required this.selected,
    required this.onChanged,
  });

  final List<String> labels;
  final int selected;
  final ValueChanged<int> onChanged;

  @override
  Size get preferredSize => const Size.fromHeight(48);

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final active = AppTheme.isDark ? AppTheme.teal : AppTheme.tealStrong;
    final still = MediaQuery.disableAnimationsOf(context);
    return SizedBox(
      height: 48,
      child: Stack(
        children: [
          Row(
            children: [
              for (final (i, label) in labels.indexed)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: i == selected,
                    child: InkWell(
                      onTap: i == selected
                          ? null
                          : () {
                              AppHaptics.selection();
                              onChanged(i);
                            },
                      child: Center(
                        child: Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTheme.bodyStrong.copyWith(
                            fontSize: 15,
                            fontWeight: i == selected ? FontWeight.w700 : FontWeight.w500,
                            color: i == selected ? active : AppTheme.inkMuted,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          IgnorePointer(
            child: AnimatedAlign(
              duration: still ? Duration.zero : const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic,
              alignment: Alignment(-1 + 2 * selected / (labels.length - 1), 1),
              child: FractionallySizedBox(
                widthFactor: 1 / labels.length,
                child: Container(height: 3, color: AppTheme.teal),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The kring as a row of faces right under the tabs, ending in a way to add
/// someone. Nothing while the kring is empty or not loaded: the sections below
/// carry those states.
class _FriendsRow extends ConsumerWidget {
  const _FriendsRow({required this.onAdd});

  final VoidCallback onAdd;

  static const _itemWidth = 72.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    AppTheme.dependOn(context);
    final friends = ref.watch(friendsKringProvider).value?.friends ?? const <FriendSummary>[];
    if (friends.isEmpty) return const SizedBox.shrink();

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border(bottom: BorderSide(color: AppTheme.rule)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(12, 16, 12, 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final friend in friends)
              _item(
                context,
                label: friend.name.trim().isEmpty
                    ? 'Vriend'
                    : friend.name.trim().split(RegExp(r'\s+')).first,
                onTap: () => openFriendProfile(context, friend.userId),
                face: _RingedFace(friend: friend),
              ),
            _item(
              context,
              label: 'Toevoegen',
              accent: true,
              onTap: onAdd,
              face: CustomPaint(
                foregroundPainter: _DashedCircle(AppTheme.teal),
                child: Container(
                  width: 60,
                  height: 60,
                  decoration: BoxDecoration(
                    color: AppTheme.tealTint,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.add,
                    size: 26,
                    color: AppTheme.isDark ? AppTheme.teal : AppTheme.tealStrong,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _item(
    BuildContext context, {
    required String label,
    required Widget face,
    required VoidCallback onTap,
    bool accent = false,
  }) {
    return SizedBox(
      width: _itemWidth,
      child: FriendTapTarget(
        onTap: onTap,
        child: Column(
          children: [
            face,
            const SizedBox(height: 12),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTheme.bodyStrong.copyWith(
                fontSize: 13,
                fontWeight: accent ? FontWeight.w600 : FontWeight.w500,
                color: accent
                    ? (AppTheme.isDark ? AppTheme.teal : AppTheme.tealStrong)
                    : Theme.of(context).colorScheme.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A face with a ring: flame-coloured with the number of days while there is a
/// leesreeks, grey without one.
class _RingedFace extends StatelessWidget {
  const _RingedFace({required this.friend});

  final FriendSummary friend;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final days = friend.streak;
    return Semantics(
      label: days > 0 ? 'Leesreeks: $days' : null,
      excludeSemantics: true,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.bottomCenter,
        children: [
          Container(
            width: 60,
            height: 60,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: days > 0 ? AppTheme.flame : AppTheme.rule,
                width: 2.5,
              ),
            ),
            child: FriendAvatar(name: friend.name, image: friend.image, size: 49),
          ),
          if (days > 0)
            Positioned(
              bottom: -9,
              child: Container(
                height: 20,
                padding: const EdgeInsets.only(left: 4, right: 6),
                decoration: BoxDecoration(
                  color: scheme.surface,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppTheme.rule),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.local_fire_department, size: 13, color: AppTheme.flame),
                    const SizedBox(width: 2),
                    Text(
                      '$days',
                      textScaler: TextScaler.noScaling,
                      style: AppTheme.bodyStrong.copyWith(
                        fontSize: 11.5,
                        height: 1,
                        fontWeight: FontWeight.w700,
                        color: scheme.onSurface,
                      ),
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

class _DashedCircle extends CustomPainter {
  const _DashedCircle(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = color;
    final rect = (Offset.zero & size).deflate(1);
    const dashes = 22;
    const step = 2 * math.pi / dashes;
    for (var i = 0; i < dashes; i++) {
      canvas.drawArc(rect, i * step, step * 0.58, false, paint);
    }
  }

  @override
  bool shouldRepaint(_DashedCircle old) => old.color != color;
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
            FriendSuggestionsSection(onDiscover: onDiscover),
            if (contactsDown)
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
                child: Text(
                  'Contacten zoeken is nu niet beschikbaar.',
                  style: AppTheme.caption.copyWith(fontSize: 13),
                ),
              ),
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
          if (!connected) ...[
            const SectionHeader(
              title: 'Vind je vrienden',
              // Short on purpose now that the card under it carries the
              // disclosure: two paragraphs of explaining read as a warning.
              description: 'Zie wie je al kent. Je kiest zelf wie je uitnodigt.',
            ),
            const SizedBox(height: 12),
            ConnectContactsButton(onPressed: onConnect),
            const SizedBox(height: 16),
          ],
          FriendSuggestionsSection(
            onDiscover: onDiscover,
            footer: connected ? _RescanButton(onPressed: onConnect, quiet: true) : null,
          ),
        ],
      ),
    );
  }
}

/// "Contacten opnieuw doorzoeken". Tapping it accepts the disclosure as this
/// build words it, so for a reader who connected under older wording the
/// current lines are printed right under it.
class _RescanButton extends ConsumerWidget {
  const _RescanButton({required this.onPressed, this.quiet = false});

  final VoidCallback onPressed;

  /// Under the people in their card: smaller and grey, centred.
  final bool quiet;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(contactsDisclosureCurrentProvider).value ?? true;
    return Column(
      crossAxisAlignment: quiet ? CrossAxisAlignment.center : CrossAxisAlignment.start,
      children: [
        if (quiet) const SizedBox(height: 4),
        TextButton.icon(
          onPressed: onPressed,
          style: quiet
              ? TextButton.styleFrom(
                  foregroundColor: AppTheme.inkMuted,
                  textStyle: AppTheme.caption.copyWith(fontSize: 13, fontWeight: FontWeight.w500),
                )
              : null,
          icon: Icon(Icons.refresh, size: quiet ? 16 : 18),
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
  const _KringTab({required this.onDiscover});

  final VoidCallback onDiscover;

  @override
  Widget build(BuildContext context) {
    return FriendsKringTab(
      onDiscover: onDiscover,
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
