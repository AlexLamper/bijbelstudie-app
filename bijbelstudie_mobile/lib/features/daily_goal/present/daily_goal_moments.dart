import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/ui/haptics.dart';
import '../../progress_tree/present/level_up_celebration.dart';
import '../../progress_tree/present/progress_tree_providers.dart';
import 'daily_goal_providers.dart';
import '../../../i18n/i18n.dart';

/// Watches the daily goal for the screen that shows it (Studie): the first time
/// the goal is seen reached it says so and [builder] gets `burst: true`, and an
/// owed level-up is celebrated (the same dialog as Profiel's).
class DailyGoalMoments extends ConsumerStatefulWidget {
  const DailyGoalMoments({super.key, required this.builder});

  final Widget Function(BuildContext context, bool burst) builder;

  @override
  ConsumerState<DailyGoalMoments> createState() => _DailyGoalMomentsState();
}

class _DailyGoalMomentsState extends ConsumerState<DailyGoalMoments> {
  bool _burst = false;
  bool _celebratingLevel = false;

  void _maybeCelebrateGoal(DailyGoalState state) {
    if (!state.owesCelebration || _burst) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _burst) return;
      setState(() => _burst = true);
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text(tr('daily_goal.daily_goal_moments.dagdoel-gehaald-10-xp'))),
      );
      unawaited(Haptics.lightImpact().catchError((_) {}));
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
      await showLevelUpCelebration(
        context,
        ref,
        level: pending,
        reducedMotion: tree.reducedMotion,
      );
      _celebratingLevel = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    _maybeCelebrateGoal(ref.watch(dailyGoalProvider));
    ref.listen(pendingLevelUpProvider, (_, next) => _maybeCelebrateLevel(next));
    _maybeCelebrateLevel(ref.read(pendingLevelUpProvider));
    return widget.builder(context, _burst);
  }
}
