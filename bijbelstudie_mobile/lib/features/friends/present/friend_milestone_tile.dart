import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../profile/domain/profile_stats.dart';
import '../data/friend_models.dart';
import 'friends_kit.dart';
import '../../../i18n/i18n.dart';

/// What a friend achieved, as quietly as it can be said: a flat icon in the
/// tone of the achievement, what it is called and what it took.
///
/// One shape for every kind - a badge, a reeks, a finished study, Pro - so the
/// feed stays calm however much there is to celebrate.
class FriendMilestoneTile extends StatelessWidget {
  const FriendMilestoneTile({super.key, required this.post});

  final FriendPost post;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final badge = friendMilestoneBadge(post);
    final source = post.sourceId ?? '';
    final streak = badge.icon == Icons.local_fire_department;
    final study = source.startsWith('study:');
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(
        children: [
          if (study)
            const FriendsArt('jug', size: 48)
          else
            Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: streak ? AppTheme.flameTint : AppTheme.sunken,
                borderRadius: BorderRadius.circular(12),
              ),
              // Only the flame has a colour; the other marks are grey.
              child: streak
                  ? FriendFlame.mark(26)
                  : Icon(badge.icon, size: 22, color: AppTheme.inkMuted),
            ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  badge.label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: friendNameStyle,
                ),
                if (badge.description.isNotEmpty)
                  Text(
                    badge.description,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.meta,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Badges only the server awards, with the copy of its `lib/badgeCatalog.ts`.
final _serverOnly = <String, (String, String, IconData, BadgeTone)>{
  'streak60': (tr('friends.friend_milestone_tile.60-dagenreeks'), tr('friends.friend_milestone_tile.60-dagen-op-rij-gelezen'), Icons.local_fire_department, BadgeTone.flame),
  'streak90': (tr('friends.friend_milestone_tile.90-dagenreeks'), tr('friends.friend_milestone_tile.90-dagen-op-rij-gelezen'), Icons.local_fire_department, BadgeTone.flame),
  'streak120': (tr('friends.friend_milestone_tile.120-dagenreeks'), tr('friends.friend_milestone_tile.120-dagen-op-rij-gelezen'), Icons.local_fire_department, BadgeTone.flame),
  'verified': (tr('friends.friend_milestone_tile.geverifieerd'), tr('friends.friend_milestone_tile.geverifieerd-account'), Icons.verified_outlined, BadgeTone.teal),
  'contributor': (tr('friends.friend_milestone_tile.bijdrager'), tr('friends.friend_milestone_tile.schreef-mee-aan-een-studie'), Icons.volunteer_activism_outlined, BadgeTone.teal),
  'completed5': (tr('friends.friend_milestone_tile.vijf-studies-af'), tr('friends.friend_milestone_tile.5-studies-voltooid'), Icons.school_outlined, BadgeTone.ai),
  'completed10': (tr('friends.friend_milestone_tile.tien-studies-af'), tr('friends.friend_milestone_tile.10-studies-voltooid'), Icons.school_outlined, BadgeTone.ai),
  'bibleyear': (tr('friends.friend_milestone_tile.hele-bijbel-gelezen'), tr('friends.friend_milestone_tile.in-een-jaar-de-bijbel-door'), Icons.menu_book_outlined, BadgeTone.teal),
  'points100': ('100 XP', tr('friends.friend_milestone_tile.100-xp-verdiend'), Icons.bolt_outlined, BadgeTone.positive),
  'points500': ('500 XP', tr('friends.friend_milestone_tile.500-xp-verdiend'), Icons.bolt_outlined, BadgeTone.positive),
  'points1000': ('1000 XP', tr('friends.friend_milestone_tile.1000-xp-verdiend'), Icons.bolt_outlined, BadgeTone.positive),
  'premium': (tr('friends.friend_milestone_tile.bijbelstudie-pro'), tr('friends.friend_milestone_tile.leest-en-studeert-nu-met-pro'), Icons.workspace_premium_outlined, BadgeTone.teal),
  'invite': (tr('friends.friend_milestone_tile.uitnodiger'), tr('friends.friend_milestone_tile.nodigde-een-vriend-uit'), Icons.person_add_alt_outlined, BadgeTone.teal),
  'commenter': (tr('friends.friend_milestone_tile.deelnemer'), tr('friends.friend_milestone_tile.plaatste-een-bericht'), Icons.chat_bubble_outline, BadgeTone.ai),
  'profilepic': (tr('friends.friend_milestone_tile.profielfoto'), tr('friends.friend_milestone_tile.stelde-een-profielfoto-in'), Icons.photo_camera_outlined, BadgeTone.teal),
  'tester': (tr('friends.friend_milestone_tile.betatester'), tr('friends.friend_milestone_tile.test-bijbelstudie-mee'), Icons.science_outlined, BadgeTone.ai),
  'anniversary': (tr('friends.friend_milestone_tile.een-jaar-lid'), tr('friends.friend_milestone_tile.al-een-jaar-bij-bijbelstudie'), Icons.celebration_outlined, BadgeTone.positive),
};

/// The badge a milestone post is about. Never shows an id: an award this build
/// does not know falls back to the name the server sent along.
BadgeDefinition friendMilestoneBadge(FriendPost post) {
  final source = post.sourceId ?? '';
  final reference = refLabel(post.reference?.trim() ?? '');
  final body = post.body.trim();
  BadgeDefinition make(String label, String description, IconData icon, BadgeTone tone) =>
      BadgeDefinition(
        id: source,
        label: label,
        description: description,
        icon: icon,
        tone: tone,
        track: BadgeTrack.awarded,
        target: 0,
      );

  if (source.startsWith('badge:')) {
    final id = source.substring('badge:'.length);
    final own = _serverOnly[id];
    if (own != null) return make(own.$1, own.$2, own.$3, own.$4);
    final known = BadgeCatalog.serverBadges[id] ??
        BadgeCatalog.milestones.where((b) => b.id == id).firstOrNull;
    if (known != null) return known;
    return make(
      reference.isNotEmpty ? reference : tr('friends.friend_milestone_tile.nieuwe-badge'),
      '',
      Icons.military_tech_outlined,
      BadgeTone.ai,
    );
  }
  final days = source.startsWith('streak:')
      ? int.tryParse(source.substring('streak:'.length))
      : int.tryParse(RegExp(r'^(\d+) dagen op rij').firstMatch(body)?.group(1) ?? '');
  if (days != null) {
    return make(tr('friends.friend_milestone_tile.dagen-op-rij', {'days': days}), tr('friends.friend_milestone_tile.elke-dag-in-de-bijbel-gelezen'),
        Icons.local_fire_department, BadgeTone.flame);
  }
  if (source.startsWith('study:')) {
    return make(
      reference.isNotEmpty ? reference : tr('friends.friend_milestone_tile.studie-afgerond'),
      reference.isNotEmpty ? tr('friends.friend_milestone_tile.studie-afgerond') : '',
      Icons.school_outlined,
      BadgeTone.ai,
    );
  }
  return make(body.isEmpty ? tr('friends.friend_milestone_tile.een-mijlpaal') : body, '', Icons.emoji_events_outlined,
      BadgeTone.teal);
}
