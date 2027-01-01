import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/friends_repository.dart';
import 'friends_kit.dart';
import 'friends_providers.dart';
import '../../../i18n/i18n.dart';

/// Asks whether to block [name], and blocks them when the answer is yes.
///
/// Shared by the friend row and the post's `...` sheet so the sentence is the
/// same wherever it is asked. Returns true when the server confirmed.
///
/// The copy says what the server actually does, because blocking is the one
/// kring action that cannot be walked back from the app: `blockUser` unfriends
/// first and then blocks, and the block holds in both directions - across the
/// feed, verzoeken and contact matching - while there is no unblock route yet.
Future<bool> confirmAndBlockFriend(
  BuildContext context,
  WidgetRef ref, {
  required String userId,
  required String name,
}) async {
  if (userId.isEmpty) return false;
  final who = name.trim().isEmpty ? tr('friends.friend_block_action.deze-persoon') : name.trim();

  final confirmed = await askFriendsConfirm(
    context,
    title: tr('friends.friend_block_action.blokkeren'),
    body:
        tr('friends.friend_block_action.gaat-uit-je-kring-jullie-zien', {'who': who}),
    action: tr('friends.friend_block_action.blokkeren-2'),
  );
  if (!confirmed || !context.mounted) return false;

  final ok = await ref.read(friendsRepositoryProvider).blockFriend(userId);
  if (!context.mounted) return ok;

  if (ok) {
    ref.invalidate(friendsKringProvider);
    ref.invalidate(friendsRequestsProvider);
    // The blocked list lives on the settings response, so it has to be refetched
    // for "Geblokkeerd" to show the person that just went in it.
    ref.invalidate(friendsSettingsProvider);
    await ref.read(friendsFeedProvider.notifier).refresh();
    if (!context.mounted) return true;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(tr('friends.friend_block_action.is-geblokkeerd', {'who': who}))),
    );
  } else {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(tr('friends.friend_block_action.dat-lukte-niet-probeer-het-zo'))),
    );
  }
  return ok;
}
