import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_button.dart';
import '../domain/ranking.dart';
import 'ranking_providers.dart';
import '../../../i18n/i18n.dart';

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
    final data = ref.watch(rankingProvider(RankingPeriod.all)).value;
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
          Text(tr('ranking.ranking_sheet.ranglijst'), style: AppTheme.h1),
          const SizedBox(height: 14),
          if (data != null)
            _Choice(
              value: pending ?? data.participating,
              onChanged: (value) => chooseRanking(context, ref, value),
            ),
          const SizedBox(height: 16),
          Text(
            tr('ranking.ranking_sheet.elke-les-oefening-en-behaald-dagdoel'),
            style: AppTheme.body,
          ),
          const SizedBox(height: 18),
          AppButton(
            label: tr('ranking.ranking_sheet.klaar'),
            size: AppButtonSize.large,
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }
}

/// Everyone takes part: a button to step out, and one to come back.
class _Choice extends StatelessWidget {
  const _Choice({required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(rankingChoiceText(value), style: AppTheme.body),
        ),
        const SizedBox(width: 12),
        RankingChoiceButton(value: value, onChanged: onChanged),
      ],
    );
  }
}

String rankingChoiceText(bool participating) =>
    participating ? tr('ranking.ranking_sheet.anderen-zien-je-naam-je-xp') : tr('ranking.ranking_sheet.je-doet-niet-mee');

class RankingChoiceButton extends StatelessWidget {
  const RankingChoiceButton({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 3),
        child: AppButton(
          label: value ? tr('ranking.ranking_sheet.niet-meer-meedoen') : tr('ranking.ranking_sheet.weer-meedoen'),
          kind: AppButtonKind.secondary,
          size: AppButtonSize.small,
          expand: false,
          onPressed: () => onChanged(!value),
        ),
      );
}
