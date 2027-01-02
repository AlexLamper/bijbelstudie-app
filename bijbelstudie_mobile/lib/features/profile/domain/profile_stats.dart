import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../i18n/i18n.dart';

/// The numbers the profile screen reports.
///
/// Every field traces back to something the app already fetches: the
/// `/dashboard` payload (streak, freezes, read chapters, earned badge ids) and
/// the `/notes` + `/highlights` lists. Nothing here is invented, so a section
/// with no data shows a zero or an empty state rather than a placeholder.
class ProfileStats {
  const ProfileStats({
    required this.streak,
    required this.freezes,
    required this.booksRead,
    required this.chaptersRead,
    required this.notesCount,
    required this.highlightsCount,
    required this.serverBadgeIds,
    this.activeDaysThisYear,
  });

  /// The Protestant canon - the denominator behind "... van 66 boeken".
  static const int canonBooks = 66;

  final int streak;

  /// Days the streak survives without a completed task. Earned server-side.
  final int freezes;

  /// Books with at least one chapter read.
  final int booksRead;

  final int chaptersRead;
  final int notesCount;
  final int highlightsCount;

  /// Distinct days this calendar year on which the reader opened something,
  /// counted server-side in Amsterdam days (`GET /dashboard`). Null from a
  /// server that predates the field, and then simply not shown - the device
  /// only ever sees the last 7 days, so there is nothing honest to guess with.
  final int? activeDaysThisYear;

  /// Badge ids the server has already granted, as `lib/gamification.ts`
  /// writes them.
  final List<String> serverBadgeIds;

  double get bookProgress =>
      (booksRead / canonBooks).clamp(0.0, 1.0).toDouble();
}

/// Which real number a badge is measured against.
enum BadgeTrack { streak, books, chapters, notes, highlights, awarded }

/// Tone of a badge tile. An enum rather than a [Color] so the definitions can
/// stay `const`: the theme colours are brightness-resolved getters.
enum BadgeTone { flame, teal, ai, positive }

extension BadgeToneX on BadgeTone {
  Color get color => switch (this) {
    BadgeTone.flame => AppTheme.flame,
    BadgeTone.teal => AppTheme.teal,
    BadgeTone.ai => AppTheme.ai,
    BadgeTone.positive => AppTheme.positive,
  };

  /// The wash behind the icon on an earned medallion - the theme's own tint
  /// for the tone, so it is right in both brightnesses.
  Color get tint => switch (this) {
    BadgeTone.flame => AppTheme.flameTint,
    BadgeTone.teal => AppTheme.tealTint,
    BadgeTone.ai => AppTheme.aiTint,
    BadgeTone.positive => AppTheme.positiveTint,
  };
}

extension BadgeTrackX on BadgeTrack {
  /// The noun behind a count on this track, in the number of [n]: "1 dag",
  /// "4 dagen". Empty for a server award, which has no count.
  String unit(int n) => switch (this) {
    BadgeTrack.streak => n == 1 ? tr('profile.profile_stats.dag') : tr('profile.profile_stats.dagen'),
    BadgeTrack.books => n == 1 ? tr('profile.profile_stats.boek') : tr('profile.profile_stats.boeken'),
    BadgeTrack.chapters => n == 1 ? tr('profile.profile_stats.hoofdstuk') : tr('profile.profile_stats.hoofdstukken'),
    BadgeTrack.notes => n == 1 ? tr('profile.profile_stats.notitie') : tr('profile.profile_stats.notities'),
    BadgeTrack.highlights => n == 1 ? tr('profile.profile_stats.vers') : tr('profile.profile_stats.verzen'),
    BadgeTrack.awarded => '',
  };
}

/// One milestone in [BadgeCatalog].
class BadgeDefinition {
  const BadgeDefinition({
    required this.id,
    required this.label,
    required this.description,
    required this.icon,
    required this.tone,
    required this.track,
    required this.target,
    this.art = 'lamp',
    this.medalArt,
  });

  final String id;
  final String label;
  final String description;
  final IconData icon;
  final BadgeTone tone;
  final BadgeTrack track;

  /// The count that unlocks it. Zero for [BadgeTrack.awarded], which the server
  /// hands out and the app cannot measure.
  final int target;

  /// The drawing on its coin, a key of `artPainters`.
  final String art;

  /// Another drawing for the big medal of the celebration; null uses [art].
  final String? medalArt;
}

/// A definition paired with the reader's real progress towards it.
class BadgeProgress {
  const BadgeProgress({
    required this.definition,
    required this.value,
    required this.unlocked,
  });

  final BadgeDefinition definition;

  /// Where the reader stands on [BadgeDefinition.track] right now.
  final int value;

  final bool unlocked;

  double get fraction {
    if (unlocked) return 1;
    final target = definition.target;
    if (target <= 0) return 0;
    return (value / target).clamp(0.0, 1.0).toDouble();
  }

  /// "3 / 7" while it runs, the description once it is earned.
  String get progressLabel =>
      unlocked ? definition.description : '$value / ${definition.target}';

  /// What is still missing, as a sentence: "Nog 4 dagen". Null once the badge
  /// is earned, and for a server award the app has no count for.
  String? get remainingLabel {
    if (unlocked || definition.track == BadgeTrack.awarded) return null;
    final left = (definition.target - value).clamp(0, definition.target);
    return tr('profile.profile_stats.nog', {'left': left, 'left2': definition.track.unit(left)});
  }
}

/// The milestones the app can prove from its own data, plus a reading of the
/// badge ids the backend awards.
///
/// The backend has no "list every badge and its criteria" endpoint - it only
/// returns the ids already earned - so the running totals below are computed
/// here from the same numbers the stat cards show. Server ids this build does
/// not recognise are still rendered, as earned, under a neutral label.
abstract final class BadgeCatalog {
  /// Every id `lib/gamification.ts` awards, named and ordered as
  /// `lib/badgeCatalog.ts` on the website does. An id that is not in here falls
  /// through to [_awarded].
  static final Map<String, BadgeDefinition> serverBadges = {
    'streak30': BadgeDefinition(
      id: 'streak30',
      label: tr('profile.profile_stats.30-dagenreeks'),
      description: tr('profile.profile_stats.30-dagen-op-rij'),
      icon: Icons.whatshot_outlined,
      tone: BadgeTone.flame,
      track: BadgeTrack.streak,
      target: 30,
      art: 'runner',
    ),
    'streak60': BadgeDefinition(
      id: 'streak60',
      label: tr('profile.profile_stats.60-dagenreeks'),
      description: tr('profile.profile_stats.60-dagen-op-rij'),
      icon: Icons.whatshot_outlined,
      tone: BadgeTone.flame,
      track: BadgeTrack.streak,
      target: 60,
      art: 'lamp',
    ),
    'streak90': BadgeDefinition(
      id: 'streak90',
      label: tr('profile.profile_stats.90-dagenreeks'),
      description: tr('profile.profile_stats.90-dagen-op-rij'),
      icon: Icons.whatshot_outlined,
      tone: BadgeTone.flame,
      track: BadgeTrack.streak,
      target: 90,
      art: 'ship',
    ),
    'streak120': BadgeDefinition(
      id: 'streak120',
      label: tr('profile.profile_stats.120-dagenreeks'),
      description: tr('profile.profile_stats.120-dagen-op-rij'),
      icon: Icons.whatshot_outlined,
      tone: BadgeTone.flame,
      track: BadgeTrack.streak,
      target: 120,
      art: 'city',
    ),
    'verified': BadgeDefinition(
      id: 'verified',
      label: tr('profile.profile_stats.geverifieerd'),
      description: tr('profile.profile_stats.geverifieerd-account'),
      icon: Icons.verified_outlined,
      tone: BadgeTone.ai,
      track: BadgeTrack.awarded,
      target: 0,
      art: 'armour',
    ),
    'contributor': BadgeDefinition(
      id: 'contributor',
      label: tr('profile.profile_stats.bijdrager'),
      description: tr('profile.profile_stats.bijdrage-aan-een-studie'),
      icon: Icons.star_outline,
      tone: BadgeTone.ai,
      track: BadgeTrack.awarded,
      target: 0,
      art: 'wisdom',
    ),
    'completed1': BadgeDefinition(
      id: 'completed1',
      label: tr('profile.profile_stats.studie-af'),
      description: tr('profile.profile_stats.een-bijbelstudie-voltooid'),
      icon: Icons.workspace_premium_outlined,
      tone: BadgeTone.ai,
      track: BadgeTrack.awarded,
      target: 0,
      art: 'bookOpen',
      medalArt: 'trail',
    ),
    'completed5': BadgeDefinition(
      id: 'completed5',
      label: tr('profile.profile_stats.vijf-studies-af'),
      description: tr('profile.profile_stats.5-studies-voltooid'),
      icon: Icons.workspace_premium_outlined,
      tone: BadgeTone.ai,
      track: BadgeTrack.awarded,
      target: 0,
      art: 'prophet',
    ),
    'completed10': BadgeDefinition(
      id: 'completed10',
      label: tr('profile.profile_stats.tien-studies-af'),
      description: tr('profile.profile_stats.10-studies-voltooid'),
      icon: Icons.workspace_premium_outlined,
      tone: BadgeTone.ai,
      track: BadgeTrack.awarded,
      target: 0,
      art: 'temple',
    ),
    'bibleyear': BadgeDefinition(
      id: 'bibleyear',
      label: tr('profile.profile_stats.hele-bijbel-gelezen'),
      description: tr('profile.profile_stats.bijbel-in-een-jaar-voltooid'),
      icon: Icons.menu_book_outlined,
      tone: BadgeTone.teal,
      track: BadgeTrack.awarded,
      target: 0,
      art: 'readingSill',
    ),
    'points100': BadgeDefinition(
      id: 'points100',
      label: tr('profile.profile_stats.100-xp'),
      description: tr('profile.profile_stats.100-xp-verdiend'),
      icon: Icons.bolt_outlined,
      tone: BadgeTone.teal,
      track: BadgeTrack.awarded,
      target: 0,
      art: 'bolt',
    ),
    'points500': BadgeDefinition(
      id: 'points500',
      label: tr('profile.profile_stats.500-xp'),
      description: tr('profile.profile_stats.500-xp-verdiend'),
      icon: Icons.bolt_outlined,
      tone: BadgeTone.teal,
      track: BadgeTrack.awarded,
      target: 0,
      art: 'chestClosed',
    ),
    'points1000': BadgeDefinition(
      id: 'points1000',
      label: tr('profile.profile_stats.1000-xp'),
      description: tr('profile.profile_stats.1000-xp-verdiend'),
      icon: Icons.bolt_outlined,
      tone: BadgeTone.teal,
      track: BadgeTrack.awarded,
      target: 0,
      art: 'chestOpen',
    ),
    'premium': BadgeDefinition(
      id: 'premium',
      label: tr('profile.profile_stats.pro-lid'),
      description: tr('profile.profile_stats.pro-abonnement'),
      icon: Icons.workspace_premium_outlined,
      tone: BadgeTone.teal,
      track: BadgeTrack.awarded,
      target: 0,
      art: 'lion',
    ),
    'invite': BadgeDefinition(
      id: 'invite',
      label: tr('profile.profile_stats.uitnodiger'),
      description: tr('profile.profile_stats.een-vriend-uitgenodigd'),
      icon: Icons.person_add_alt_outlined,
      tone: BadgeTone.teal,
      track: BadgeTrack.awarded,
      target: 0,
      art: 'house',
    ),
    'commenter': BadgeDefinition(
      id: 'commenter',
      label: tr('profile.profile_stats.deelnemer'),
      description: tr('profile.profile_stats.een-bericht-geplaatst'),
      icon: Icons.chat_bubble_outline,
      tone: BadgeTone.ai,
      track: BadgeTrack.awarded,
      target: 0,
      art: 'letter',
    ),
    'profilepic': BadgeDefinition(
      id: 'profilepic',
      label: tr('profile.profile_stats.profielfoto'),
      description: tr('profile.profile_stats.profielfoto-ingesteld'),
      icon: Icons.photo_camera_outlined,
      tone: BadgeTone.teal,
      track: BadgeTrack.awarded,
      target: 0,
      art: 'coat',
    ),
    'firstlesson': BadgeDefinition(
      id: 'firstlesson',
      label: tr('profile.profile_stats.eerste-les'),
      description: tr('profile.profile_stats.eerste-les-afgerond'),
      icon: Icons.school_outlined,
      tone: BadgeTone.ai,
      track: BadgeTrack.awarded,
      target: 0,
      art: 'creation',
      medalArt: 'wisdom',
    ),
    'tester': BadgeDefinition(
      id: 'tester',
      label: tr('profile.profile_stats.betatester'),
      description: tr('profile.profile_stats.betatester'),
      icon: Icons.science_outlined,
      tone: BadgeTone.ai,
      track: BadgeTrack.awarded,
      target: 0,
      art: 'boat',
    ),
    'anniversary': BadgeDefinition(
      id: 'anniversary',
      label: tr('profile.profile_stats.een-jaar-lid'),
      description: tr('profile.profile_stats.een-jaar-lid'),
      icon: Icons.celebration_outlined,
      tone: BadgeTone.positive,
      track: BadgeTrack.awarded,
      target: 0,
      art: 'vine',
    ),
  };

  /// Milestones measured against [ProfileStats], which only the app keeps.
  static final List<BadgeDefinition> milestones = [
    BadgeDefinition(
      id: 'streak3',
      label: tr('profile.profile_stats.op-dreef'),
      description: tr('profile.profile_stats.3-dagen-op-rij-gelezen'),
      icon: Icons.local_fire_department_outlined,
      tone: BadgeTone.flame,
      track: BadgeTrack.streak,
      target: 3,
      art: 'runner',
    ),
    BadgeDefinition(
      id: 'streak7',
      label: tr('profile.profile_stats.week-vol'),
      description: tr('profile.profile_stats.7-dagen-op-rij-gelezen'),
      icon: Icons.local_fire_department,
      tone: BadgeTone.flame,
      track: BadgeTrack.streak,
      target: 7,
      art: 'tree',
    ),
    // The website's 30 days: [resolve] shows the one in [serverBadges].
    BadgeDefinition(
      id: 'streak30',
      label: tr('profile.profile_stats.maand-vol'),
      description: tr('profile.profile_stats.30-dagen-op-rij-gelezen'),
      icon: Icons.whatshot_outlined,
      tone: BadgeTone.flame,
      track: BadgeTrack.streak,
      target: 30,
      art: 'runner',
    ),
    BadgeDefinition(
      id: 'books5',
      label: tr('profile.profile_stats.ontdekker'),
      description: tr('profile.profile_stats.5-bijbelboeken-geopend'),
      icon: Icons.explore_outlined,
      tone: BadgeTone.teal,
      track: BadgeTrack.books,
      target: 5,
      art: 'ship',
    ),
    BadgeDefinition(
      id: 'books20',
      label: tr('profile.profile_stats.doorlezer'),
      description: tr('profile.profile_stats.20-bijbelboeken-geopend'),
      icon: Icons.auto_stories_outlined,
      tone: BadgeTone.teal,
      track: BadgeTrack.books,
      target: 20,
      art: 'camel',
    ),
    BadgeDefinition(
      id: 'books66',
      label: tr('profile.profile_stats.hele-bijbel'),
      description: tr('profile.profile_stats.alle-66-boeken-geopend'),
      icon: Icons.menu_book_outlined,
      tone: BadgeTone.teal,
      track: BadgeTrack.books,
      target: ProfileStats.canonBooks,
      art: 'ark',
    ),
    BadgeDefinition(
      id: 'chapters50',
      label: tr('profile.profile_stats.vijftig'),
      description: tr('profile.profile_stats.50-hoofdstukken-gelezen'),
      icon: Icons.layers_outlined,
      tone: BadgeTone.positive,
      track: BadgeTrack.chapters,
      target: 50,
      art: 'sower',
    ),
    BadgeDefinition(
      id: 'notes10',
      label: tr('profile.profile_stats.aantekenaar'),
      description: tr('profile.profile_stats.10-notities-geschreven'),
      icon: Icons.edit_note_outlined,
      tone: BadgeTone.ai,
      track: BadgeTrack.notes,
      target: 10,
      art: 'letter',
    ),
    BadgeDefinition(
      id: 'notes50',
      label: tr('profile.profile_stats.schrijver'),
      description: tr('profile.profile_stats.50-notities-geschreven'),
      icon: Icons.history_edu_outlined,
      tone: BadgeTone.ai,
      track: BadgeTrack.notes,
      target: 50,
      art: 'tablets',
    ),
    BadgeDefinition(
      id: 'highlights25',
      label: tr('profile.profile_stats.markeerder'),
      description: tr('profile.profile_stats.25-verzen-gemarkeerd'),
      icon: Icons.brush_outlined,
      tone: BadgeTone.positive,
      track: BadgeTrack.highlights,
      target: 25,
      art: 'lamp',
    ),
  ];

  /// A stand-in for a server badge id this build does not know yet, so a new
  /// award still shows up instead of silently disappearing.
  static BadgeDefinition _awarded(String id) => BadgeDefinition(
    id: id,
    label: tr('profile.profile_stats.beloning'),
    description: tr('profile.profile_stats.toegekend-door-bijbelstudie'),
    icon: Icons.military_tech_outlined,
    tone: BadgeTone.ai,
    track: BadgeTrack.awarded,
    target: 0,
    art: 'chestOpen',
  );

  /// Every badge with the reader's real standing: earned ones first, then the
  /// nearest to done, so the row opens on what matters.
  static List<BadgeProgress> resolve(ProfileStats stats) {
    final earnedIds = stats.serverBadgeIds.toSet();
    final out = <BadgeProgress>[];

    for (final id in stats.serverBadgeIds) {
      out.add(
        BadgeProgress(
          definition: serverBadges[id] ?? _awarded(id),
          value: 1,
          unlocked: true,
        ),
      );
    }

    final rest = [
      ...serverBadges.values,
      ...milestones.where((b) => !serverBadges.containsKey(b.id)),
    ];
    for (final definition in rest) {
      if (earnedIds.contains(definition.id)) continue;
      final value = switch (definition.track) {
        BadgeTrack.streak => stats.streak,
        BadgeTrack.books => stats.booksRead,
        BadgeTrack.chapters => stats.chaptersRead,
        BadgeTrack.notes => stats.notesCount,
        BadgeTrack.highlights => stats.highlightsCount,
        BadgeTrack.awarded => 0,
      };
      out.add(
        BadgeProgress(
          definition: definition,
          value: value,
          unlocked: value >= definition.target,
        ),
      );
    }

    // The index keeps badges that are equally far in the order of the catalog.
    final order = {for (var i = 0; i < out.length; i++) out[i]: i};
    out.sort((a, b) {
      if (a.unlocked != b.unlocked) return a.unlocked ? -1 : 1;
      final byFraction = b.fraction.compareTo(a.fraction);
      return byFraction != 0 ? byFraction : order[a]!.compareTo(order[b]!);
    });
    return out;
  }
}
