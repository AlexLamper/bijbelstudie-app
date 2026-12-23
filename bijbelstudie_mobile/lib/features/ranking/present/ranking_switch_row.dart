import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../settings/present/settings_controls.dart';
import '../domain/ranking.dart';
import 'ranking_providers.dart';

/// "Meedoen aan de ranglijst" among the settings rows. Nothing while loading,
/// on error, or with a server that does not have the ranking yet.
class RankingSwitchRow extends ConsumerWidget implements SettingsRowLike {
  const RankingSwitchRow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(rankingProvider(RankingPeriod.month)).value;
    final pending = ref.watch(rankingChoiceProvider);
    if (data == null) return const SizedBox.shrink();
    return SettingsRow(
      label: 'Meedoen aan de ranglijst',
      subtitle: 'Anderen zien je naam en je XP.',
      switchValue: pending ?? data.participating,
      onSwitchChanged: (value) => chooseRanking(context, ref, value),
    );
  }
}
