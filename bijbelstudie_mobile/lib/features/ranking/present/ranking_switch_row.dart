import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../settings/present/settings_controls.dart';
import '../domain/ranking.dart';
import 'ranking_providers.dart';
import 'ranking_sheet.dart';
import '../../../i18n/i18n.dart';

/// Stepping out of the ranglijst, or back in, among the settings rows. Nothing while loading,
/// on error, or with a server that does not have the ranking yet.
class RankingSwitchRow extends ConsumerWidget implements SettingsRowLike {
  const RankingSwitchRow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(rankingProvider(RankingPeriod.all)).value;
    final pending = ref.watch(rankingChoiceProvider);
    if (data == null) return const SizedBox.shrink();
    final participating = pending ?? data.participating;
    return SettingsRow(
      label: tr('ranking.ranking_switch_row.ranglijst'),
      subtitle: rankingChoiceText(participating),
      trailing: RankingChoiceButton(
        value: participating,
        onChanged: (value) => chooseRanking(context, ref, value),
      ),
    );
  }
}
