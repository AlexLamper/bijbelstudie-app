import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../onboarding/present/tour_controller.dart';
import 'daily_goal_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../onboarding/present/onboarding_ui.dart';
import 'daily_goal_setup_step.dart';

/// Asks the daily goal once, on Start, instead of in the onboarding (Alex,
/// Dec 2026: "eerder daarna pas, wanneer je de app opent").
///
/// Shown when the goal has never been chosen, this phone has not asked yet,
/// the hands-on tour is not running, and Start is the screen on top. Renders
/// nothing itself.
class DailyGoalFirstAsk extends ConsumerStatefulWidget {
  const DailyGoalFirstAsk({super.key});

  static const _kAsked = 'daily_goal_first_ask_shown';

  @override
  ConsumerState<DailyGoalFirstAsk> createState() => _DailyGoalFirstAskState();
}

class _DailyGoalFirstAskState extends ConsumerState<DailyGoalFirstAsk> {
  bool _scheduled = false;

  Future<void> _maybeAsk() async {
    if (_scheduled) return;
    _scheduled = true;
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(DailyGoalFirstAsk._kAsked) ?? false) return;
    // Let Start settle (and any route transition finish) first.
    await Future<void>.delayed(const Duration(milliseconds: 1200));
    if (!mounted) return;
    final state = ref.read(dailyGoalProvider);
    final touring = ref.read(tourControllerProvider).active;
    final onTop = ModalRoute.of(context)?.isCurrent ?? true;
    if (!state.loaded || state.goal.chosen || touring || !onTop) {
      _scheduled = false; // Try again on a later build.
      return;
    }
    await prefs.setBool(DailyGoalFirstAsk._kAsked, true);
    if (!mounted) return;
    unawaited(
      showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        backgroundColor: AppTheme.paperRaised,
        builder: (context) => SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // The old setup step, unchanged: 5/10/15/20 minutes, saved on tap.
              const Flexible(child: DailyGoalSetupStep()),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
                child: OnboardingCta(
                  label: 'Klaar',
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final loaded = ref.watch(dailyGoalProvider.select((s) => s.loaded && !s.goal.chosen));
    final touring = ref.watch(tourControllerProvider.select((s) => s.active));
    if (loaded && !touring) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _maybeAsk());
    }
    return const SizedBox.shrink();
  }
}
