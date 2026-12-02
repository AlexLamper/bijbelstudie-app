import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../progress_tree/present/progress_tree_celebration.dart';
import '../../progress_tree/present/progress_tree_providers.dart';
import 'daily_goal_providers.dart';
import 'daily_goal_ring.dart';
import 'daily_goal_sheet.dart';

/// Start's one card, at the top of the column: a single row with "Waar je
/// gebleven was" (when there is something to resume), then today's goal as a
/// small ring and the level with its XP bar.
///
/// One card instead of three, compact and quiet on purpose (the tekst van de
/// dag below it must stay in view), and the places a reader's progress becomes
/// visible every day:
///
/// - the ring fills as the reading clock counts (daily_goal_providers.dart),
///   with a short burst the first time Start sees it reached;
/// - the level and XP, in the app's teal, and an owed level-up is celebrated
///   from here too (the same dialog as Profiel's).
class StartProgressStrip extends ConsumerStatefulWidget {
  const StartProgressStrip({super.key, this.resume});

  /// The "Waar je gebleven was" row (HomeMainCard with `flat: true`), or null
  /// when there is nothing to resume - then the card is just the progress row.
  final Widget? resume;

  @override
  ConsumerState<StartProgressStrip> createState() => _StartProgressStripState();
}

class _StartProgressStripState extends ConsumerState<StartProgressStrip> {
  bool _burst = false;
  bool _showReached = false;
  Timer? _hideReached;
  bool _celebratingLevel = false;

  @override
  void dispose() {
    _hideReached?.cancel();
    super.dispose();
  }

  void _maybeCelebrateGoal(DailyGoalState state) {
    if (!state.owesCelebration || _burst) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() {
        _burst = true;
        _showReached = true;
      });
      unawaited(HapticFeedback.lightImpact().catchError((_) {}));
      unawaited(ref.read(dailyGoalProvider.notifier).markCelebrated());
      _hideReached = Timer(const Duration(seconds: 5), () {
        if (mounted) setState(() => _showReached = false);
      });
    });
  }

  void _maybeCelebrateLevel(int? pending) {
    if (pending == null || _celebratingLevel) return;
    final tree = ref.read(treeStateProvider).value;
    if (tree == null) return;
    _celebratingLevel = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await showProgressTreeCelebration(
        context,
        ref,
        seed: tree.seed,
        level: pending,
        avatar: tree.avatar,
        reducedMotion: tree.reducedMotion,
        tree: tree,
      );
      _celebratingLevel = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final scheme = Theme.of(context).colorScheme;
    final goalState = ref.watch(dailyGoalProvider);
    final tree = ref.watch(treeStateProvider).value;
    _maybeCelebrateGoal(goalState);
    ref.listen(pendingLevelUpProvider, (_, next) => _maybeCelebrateLevel(next));
    _maybeCelebrateLevel(ref.read(pendingLevelUpProvider));

    final p = goalState.progress;

    final resume = widget.resume;
    final needsGoalHint = !goalState.goal.chosen && !p.reached;

    final ringTap = _Tap(
      semantics: p.reached
          ? 'Dagdoel gehaald, ${p.minutes} minuten'
          : needsGoalHint
          ? 'Kies je dagdoel'
          : 'Dagdoel: ${p.minutesRead} van ${p.minutes} minuten gelezen',
      onTap: () => showDailyGoalSheet(context),
      padding: EdgeInsets.fromLTRB(resume == null ? 12 : 11, 20, resume == null ? 9 : 4, 20),
      borderRadius: resume == null
          ? const BorderRadius.horizontal(left: Radius.circular(AppTheme.radiusLg))
          : BorderRadius.zero,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox.square(
            dimension: 32,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                DailyGoalRing(
                  // No goal chosen yet: an empty ring with a "+" (set it up).
                  progress: needsGoalHint ? 0 : p.progress,
                  size: 32,
                  stroke: 4,
                  child: Text(
                    needsGoalHint ? '+' : '${p.minutesRead}',
                    style: AppTheme.bodyStrong.copyWith(
                      fontSize: needsGoalHint ? 13 : 11,
                      fontWeight: FontWeight.w700,
                      height: 1,
                    ),
                  ),
                ),
                Positioned(
                  left: -24,
                  top: -24,
                  child: GoalBurst(size: 80, play: _burst),
                ),
              ],
            ),
          ),
          // No resume row means there is room: spell the hint out as well.
          if (resume == null && needsGoalHint) ...[
            const SizedBox(width: 9),
            Text(
              'Kies je dagdoel',
              style: AppTheme.bodyStrong.copyWith(fontSize: 12, fontWeight: FontWeight.w700),
              maxLines: 1,
            ),
          ],
        ],
      ),
    );

    final levelColumn = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          tree == null ? 'Niveau' : 'Niveau ${tree.level}',
          style: AppTheme.bodyStrong.copyWith(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: scheme.onSurface,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(AppTheme.radiusPill),
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: (tree?.progress ?? 0).clamp(0.0, 1.0)),
            duration: const Duration(milliseconds: 700),
            curve: Curves.easeOutCubic,
            builder: (context, v, _) => LinearProgressIndicator(
              value: v,
              minHeight: 4,
              backgroundColor: scheme.outline,
              color: AppTheme.teal,
            ),
          ),
        ),
        const SizedBox(height: 3),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            tree == null ? ' ' : '${tree.xpIntoLevel}/${tree.xpForNextLevel} XP',
            style: AppTheme.caption.copyWith(fontSize: 10, color: AppTheme.inkFaint),
            maxLines: 1,
          ),
        ),
      ],
    );

    final levelTap = _Tap(
      semantics: tree == null
          ? 'Niveau'
          : 'Niveau ${tree.level}, ${tree.xpIntoLevel} van ${tree.xpForNextLevel} XP',
      onTap: () => context.push('/profile/boom'),
      padding: const EdgeInsets.fromLTRB(5, 20, 12, 20),
      borderRadius: const BorderRadius.horizontal(right: Radius.circular(AppTheme.radiusLg)),
      child: SizedBox(width: 62, child: levelColumn),
    );

    final divider = Center(
      child: Container(width: 1, height: 52, color: scheme.outline),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: scheme.surface,
            borderRadius: BorderRadius.circular(AppTheme.radiusLg),
            border: Border.all(color: scheme.outline),
          ),
          // One row: resume block | ring | level. Each part is its own tap
          // region and carries its own padding, so the touch areas fill the
          // card's height. Without a resume block the row is just ring + level
          // (no divider, no gap); the level column then takes the free width.
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (resume != null) ...[Expanded(child: resume), divider],
                ringTap,
                if (resume != null) levelTap else Expanded(child: Align(alignment: Alignment.centerRight, child: levelTap)),
              ],
            ),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: _showReached
              ? Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: _Notice(
                    icon: Icons.emoji_events_outlined,
                    color: AppTheme.teal,
                    text: 'Dagdoel gehaald. +10 XP.',
                  ),
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }
}

class _Tap extends StatelessWidget {
  const _Tap({
    required this.child,
    required this.onTap,
    required this.semantics,
    required this.padding,
    required this.borderRadius,
  });

  final Widget child;
  final VoidCallback onTap;
  final String semantics;
  final EdgeInsets padding;
  final BorderRadius borderRadius;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semantics,
      excludeSemantics: true,
      child: InkWell(
        borderRadius: borderRadius,
        onTap: onTap,
        child: Padding(
          padding: padding,
          child: Center(child: child),
        ),
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.icon, required this.color, required this.text});

  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      child: Row(
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 6),
          Expanded(
            child: Text(text, style: AppTheme.caption.copyWith(color: AppTheme.inkSoft)),
          ),
        ],
      ),
    );
  }
}
