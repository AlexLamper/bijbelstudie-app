import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/ui/press_down.dart';
import '../../../../core/ui/pressable.dart';
import '../../../learn/present/learn_sheets.dart';
import '../../../learn/present/streak_flame.dart';
import '../dashboard_providers.dart';

/// The reading streak in Start's header: the flame and the number on a raised
/// key, the same as in the website's top bar. Opens "Je leesreeks", the sheet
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
    final corners = BorderRadius.circular(AppTheme.radiusMd);
    void open() => showReeksSheet(context, ref);

    return Semantics(
      button: true,
      label:
          'Reeks van $streak ${streak == 1 ? 'dag' : 'dagen'}'
          '${frozen ? ', bevroren met een vriesdag' : ''}',
      onTap: open,
      excludeSemantics: true,
      child: PressDown(
        depth: 3,
        pressedScale: 1,
        radius: corners,
        edge: AppTheme.ruleStrong,
        onTap: AppHaptics.tap(open),
        child: Container(
          height: 38,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: AppTheme.surface,
            borderRadius: corners,
            border: Border.all(color: AppTheme.rule, width: 1.5),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (frozen)
                Icon(Icons.ac_unit, size: 21, color: AppTheme.frost)
              else
                StreakFlame(size: 23, lit: streak > 0),
              const SizedBox(width: 6),
              Text(
                '$streak',
                style: AppTheme.bodyStrong.copyWith(
                  fontSize: 16,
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
    );
  }
}
