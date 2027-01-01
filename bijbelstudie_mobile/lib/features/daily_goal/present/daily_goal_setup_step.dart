import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_widgets.dart';
import 'daily_goal_providers.dart';
import 'daily_goal_sheet.dart';
import '../../../i18n/i18n.dart';

/// The setup wizard's daily-goal step (`setup_flow_screen.dart`): 5, 10, 15
/// or 20 minutes a day. Self-contained so the wizard only lists it.
///
/// Optional like every step there: "Volgende" without a pick keeps the
/// default of 10 minutes, unchosen, and Start then says "Kies je dagdoel".
class DailyGoalSetupStep extends ConsumerWidget {
  const DailyGoalSetupStep({
    super.key,
    this.padding = const EdgeInsets.fromLTRB(20, 24, 20, 24),
  });

  final EdgeInsets padding;

  static final _hints = {
    5: tr('daily_goal.daily_goal_setup_step.rustig-beginnen-een-hoofdstuk-of-de'),
    10: tr('daily_goal.daily_goal_setup_step.een-hoofdstuk-en-even-nadenken-voor'),
    15: tr('daily_goal.daily_goal_setup_step.een-hele-les-uit-een-studie'),
    20: tr('daily_goal.daily_goal_setup_step.diep-erin-elke-dag'),
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    AppTheme.dependOn(context);
    final goal = ref.watch(dailyGoalProvider.select((s) => s.goal));
    final hint = goal.chosen ? _hints[goal.minutes] : null;
    return SingleChildScrollView(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Eyebrow(tr('daily_goal.daily_goal_setup_step.dagdoel')),
          const SizedBox(height: 4),
          Text(tr('daily_goal.daily_goal_setup_step.hoeveel-tijd-wil-je-per-dag'), style: AppTheme.h1),
          const SizedBox(height: 8),
          Text(
            tr('daily_goal.daily_goal_setup_step.een-klein-doel-dat-je-echt'),
            style: AppTheme.body,
          ),
          const SizedBox(height: 20),
          const DailyGoalChoices(source: 'setup'),
          const SizedBox(height: 12),
          AnimatedSwitcher(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 200),
            child: Text(
              hint ?? tr('daily_goal.daily_goal_setup_step.minuten-per-dag'),
              key: ValueKey(hint),
              style: AppTheme.meta,
            ),
          ),
        ],
      ),
    );
  }
}
