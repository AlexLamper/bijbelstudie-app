import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/provider_cache.dart';
import '../../auth/present/auth_controller.dart' show apiClientProvider;
import '../data/bronnen_prefs.dart';
import '../data/bronnen_repository.dart';
import '../data/bronnen_store.dart';
import '../domain/bronnen_models.dart';

final bronnenStoreProvider = Provider<BronnenStore>((ref) => FileBronnenStore());

final bronnenRepositoryProvider = Provider((ref) {
  return BronnenRepository(
    ref.watch(apiClientProvider),
    ref.watch(bronnenStoreProvider),
  );
});

final bronnenIndexProvider = FutureProvider.autoDispose<BronnenIndex>((ref) {
  ref.cacheFor();
  return ref.watch(bronnenRepositoryProvider).getIndex();
});

/// One work in full. Asks the index for the current version first, so a
/// cached copy is used only while it is still current; without an index
/// (offline, first launch) any cached copy is served.
final bronWorkProvider = FutureProvider.autoDispose.family<BronWork, String>((
  ref,
  slug,
) async {
  ref.cacheFor();
  String? version;
  try {
    version = (await ref.watch(bronnenIndexProvider.future)).work(slug)?.version;
  } catch (_) {
    version = null;
  }
  return ref.watch(bronnenRepositoryProvider).getWork(slug, version: version);
});

/// The section id the reader was last on in a work, or null.
final bronPositionProvider = FutureProvider.autoDispose.family<String?, String>(
  (ref, slug) => BronnenPrefs.position(slug),
);

/// Whether a work was once read to its end.
final bronDoneProvider = FutureProvider.autoDispose.family<bool, String>(
  (ref, slug) => BronnenPrefs.isDone(slug),
);

/// How far the reader is in a work, 0 to 1. Only [done] is ever full: being on
/// the last section is not yet having read it.
double bronProgress({
  required List<BronSectionHead> sections,
  required String? position,
  required bool done,
}) {
  if (done) return 1;
  final at = sections.indexWhere((s) => s.id == position);
  if (at < 0) return 0;
  final last = at == sections.length - 1;
  return (at + (last ? .5 : 1)) / sections.length;
}

/// "Schriftteksten voluit": every reference opens with its verses.
final bronExpandAllProvider = NotifierProvider<BronExpandAll, bool>(
  BronExpandAll.new,
);

class BronExpandAll extends Notifier<bool> {
  bool _written = false;

  @override
  bool build() {
    unawaited(_load());
    return false;
  }

  Future<void> _load() async {
    final stored = await BronnenPrefs.expandAll();
    if (!ref.mounted || _written) return;
    if (stored != state) state = stored;
  }

  void set(bool value) {
    _written = true;
    state = value;
    unawaited(BronnenPrefs.setExpandAll(value));
  }
}
