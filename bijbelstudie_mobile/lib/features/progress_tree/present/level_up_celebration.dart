import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/analytics/analytics.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_widgets.dart';
import '../../../core/ui/haptics.dart';
import '../../music/data/music_audio.dart';
import '../../premium/present/pro_access_provider.dart';
import '../../premium/present/promo_moments.dart';
import '../domain/chime.dart';
import 'level_medal.dart';
import 'progress_tree_providers.dart';
import '../../../i18n/i18n.dart';

/// The level-up moment: a medal with the new level, one line and a way on.
/// Marks [level] seen once it is closed.
Future<void> showLevelUpCelebration(
  BuildContext context,
  WidgetRef ref, {
  required int level,
  required bool reducedMotion,
}) async {
  // Start and Profiel both watch for an owed level-up; whichever gets there
  // first shows it, and the other must not stack a second dialog on top.
  if (_celebrationShowing) return;
  _celebrationShowing = true;
  try {
    await _showCelebration(context, ref, level: level, reducedMotion: reducedMotion);
  } finally {
    _celebrationShowing = false;
  }
}

bool _celebrationShowing = false;

Future<void> _showCelebration(
  BuildContext context,
  WidgetRef ref, {
  required int level,
  required bool reducedMotion,
}) async {
  try {
    ref.read(analyticsProvider).track(AnalyticsEvents.levelUpSeen, {'level': '$level'});
  } catch (_) {
    /* measurement only */
  }
  if (!ref.read(hasProProvider)) {
    ref.read(promoMomentProvider.notifier).request(PromoMoment.treeLevel);
  }

  if (!reducedMotion) {
    // Gentle, once: a level-up is rare enough for it.
    await Haptics.mediumImpact();
    await _playChime();
  }

  if (!context.mounted) return;
  await showDialog<void>(
    context: context,
    barrierColor: Colors.black54,
    builder: (_) => _CelebrationDialog(level: level, reducedMotion: reducedMotion),
  );

  await ref.read(treeStateProvider.notifier).markSeen(level);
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

class _CelebrationDialog extends StatelessWidget {
  const _CelebrationDialog({required this.level, required this.reducedMotion});

  final int level;
  final bool reducedMotion;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final still = reducedMotion || MediaQuery.maybeDisableAnimationsOf(context) == true;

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
            // The ring fills up once: the level is complete.
            TweenAnimationBuilder<double>(
              tween: Tween(begin: still ? 1 : 0, end: 1),
              duration: const Duration(milliseconds: 900),
              curve: Curves.easeOutCubic,
              builder: (_, v, _) => LevelMedal(level: level, progress: v, ribbon: true),
            ),
            const SizedBox(height: 18),
            Text(
              tr('progress_tree.level_up_celebration.niveau', {'level': level}),
              textAlign: TextAlign.center,
              style: AppTheme.displayMedium.copyWith(color: AppTheme.ink),
            ),
            const SizedBox(height: 8),
            Text(
              tr('progress_tree.level_up_celebration.mooi-zo-je-bent-weer-een'),
              textAlign: TextAlign.center,
              style: AppTheme.bodyMuted,
            ),
            const SizedBox(height: 22),
            SiteButton(
              label: tr('progress_tree.level_up_celebration.verder'),
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      ),
    );
  }
}
