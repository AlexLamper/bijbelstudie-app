import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/present/auth_controller.dart';
import '../data/ranking_repository.dart';
import '../domain/ranking.dart';

final rankingProvider =
    FutureProvider.autoDispose.family<Ranking?, RankingPeriod>((ref, period) {
  ref.watch(sessionAccountProvider);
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
      await ref.read(rankingProvider(RankingPeriod.month).future);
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
      const SnackBar(content: Text('Opslaan mislukt. Probeer het opnieuw.')),
    );
  }
}
