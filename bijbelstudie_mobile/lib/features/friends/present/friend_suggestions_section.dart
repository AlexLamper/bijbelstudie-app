import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_widgets.dart';
import '../data/friend_models.dart';
import '../data/friends_repository.dart';
import 'friend_post_card.dart' show FriendAvatar;
import 'friend_profile_screen.dart' show openFriendProfile;
import 'friend_tap_target.dart';
import 'friends_error_card.dart';
import 'friends_people_tab.dart' show PeopleListSkeleton;
import 'friends_providers.dart';

/// "Mensen die je misschien kent" - `GET /friends/suggestions`, under the
/// kring in the Vrienden tab.
///
/// Friends of the people already in the kring, which is why it belongs here
/// and nowhere that implies otherwise: a reader with no friends has no
/// friends-of-friends, so for them the list is structurally empty, not broken.
///
/// Every state says what it is. A failure is an error card with a retry, never
/// a section that quietly is not there - "we konden het niet laden" and "er is
/// niemand" are different sentences. [onDiscover], when given, adds the way to
/// the Ontdek tab under the empty state.
class FriendSuggestionsSection extends ConsumerWidget {
  const FriendSuggestionsSection({super.key, this.onDiscover, this.footer});

  /// Opens the Ontdek tab: "Alles", and the button under the empty state.
  final VoidCallback? onDiscover;

  /// A quiet line under the people, inside the same card.
  final Widget? footer;

  static const _title = 'Mensen die je misschien kent';

  /// Loading, error and empty are cards of their own, with the title above.
  Widget _stateBox(Widget child) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SectionHeader(title: _title),
      const SizedBox(height: 12),
      child,
      ?footer,
    ],
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    AppTheme.dependOn(context);
    final async = ref.watch(friendSuggestionsProvider);
    final response = async.value;
    final people = response?.suggestions;
    if (people == null) {
      // The error is checked before the loading flag: an `AsyncError` can
      // still report `isLoading` while it retries.
      if (async.hasError) {
        return _stateBox(FriendsErrorCard(
          compact: true,
          failure: async.error!,
          onRetry: () async {
            ref.invalidate(friendSuggestionsProvider);
            try {
              await ref.read(friendSuggestionsProvider.future);
            } catch (_) {}
          },
        ));
      }
      return _stateBox(const PeopleListSkeleton(rows: 3));
    }
    if (people.isEmpty) {
      return _stateBox(AppCard(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Nog geen suggesties. Die komen er zodra je vrienden hebt of je contacten '
              'verbindt.',
              textAlign: TextAlign.center,
              style: AppTheme.caption.copyWith(fontSize: 13.5),
            ),
            if (onDiscover != null) ...[
              const SizedBox(height: 14),
              SiteOutlineButton(
                label: 'Ontdek mensen',
                icon: Icons.search,
                height: 44,
                onPressed: onDiscover,
              ),
            ],
          ],
        ),
      ));
    }

    final dismissed = ref.watch(dismissedSuggestionsProvider);
    final visible = [
      for (final person in people)
        if (!dismissed.contains(person.userId)) person,
    ];

    return AppCard(
      padding: EdgeInsets.fromLTRB(0, 6, 0, footer == null ? 16 : 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 16, right: 6),
            child: Row(
              children: [
                Expanded(child: Text(_title, style: AppTheme.displayBase)),
                if (onDiscover != null)
                  TextButton(
                    onPressed: onDiscover,
                    style: TextButton.styleFrom(
                      minimumSize: const Size(44, 44),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      foregroundColor: AppTheme.isDark
                          ? AppTheme.teal
                          : AppTheme.tealStrong,
                      textStyle: AppTheme.bodyStrong.copyWith(fontSize: 14),
                    ),
                    child: const Text('Alles'),
                  )
                else
                  const SizedBox(height: 44),
              ],
            ),
          ),
          const SizedBox(height: 6),
          if (visible.isEmpty)
            Padding(
              padding: const EdgeInsets.only(left: 16, right: 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Je bent helemaal bij.',
                      style: AppTheme.bodyMuted.copyWith(fontSize: 15),
                    ),
                  ),
                  TextButton(
                    onPressed: () =>
                        ref.read(dismissedSuggestionsProvider.notifier).reset(),
                    child: const Text('Herstel'),
                  ),
                ],
              ),
            )
          else
            // As tall as its people need, so there is no dead space between
            // the name and the button, and larger text still fits.
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (i, person) in visible.indexed) ...[
                      if (i > 0) const SizedBox(width: 10),
                      FriendSuggestionCard(
                        key: ValueKey(person.userId),
                        person: person,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ?footer,
        ],
      ),
    );
  }
}

/// Suggestions the reader swiped away with the X, for this session. There is no
/// server call for it (the API has no "hide suggestion"), so they come back on
/// the next app start; "Herstel" brings them back at once.
class DismissedSuggestions extends Notifier<Set<String>> {
  @override
  Set<String> build() => const {};

  void dismiss(String userId) => state = {...state, userId};

  void reset() => state = const {};
}

final dismissedSuggestionsProvider =
    NotifierProvider<DismissedSuggestions, Set<String>>(DismissedSuggestions.new);

/// One person in the "Mensen die je misschien kent" card: a large face with the
/// dismiss X on it, name, why they are suggested and the add button. Like the row, it
/// stays after the verzoek is sent and says so.
class FriendSuggestionCard extends ConsumerStatefulWidget {
  const FriendSuggestionCard({super.key, required this.person});

  final FriendSummary person;

  @override
  ConsumerState<FriendSuggestionCard> createState() => _FriendSuggestionCardState();
}

class _FriendSuggestionCardState extends ConsumerState<FriendSuggestionCard> {
  bool _busy = false;
  bool _sent = false;

  Future<void> _invite() async {
    if (_busy || _sent) return;
    setState(() => _busy = true);
    final result = await ref
        .read(friendsRepositoryProvider)
        .invite(
          userId: widget.person.userId,
          source: widget.person.inContacts ? 'contacts' : 'suggestion',
        );
    if (!mounted) return;
    setState(() {
      _busy = false;
      _sent = result.ok;
    });
    if (result.ok) {
      ref.invalidate(friendsRequestsProvider);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(result.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final scheme = Theme.of(context).colorScheme;
    final person = widget.person;
    final name = person.name.trim().isEmpty ? 'Een lezer' : person.name.trim();
    // Shorter than on a row: this column is narrow.
    final why = person.suggestionLabel
        ?.replaceFirst('gezamenlijke vrienden', 'vrienden samen')
        .replaceFirst('gezamenlijke vriend', 'vriend samen');

    return SizedBox(
      width: 142,
      child: Column(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: FriendTapTarget(
                  circle: true,
                  onTap: () => openFriendProfile(context, person.userId),
                  child: FriendAvatar(name: person.name, image: person.image, size: 76),
                ),
              ),
              // The mark sits on the edge of the face; the tap area around it
              // is a full 44.
              Positioned(
                top: -9,
                right: -3,
                child: Semantics(
                  button: true,
                  label: 'Verberg $name',
                  excludeSemantics: true,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () =>
                        ref.read(dismissedSuggestionsProvider.notifier).dismiss(person.userId),
                    child: SizedBox.square(
                      dimension: 44,
                      child: Center(
                        child: Container(
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            color: AppTheme.paperSunkenStrong,
                            shape: BoxShape.circle,
                            border: Border.all(color: scheme.surface, width: 2),
                          ),
                          child: Icon(Icons.close, size: 13, color: AppTheme.inkSoft),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTheme.bodyStrong.copyWith(fontSize: 15, color: scheme.onSurface),
          ),
          if (why != null) ...[
            const SizedBox(height: 2),
            Text(
              why,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTheme.caption.copyWith(fontSize: 12.5),
            ),
          ],
          const SizedBox(height: 12),
          const Spacer(),
          SizedBox(
            width: double.infinity,
            child: _sent
                ? const SiteOutlineButton(
                    label: 'Verstuurd',
                    icon: Icons.check,
                    height: 40,
                    onPressed: null,
                  )
                : SiteButton(
                    label: _busy ? 'Versturen...' : 'Toevoegen',
                    icon: _busy ? null : Icons.add,
                    height: 40,
                    onPressed: _busy ? null : _invite,
                  ),
          ),
        ],
      ),
    );
  }
}

/// One suggestion: a face, a name, what they have in common, and the way in.
///
/// The row stays after the verzoek is sent and says so, rather than vanishing:
/// a row that disappears under the thumb reads as a mis-tap, and the verzoek
/// is pending, not done.
class FriendSuggestionRow extends ConsumerStatefulWidget {
  const FriendSuggestionRow({super.key, required this.person});

  final FriendSummary person;

  @override
  ConsumerState<FriendSuggestionRow> createState() => _FriendSuggestionRowState();
}

class _FriendSuggestionRowState extends ConsumerState<FriendSuggestionRow> {
  bool _busy = false;
  bool _sent = false;

  Future<void> _invite() async {
    if (_busy || _sent) return;
    setState(() => _busy = true);
    final result = await ref
        .read(friendsRepositoryProvider)
        .invite(
          userId: widget.person.userId,
          source: widget.person.inContacts ? 'contacts' : 'suggestion',
        );
    if (!mounted) return;
    setState(() {
      _busy = false;
      _sent = result.ok;
    });
    if (result.ok) {
      ref.invalidate(friendsRequestsProvider);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(result.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final scheme = Theme.of(context).colorScheme;
    final person = widget.person;
    // Never formatted here: `mutualLabel` is null for an unknown count and for
    // zero alike, so "0 gezamenlijke vrienden" cannot be said.
    // "In je contacten" stands in for a contact match with nobody in common.
    final mutual = person.suggestionLabel;

    return FriendTapTarget(
      onTap: () => openFriendProfile(context, person.userId),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
        child: Row(
          children: [
            FriendAvatar(name: person.name, image: person.image, size: 40),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    person.name.trim().isEmpty ? 'Een lezer' : person.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.bodyStrong.copyWith(
                      fontSize: 14,
                      color: scheme.onSurface,
                    ),
                  ),
                  if (mutual != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      mutual,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.caption.copyWith(fontSize: 12.5),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            if (_sent)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: Text(
                  'Verzoek verstuurd',
                  style: AppTheme.caption.copyWith(fontSize: 12.5),
                ),
              )
            else
              SiteButton(
                // "Toevoegen", not "Uitnodigen": this person already uses the
                // app, and "Uitnodigen" is what the contacts without it get.
                label: _busy ? 'Versturen...' : 'Toevoegen',
                icon: _busy ? null : Icons.add,
                expand: false,
                height: 40,
                onPressed: _busy ? null : _invite,
              ),
          ],
        ),
      ),
    );
  }
}
