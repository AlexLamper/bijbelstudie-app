import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/present/auth_controller.dart';
import '../../progress_tree/present/progress_tree_providers.dart';
import '../data/ranking_repository.dart';
import '../domain/ranking.dart';
import '../../../i18n/i18n.dart';

final rankingProvider =
    FutureProvider.autoDispose.family<Ranking?, RankingPeriod>((ref, period) {
  ref.watch(sessionAccountProvider);
  // XP earned anywhere moves the reader's place, also in the card on Start
  // that waits underneath a lesson.
  ref.listen(treeStateProvider.select((tree) => tree.value?.xp), (before, now) {
    if (before != null && now != null && before != now) ref.invalidateSelf();
  });
  return ref.watch(rankingRepositoryProvider).get(period);
});

/// The choice being saved, so the switch moves at once; null when nothing is.
final rankingChoiceProvider =
    NotifierProvider<RankingChoice, bool?>(RankingChoice.new);

class RankingChoice extends Notifier<bool?> {
  @override
  bool? build() {
    ref.watch(sessionAccountProvider);
    return null;
  }

  /// False when the server did not take it.
  Future<bool> choose(bool participate) async {
    if (state != null) return true;
    state = participate;
    try {
      await ref.read(rankingRepositoryProvider).setParticipating(participate);
    } catch (_) {
      state = null;
      return false;
    }
    ref.invalidate(rankingProvider);
    try {
      await ref.read(rankingProvider(RankingPeriod.all).future);
    } catch (_) {
      // Saved; the list comes with the next load.
    }
    state = null;
    return true;
  }
}

Future<void> chooseRanking(
  BuildContext context,
  WidgetRef ref,
  bool participate,
) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  final saved =
      await ref.read(rankingChoiceProvider.notifier).choose(participate);
  if (!saved) {
    messenger?.showSnackBar(
      SnackBar(content: Text(tr('ranking.ranking_providers.opslaan-mislukt-probeer-het-opnieuw'))),
    );
  }
}
