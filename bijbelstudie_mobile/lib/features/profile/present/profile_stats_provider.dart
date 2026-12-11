import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../dashboard/present/dashboard_providers.dart';
import '../../progress_tree/present/progress_tree_providers.dart';
import '../../notes/present/notes_providers.dart';
import '../domain/profile_stats.dart';

/// The profile's headline numbers.
///
/// Gates on `/dashboard`, which is the only source for the reading history.
/// The streak and the freezes come from [currentStreakProvider], the one source
/// the Start header reads too, so the two can never disagree. The awarded badge
/// ids come from the progress tree payload (it returns the badge ids the server
/// actually granted); while that request is in flight the dashboard's own list
/// stands in, so the card never renders empty.
///
/// The notes and highlight lists are read opportunistically: they are separate
/// requests, and a slow one must not hold up the streak card.
final profileStatsProvider = Provider.autoDispose<AsyncValue<ProfileStats>>((
  ref,
) {
  final dashboard = ref.watch(dashboardProvider);
  final tree = ref.watch(treeStateProvider).value;
  final current = ref.watch(currentStreakProvider);
  final notes = ref.watch(notesListProvider).value;
  final highlights = ref.watch(highlightsListProvider).value;

  return dashboard.whenData((data) {
    final chapters = data.readChapters.values.fold<int>(
      0,
      (sum, list) => sum + list.length,
    );
    return ProfileStats(
      // The same number the Start header shows ([currentStreakProvider]).
      // It used to be the progress tree's: that payload is fetched once and
      // cached, so after a first chapter Start said "1" and this said "0".
      streak: current?.streak ?? data.streak,
      freezes: current?.freezes ?? data.freezes,
      booksRead: data.booksStarted,
      chaptersRead: chapters,
      // The Start tab no longer carries a notes section, so the count is taken
      // from the notes list itself and only falls back to the dashboard's own
      // figure while that request is still in flight.
      notesCount: notes?.length ?? data.notesCount,
      // No dashboard field mirrors this one, so an unloaded list reads as zero
      // rather than as a guess.
      highlightsCount: highlights?.length ?? 0,
      serverBadgeIds: tree?.badges ?? data.badges,
      activeDaysThisYear: data.activeDaysThisYear,
    );
  });
});

/// Every badge with the reader's real standing against it. Empty until the
/// stats land - the catalog has nothing to measure before then.
final profileBadgesProvider = Provider.autoDispose<List<BadgeProgress>>((ref) {
  final stats = ref.watch(profileStatsProvider).value;
  if (stats == null) return const <BadgeProgress>[];
  return BadgeCatalog.resolve(stats);
});
