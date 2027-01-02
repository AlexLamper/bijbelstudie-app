import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/content_cache.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_button.dart';
import '../../../core/ui/app_widgets.dart';
import '../../../core/ui/lucide_icon.dart';
import '../../../core/ui/skeleton.dart';
import '../data/bible_repository.dart';
import '../domain/bible_models.dart';
import 'bible_providers.dart';
import 'book_download_button.dart';
import 'reader_kit.dart';
import '../../../i18n/format.dart';
import '../../../i18n/i18n.dart';

/// "Offline lezen": what is on this device, and how to add or remove a book.
///
/// It opens from the reader's own toolbar rather than from inside the book
/// picker's expanded chapter grid, which was the only way to reach the download
/// button before. A feature the paywall sells has to be findable by someone who
/// is not hunting for it, and the reader is where the thought "I am about to
/// lose signal" actually occurs.
Future<void> showOfflineLibrarySheet(BuildContext context) {
  return showReaderSheet<void>(
    context: context,
    builder: (_) => const _OfflineLibrary(),
  );
}

class _OfflineLibrary extends ConsumerWidget {
  const _OfflineLibrary();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final location = ref.watch(readerLocationProvider);
    final bookRef = BookRef(location.versionId, location.book);
    final chapters = ref.watch(bibleChaptersProvider(bookRef)).value ?? const <int>[];

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.62,
      maxChildSize: 0.92,
      builder: (context, controller) => Column(
        children: [
          ReaderSheetHeader(title: tr('bible.offline_library_sheet.offline-lezen')),
          Expanded(
            child: ListView(
              controller: controller,
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
              children: [
                Text(bookLabel(location.book), style: AppTheme.h3),
                const SizedBox(height: 10),
                BookDownloadButton(
                  versionId: location.versionId,
                  book: location.book,
                  chapters: chapters,
                ),
                if (chapters.isEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    tr('bible.offline_library_sheet.de-hoofdstukkenlijst-van-dit-boek-is'),
                    style: AppTheme.small,
                  ),
                ],
                const SizedBox(height: 20),
                const RuleLine(),
                const SizedBox(height: 16),
                Text(
                  tr('bible.offline_library_sheet.op-dit-apparaat').toUpperCase(),
                  style: AppTheme.eyebrow.copyWith(color: AppTheme.inkMuted),
                ),
                const SizedBox(height: 2),
                Text(tr('bible.offline_library_sheet.opgeslagen-boeken'), style: AppTheme.h3),
                const SizedBox(height: 6),
                OfflineBooksList(
                  onOpen: (offline) {
                    ref
                        .read(readerLocationProvider.notifier)
                        .openChapter(versionId: offline.sourceId, book: offline.book, chapter: 1);
                    Navigator.of(context).pop();
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Every downloaded book with what it costs and a way to get that space back.
///
/// The chapter count comes out of the cache on every read, so a book that lost
/// chapters to eviction is shown as the partial thing it now is instead of
/// keeping the label it earned on the day it was downloaded.
class OfflineBooksList extends ConsumerWidget {
  const OfflineBooksList({super.key, this.onOpen});

  final void Function(OfflineBook book)? onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final booksAsync = ref.watch(offlineBooksProvider);
    final versions = ref.watch(bibleVersionsProvider).value ?? const <BibleSource>[];

    return booksAsync.when(
      loading: () => const Padding(
        padding: EdgeInsets.symmetric(vertical: 12),
        child: SkeletonText(lines: 4, lineHeight: 12, gap: 14),
      ),
      error: (_, __) => Text(
        tr('bible.offline_library_sheet.opgeslagen-boeken-konden-niet-worden-gelezen'),
        style: AppTheme.meta,
      ),
      data: (books) {
        if (books.isEmpty) {
          return Text(
            tr('bible.offline_library_sheet.je-hebt-nog-geen-boeken-gedownload'),
            style: AppTheme.meta,
          );
        }
        return Column(
          children: [
            for (var i = 0; i < books.length; i++)
              _OfflineBookTile(
                book: books[i],
                versionName: versions
                        .where((v) => v.id == books[i].sourceId)
                        .map((v) => v.name)
                        .firstOrNull ??
                    books[i].sourceId,
                showRule: i < books.length - 1,
                onOpen: onOpen == null ? null : () => onOpen!(books[i]),
              ),
          ],
        );
      },
    );
  }
}

class _OfflineBookTile extends ConsumerWidget {
  const _OfflineBookTile({
    required this.book,
    required this.versionName,
    required this.showRule,
    this.onOpen,
  });

  final OfflineBook book;
  final String versionName;
  final bool showRule;
  final VoidCallback? onOpen;

  Future<void> _remove(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr('bible.offline_library_sheet.verwijderen', {'book': book.book}), style: AppTheme.h2),
        content: Text(
          tr('bible.offline_library_sheet.de-opgeslagen-tekst-wordt-van-dit'),
          style: AppTheme.body,
        ),
        actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        actions: [
          Row(
            children: [
              Expanded(
                child: AppButton(
                  label: tr('bible.offline_library_sheet.annuleren'),
                  kind: AppButtonKind.secondary,
                  onPressed: () => Navigator.of(context).pop(false),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: AppButton(
                  label: tr('bible.offline_library_sheet.verwijderen-2'),
                  kind: AppButtonKind.danger,
                  onPressed: () => Navigator.of(context).pop(true),
                ),
              ),
            ],
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    await ref.read(bibleRepositoryProvider).removeOfflineBook(book.sourceId, book.book);
    ref.invalidate(offlineBooksProvider);
    ref.invalidate(bookOfflineStatusProvider(BookRef(book.sourceId, book.book)));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    AppTheme.dependOn(context);
    return Container(
      constraints: const BoxConstraints(minHeight: 58),
      decoration: BoxDecoration(
        border: showRule ? Border(bottom: BorderSide(color: AppTheme.rule)) : null,
      ),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              onTap: AppHaptics.tap(onOpen),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 9),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      bookLabel(book.book),
                      style: AppTheme.body.copyWith(
                        height: 1.35,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      // Chapters, not "downloaded": the number is whatever the
                      // cache holds right now.
                      tr('bible.offline_library_sheet.hoofdstuk', {'versionName': versionName, 'chapterCount': book.chapterCount, 'ken': book.chapterCount == 1 ? '' : tr('bible.offline_library_sheet.ken'), 'bytes': formatCacheBytes(book.bytes)}),
                      style: AppTheme.small,
                    ),
                  ],
                ),
              ),
            ),
          ),
          ReaderIconButton(
            icon: LucideIcons.trash2,
            size: 19,
            tooltip: tr('bible.offline_library_sheet.verwijderen-3', {'book': book.book}),
            onTap: () => _remove(context, ref),
          ),
        ],
      ),
    );
  }
}

String formatCacheBytes(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} kB';
  return '${sizeDecimal((bytes / (1024 * 1024)).toStringAsFixed(1))} MB';
}
