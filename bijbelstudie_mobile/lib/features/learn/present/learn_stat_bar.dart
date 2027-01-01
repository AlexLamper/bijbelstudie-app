import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/lucide_icon.dart';
import '../../../core/ui/pressable.dart';
import '../../daily_goal/domain/daily_goal.dart';
import '../../daily_goal/present/daily_goal_ring.dart';
import '../data/learn_models.dart';
import 'path_art/path_art_view.dart';
import 'streak_flame.dart';
import '../../../i18n/i18n.dart';

/// The white bar over Studie: today's minutes, the reading streak and the energy
/// that is left, each a button to what is behind it.
class LearnStatBar extends StatelessWidget {
  const LearnStatBar({
    super.key,
    required this.state,
    required this.goal,
    required this.onGoal,
    required this.onStreak,
    required this.onEnergy,
    this.burst = false,
  });

  final LearnState state;
  final DailyGoalProgress goal;

  /// The day's reading goal was just seen reached.
  final bool burst;
  final VoidCallback onGoal;
  final VoidCallback onStreak;
  final VoidCallback onEnergy;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final energy = state.energy;
    final line = Container(
      width: 1,
      height: 30,
      color: AppTheme.rule,
    );
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppTheme.surface,
        border: Border(bottom: BorderSide(color: AppTheme.rule)),
      ),
      padding: EdgeInsets.fromLTRB(
        8,
        MediaQuery.paddingOf(context).top + 12,
        8,
        10,
      ),
      child: Row(
        children: [
          Expanded(
            child: _Stat(
              label: goal.reached
                  ? tr('learn.learn_stat_bar.dagdoel-van-minuten-gehaald', {'minutes': goal.minutes})
                  : tr('learn.learn_stat_bar.dagdoel-van-minuten', {'minutesShown': goal.minutesShown, 'minutes': goal.minutes}),
              onTap: onGoal,
              number: goal.reached ? tr('learn.learn_stat_bar.gehaald') : tr('learn.learn_stat_bar.vandaag'),
              numberSize: 14,
              unit: tr('learn.learn_stat_bar.doel-min', {'minutes': goal.minutes}),
              iconWidth: 40,
              icon: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  DailyGoalArc(
                    progress: goal.progress,
                    size: 40,
                    stroke: 4.6,
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 5),
                        child: goal.reached
                            ? LucideIcon(
                                LucideIcons.check,
                                size: 17,
                                strokeWidth: 3.4,
                                color: AppTheme.positive,
                              )
                            : Text(
                                '${goal.minutesShown}',
                                style: AppTheme.h3.copyWith(
                                  fontSize: 15,
                                  height: 1.2,
                                  fontWeight: FontWeight.w700,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: OverflowBox(
                      maxWidth: 62,
                      maxHeight: 62,
                      child: GoalBurst(size: 62, play: burst),
                    ),
                  ),
                ],
              ),
            ),
          ),
          line,
          Expanded(
            child: _Stat(
              label:
                  tr('learn.learn_stat_bar.reeks-van', {'streak': state.streak, 'dagen': state.streak == 1 ? tr('learn.learn_stat_bar.dag') : tr('learn.learn_stat_bar.dagen')}),
              onTap: onStreak,
              number: '${state.streak}',
              unit: state.streak == 1 ? tr('learn.learn_stat_bar.dag') : tr('learn.learn_stat_bar.dagen'),
              icon: StreakFlame(size: 28, lit: state.streak > 0),
            ),
          ),
          line,
          Expanded(
            child: _Stat(
              label: energy.unlimited
                  ? tr('learn.learn_stat_bar.onbeperkte-energie')
                  : tr('learn.learn_stat_bar.energie-van', {'left': energy.left, 'energy': energy.max}),
              onTap: energy.unlimited ? null : onEnergy,
              number: energy.unlimited ? '∞' : '${energy.left}',
              unit: 'energie',
              icon: ArtPicture(
                'bolt',
                size: 25,
                ground: false,
                still: true,
                awake: !energy.empty,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatefulWidget {
  const _Stat({
    required this.label,
    required this.icon,
    required this.number,
    required this.unit,
    required this.onTap,
    this.numberSize = 17,
    this.iconWidth = 28,
  });

  final String label;
  final Widget icon;
  final double iconWidth;
  final String number;
  final double numberSize;
  final String unit;
  final VoidCallback? onTap;

  @override
  State<_Stat> createState() => _StatState();
}

class _StatState extends State<_Stat> {
  bool _down = false;

  void _press(bool down) {
    if (widget.onTap != null && _down != down) setState(() => _down = down);
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: widget.onTap != null,
      label: widget.label,
      onTap: widget.onTap,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _press(true),
        onTapUp: (_) => _press(false),
        onTapCancel: () => _press(false),
        onTap: AppHaptics.tap(widget.onTap),
        child: AnimatedContainer(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 120),
          curve: Curves.ease,
          height: 44,
          transform: Matrix4.translationValues(0, _down ? 2 : 0, 0),
          padding: const EdgeInsets.symmetric(horizontal: 4),
          alignment: Alignment.center,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: widget.iconWidth,
                  child: Center(child: widget.icon),
                ),
                const SizedBox(width: 8),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.number,
                      style: AppTheme.h3.copyWith(
                        fontSize: widget.numberSize,
                        height: 1.2,
                        fontWeight: FontWeight.w700,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    Text(
                      widget.unit,
                      style: AppTheme.small.copyWith(
                        fontWeight: FontWeight.w500,
                        height: 1.3,
                        color: AppTheme.inkMuted,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
