import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../data/friend_models.dart';
import 'friend_post_card.dart' show FriendAvatar;
import 'friend_profile_screen.dart' show openFriendProfile;
import 'friend_tap_target.dart';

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

  static const _months = [
    'januari', 'februari', 'maart', 'april', 'mei', 'juni',
    'juli', 'augustus', 'september', 'oktober', 'november', 'december', //
  ];

  /// "Vrienden sinds mei 2025" when known, else "Leest mee".
  String get subtitle {
    final since = friend.friendsSince;
    if (since == null) return 'Leest mee';
    return 'Vrienden sinds ${_months[since.month - 1]} ${since.year}';
  }

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final scheme = Theme.of(context).colorScheme;
    final name = friend.name.isEmpty ? 'Een vriend' : friend.name;

    return Semantics(
      button: true,
      label: friend.streak > 0 ? '$name, reeks van ${friend.streak} dagen' : name,
      excludeSemantics: true,
      child: FriendTapTarget(
        onTap: () => openFriendProfile(context, friend.userId),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 72),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Row(
              children: [
                FriendAvatar(name: friend.name, image: friend.image, size: 44),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.bodyStrong.copyWith(
                          fontSize: 15,
                          color: scheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.caption.copyWith(fontSize: 13),
                      ),
                    ],
                  ),
                ),
                if (friend.streak > 0) ...[
                  const SizedBox(width: 8),
                  _StreakChip(days: friend.streak),
                ],
                const SizedBox(width: 8),
                Icon(Icons.chevron_right, size: 20, color: AppTheme.inkMuted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StreakChip extends StatelessWidget {
  const _StreakChip({required this.days});

  final int days;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 28,
      padding: const EdgeInsets.fromLTRB(8, 0, 10, 0),
      decoration: BoxDecoration(
        color: AppTheme.flameTint,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.local_fire_department_outlined, size: 15, color: AppTheme.flame),
          const SizedBox(width: 4),
          Text(
            '$days',
            style: AppTheme.bodyStrong.copyWith(
              fontSize: 13,
              color: AppTheme.flame,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
