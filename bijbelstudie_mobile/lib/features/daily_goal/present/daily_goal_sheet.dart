import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_button.dart';
import '../../../core/ui/lucide_icon.dart';
import '../../learn/present/learn_ui.dart' show showLearnSheet;
import '../domain/daily_goal.dart';
import 'daily_goal_providers.dart';
import 'daily_goal_ring.dart';

/// The goal, close up: the big ring, what counts, and the four goals to pick
/// from. Opened from Studie.
Future<void> showDailyGoalSheet(BuildContext context) => showLearnSheet<void>(
  context,
  label: 'Dagdoel',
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
          child: DailyGoalRing(
            progress: p.progress,
            size: 120,
            stroke: 10,
            child: p.reached
                ? LucideIcon(
                    LucideIcons.check,
                    size: 52,
                    color: AppTheme.positive,
                    strokeWidth: 3,
                  )
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${p.minutesRead}',
                        style: AppTheme.h2.copyWith(
                          fontSize: 24,
                          height: 1.2,
                          fontWeight: FontWeight.w700,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      Text('van ${p.minutes} min', style: AppTheme.small),
                    ],
                  ),
          ),
        ),
        const SizedBox(height: 14),
        Semantics(
          header: true,
          child: Text(
            p.reached
                ? 'Dagdoel gehaald'
                : 'Nog ${p.minutesLeft} ${p.minutesLeft == 1 ? 'minuut' : 'minuten'} vandaag',
            style: AppTheme.h2,
            textAlign: TextAlign.center,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          p.reached
              ? 'Je kreeg er 10 XP bij. Morgen weer?'
              : 'Elke minuut in de lezer of in een les telt mee. Haal je je doel, dan krijg je 10 XP extra.',
          style: AppTheme.meta,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 20),
        Text('Je dagdoel', style: AppTheme.h3),
        const SizedBox(height: 10),
        const DailyGoalChoices(source: 'start'),
        const SizedBox(height: 12),
        Text(
          'Hetzelfde doel op de website. Aanpassen kan ook bij Instellingen.',
          style: AppTheme.small,
          textAlign: TextAlign.center,
        ),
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
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                    content: Text('Opslaan is niet gelukt. Probeer het later opnieuw.'),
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
    label: '$minutes minuten per dag',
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
            '$minutes min',
            maxLines: 1,
            style: AppTheme.h3.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          Text('per dag', maxLines: 1, style: AppTheme.small),
        ],
      ),
    ),
  );
}
