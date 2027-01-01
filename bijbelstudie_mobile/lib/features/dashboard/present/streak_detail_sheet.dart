import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/notifications/notification_scheduler.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_widgets.dart';
import '../../progress_tree/present/progress_tree_providers.dart';
import '../../studies/present/studies_providers.dart';
import '../data/dashboard_models.dart';
import 'dashboard_providers.dart';
import '../../../i18n/format.dart';
import '../../../i18n/i18n.dart';

/// The detail panel behind the header streak/week-goal ring
/// (`HomeStreakIndicator`). Says, in plain Dutch and as briefly as it can,
/// what today's value is, which of the last 7 days were done, and what keeps
/// the thing running - a daily streak or a "3x per week" week goal, depending
/// on the reader's own study cadence. It is deliberately short: readers scan
/// this sheet, they do not read it.
///
/// All the numbers shown here come from the caller (`HomeStreakIndicator`,
/// which already reads `retentionStoreProvider` and the dashboard's weekly
/// data). The sheet reads `treeStateProvider` on its own only for the motion
/// pref and "beste reeks", which live on that state.
Future<void> showStreakDetailSheet(
  BuildContext context, {
  required CadenceInfo cadence,
  required int streak,
  required int freezes,
  required int completionsThisWeek,
  required List<WeekDay> weekDays,
  bool freezeHolding = false,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _StreakDetailSheet(
      cadence: cadence,
      streak: streak,
      freezes: freezes,
      freezeHolding: freezeHolding,
      completionsThisWeek: completionsThisWeek,
      weekDays: weekDays,
    ),
  );
}

/// The same sheet as the daily streak popup (`streak_popup.dart`): it opens on
/// its own rather than from a tap, so it follows [currentStreakProvider] and
/// the dashboard's week strip while it is up - the payload behind it may still
/// be landing - and its one button only closes it ([dismissLabel]), because
/// whatever comes next (the guide, Start) is the caller's to decide.
Future<void> showStreakPopupSheet(
  BuildContext context, {
  required CadenceInfo cadence,
  required int completionsThisWeek,
  required String dismissLabel,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => Consumer(
      builder: (context, ref, _) {
        final current = ref.watch(currentStreakProvider);
        final data = ref.watch(dashboardProvider).value;
        return _StreakDetailSheet(
          cadence: cadence,
          streak: current?.streak ?? 0,
          freezes: current?.freezes ?? 0,
          freezeHolding: current?.freezeHolding ?? false,
          completionsThisWeek: completionsThisWeek,
          weekDays: data?.weekDays ?? const [],
          dismissLabel: dismissLabel,
        );
      },
    ),
  );
}

final _kWeekdayLabels = weekdayInitials;

/// The header mark is 48; the sheet shows the same icon, plain, at this size.
const double _kMarkSize = 40;

String _dayWord(int n) => n == 1 ? tr('dashboard.streak_detail_sheet.dag') : tr('dashboard.streak_detail_sheet.dagen');
String _lessonWord(int n) => n == 1 ? tr('dashboard.streak_detail_sheet.les') : tr('dashboard.streak_detail_sheet.lessen');

class _StreakDetailSheet extends ConsumerWidget {
  const _StreakDetailSheet({
    required this.cadence,
    required this.streak,
    required this.freezes,
    required this.freezeHolding,
    required this.completionsThisWeek,
    required this.weekDays,
    this.dismissLabel,
  });

  /// Set for the popup: the button only closes the sheet, with this label.
  final String? dismissLabel;

  final CadenceInfo cadence;
  final int streak;
  final int freezes;

  /// The run is standing on a freeze, not on today's reading - see
  /// `HomeStreakIndicator`. The mark and the explainer both change for it.
  final bool freezeHolding;
  final int completionsThisWeek;
  final List<WeekDay> weekDays;

  bool get _isWeekGoal => cadence.model == RetentionModel.weekGoal;

  /// Whether there is anything to show yet: a running streak, or at least
  /// one completion this week. Otherwise the icon stays muted.
  bool get _lit => _isWeekGoal ? completionsThisWeek > 0 : streak > 0;

  /// The same swap the header pill makes: snowflake for flame while a freeze is
  /// holding the run up.
  bool get _frozen => !_isWeekGoal && freezeHolding && streak > 0;

  /// "Elke dag", "3x per week (ma, wo, vr)", …
  String get _cadenceLabel {
    if (!_isWeekGoal) return tr('dashboard.streak_detail_sheet.elke-dag');
    if (cadence.fixedWeekdays.isEmpty) {
      return tr('dashboard.streak_detail_sheet.x-per-week', {'weekGoalTarget': cadence.weekGoalTarget});
    }
    final days = cadence.fixedWeekdays.toList()..sort();
    final labels = days.map((d) => _kWeekdayLabels[d - 1]).join(', ');
    return tr('dashboard.streak_detail_sheet.x-per-week-2', {'weekGoalTarget': cadence.weekGoalTarget, 'labels': labels});
  }

  /// The count under the title. Singular and plural are both real cases here:
  /// a streak of 1 is the most common streak there is.
  String get _countLine {
    if (_isWeekGoal) {
      return tr('dashboard.streak_detail_sheet.van-de-keer-deze-week', {'completionsThisWeek': completionsThisWeek, 'weekGoalTarget': cadence.weekGoalTarget});
    }
    if (streak > 0) return tr('dashboard.streak_detail_sheet.op-rij', {'streak': streak, 'streak2': _dayWord(streak)});
    // The popup opens on its own, a brand-new account included: an invitation
    // reads better there than a bare "nothing yet".
    return dismissLabel != null ? tr('dashboard.streak_detail_sheet.lees-vandaag-een-hoofdstuk-en-je') : tr('dashboard.streak_detail_sheet.nog-geen-reeks');
  }

  /// What the vriesdag line says. Three states, because all three are worth
  /// saying: one is holding the reeks up right now, there are some in the bank,
  /// or there are none yet and the reader should know how to get one.
  String get _freezeLine {
    final word = freezes == 1 ? tr('dashboard.streak_detail_sheet.vriesdag') : tr('dashboard.streak_detail_sheet.vriesdagen');
    if (freezeHolding) {
      return tr('dashboard.streak_detail_sheet.een-vriesdag-houdt-je-reeks-heel', {'freezes': freezes});
    }
    if (freezes > 0) {
      return tr('dashboard.streak_detail_sheet.je-hebt-gespaard-mis-je-een', {'freezes': freezes, 'word': word});
    }
    return tr('dashboard.streak_detail_sheet.nog-geen-vriesdagen-lees-zeven-dagen');
  }

  /// The very mark the reader just tapped in the header, drawn plain: the
  /// flame of `StreakFlamePill`, or its check for a week goal.
  Widget _mark() {
    final target = cadence.weekGoalTarget;
    return Semantics(
      label: _isWeekGoal
          ? tr('dashboard.streak_detail_sheet.van-deze-week', {'completionsThisWeek': completionsThisWeek, 'target': target, 'target2': _lessonWord(target)})
          : (freezeHolding
                ? tr('dashboard.streak_detail_sheet.reeks-van-bevroren-met-een-vriesdag', {'streak': streak, 'streak2': _dayWord(streak)})
                : tr('dashboard.streak_detail_sheet.reeks-van', {'streak': streak, 'streak2': _dayWord(streak)})),
      child: Icon(
        _isWeekGoal
            ? Icons.check_circle_outline
            : (_frozen ? Icons.ac_unit : Icons.local_fire_department),
        color: _lit
            ? (_isWeekGoal
                  ? AppTheme.teal
                  : (_frozen ? AppTheme.frost : AppTheme.flame))
            : AppTheme.inkMuted,
        size: _kMarkSize,
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final pick = ref.watch(continueStudyProvider);
    final tree = ref.watch(treeStateProvider).value;

    // Same rule as the lesson card and the celebration: the account's own
    // motion pref, or the OS one, and nothing moves.
    final still =
        (tree?.reducedMotion ?? false) ||
        MediaQuery.maybeDisableAnimationsOf(context) == true;

    final best = tree?.longestStreak ?? 0;

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                _mark(),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _isWeekGoal ? tr('dashboard.streak_detail_sheet.je-weekdoel') : tr('dashboard.streak_detail_sheet.je-leesreeks'),
                        style: AppTheme.displayTitle.copyWith(color: scheme.onSurface),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _countLine,
                        style: AppTheme.bodyStrong.copyWith(
                          color: AppTheme.teal,
                          fontSize: 13,
                        ),
                      ),
                      if (!_isWeekGoal && best > 0) ...[
                        const SizedBox(height: 2),
                        Text(
                          streak >= best
                              ? tr('dashboard.streak_detail_sheet.je-beste-reeks-tot-nu-toe')
                              : tr('dashboard.streak_detail_sheet.beste-reeks', {'best': best, 'best2': _dayWord(best)}),
                          style: AppTheme.caption.copyWith(color: AppTheme.inkFaint),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            _WeekStrip(days: weekDays, still: still),
            const SizedBox(height: 20),
            Text(
              _isWeekGoal
                  ? tr('dashboard.streak_detail_sheet.je-doel-een-hoofdstuk-lezen-of', {'cadenceLabel': _cadenceLabel})
                  : tr('dashboard.streak_detail_sheet.elke-dag-een-hoofdstuk-lezen-of'),
              style: AppTheme.bodyMuted,
            ),
            // Always said, also at nul vriesdagen: a reader who does not know
            // the freeze exists cannot count on it, and the one who finds out
            // the day a reeks of 21 dagen ends finds out too late.
            if (!_isWeekGoal) ...[
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.ac_unit, size: 16, color: AppTheme.frost),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _freezeLine,
                      style: AppTheme.caption.copyWith(color: scheme.onSurface),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 20),
            if (dismissLabel != null)
              SiteButton(
                label: dismissLabel!,
                trailingIcon: Icons.arrow_forward,
                onPressed: () => Navigator.of(context).pop(),
              )
            else
            SiteButton(
              label: pick != null ? tr('dashboard.streak_detail_sheet.verder-met', {'title': pick.study.title}) : tr('dashboard.streak_detail_sheet.bekijk-bijbelstudies'),
              trailingIcon: Icons.arrow_forward,
              onPressed: () {
                Navigator.of(context).pop();
                if (pick != null) {
                  context.push('/studie/${pick.study.id}/${pick.resumeDay}');
                } else {
                  context.push('/studies');
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// What the screen reader says about one day of the strip.
String _dayStatus(WeekDay day) {
  if (day.count > 0) return tr('dashboard.streak_detail_sheet.gelezen', {'label': day.label});
  if (day.frozen) return tr('dashboard.streak_detail_sheet.vriesdag-gebruikt-je-reeks-bleef-staan', {'label': day.label});
  return tr('dashboard.streak_detail_sheet.niets-gelezen', {'label': day.label});
}

/// A compact Ma-Zo strip: a filled dot for a day with activity, an outline for
/// one without, a frost snowflake for a day a vriesdag covered, and a teal ring
/// around today. The same 7-day data the server hands the header, so the strip
/// and the pill never disagree.
class _WeekStrip extends StatelessWidget {
  const _WeekStrip({required this.days, required this.still});

  final List<WeekDay> days;
  final bool still;

  @override
  Widget build(BuildContext context) {
    final week = days.length == 7
        ? days
        : _kWeekdayLabels
              .map((l) => WeekDay(label: l, count: 0, heightPct: 0, isToday: false))
              .toList();

    return Row(
      children: [
        for (var i = 0; i < week.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            // One node per day, so "vriesdag gebruikt" is spoken instead of a
            // bare weekday with an unexplained shape next to it.
            child: Semantics(
              label: _dayStatus(week[i]),
              excludeSemantics: true,
              child: Column(
                children: [
                  _WeekDot(day: week[i], order: i, still: still),
                  const SizedBox(height: 6),
                  Text(
                    week[i].label,
                    style: AppTheme.overline.copyWith(
                      letterSpacing: 0,
                      color: week[i].isToday ? AppTheme.teal : AppTheme.inkFaint,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// One day of the strip. Done days - and days a vriesdag carried - pop in left
/// to right when the sheet opens, so the week reads as being counted up rather
/// than as a static chart. Each dot is its own finite tween on a shared
/// timeline (an [Interval] per position), and days without activity - and every
/// day under reduced motion - are simply drawn.
class _WeekDot extends StatelessWidget {
  const _WeekDot({required this.day, required this.order, required this.still});

  final WeekDay day;
  final int order;
  final bool still;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final done = day.count > 0;
    // A day a vriesdag covered: not a tick, because nothing was read, and not
    // an empty outline either, because the reeks never stopped. Its own mark,
    // in the freeze's own colour - the whole point is that the reader can see
    // at a glance which day was saved.
    final frozen = !done && day.frozen;

    final dot = Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: done
            ? AppTheme.teal
            : (frozen ? AppTheme.frost : scheme.surfaceContainerHighest),
        border: day.isToday ? Border.all(color: AppTheme.teal, width: 2) : null,
      ),
      child: done
          ? const Icon(Icons.check, size: 14, color: Colors.white)
          : (frozen
                ? const Icon(Icons.ac_unit, size: 14, color: Colors.white)
                : null),
    );

    if (still || !(done || frozen)) return dot;

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 900),
      curve: Interval(0.11 * order, 1, curve: Curves.easeOutBack),
      builder: (context, t, child) => Transform.scale(
        scale: 0.6 + 0.4 * t,
        // easeOutBack overshoots 1 for a moment; opacity must not.
        child: Opacity(opacity: t.clamp(0.0, 1.0), child: child),
      ),
      child: dot,
    );
  }
}
