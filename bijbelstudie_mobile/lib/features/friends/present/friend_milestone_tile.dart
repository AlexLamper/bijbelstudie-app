import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../profile/domain/profile_stats.dart';
import '../data/friend_models.dart';
import 'friends_kit.dart';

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
const _serverOnly = <String, (String, String, IconData, BadgeTone)>{
  'streak60': ('60-dagenreeks', '60 dagen op rij gelezen', Icons.local_fire_department, BadgeTone.flame),
  'streak90': ('90-dagenreeks', '90 dagen op rij gelezen', Icons.local_fire_department, BadgeTone.flame),
  'streak120': ('120-dagenreeks', '120 dagen op rij gelezen', Icons.local_fire_department, BadgeTone.flame),
  'verified': ('Geverifieerd', 'Geverifieerd account', Icons.verified_outlined, BadgeTone.teal),
  'contributor': ('Bijdrager', 'Schreef mee aan een studie', Icons.volunteer_activism_outlined, BadgeTone.teal),
  'completed5': ('Vijf studies af', '5 studies voltooid', Icons.school_outlined, BadgeTone.ai),
  'completed10': ('Tien studies af', '10 studies voltooid', Icons.school_outlined, BadgeTone.ai),
  'bibleyear': ('Hele Bijbel gelezen', 'In een jaar de Bijbel door', Icons.menu_book_outlined, BadgeTone.teal),
  'points100': ('100 XP', '100 XP verdiend', Icons.bolt_outlined, BadgeTone.positive),
  'points500': ('500 XP', '500 XP verdiend', Icons.bolt_outlined, BadgeTone.positive),
  'points1000': ('1000 XP', '1000 XP verdiend', Icons.bolt_outlined, BadgeTone.positive),
  'premium': ('BijbelStudie Pro', 'Leest en studeert nu met Pro', Icons.workspace_premium_outlined, BadgeTone.teal),
  'invite': ('Uitnodiger', 'Nodigde een vriend uit', Icons.person_add_alt_outlined, BadgeTone.teal),
  'commenter': ('Deelnemer', 'Plaatste een bericht', Icons.chat_bubble_outline, BadgeTone.ai),
  'profilepic': ('Profielfoto', 'Stelde een profielfoto in', Icons.photo_camera_outlined, BadgeTone.teal),
  'tester': ('Bètatester', 'Test BijbelStudie mee', Icons.science_outlined, BadgeTone.ai),
  'anniversary': ('Eén jaar lid', 'Al een jaar bij BijbelStudie', Icons.celebration_outlined, BadgeTone.positive),
};

/// The badge a milestone post is about. Never shows an id: an award this build
/// does not know falls back to the name the server sent along.
BadgeDefinition friendMilestoneBadge(FriendPost post) {
  final source = post.sourceId ?? '';
  final reference = post.reference?.trim() ?? '';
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
      reference.isNotEmpty ? reference : 'Nieuwe badge',
      '',
      Icons.military_tech_outlined,
      BadgeTone.ai,
    );
  }
  final days = source.startsWith('streak:')
      ? int.tryParse(source.substring('streak:'.length))
      : int.tryParse(RegExp(r'^(\d+) dagen op rij').firstMatch(body)?.group(1) ?? '');
  if (days != null) {
    return make('$days dagen op rij', 'Elke dag in de Bijbel gelezen',
        Icons.local_fire_department, BadgeTone.flame);
  }
  if (source.startsWith('study:')) {
    return make(
      reference.isNotEmpty ? reference : 'Studie afgerond',
      reference.isNotEmpty ? 'Studie afgerond' : '',
      Icons.school_outlined,
      BadgeTone.ai,
    );
  }
  return make(body.isEmpty ? 'Een mijlpaal' : body, '', Icons.emoji_events_outlined,
      BadgeTone.teal);
}
