import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/ui/pressable.dart';
import '../../../learn/present/learn_sheets.dart';
import '../../../learn/present/streak_flame.dart';
import '../dashboard_providers.dart';
import '../../../../i18n/i18n.dart';

/// The reading streak in Start's header: the flame and the number, an icon like
/// the one beside it and the same as in the website's top bar. Opens "Je leesreeks", the sheet
/// Studie opens too. A snowflake while the run stands on a freeze.
class HomeStreakButton extends ConsumerWidget {
  const HomeStreakButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    AppTheme.dependOn(context);
    final current = ref.watch(currentStreakProvider);
    if (current == null) return const SizedBox.shrink();
    final streak = current.streak;
    final frozen = current.freezeHolding && streak > 0;
    void open() => showReeksSheet(context, ref);

    // Bare, like the vriendenkring icon beside it: no edge, no plate.
    return Semantics(
      button: true,
      label:
          tr('dashboard.widgets.home_streak_button.reeks-van', {'streak': streak, 'dagen': streak == 1 ? tr('dashboard.widgets.home_streak_button.dag') : tr('dashboard.widgets.home_streak_button.dagen'), 'bevrorenMet': frozen ? tr('dashboard.widgets.home_streak_button.bevroren-met-een-vriesdag') : ''}),
      onTap: open,
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: AppHaptics.tap(open),
          child: Container(
            height: 44,
            constraints: const BoxConstraints(minWidth: 44),
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (frozen) ...[
                  Icon(Icons.ac_unit, size: 24, color: AppTheme.frost),
                  const SizedBox(width: 4),
                ] else
                  StreakFlame(size: 28, lit: streak > 0),
                Text(
                  '$streak',
                  style: AppTheme.bodyStrong.copyWith(
                    fontSize: 15,
                    height: 1,
                    fontWeight: FontWeight.w700,
                    color: streak > 0 ? AppTheme.ink : AppTheme.inkMuted,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
