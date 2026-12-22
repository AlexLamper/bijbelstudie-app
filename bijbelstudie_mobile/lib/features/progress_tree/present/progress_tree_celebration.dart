import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../premium/present/pro_access_provider.dart';
import '../../premium/present/promo_moments.dart';
import 'package:go_router/go_router.dart';

import '../../../core/analytics/analytics.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_widgets.dart';
import '../../music/data/music_audio.dart';
import '../domain/catalog.dart';
import '../domain/chime.dart';
import '../domain/growth.dart';
import '../domain/growth_copy.dart';
import '../domain/stages.dart';
import '../domain/tree_state.dart';
import 'progress_tree_providers.dart';
import 'tree_analytics.dart';
import 'tree_view.dart';
import '../../../core/ui/haptics.dart';

/// The level-up moment.
///
/// Kept for level-ups and fruit unlocks only - rare enough to stay worth
/// stopping for. There is nothing to collect and no "claim" button: what grew
/// (the growth-v2 copy rules, `growth_copy.dart`), the items the level just
/// unlocked, and a way out. The mirror of the website's
/// `components/progressTree/LevelUpDialog.tsx`.
///
/// [tree] carries the growth floor and the last level the reader was shown, so
/// a jump over several levels is one card from there to here. Without it the
/// card works from [level] alone, as an account without a floor.
Future<void> showProgressTreeCelebration(
  BuildContext context,
  WidgetRef ref, {
  required String seed,
  required int level,
  required bool reducedMotion,
  AvatarChoice avatar = AvatarChoice.defaults,
  TreeState? tree,
}) async {
  // Start and Profiel both watch for an owed level-up; whichever gets there
  // first shows it, and the other must not stack a second dialog on top.
  if (_celebrationShowing) return;
  _celebrationShowing = true;
  try {
    await _showCelebration(context, ref,
        seed: seed, level: level, reducedMotion: reducedMotion, avatar: avatar, tree: tree);
  } finally {
    _celebrationShowing = false;
  }
}

bool _celebrationShowing = false;

Future<void> _showCelebration(
  BuildContext context,
  WidgetRef ref, {
  required String seed,
  required int level,
  required bool reducedMotion,
  required AvatarChoice avatar,
  TreeState? tree,
}) async {
  final floor = tree?.floor;
  final copy = levelUpCopy(level: level, fromLevel: tree?.lastSeenLevel, floor: floor);

  trackTree(ref, AnalyticsEvents.treeLevelupSeen, {
    'level': '$level',
    'step': '${copy.step}',
    'phase': phaseForStep(copy.step).id,
    'floored': floor != null ? 'true' : 'false',
  });
  if (!ref.read(hasProProvider)) {
    ref.read(promoMomentProvider.notifier).request(PromoMoment.treeLevel);
  }

  if (!reducedMotion) {
    // Gentle, once. `mediumImpact` is the heaviest thing this app does, and it
    // is reserved for exactly this.
    await Haptics.mediumImpact();
    await _playChime();
  }

  if (!context.mounted) return;
  await showDialog<void>(
    context: context,
    barrierColor: Colors.black54,
    builder: (_) => _CelebrationDialog(
      seed: seed,
      level: level,
      fromLevel: _fromLevel(level, tree?.lastSeenLevel),
      floor: floor,
      copy: copy,
      avatar: avatar,
      reducedMotion: reducedMotion,
    ),
  );

  await ref.read(treeStateProvider.notifier).markSeen(level);
}

/// The level the growth tween starts from: the last one the reader was shown,
/// or the one before this, never below 1. The website's `LevelUpDialog`.
int _fromLevel(int level, int? lastSeenLevel) {
  final previous = lastSeenLevel ?? level - 1;
  return math.max(1, math.min(level - 1, previous));
}

/// Plays the chime, respecting the silent switch.
///
/// `AudioContextConfig(respectSilence: true)` is the point of doing this by
/// hand: the default session category keeps playing with the ringer off, which
/// is right for a podcast and wrong for a decorative chime on a Bible app.
/// Everything here fails silently - audio is decoration, and a device with no
/// audio route must not break the celebration that triggered it.
Future<void> _playChime() async {
  try {
    final player = AudioPlayer();
    // Background music owns the (process-wide) iOS audio session while it
    // plays; switching it to ambient here would mute the music on the silent
    // switch and stop it behind a locked screen. The chime rides along on the
    // music's session instead.
    if (!MusicAudioSession.inUse) {
      await player.setAudioContext(
        AudioContextConfig(respectSilence: true, focus: AudioContextConfigFocus.mixWithOthers)
            .build(),
      );
    }
    await player.play(BytesSource(levelUpChimeWav()), volume: 0.9);
    // Nothing else holds a reference, so release the platform player when the
    // sound ends rather than leaking one per level-up.
    player.onPlayerComplete.first.then((_) => player.dispose()).catchError((_) {});
  } catch (_) {
    /* decoration only */
  }
}

/// The level-up card, in the app's own style: a plain raised card, the
/// reader's tree small in its ring (the same picture as Start's avatar), the
/// level, one line and a way on.
///
/// Alex, Dec 2026: the old night-sky card with the tree filling half the
/// screen read as a promotion for the tree, which is not what the app is
/// about. The tree stays - it is the reader's own - but as a small picture,
/// and what the card says is the level, not the botany.
class _CelebrationDialog extends StatelessWidget {
  const _CelebrationDialog({
    required this.seed,
    required this.level,
    required this.fromLevel,
    required this.floor,
    required this.copy,
    required this.avatar,
    required this.reducedMotion,
  });

  final String seed;
  final int level;

  /// Where the growth starts: the previous level, or the last level the reader
  /// saw celebrated when this is a jump over several.
  final int fromLevel;
  final GrowthFloor? floor;
  final LevelUpCopy copy;
  final AvatarChoice avatar;
  final bool reducedMotion;

  static const double _avatar = 96;

  @override
  Widget build(BuildContext context) {
    final still = reducedMotion || MediaQuery.maybeDisableAnimationsOf(context) == true;
    // Everything the levels since the last card unlocked, not only the last one.
    final unlocked = [
      for (var at = fromLevel + 1; at <= level; at++) ...itemsUnlockedAtLevel(at),
    ];
    final stroke = 4.0;
    final badge = _avatar * 0.3;

    return Dialog(
      backgroundColor: AppTheme.paperRaised,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusLg + 4),
      ),
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: _avatar,
              height: _avatar,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  // The XP ring filling up once: the level is complete.
                  Positioned.fill(
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(begin: still ? 1 : 0, end: 1),
                      duration: const Duration(milliseconds: 900),
                      curve: Curves.easeOutCubic,
                      builder: (_, v, _) => CircularProgressIndicator(
                        value: v,
                        strokeWidth: stroke,
                        strokeCap: StrokeCap.round,
                        backgroundColor: AppTheme.rule,
                        color: AppTheme.teal,
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: Padding(
                      padding: EdgeInsets.all(stroke + 3),
                      child: ClipOval(
                        child: TreeView(
                          seed: seed,
                          level: level,
                          frac: 0,
                          floor: floor,
                          from: TreeFrom(
                            level: fromLevel,
                            frac: fromLevel == level - 1 ? 0.999 : 0,
                          ),
                          species: avatar.species,
                          scene: avatar.scene,
                          animal: avatar.animal,
                          framing: TreeFraming.portrait,
                          reducedMotion: still,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    right: -4,
                    bottom: 0,
                    child: Container(
                      constraints: BoxConstraints(minWidth: badge),
                      height: badge,
                      padding: EdgeInsets.symmetric(horizontal: '$level'.length > 2 ? 6 : 0),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: AppTheme.tealStrong,
                        borderRadius: BorderRadius.circular(AppTheme.radiusPill),
                        border: Border.all(color: AppTheme.paperRaised, width: 3),
                      ),
                      child: Text(
                        '$level',
                        style: AppTheme.bodyStrong.copyWith(
                          color: Colors.white,
                          fontSize: badge * 0.46,
                          fontWeight: FontWeight.w700,
                          height: 1,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'NIEUW NIVEAU',
              style: AppTheme.caption.copyWith(
                color: AppTheme.tealStrong,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.2,
                fontSize: 11,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Niveau $level',
              textAlign: TextAlign.center,
              style: AppTheme.displayMedium.copyWith(color: AppTheme.ink),
            ),
            const SizedBox(height: 8),
            Text(
              'Mooi zo. Je bent weer een stap verder in je bijbelstudie.',
              textAlign: TextAlign.center,
              style: AppTheme.bodyMuted,
            ),
            if (unlocked.isNotEmpty) ...[
              const SizedBox(height: 16),
              // One quiet line, not a showcase: what is new, and where to see it.
              Material(
                color: AppTheme.tealTint,
                borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                child: InkWell(
                  borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                  onTap: () {
                    Navigator.of(context).pop();
                    context.push('/profile/boom');
                  },
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Nieuw voor je boom: ${unlocked.map((i) => i.name).join(', ')}',
                            style: AppTheme.caption.copyWith(color: AppTheme.ink),
                          ),
                        ),
                        Icon(Icons.chevron_right, size: 20, color: AppTheme.inkMuted),
                      ],
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 22),
            SiteButton(
              label: 'Verder',
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      ),
    );
  }
}
