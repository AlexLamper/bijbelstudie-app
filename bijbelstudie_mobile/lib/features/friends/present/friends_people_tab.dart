import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_widgets.dart';
import '../../../core/ui/lucide_icon.dart';
import 'friends_kit.dart';
import '../../../core/ui/skeleton.dart';
import '../data/friend_models.dart';
import '../data/friends_failure.dart';
import '../data/friends_repository.dart';
import 'friend_post_card.dart' show FriendAvatar;
import 'friend_profile_screen.dart' show openFriendProfile;
import 'friend_tap_target.dart';
import 'friends_providers.dart';
import '../../../i18n/i18n.dart';

/// The "Ontdek" tab: a search box on top of a list of people the reader could
/// add - `GET /friends/people`.
///
/// Empty box: the browse list under "Ontdek mensen". Typing: a name search,
/// debounced by [friendsPeopleSearchDebounce] so a word is one request.
///
/// Every outcome has its own face: a skeleton while loading, a Dutch empty
/// state, and an error card with a retry. A failure is never drawn as an empty
/// list - the people list is never empty server-side, so "niemand" on a failed
/// call would simply be a lie.
///
/// Paging is a "Meer laden" button, like the feed's: the first page comes from
/// [friendsPeopleProvider], further pages are appended here with the cursor.
class FriendsPeopleTab extends ConsumerStatefulWidget {
  const FriendsPeopleTab({super.key, this.autofocus = false});

  /// Opened with the search icon: the box is ready to type in.
  final bool autofocus;

  @override
  ConsumerState<FriendsPeopleTab> createState() => _FriendsPeopleTabState();
}

class _FriendsPeopleTabState extends ConsumerState<FriendsPeopleTab> {
  final _controller = TextEditingController();
  Timer? _debounce;

  /// The text the list is currently built for - what the box said when it last
  /// sat still, not what is in it now.
  String _query = '';

  // Pages after the first, appended under it.
  List<PersonResult> _more = const [];
  String? _moreCursor;
  bool _pagedPast = false;
  bool _loadingMore = false;
  bool _moreFailed = false;

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _resetPaging() {
    _more = const [];
    _moreCursor = null;
    _pagedPast = false;
    _loadingMore = false;
    _moreFailed = false;
  }

  void _onChanged(String value) {
    // Rebuild now for the clear button; the request waits for the pause.
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(friendsPeopleSearchDebounce, () => _commit(value));
  }

  void _commit(String value) {
    if (!mounted) return;
    final next = value.trim();
    if (next == _query) return;
    setState(() {
      _query = next;
      _resetPaging();
    });
  }

  void _clear() {
    _debounce?.cancel();
    _controller.clear();
    setState(() {
      _query = '';
      _resetPaging();
    });
  }

  Future<void> _retry() async {
    ref.invalidate(friendsPeopleProvider(_query));
    try {
      await ref.read(friendsPeopleProvider(_query).future);
    } catch (_) {}
  }

  Future<void> _loadMore(PeoplePage first) async {
    final cursor = _pagedPast ? _moreCursor : first.nextCursor;
    if (_loadingMore || cursor == null) return;
    final forQuery = _query;
    setState(() {
      _loadingMore = true;
      _moreFailed = false;
    });
    try {
      final page = await ref
          .read(friendsRepositoryProvider)
          .getPeople(
            q: forQuery.isEmpty ? null : forQuery,
            limit: friendsPeoplePageSize,
            cursor: cursor,
          );
      // The reader kept typing while it loaded: this page belongs to a list
      // that is no longer on screen.
      if (!mounted || forQuery != _query) return;
      final seen = {for (final person in first.people) person.id, for (final p in _more) p.id};
      setState(() {
        _more = [
          ..._more,
          for (final person in page.people)
            if (!seen.contains(person.id)) person,
        ];
        _moreCursor = page.nextCursor;
        _pagedPast = true;
        _loadingMore = false;
      });
    } catch (_) {
      if (!mounted || forQuery != _query) return;
      setState(() {
        _loadingMore = false;
        _moreFailed = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final async = ref.watch(friendsPeopleProvider(_query));
    // A fresh first page (pull to refresh, retry) replaces what was appended.
    ref.listen(friendsPeopleProvider(_query), (previous, next) {
      if (next.hasValue && !next.isLoading && (previous?.isLoading ?? false) && _pagedPast) {
        setState(_resetPaging);
      }
    });

    final first = async.value;
    final searching = _query.isNotEmpty;

    return ListView(
      padding: EdgeInsets.fromLTRB(20, 16, 20, 40 + MediaQuery.paddingOf(context).bottom),
      physics: const AlwaysScrollableScrollPhysics(),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      children: [
        TextField(
          controller: _controller,
          autofocus: widget.autofocus,
          textInputAction: TextInputAction.search,
          onChanged: _onChanged,
          onSubmitted: (value) {
            // Enter skips the wait.
            _debounce?.cancel();
            _commit(value);
          },
          decoration: InputDecoration(
            hintText: tr('friends.friends_people_tab.zoek-op-naam'),
            isDense: true,
            prefixIcon: Padding(
              padding: const EdgeInsets.only(left: 14, right: 10),
              child: LucideIcon(LucideIcons.search, size: 19, color: AppTheme.inkMuted),
            ),
            prefixIconConstraints: const BoxConstraints(minHeight: 44),
            suffixIcon: _controller.text.isEmpty
                ? null
                : IconButton(
                    tooltip: tr('friends.friends_people_tab.wissen'),
                    icon: LucideIcon(LucideIcons.x, size: 18, color: AppTheme.inkMuted),
                    onPressed: _clear,
                  ),
          ),
        ),
        const SizedBox(height: 20),
        FriendsHeading(
          searching ? tr('friends.friends_people_tab.resultaten') : tr('friends.friends_people_tab.ontdek-mensen'),
          description: searching ? null : tr('friends.friends_people_tab.mensen-uit-de-kring-van-je'),
        ),
        const SizedBox(height: 12),
        if (first != null)
          ..._results(first, searching)
        else if (async.hasError)
          _PeopleError(failure: async.error!, onRetry: _retry)
        else
          const PeopleListSkeleton(),
      ],
    );
  }

  List<Widget> _results(PeoplePage first, bool searching) {
    final people = [...first.people, ..._more];
    if (people.isEmpty) {
      return [
        FriendsNobody(
          title: searching ? tr('friends.friends_people_tab.niemand-gevonden') : tr('friends.friends_people_tab.nog-niemand-om-te-laten-zien'),
          description: searching
              ? tr('friends.friends_people_tab.er-is-niemand-met-die-naam')
              : tr('friends.friends_people_tab.kom-later-nog-eens-terug-of'),
        ),
      ];
    }
    final hasMore = (_pagedPast ? _moreCursor : first.nextCursor) != null;
    return [
      FriendsRows(
        children: [
          for (final person in people) PersonResultRow(key: ValueKey(person.id), person: person),
        ],
      ),
      if (hasMore) ...[
        const SizedBox(height: 14),
        SiteOutlineButton(
          label: _loadingMore
              ? tr('friends.friends_people_tab.laden')
              : _moreFailed
              ? tr('friends.friends_people_tab.opnieuw-proberen')
              : tr('friends.friends_people_tab.meer-laden'),
          icon: _moreFailed ? Icons.refresh : null,
          height: 44,
          onPressed: _loadingMore ? null : () => _loadMore(first),
        ),
        if (_moreFailed) ...[
          const SizedBox(height: 8),
          Text(
            tr('friends.friends_people_tab.meer-mensen-laden-lukte-niet'),
            textAlign: TextAlign.center,
            style: AppTheme.caption.copyWith(fontSize: 12.5),
          ),
        ],
      ],
    ];
  }
}

/// One person in the Ontdek list: a face, a name, what they share with the
/// reader, and the one action their [PersonResult.relation] allows.
///
/// "Toevoegen" and "Accepteren" both go through `POST /friends/requests` with
/// the user id - the server turns a request onto a waiting one into a
/// friendship ("Jullie zijn nu vrienden."), which is also why no request id is
/// needed here. The row keeps its own relation afterwards instead of vanishing,
/// so the tap that landed is visibly answered.
class PersonResultRow extends ConsumerStatefulWidget {
  const PersonResultRow({super.key, required this.person});

  final PersonResult person;

  @override
  ConsumerState<PersonResultRow> createState() => _PersonResultRowState();
}

class _PersonResultRowState extends ConsumerState<PersonResultRow> {
  late PersonRelation _relation = widget.person.relation;
  bool _busy = false;

  Future<void> _act() async {
    if (_busy) return;
    final wasReceived = _relation == PersonRelation.requestReceived;
    setState(() => _busy = true);
    final result = await ref
        .read(friendsRepositoryProvider)
        .invite(userId: widget.person.id, source: 'suggestion');
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (result.ok) {
        _relation = wasReceived ? PersonRelation.friend : PersonRelation.requestSent;
      }
    });
    if (!result.ok) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(result.message)));
      return;
    }
    ref.invalidate(friendsRequestsProvider);
    if (wasReceived) {
      ref.invalidate(friendsKringProvider);
      ref.invalidate(friendsFeedProvider);
    }
  }

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final person = widget.person;
    final mutual = person.mutualLabel;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 11, 16, 11),
      child: Row(
        children: [
          Expanded(
            child: FriendTapTarget(
              onTap: () => openFriendProfile(context, person.id),
              child: Row(
                children: [
                  FriendAvatar(name: person.name, image: person.image, size: 44),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          person.name.isEmpty ? tr('friends.friends_people_tab.een-lezer') : person.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: friendNameStyle,
                        ),
                        if (mutual != null)
                          Text(
                            mutual,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTheme.meta,
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          _action(),
        ],
      ),
    );
  }

  Widget _action() {
    switch (_relation) {
      case PersonRelation.friend:
        return Text(tr('friends.friends_people_tab.vriend'), style: AppTheme.meta);
      case PersonRelation.requestSent:
        // Disabled on purpose: withdrawing lives under Je vrienden > Verstuurd.
        return FriendsSmallButton(label: tr('friends.friends_people_tab.verzonden'), done: true, onPressed: null);
      case PersonRelation.requestReceived:
        return FriendsSmallButton(
          label: _busy ? tr('friends.friends_people_tab.bezig') : tr('friends.friends_people_tab.accepteren'),
          onPressed: _busy ? null : _act,
        );
      case PersonRelation.none:
        return FriendsSmallButton(
          label: _busy ? tr('friends.friends_people_tab.versturen') : tr('friends.friends_people_tab.toevoegen'),
          icon: _busy ? null : LucideIcons.plus,
          onPressed: _busy ? null : _act,
        );
    }
  }
}

/// The card for a search that found nobody.
class FriendsNobody extends StatelessWidget {
  const FriendsNobody({super.key, required this.title, required this.description, this.action});

  final String title;
  final String description;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 22),
      child: Column(
        children: [
          const FriendsArt('lamp', size: 96),
          const SizedBox(height: 8),
          Text(title, textAlign: TextAlign.center, style: AppTheme.h3),
          const SizedBox(height: 4),
          Text(description, textAlign: TextAlign.center, style: AppTheme.meta),
          if (action != null) ...[const SizedBox(height: 14), action!],
        ],
      ),
    );
  }
}

/// Rows shaped like [PersonResultRow] while the first page is in flight.
class PeopleListSkeleton extends StatelessWidget {
  const PeopleListSkeleton({super.key, this.rows = 4});

  /// How many placeholder rows to draw.
  final int rows;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (var i = 0; i < rows; i++) ...[
            if (i > 0) Divider(height: 1, thickness: 1, color: AppTheme.rule),
            const Padding(
              padding: EdgeInsets.fromLTRB(14, 12, 14, 12),
              child: Row(
                children: [
                  Skeleton.circle(40),
                  SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Skeleton(height: 12, width: 130),
                        SizedBox(height: 8),
                        Skeleton(height: 10, width: 90),
                      ],
                    ),
                  ),
                  SizedBox(width: 8),
                  Skeleton(height: 40, width: 92, radius: 10),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// The people list could not be fetched: what went wrong, and a retry that is
/// always offered here (a list that is "uit" may be back in a minute).
class _PeopleError extends StatefulWidget {
  const _PeopleError({required this.failure, required this.onRetry});

  final Object failure;
  final Future<void> Function() onRetry;

  @override
  State<_PeopleError> createState() => _PeopleErrorState();
}

class _PeopleErrorState extends State<_PeopleError> {
  bool _busy = false;

  Future<void> _retry() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await widget.onRetry();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final error = friendsFailureFrom(widget.failure);
    return AppCard(
      padding: EdgeInsets.zero,
      child: AppEmptyState(
        icon: error.kind == FriendsFailure.offline
            ? Icons.wifi_off_outlined
            : Icons.cloud_off_outlined,
        title: error.title,
        description: error.kind == FriendsFailure.unavailable
            ? tr('friends.friends_people_tab.mensen-zoeken-is-nu-niet-beschikbaar')
            : error.message,
        action: SiteOutlineButton(
          label: _busy ? tr('friends.friends_people_tab.opnieuw-proberen-2') : tr('friends.friends_people_tab.opnieuw-proberen'),
          icon: Icons.refresh,
          height: 44,
          expand: false,
          onPressed: _busy ? null : _retry,
        ),
      ),
    );
  }
}
