import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../progress_tree/present/progress_tree_celebration.dart';
import '../../progress_tree/present/progress_tree_providers.dart';
import '../../learn/present/study_banner_surface.dart';
import '../domain/daily_goal.dart';
import 'daily_goal_providers.dart';
import 'daily_goal_ring.dart';
import 'daily_goal_sheet.dart';

/// Start's one card, at the top of the column: the "Waar je gebleven was"
/// banner (when there is something to resume) with today's reading goal
/// attached under it. The level is not shown here (it lives on Profiel); an
/// owed level-up is still celebrated from here.
///
/// Compact on purpose (the tekst van de dag below it must stay in view), and
/// the place a reader's progress becomes visible every day:
///
/// - the bar fills as the reading clock counts (daily_goal_providers.dart),
///   with a short burst the first time Start sees the goal reached;
/// - an owed level-up is celebrated from here too (the same dialog as
///   Profiel's).
class StartProgressStrip extends ConsumerStatefulWidget {
  const StartProgressStrip({super.key, this.resume});

  /// The "Waar je gebleven was" banner (ContinueStudyCard), or null when there
  /// is nothing to resume - then the card is just the goal.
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
    _maybeCelebrateGoal(goalState);
    ref.listen(pendingLevelUpProvider, (_, next) => _maybeCelebrateLevel(next));
    _maybeCelebrateLevel(ref.read(pendingLevelUpProvider));

    final p = goalState.progress;

    final resume = widget.resume;
    final noGoalChosen = !goalState.goal.chosen && !p.reached;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // No padding for the border: the banner lies over it, edge to edge.
        DecoratedBox(
          decoration: BoxDecoration(
            color: scheme.surface,
            borderRadius: BorderRadius.circular(StudyBannerSurface.radius),
            border: Border.all(color: scheme.outline),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (resume != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: StudyBannerSurface.edge),
                  child: resume,
                ),
              _GoalRow(
                progress: p,
                chosen: !noGoalChosen,
                burst: _burst,
                onTap: () => showDailyGoalSheet(context),
              ),
            ],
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

/// Today's reading time towards the goal: a timer, a bar and the minutes.
class _GoalRow extends StatelessWidget {
  const _GoalRow({
    required this.progress,
    required this.chosen,
    required this.burst,
    required this.onTap,
  });

  final DailyGoalProgress progress;
  final bool chosen;
  final bool burst;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = progress;
    final done = p.reached;
    final accent = done ? AppTheme.positive : AppTheme.teal;
    return Semantics(
      button: true,
      label: done
          ? 'Dagdoel gehaald, ${p.minutes} minuten'
          : chosen
          ? 'Dagdoel: ${p.minutesRead} van ${p.minutes} minuten gelezen'
          : 'Dagdoel: nog geen doel ingesteld, ${p.minutesRead} minuten gelezen',
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(StudyBannerSurface.radius),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    alignment: Alignment.center,
                    children: [
                      Icon(
                        done ? Icons.check_circle_rounded : Icons.timer_outlined,
                        size: 21,
                        color: accent,
                      ),
                      Positioned(
                        left: -20,
                        top: -20,
                        child: GoalBurst(size: 61, play: burst),
                      ),
                    ],
                  ),
                  const SizedBox(width: 10),
                  Text('Dagdoel', style: AppTheme.bodyStrong.copyWith(fontSize: 14)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: chosen
                        ? ClipRRect(
                            borderRadius: BorderRadius.circular(99),
                            child: LinearProgressIndicator(
                              value: done ? 1 : p.progress.clamp(0.0, 1.0),
                              minHeight: 8,
                              color: accent,
                              backgroundColor: AppTheme.rule,
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    done
                        ? 'Gehaald'
                        : chosen
                        ? '${p.minutesRead} van ${p.minutes} min'
                        : 'Stel in',
                    style: AppTheme.caption.copyWith(
                      fontSize: 13,
                      fontWeight: done || !chosen ? FontWeight.w700 : FontWeight.w500,
                      color: done
                          ? AppTheme.positive
                          : chosen
                          ? AppTheme.inkMuted
                          : AppTheme.tealStrong,
                    ),
                  ),
                  if (!chosen)
                    Icon(Icons.chevron_right_rounded, size: 18, color: AppTheme.tealStrong),
                ],
              ),
            ),
          ),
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
