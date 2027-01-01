import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/notifications/notification_scheduler.dart';
import '../../../../core/notifications/retention_store.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../studies/data/study_models.dart';
import '../../../studies/data/study_plan_store.dart';
import '../../../studies/present/studies_providers.dart';
import '../../data/dashboard_models.dart';
import '../streak_detail_sheet.dart';
import 'home_header_actions.dart';
import '../../../../i18n/i18n.dart';

/// The header's streak button (`RETENTION_PLAN.md` §3.1): a pill with an
/// orange flame and the number of days in a row.
///
/// A reader measured on a week goal instead of a daily streak gets the same
/// pill with `done/target` and a check rather than a flame, since a flame
/// would say something untrue about what is being counted.
///
/// When the run is only standing because a banked freeze covers the missed
/// day(s), the flame becomes a frost snowflake - same pill, same shape, a
/// freezing colour - so the reader can see that the streak is being held rather
/// than earned today.
///
/// Tapping it opens [showStreakDetailSheet], which explains whichever of the
/// two this reader is actually looking at.
class HomeStreakIndicator extends ConsumerWidget {
  const HomeStreakIndicator({
    super.key,
    required this.serverStreak,
    required this.freezes,
    required this.weekDays,
    this.freezeHolding = false,
  });

  final int serverStreak;
  final int freezes;

  /// The run is standing on a banked freeze, not on today's reading: the pill
  /// shows a frost snowflake instead of the flame. The server decides it
  /// (`lib/streak.ts`), so both clients agree about what the mark means.
  final bool freezeHolding;

  /// The same 7-day activity strip the "Deze week" card renders, reused here
  /// so the detail sheet doesn't need a second source of truth for it.
  final List<WeekDay> weekDays;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Watched here so the pill follows a study starting or ending; the
    // resolver itself only reads, so the popup can call it from a callback.
    ref.watch(studyEnrollmentsProvider);
    ref.watch(studyPlansProvider);
    final cadence = resolveStreakCadence(ref);

    if (cadence.model == RetentionModel.weekGoal) {
      final store = ref.watch(retentionStoreProvider);
      final done = ref.read(retentionStoreProvider.notifier).completionsThisWeek;
      final _ = store; // rebuild on change
      final target = cadence.weekGoalTarget;
      return _Tappable(
        tooltip: tr('dashboard.widgets.streak_ring.bekijk-je-weekdoel'),
        hint: tr('dashboard.widgets.streak_ring.open-uitleg-over-je-weekdoel-en'),
        onTap: () => showStreakDetailSheet(
          context,
          cadence: cadence,
          streak: serverStreak,
          freezes: freezes,
          completionsThisWeek: done,
          weekDays: weekDays,
        ),
        child: StreakFlamePill(
          height: 37,
          padding: 10,
          scale: 1.09,
          label: '$done/$target',
          icon: Icons.check_circle_outline,
          dormant: done <= 0,
          semanticsLabel:
              tr('dashboard.widgets.streak_ring.van-deze-week', {'done': done, 'target': target, 'lessen': target == 1 ? tr('dashboard.widgets.streak_ring.les') : tr('dashboard.widgets.streak_ring.lessen')}),
        ),
      );
    }

    ref.watch(retentionStoreProvider);
    final thisWeek = ref.read(retentionStoreProvider.notifier).completionsThisWeek;
    final days = serverStreak == 1 ? tr('dashboard.widgets.streak_ring.dag') : tr('dashboard.widgets.streak_ring.dagen');
    return _Tappable(
      tooltip: tr('dashboard.widgets.streak_ring.bekijk-je-leesreeks'),
      hint: tr('dashboard.widgets.streak_ring.open-uitleg-over-je-leesreeks-en'),
      onTap: () => showStreakDetailSheet(
        context,
        cadence: cadence,
        streak: serverStreak,
        freezes: freezes,
        freezeHolding: freezeHolding,
        completionsThisWeek: thisWeek,
        weekDays: weekDays,
      ),
      child: StreakFlamePill(
          height: 37,
          padding: 10,
          scale: 1.09,
        label: '$serverStreak',
        dormant: serverStreak <= 0,
        frozen: freezeHolding,
        semanticsLabel: freezeHolding
            ? tr('dashboard.widgets.streak_ring.reeks-van-bevroren-met-een-vriesdag', {'serverStreak': serverStreak, 'days': days})
            : (freezes > 0
                  ? tr('dashboard.widgets.streak_ring.reeks-van-met-een-vriesdag-gespaard', {'serverStreak': serverStreak, 'days': days})
                  : tr('dashboard.widgets.streak_ring.reeks-van', {'serverStreak': serverStreak, 'days': days})),
      ),
    );
  }
}

/// Whether this reader is on a daily streak or a week goal - their running
/// study's rhythm, else a started plan's cadence, else the daily streak. Shared
/// by the header pill and the daily streak popup so both explain the same thing.
CadenceInfo resolveStreakCadence(WidgetRef ref) {
  final enrollments = ref.read(studyEnrollmentsProvider).value ?? const {};
  final plans = ref.read(studyPlansProvider);

  for (final e in enrollments.values) {
    if (e.isActive && !e.isCompleted) {
      return cadenceFrom(
        rhythm: e.rhythm,
        reminderDays: e.reminderDays,
        startedAt: e.startedAt,
      );
    }
  }
  StudyPlan? plan;
  for (final p in plans.values) {
    if (p.started) plan = p;
  }
  if (plan != null) {
    return cadenceFrom(localCadence: plan.cadence, startedAt: plan.startedAt);
  }
  return const CadenceInfo(model: RetentionModel.dailyStreak, remind: false);
}

/// The ripple, tooltip and semantics that make [HomeStreakIndicator] read as
/// tappable. [child] keeps its own descriptive `Semantics` label (the streak
/// count, or the week fraction); this only adds the "button" role and a hint
/// for what tapping does, merged onto that same node.
class _Tappable extends StatelessWidget {
  const _Tappable({
    required this.child,
    required this.onTap,
    required this.tooltip,
    required this.hint,
  });

  final Widget child;
  final VoidCallback onTap;
  final String tooltip;
  final String hint;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: MergeSemantics(
        child: Semantics(
          button: true,
          hint: hint,
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(AppTheme.radiusPill),
            child: InkWell(
              borderRadius: BorderRadius.circular(AppTheme.radiusPill),
              onTap: onTap,
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

/// Studies helper reused by the continue card.
int firstUndoneDayFor(CuratedStudy study, Set<int> completedDays) {
  for (final lesson in study.lessons) {
    if (!completedDays.contains(lesson.day)) return lesson.day;
  }
  return study.firstLesson?.day ?? 1;
}
