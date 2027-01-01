import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import 'friends_kit.dart';
import '../data/friend_models.dart';
import 'friend_suggestions_section.dart' show FriendSuggestionRow;
import 'friends_people_tab.dart' show PeopleListSkeleton, PersonResultRow;
import 'friends_providers.dart';
import '../../../i18n/i18n.dart';

/// "Mensen om toe te voegen", under the reader's own kring: whoever they may
/// know first (contacts, friends of friends), topped up with other readers so
/// a small kring never leaves the page empty.
///
/// Silent when both lists are empty or failed: the invitation card right under
/// it is the answer then, and the kring above already reports the connection.
class PeopleToAddSection extends ConsumerWidget {
  const PeopleToAddSection({super.key, required this.onDiscover, this.gapAbove = true});

  static const _max = 8;

  final VoidCallback onDiscover;
  final bool gapAbove;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    AppTheme.dependOn(context);
    final known = ref.watch(friendSuggestionsProvider);
    final readers = ref.watch(friendsPeopleProvider(''));
    final kring = {
      for (final f in ref.watch(friendsKringProvider).value?.friends ?? const <FriendSummary>[])
        f.userId,
    };

    final suggestions = [
      for (final person in known.value?.suggestions ?? const <FriendSummary>[])
        if (!kring.contains(person.userId)) person,
    ].take(_max).toList();
    final seen = {...kring, for (final person in suggestions) person.userId};
    final others = [
      for (final person in readers.value?.people ?? const <PersonResult>[])
        if (person.relation == PersonRelation.none && !seen.contains(person.id)) person,
    ].take(_max - suggestions.length).toList();

    final rows = <Widget>[
      for (final person in suggestions)
        FriendSuggestionRow(key: ValueKey('s-${person.userId}'), person: person),
      for (final person in others)
        PersonResultRow(key: ValueKey('p-${person.id}'), person: person),
    ];
    final waiting = (known.isLoading && !known.hasError && !known.hasValue) ||
        (readers.isLoading && !readers.hasError && !readers.hasValue);
    if (rows.isEmpty && !waiting) return const SizedBox.shrink();

    return Padding(
      padding: EdgeInsets.only(top: gapAbove ? 22 : 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FriendsHeading(
            suggestions.isEmpty ? tr('friends.people_to_add_section.andere-lezers') : tr('friends.people_to_add_section.mensen-die-je-misschien-kent'),
            trailing: InkWell(
              onTap: onDiscover,
              child: Text(tr('friends.people_to_add_section.meer'), style: AppTheme.link),
            ),
          ),
          const SizedBox(height: 10),
          if (rows.isEmpty)
            const PeopleListSkeleton()
          else
            FriendsRows(children: rows),
        ],
      ),
    );
  }
}
