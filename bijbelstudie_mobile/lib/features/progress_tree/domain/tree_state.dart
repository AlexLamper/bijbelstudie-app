/// Level, XP, streak, freezes and badges, as `GET /api/v1/gamification`
/// returns them.
///
/// One endpoint for all of it, so the phone and the website cannot disagree.
/// The names are history: this used to carry the progress tree as well, and the
/// server still sends that under `levensboom`. Of that block only what is not
/// about the tree is read; everything else in it is ignored.
library;

import 'level_curve.dart';

/// Where a repository hands the raw `xp` field of a response.
///
/// Wired in each repository's provider to the XP bus. Passing a sink in rather
/// than making every repository depend on Riverpod state keeps the data layer
/// simple: it forwards what the server said and nothing more, and a null sink
/// (tests, preview mode) is a no-op.
typedef XpSink = void Function(Object? xp);

/// What an XP-earning endpoint hands back, so the level can move without a
/// second request. Every XP route on the server returns this as `xp`.
class XpGrant {
  const XpGrant({
    required this.xp,
    required this.level,
    required this.levelledUp,
    required this.awarded,
    required this.newBadges,
  });

  final int xp;
  final int level;
  final bool levelledUp;
  final int awarded;
  final List<String> newBadges;

  static XpGrant? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final awarded = (raw['awarded'] as num?)?.toInt() ?? 0;
    if (awarded <= 0) return null;
    return XpGrant(
      xp: (raw['xp'] as num?)?.toInt() ?? 0,
      level: (raw['level'] as num?)?.toInt() ?? 1,
      levelledUp: raw['levelledUp'] == true,
      awarded: awarded,
      newBadges: (raw['newBadges'] as List?)?.whereType<String>().toList() ?? const [],
    );
  }
}

class TreeState {
  const TreeState({
    required this.xp,
    required this.level,
    required this.xpIntoLevel,
    required this.xpForNextLevel,
    required this.progressPercentage,
    required this.streak,
    required this.freezes,
    required this.badges,
    required this.seed,
    required this.lastSeenLevel,
    required this.reducedMotion,
    this.daysSinceActive = 0,
    this.disabled = false,
    this.longestStreak = 0,
    this.publicProfile = false,
  });

  final int xp;
  final int level;
  final int xpIntoLevel;
  final int xpForNextLevel;
  final int progressPercentage;
  final int streak;
  final int freezes;
  final List<String> badges;

  /// The account's public id: the last part of its public profile link.
  final String seed;

  /// The highest level the reader has already been shown a celebration for.
  final int lastSeenLevel;

  final bool reducedMotion;
  final int daysSinceActive;

  /// The old "Boom tonen" switch turned off. Nothing sets it any more, but the
  /// server still hides the public profile while it is on. It does not affect
  /// the level-up celebration.
  final bool disabled;
  final int longestStreak;
  final bool publicProfile;

  /// 0..1 within the current level.
  double get progress => xpForNextLevel > 0 ? xpIntoLevel / xpForNextLevel : 0;

  int get xpToNextLevel {
    final left = xpForNextLevel - xpIntoLevel;
    return left < 0 ? 0 : left;
  }

  bool get shouldCelebrate => level > lastSeenLevel;

  /// The optimistic update after an XP-earning call, before the next fetch.
  /// Both sides use the same level curve, so this and the server agree.
  TreeState applyGrant(XpGrant grant) {
    final level = levelForXp(grant.xp);
    final from = xpForLevel(level);
    final to = xpForLevel(level + 1);
    final span = to - from < 1 ? 1 : to - from;
    return copyWith(
      xp: grant.xp,
      level: level,
      xpIntoLevel: grant.xp - from,
      xpForNextLevel: to - from,
      progressPercentage: (((grant.xp - from) / span) * 100).round().clamp(0, 100),
      badges: {...badges, ...grant.newBadges}.toList(),
      // Earning XP means the reader is here today.
      daysSinceActive: 0,
    );
  }

  /// Replaces the account block with what `/api/v1/levensboom` answered.
  TreeState mergeTree(Map<String, dynamic> block) =>
      TreeState.fromJson({..._summaryJson(), 'levensboom': block});

  TreeState copyWith({
    int? xp,
    int? level,
    int? xpIntoLevel,
    int? xpForNextLevel,
    int? progressPercentage,
    int? streak,
    int? freezes,
    List<String>? badges,
    int? lastSeenLevel,
    bool? reducedMotion,
    int? daysSinceActive,
    bool? disabled,
    int? longestStreak,
    bool? publicProfile,
  }) {
    return TreeState(
      xp: xp ?? this.xp,
      level: level ?? this.level,
      xpIntoLevel: xpIntoLevel ?? this.xpIntoLevel,
      xpForNextLevel: xpForNextLevel ?? this.xpForNextLevel,
      progressPercentage: progressPercentage ?? this.progressPercentage,
      streak: streak ?? this.streak,
      freezes: freezes ?? this.freezes,
      badges: badges ?? this.badges,
      seed: seed,
      lastSeenLevel: lastSeenLevel ?? this.lastSeenLevel,
      reducedMotion: reducedMotion ?? this.reducedMotion,
      daysSinceActive: daysSinceActive ?? this.daysSinceActive,
      disabled: disabled ?? this.disabled,
      longestStreak: longestStreak ?? this.longestStreak,
      publicProfile: publicProfile ?? this.publicProfile,
    );
  }

  factory TreeState.fromJson(Map<String, dynamic> json) {
    final block = (json['levensboom'] as Map?)?.cast<String, dynamic>() ?? const {};
    final level = (json['level'] as num?)?.toInt() ?? 1;
    return TreeState(
      xp: (json['xp'] as num?)?.toInt() ?? 0,
      level: level,
      xpIntoLevel: (json['xpIntoLevel'] as num?)?.toInt() ?? 0,
      xpForNextLevel: (json['xpForNextLevel'] as num?)?.toInt() ?? 100,
      progressPercentage: (json['progressPercentage'] as num?)?.toInt() ?? 0,
      streak: (json['streak'] as num?)?.toInt() ?? 0,
      freezes: (json['freezes'] as num?)?.toInt() ?? 0,
      badges: (json['badges'] as List?)?.whereType<String>().toList() ?? const [],
      seed: (block['seed'] as String?) ?? '',
      // Without a marker nothing is owed.
      lastSeenLevel: (block['lastSeenLevel'] as num?)?.toInt() ?? level,
      reducedMotion: block['reducedMotion'] == true,
      daysSinceActive: (block['daysSinceActive'] as num?)?.toInt() ?? 0,
      disabled: block['disabled'] == true,
      longestStreak: (block['longestStreak'] as num?)?.toInt() ?? 0,
      publicProfile: block['publicProfile'] == true,
    );
  }

  Map<String, dynamic> _summaryJson() => {
    'xp': xp,
    'level': level,
    'xpIntoLevel': xpIntoLevel,
    'xpForNextLevel': xpForNextLevel,
    'progressPercentage': progressPercentage,
    'streak': streak,
    'freezes': freezes,
    'badges': badges,
  };

  /// The shape [TreeState.fromJson] reads, for the copy cached on the device.
  Map<String, dynamic> toJson() => {
    ..._summaryJson(),
    'levensboom': {
      'seed': seed,
      'lastSeenLevel': lastSeenLevel,
      'reducedMotion': reducedMotion,
      'daysSinceActive': daysSinceActive,
      'disabled': disabled,
      'longestStreak': longestStreak,
      'publicProfile': publicProfile,
    },
  };
}
