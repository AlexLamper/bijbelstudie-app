import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/pressable.dart';
import '../../daily_goal/present/daily_goal_ring.dart';
import '../data/learn_models.dart';
import 'path_art/path_art_view.dart';
import 'streak_flame.dart';

/// The white bar over Studie: today's XP, the reading streak and the energy
/// that is left, each a button to what is behind it.
class LearnStatBar extends StatelessWidget {
  const LearnStatBar({
    super.key,
    required this.state,
    required this.onGoal,
    required this.onStreak,
    required this.onEnergy,
    this.burst = false,
  });

  final LearnState state;

  /// The day's reading goal was just seen reached.
  final bool burst;
  final VoidCallback onGoal;
  final VoidCallback onStreak;
  final VoidCallback onEnergy;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final goal = state.xpGoal;
    final share = goal <= 0 ? 0.0 : (state.xpToday / goal).clamp(0.0, 1.0);
    final energy = state.energy;
    final still = MediaQuery.disableAnimationsOf(context);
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
              label: share >= 1
                  ? 'Dagdoel gehaald: ${state.xpToday} XP'
                  : 'Dagdoel: ${state.xpToday} van $goal XP',
              onTap: onGoal,
              number: '${state.xpToday}',
              unit: 'van $goal XP',
              icon: TweenAnimationBuilder<double>(
                tween: Tween(end: share),
                duration: still
                    ? Duration.zero
                    : const Duration(milliseconds: 500),
                curve: const Cubic(.33, 1, .68, 1),
                builder: (_, value, _) => Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.center,
                  children: [
                    CustomPaint(
                      size: const Size.square(24),
                      painter: _GoalRing(value, AppTheme.ruleStrong),
                    ),
                    Positioned(
                      left: -9,
                      top: -9,
                      child: GoalBurst(size: 42, play: burst),
                    ),
                  ],
                ),
              ),
            ),
          ),
          line,
          Expanded(
            child: _Stat(
              label:
                  'Reeks van ${state.streak} ${state.streak == 1 ? 'dag' : 'dagen'}',
              onTap: onStreak,
              number: '${state.streak}',
              unit: state.streak == 1 ? 'dag' : 'dagen',
              icon: StreakFlame(size: 28, lit: state.streak > 0),
            ),
          ),
          line,
          Expanded(
            child: _Stat(
              label: energy.unlimited
                  ? 'Onbeperkte energie'
                  : 'Energie: ${energy.left} van ${energy.max}',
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
  });

  final String label;
  final Widget icon;
  final String number;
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
                SizedBox.square(dimension: 28, child: Center(child: widget.icon)),
                const SizedBox(width: 8),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.number,
                      style: AppTheme.h3.copyWith(
                        fontSize: 17,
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

class _GoalRing extends CustomPainter {
  const _GoalRing(this.share, this.track);

  final double share;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 36);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..color = track;
    const centre = Offset(18, 18);
    canvas.drawCircle(centre, 14, paint);
    if (share <= 0) return;
    canvas.drawArc(
      Rect.fromCircle(center: centre, radius: 14),
      -math.pi / 2,
      2 * math.pi * share,
      false,
      paint
        ..color = AppTheme.lightTeal
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_GoalRing old) =>
      old.share != share || old.track != track;
}
