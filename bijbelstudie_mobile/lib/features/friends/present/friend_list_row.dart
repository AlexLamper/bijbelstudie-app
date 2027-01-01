import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/lucide_icon.dart';
import 'friends_kit.dart';
import '../data/friend_models.dart';
import 'friend_post_card.dart' show FriendAvatar;
import 'friend_profile_screen.dart' show openFriendProfile;
import 'friend_tap_target.dart';
import '../../../i18n/format.dart';
import '../../../i18n/i18n.dart';

/// One friend in the "Je vrienden" list: avatar, name, a quiet line, the
/// streak chip (only with a real streak) and a chevron. The whole row opens
/// the friend's profile, where removing and blocking live.
///
/// Only what the server sends is shown: there is no "read today" or "last
/// passage" data on [FriendSummary], so neither the ring nor a passage line
/// is drawn.
class FriendListRow extends StatelessWidget {
  const FriendListRow({super.key, required this.friend});

  final FriendSummary friend;

  /// "Vrienden sinds mei 2025" when known, else "Leest mee".
  String get subtitle {
    final since = friend.friendsSince;
    if (since == null) return tr('friends.friend_list_row.leest-mee');
    return tr('friends.friend_list_row.vrienden-sinds', {'month': monthName(since.month), 'year': since.year});
  }

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final name = friend.name.isEmpty ? tr('friends.friend_list_row.een-vriend') : friend.name;

    return Semantics(
      button: true,
      label: friend.streak > 0 ? tr('friends.friend_list_row.reeks-van-dagen', {'name': name, 'streak': friend.streak}) : name,
      excludeSemantics: true,
      child: FriendTapTarget(
        onTap: () => openFriendProfile(context, friend.userId),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 68),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Row(
              children: [
                FriendAvatar(name: friend.name, image: friend.image, size: 44),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: friendNameStyle,
                      ),
                      Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTheme.meta),
                    ],
                  ),
                ),
                if (friend.streak > 0) ...[
                  const SizedBox(width: 8),
                  FriendFlame(days: friend.streak),
                ],
                const SizedBox(width: 12),
                LucideIcon(LucideIcons.chevronRight, size: 20, color: AppTheme.inkMuted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
