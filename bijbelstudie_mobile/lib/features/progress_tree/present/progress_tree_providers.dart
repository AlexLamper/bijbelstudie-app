import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/provider_cache.dart';
import '../data/progress_tree_repository.dart';
import '../domain/tree_state.dart';
import '../../../i18n/i18n.dart';

/// Level, XP, streak and badges, and the bus every XP-earning screen pushes
/// into.
///
/// There is no realtime infrastructure anywhere in this product - every call is
/// request/response - so the pattern is the one the streak flow already uses:
/// the server owns the arithmetic and returns the `GrantResult`, the client
/// applies it immediately so the bar moves without a second round trip, and the
/// next fetch reconciles. Both sides run the same level curve, so they agree.

/// What saving a setting came back with.
class SaveOutcome {
  const SaveOutcome.ok() : failed = false, error = null;

  const SaveOutcome.failed(this.error) : failed = true;

  final bool failed;
  final String? error;

  /// The server answered, but has no `PATCH /levensboom`: a website
  /// deployment older than this app (404), or one whose route lacks the
  /// method (405).
  bool get routeMissing => error == 'HTTP_404' || error == 'HTTP_405';

  /// The host was never reached.
  bool get offline => error == 'NETWORK';

  /// What the reader is told when the save [failed]. Generic on purpose for
  /// everything else: a 500 or a refused token is nothing they can act on.
  String get message {
    if (routeMissing) {
      return tr('progress_tree.progress_tree_providers.de-server-kent-deze-functie-nog');
    }
    if (offline) return tr('progress_tree.progress_tree_providers.geen-verbinding-probeer-het-later-opnieuw');
    return tr('progress_tree.progress_tree_providers.opslaan-is-niet-gelukt-probeer-het');
  }
}

class TreeStateNotifier extends AsyncNotifier<TreeState> {
  @override
  Future<TreeState> build() async {
    ref.cacheFor();
    final repository = ref.watch(progressTreeRepositoryProvider);

    // Show the cached copy while the request is in flight.
    final cached = await repository.cached();
    if (cached != null && state is AsyncLoading) {
      state = AsyncData(cached);
    }

    return repository.fetch();
  }

  Future<void> refresh() async {
    final repository = ref.read(progressTreeRepositoryProvider);
    try {
      state = AsyncData(await repository.fetch());
    } catch (_) {
      // Keep whatever is on screen. A failed refresh must never blank it.
    }
  }

  /// Applies an XP grant returned by an action endpoint. A refresh follows a
  /// level-up, so the server has the last word.
  void applyGrant(XpGrant grant) {
    final current = state.value;
    if (current == null) return;
    state = AsyncData(current.applyGrant(grant));
    // A plain unawaited call, not `Future(...)`: that would schedule a Timer,
    // and a Timer left pending when a screen is torn down is a test failure
    // (and a wasted wake-up) for nothing.
    if (grant.levelledUp) unawaited(refresh());
  }

  /// Called when the celebration for [level] has been shown.
  Future<void> markSeen(int level) async {
    final current = state.value;
    if (current != null) {
      state = AsyncData(current.copyWith(lastSeenLevel: level));
    }
    try {
      await ref.read(progressTreeRepositoryProvider).markSeen(level: level);
    } catch (_) {
      // Worst case it celebrates once more on the next cold start.
    }
  }

  Future<void> setPrefs({bool? reducedMotion, bool? disabled}) async {
    final current = state.value;
    if (current != null) {
      state = AsyncData(current.copyWith(reducedMotion: reducedMotion, disabled: disabled));
    }
    try {
      await ref
          .read(progressTreeRepositoryProvider)
          .markSeen(reducedMotion: reducedMotion, disabled: disabled);
    } catch (_) {
      // Cosmetic; the next toggle retries the write.
    }
  }

  /// Optimistic: the switch moves at once, the server answers with its own
  /// block, and a refusal rolls back.
  Future<SaveOutcome> setPublicProfile(bool value) async {
    final before = state.value;
    if (before != null) {
      state = AsyncData(before.copyWith(publicProfile: value));
    }
    final repository = ref.read(progressTreeRepositoryProvider);
    final result = await repository.patchPublicProfile(value);
    final block = result.tree;
    if (block == null) {
      if (before != null) state = AsyncData(before);
      return SaveOutcome.failed(result.error);
    }
    final current = state.value ?? before;
    if (current != null) {
      final merged = current.mergeTree(block);
      state = AsyncData(merged);
      await repository.cache(merged);
    }
    return const SaveOutcome.ok();
  }
}

// autoDispose so that switching accounts can drop it outright (see
// `cacheFor`); `cacheFor` keeps it alive in normal use as before. A keep-alive
// provider can only be rebuilt, and a rebuild keeps the previous reader's state
// readable through `.value` until the new one lands.
final treeStateProvider = AsyncNotifierProvider.autoDispose<TreeStateNotifier, TreeState>(
  TreeStateNotifier.new,
);

/// The one-shot XP bus.
///
/// A screen that has just earned XP pushes the grant here, and the celebration
/// reads [pendingLevelUpProvider]. Nothing is persisted: a level-up that is
/// missed is picked up from `lastSeenLevel` on the next fetch.
class TreeAnimationEvent {
  const TreeAnimationEvent({required this.grant, required this.at});

  final XpGrant grant;
  final DateTime at;
}

class TreeAnimationBus extends Notifier<TreeAnimationEvent?> {
  @override
  TreeAnimationEvent? build() => null;

  void push(Object? rawXp) {
    final grant = XpGrant.fromJson(rawXp);
    if (grant == null) return;
    ref.read(treeStateProvider.notifier).applyGrant(grant);
    state = TreeAnimationEvent(grant: grant, at: DateTime.now());
  }

  /// Consumed by whichever widget rendered it, so it fires exactly once.
  void clear() => state = null;
}

final treeAnimationEventProvider =
    NotifierProvider<TreeAnimationBus, TreeAnimationEvent?>(TreeAnimationBus.new);

/// The level whose celebration is owed, or null. Covers both routes in: an
/// XP call that levelled up just now, and a level-up earned on another device.
final pendingLevelUpProvider = Provider.autoDispose<int?>((ref) {
  final tree = ref.watch(treeStateProvider).value;
  if (tree == null) return null;
  return tree.shouldCelebrate ? tree.level : null;
});
