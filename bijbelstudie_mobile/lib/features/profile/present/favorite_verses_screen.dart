import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_widgets.dart';
import '../../../core/ui/skeleton.dart';
import '../../../core/ui/timed_snack_bar.dart';
import '../../bible/present/bible_providers.dart';
import '../../dashboard/data/daily_verse_store.dart';
import '../../dashboard/present/dashboard_providers.dart';
import '../../notes/present/note_row.dart';
import '../../../core/ui/haptics.dart';
import '../../../i18n/i18n.dart';

/// The hearted daily verses, newest like first.
///
/// Derived rather than stored: the hearts live in [dailyVerseStoreProvider]
/// with the rest of the "Tekst van de dag" memory, and this only gives the
/// screen the one slice of it that it draws.
final favoriteVersesProvider = Provider<List<LikedVerse>>((ref) {
  final likes = ref.watch(dailyVerseStoreProvider).likes;
  final sorted = [...likes]..sort((a, b) => b.likedAt.compareTo(a.likedAt));
  return List.unmodifiable(sorted);
});

/// "Favoriete teksten": every daily verse the reader has hearted.
///
/// The heart on the Tekst van de dag card used to go nowhere visible - this is
/// where it lands. Rows are the same edge-to-edge [NoteListRow] the Notities
/// screen uses, so a favourite reads like a note: reference and the day it was
/// hearted on top, the verse itself under a hairline. Tapping one opens the
/// reader at that chapter; the row menu shares or un-hearts it.
class FavoriteVersesScreen extends ConsumerWidget {
  const FavoriteVersesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    AppTheme.dependOn(context);
    final memory = ref.watch(dailyVerseStoreProvider);
    final favorites = ref.watch(favoriteVersesProvider);

    final Widget body;
    if (!memory.loaded) {
      // The likes come off disk on launch; until they have, an empty list is
      // indistinguishable from "none yet".
      body = const SkeletonList(rows: 5);
    } else if (favorites.isEmpty && memory.strandedLikes) {
      // Hearts are on this device under an account id it cannot place - what
      // a deleted and recreated account leaves behind. They may be this
      // reader's, they may be the person who had the phone before them, and
      // nothing stored here can tell: so they are offered, not handed over.
      body = AppEmptyState(
        icon: Icons.favorite_border,
        title: tr('profile.favorite_verses_screen.nog-geen-favorieten'),
        description:
            tr('profile.favorite_verses_screen.op-dit-toestel-staan-nog-favoriete'),
        action: SiteOutlineButton(
          label: tr('profile.favorite_verses_screen.favorieten-terugzetten'),
          expand: false,
          onPressed: () => _restoreStranded(context, ref),
        ),
      );
    } else if (favorites.isEmpty) {
      body = AppEmptyState(
        icon: Icons.favorite_border,
        title: tr('profile.favorite_verses_screen.nog-geen-favorieten'),
        description:
            tr('profile.favorite_verses_screen.tik-op-het-hartje-bij-de'),
      );
    } else {
      body = ListView.builder(
        padding: const EdgeInsets.only(bottom: 32),
        itemCount: favorites.length,
        itemBuilder: (context, index) =>
            _FavoriteVerseRow(like: favorites[index]),
      );
    }

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(title: Text(tr('profile.favorite_verses_screen.favoriete-teksten'))),
      body: body,
    );
  }

  /// Takes over the hearts stranded under an id this device cannot place.
  Future<void> _restoreStranded(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final restored = await ref
        .read(dailyVerseStoreProvider.notifier)
        .restoreStrandedLikes();
    showTimedSnackBar(
      messenger,
      SnackBar(
        content: Text(
          restored
              ? tr('profile.favorite_verses_screen.favorieten-teruggezet')
              : tr('profile.favorite_verses_screen.er-was-niets-meer-om-terug'),
        ),
        duration: kActionSnackBarDuration,
      ),
    );
  }
}

/// One favourite: reference and the day it was hearted, then the verse.
class _FavoriteVerseRow extends ConsumerWidget {
  const _FavoriteVerseRow({required this.like});

  final LikedVerse like;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    AppTheme.dependOn(context);

    // A like migrated from the old store knows only its reference, so there is
    // no chapter to open and no date to print.
    final canOpen = like.book.isNotEmpty;
    final known = like.likedAt.millisecondsSinceEpoch > 0;

    return NoteListRow(
      onMenu: () => _menu(context, ref),
      onTap: canOpen
          ? () {
              ref
                  .read(readerLocationProvider.notifier)
                  .openChapter(book: like.book, chapter: like.chapter);
              context.go('/read');
            }
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          NoteMetaLine(
            reference: like.referenceWithVersion,
            date: known ? dutchRelativeDate(like.likedAt) : tr('profile.favorite_verses_screen.eerder-bewaard'),
          ),
          if (like.text.trim().isNotEmpty) ...[
            const SizedBox(height: 9),
            Text(like.text, style: AppTheme.verseFragment),
            // Licensed text (NBG51) carries its notice, verbatim.
            if (attributionForVersionLabel(like.version) case final notice?) ...[
              const SizedBox(height: 6),
              Text(notice, style: AppTheme.bodyMuted.copyWith(fontSize: 11)),
            ],
          ],
        ],
      ),
    );
  }

  Future<void> _menu(BuildContext context, WidgetRef ref) async {
    final picked = await showNoteRowMenu(context, canShare: true);
    if (picked == null || !context.mounted) return;

    if (picked == NoteRowAction.share) {
      final notice = like.text.trim().isEmpty
          ? null
          : attributionForVersionLabel(like.version);
      final text = [
        like.text.trim(),
        [like.referenceWithVersion, if (notice != null) notice].join('\n'),
      ].where((part) => part.isNotEmpty).join('\n\n');
      await shareRowText(context, text: text, subject: refLabel(like.reference));
      return;
    }

    final confirmed = await confirmNoteDelete(
      context,
      title: tr('profile.favorite_verses_screen.favoriet-verwijderen'),
      message:
          tr('profile.favorite_verses_screen.weet-je-zeker-dat-je-uit', {'reference': like.reference}),
    );
    if (!confirmed || !context.mounted) return;

    // Captured before the row disappears with the like it was drawn from -
    // "Ongedaan maken" is tapped when this ref is already disposed.
    final container = ProviderScope.containerOf(context, listen: false);
    final messenger = ScaffoldMessenger.of(context);
    final removed = like;

    await ref.read(dailyVerseStoreProvider.notifier).removeLike(like.reference);
    await Haptics.selectionClick();
    showTimedSnackBar(
      messenger,
      SnackBar(
        content: Text(tr('profile.favorite_verses_screen.favoriet-verwijderd')),
        duration: kActionSnackBarDuration,
        action: SnackBarAction(
          label: tr('profile.favorite_verses_screen.ongedaan-maken'),
          onPressed: () => container
              .read(dailyVerseStoreProvider.notifier)
              .restoreLike(removed),
        ),
      ),
    );
  }
}
