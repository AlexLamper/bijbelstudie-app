import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../progress_tree/present/progress_tree_celebration.dart';
import '../../progress_tree/present/progress_tree_providers.dart';
import '../../dashboard/present/continue_study_card.dart';
import 'daily_goal_providers.dart';
import 'daily_goal_ring.dart';
import 'daily_goal_sheet.dart';

/// Start's one card, at the top of the column: a single row with "Waar je
/// gebleven was" (when there is something to resume), then today's goal as a
/// ring with its "Dagdoel" label. The level is not shown here (it lives on
/// Profiel); an owed level-up is still celebrated from here.
///
/// One card instead of three, compact and quiet on purpose (the tekst van de
/// dag below it must stay in view), and the places a reader's progress becomes
/// visible every day:
///
/// - the ring fills as the reading clock counts (daily_goal_providers.dart),
///   with a short burst the first time Start sees it reached;
/// - an owed level-up is celebrated from here too (the same dialog as
///   Profiel's).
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
    _maybeCelebrateGoal(goalState);
    ref.listen(pendingLevelUpProvider, (_, next) => _maybeCelebrateLevel(next));
    _maybeCelebrateLevel(ref.read(pendingLevelUpProvider));

    final p = goalState.progress;

    final resume = widget.resume;
    final noGoalChosen = !goalState.goal.chosen && !p.reached;

    final ringTap = _Tap(
      semantics: p.reached
          ? 'Dagdoel gehaald, ${p.minutes} minuten'
          : noGoalChosen
          ? 'Dagdoel: nog geen doel ingesteld, ${p.minutesRead} minuten gelezen'
          : 'Dagdoel: ${p.minutesRead} van ${p.minutes} minuten gelezen',
      onTap: () => showDailyGoalSheet(context),
      padding: EdgeInsets.fromLTRB(resume == null ? 16 : 4, 14, resume == null ? 16 : 4, 14),
      borderRadius: BorderRadius.zero,
      child: SizedBox(
        width: 68,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox.square(
              dimension: 54,
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  DailyGoalRing(
                    progress: p.progress,
                    size: 54,
                    stroke: 5,
                    // The timer says at a glance that this ring counts
                    // reading time towards today's goal.
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.timer_outlined,
                          size: 15,
                          color: AppTheme.teal,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${p.minutesRead}',
                          style: AppTheme.bodyStrong.copyWith(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            height: 1,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Positioned(
                    left: -13,
                    top: -13,
                    child: GoalBurst(size: 80, play: _burst),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Dagdoel',
              maxLines: 1,
              style: AppTheme.caption.copyWith(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppTheme.inkSoft,
              ),
            ),
            const SizedBox(height: 1),
            Text(
              p.reached
                  ? 'Gehaald'
                  : noGoalChosen
                  ? 'Stel in'
                  : '${p.minutesRead} van ${p.minutes} min',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTheme.caption.copyWith(fontSize: 11),
            ),
          ],
        ),
      ),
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
          // One row. With something to resume: text | dagdoel ring | chevron
          // (the resume row lays itself out and takes the ring through
          // FlatResumeTrailing). Without: just the ring and its label, which
          // opens the daily-goal sheet.
          child: resume != null
              ? IntrinsicHeight(child: FlatResumeTrailing(trailing: ringTap, child: resume))
              : Align(alignment: Alignment.centerLeft, child: ringTap),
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
