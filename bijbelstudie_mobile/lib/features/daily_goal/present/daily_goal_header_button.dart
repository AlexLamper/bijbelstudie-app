import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../progress_tree/present/progress_tree_celebration.dart';
import '../../progress_tree/present/progress_tree_providers.dart';
import 'daily_goal_providers.dart';
import 'daily_goal_ring.dart';
import 'daily_goal_sheet.dart';

/// Today's reading goal as the third round button in Start's header, beside
/// vriendenkring and the streak: a ring that fills as the reading clock counts
/// (daily_goal_providers.dart), a check once the goal is in. A tap opens the
/// goal sheet.
///
/// Because it is the piece of Start that watches the goal, it also plays the
/// burst the first time the goal is seen reached, and celebrates an owed
/// level-up (the same dialog as Profiel's).
class DailyGoalHeaderButton extends ConsumerStatefulWidget {
  const DailyGoalHeaderButton({super.key, this.size = 44});

  final double size;

  @override
  ConsumerState<DailyGoalHeaderButton> createState() => _DailyGoalHeaderButtonState();
}

class _DailyGoalHeaderButtonState extends ConsumerState<DailyGoalHeaderButton> {
  bool _burst = false;
  bool _celebratingLevel = false;

  void _maybeCelebrateGoal(DailyGoalState state) {
    if (!state.owesCelebration || _burst) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() => _burst = true);
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(content: Text('Dagdoel gehaald. +10 XP.')),
      );
      unawaited(HapticFeedback.lightImpact().catchError((_) {}));
      unawaited(ref.read(dailyGoalProvider.notifier).markCelebrated());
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
    _maybeCelebrateGoal(goalState);
    ref.listen(pendingLevelUpProvider, (_, next) => _maybeCelebrateLevel(next));
    _maybeCelebrateLevel(ref.read(pendingLevelUpProvider));

    final p = goalState.progress;
    final done = p.reached;
    final chosen = goalState.goal.chosen || done;
    final size = widget.size;

    return Tooltip(
      message: 'Dagdoel',
      child: Semantics(
        button: true,
        label: done
            ? 'Dagdoel gehaald, ${p.minutes} minuten'
            : chosen
            ? 'Dagdoel: ${p.minutesRead} van ${p.minutes} minuten gelezen'
            : 'Dagdoel: nog geen doel ingesteld, ${p.minutesRead} minuten gelezen',
        excludeSemantics: true,
        onTap: () => showDailyGoalSheet(context),
        child: SizedBox.square(
          dimension: size,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              Material(
                color: scheme.surface,
                shape: const CircleBorder(),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () => showDailyGoalSheet(context),
                  // The ring is the button's border: the hairline of the two
                  // buttons beside it, filling up in teal.
                  child: DailyGoalRing(
                    progress: done
                        ? 1
                        : chosen
                        ? p.progress
                        : 0,
                    size: size,
                    stroke: 3,
                    child: Icon(Icons.timer_outlined, size: size * 0.46, color: AppTheme.ink),
                  ),
                ),
              ),
              Positioned(
                left: -size * 0.2,
                top: -size * 0.2,
                child: GoalBurst(size: size * 1.4, play: _burst),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
