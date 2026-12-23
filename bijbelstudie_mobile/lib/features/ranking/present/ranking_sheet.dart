import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_button.dart';
import '../domain/ranking.dart';
import 'ranking_providers.dart';

/// The gear on the ranking: taking part, and what counts.
Future<void> showRankingSheet(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: AppTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      showDragHandle: false,
      builder: (context) => const RankingSheet(),
    );

class RankingSheet extends ConsumerWidget {
  const RankingSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    AppTheme.dependOn(context);
    final data = ref.watch(rankingProvider(RankingPeriod.month)).value;
    final pending = ref.watch(rankingChoiceProvider);
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        20,
        12,
        20,
        24 + MediaQuery.paddingOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 38,
              height: 5,
              margin: const EdgeInsets.only(bottom: 14),
              decoration: BoxDecoration(
                color: AppTheme.ruleStrong,
                borderRadius: BorderRadius.circular(9),
              ),
            ),
          ),
          Text('Ranglijst', style: AppTheme.h1),
          const SizedBox(height: 14),
          if (data != null)
            _Choice(
              value: pending ?? data.participating,
              onChanged: (value) => chooseRanking(context, ref, value),
            ),
          const SizedBox(height: 16),
          Text(
            'Elke les, oefening en behaald dagdoel geeft XP. Op de eerste dag '
            'van de maand begint iedereen opnieuw.',
            style: AppTheme.body,
          ),
          const SizedBox(height: 18),
          AppButton(
            label: 'Klaar',
            size: AppButtonSize.large,
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    final move = still ? Duration.zero : const Duration(milliseconds: 150);
    return MergeSemantics(
      child: Semantics(
        toggled: value,
        child: InkWell(
          onTap: () => onChanged(!value),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Meedoen aan de ranglijst',
                      style: AppTheme.body.copyWith(
                        color: AppTheme.ink,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text('Anderen zien je naam en je XP.', style: AppTheme.meta),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              AnimatedContainer(
                duration: move,
                width: 46,
                height: 28,
                padding: const EdgeInsets.all(3),
                alignment: value ? Alignment.centerRight : Alignment.centerLeft,
                decoration: BoxDecoration(
                  color: value ? AppTheme.teal : AppTheme.ruleStrong,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Container(
                  width: 22,
                  height: 22,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(color: Color(0x33000000), blurRadius: 3, offset: Offset(0, 1)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
