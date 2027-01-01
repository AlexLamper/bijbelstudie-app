import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_button.dart';
import '../../learn/present/learn_ui.dart' show showLearnSheet;
import '../domain/daily_goal.dart';
import 'daily_goal_providers.dart';
import 'daily_goal_ring.dart';
import '../../../i18n/i18n.dart';

/// The goal, close up: the big arc, what counts, and the four goals to pick
/// from. Opened from Studie.
Future<void> showDailyGoalSheet(BuildContext context) => showLearnSheet<void>(
  context,
  label: tr('daily_goal.daily_goal_sheet.dagdoel'),
  builder: (_) => const _DailyGoalSheet(),
);

class _DailyGoalSheet extends ConsumerWidget {
  const _DailyGoalSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    AppTheme.dependOn(context);
    final p = ref.watch(dailyGoalProvider).progress;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 4),
        Center(
          child: DailyGoalArc(
            progress: p.progress,
            size: 200,
            stroke: 17,
            child: Padding(
              padding: const EdgeInsets.only(top: 46),
              child: Column(
                children: [
                  Text(
                    '${p.minutesShown}',
                    style: AppTheme.h1.copyWith(
                      fontSize: 60,
                      height: 1,
                      letterSpacing: -1.5,
                      fontWeight: FontWeight.w700,
                      color: p.reached ? AppTheme.positive : AppTheme.ink,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    tr('daily_goal.daily_goal_sheet.van-min', {'minutes': p.minutes}),
                    style: AppTheme.meta.copyWith(fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Semantics(
          header: true,
          child: Text(
            p.reached
                ? tr('daily_goal.daily_goal_sheet.dagdoel-gehaald')
                : tr('daily_goal.daily_goal_sheet.nog-vandaag', {'minutesLeft': p.minutesLeft, 'minuten': p.minutesLeft == 1 ? tr('daily_goal.daily_goal_sheet.minuut') : tr('daily_goal.daily_goal_sheet.minuten')}),
            style: AppTheme.h2,
            textAlign: TextAlign.center,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          tr('daily_goal.daily_goal_sheet.lezen-en-studeren-tellen-allebei-mee'),
          style: AppTheme.meta,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 20),
        Text(tr('daily_goal.daily_goal_sheet.je-dagdoel'), style: AppTheme.h3),
        const SizedBox(height: 10),
        const DailyGoalChoices(source: 'start'),
      ],
    );
  }
}

/// The four goals as one row of tiles. Used by the sheet, the setup step and
/// Instellingen; [source] says which, for `daily_goal_set`.
class DailyGoalChoices extends ConsumerWidget {
  const DailyGoalChoices({super.key, required this.source, this.onChosen});

  final String source;
  final VoidCallback? onChosen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    AppTheme.dependOn(context);
    final goal = ref.watch(dailyGoalProvider.select((s) => s.goal));
    return Row(
      children: [
        for (final (i, minutes) in kDailyGoalOptions.indexed) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: _GoalTile(
              minutes: minutes,
              selected: goal.chosen && goal.minutes == minutes,
              onTap: () async {
                final ok = await ref
                    .read(dailyGoalProvider.notifier)
                    .choose(minutes, source: source);
                if (!ok && context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    content: Text(tr('daily_goal.daily_goal_sheet.opslaan-is-niet-gelukt-probeer-het')),
                  ));
                  return;
                }
                onChosen?.call();
              },
            ),
          ),
        ],
      ],
    );
  }
}

class _GoalTile extends StatelessWidget {
  const _GoalTile({
    required this.minutes,
    required this.selected,
    required this.onTap,
  });

  final int minutes;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    label: tr('daily_goal.daily_goal_sheet.minuten-per-dag', {'minutes': minutes}),
    excludeSemantics: true,
    button: true,
    selected: selected,
    onTap: onTap,
    child: AppTile(
      selected: selected,
      radius: 12,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 9),
      onTap: onTap,
      child: Column(
        children: [
          Text(
            tr('daily_goal.daily_goal_sheet.min', {'minutes': minutes}),
            maxLines: 1,
            style: AppTheme.h3.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          Text(tr('daily_goal.daily_goal_sheet.per-dag'), maxLines: 1, style: AppTheme.small),
        ],
      ),
    ),
  );
}
