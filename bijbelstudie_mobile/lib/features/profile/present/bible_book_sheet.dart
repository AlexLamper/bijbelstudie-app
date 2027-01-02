import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/lucide_icon.dart';
import '../../learn/data/chapter_query.dart';
import '../../learn/present/book_tiles.dart';
import '../../learn/present/chapter_sheet.dart';
import '../../learn/present/learn_ui.dart';
import '../../learn/present/path_art/path_art_view.dart';
import '../domain/bible_progress.dart';
import '../domain/bookcase.dart';
import '../../../i18n/i18n.dart';

/// Opens the sheet for one book: every chapter, with what is read and studied,
/// and two buttons for the chosen one. [leeslint] is the chapter the reading
/// ribbon lies at when this is the current book. [onRead] gets the chapter to
/// open after the sheet has closed itself.
Future<void> showShelfBookSheet(
  BuildContext context, {
  required BookProgress book,
  int? leeslint,
  required void Function(int chapter) onRead,
}) => showLearnSheet<void>(
  context,
  label: bookLabel(book.name),
  scroll: false,
  builder: (_) => _BookSheet(
    book: book,
    leeslint: leeslint,
    onRead: onRead,
    outside: context,
  ),
);

class _BookSheet extends ConsumerStatefulWidget {
  const _BookSheet({
    required this.book,
    required this.leeslint,
    required this.onRead,
    required this.outside,
  });

  final BookProgress book;
  final int? leeslint;
  final void Function(int chapter) onRead;

  /// The screen under the sheet, which outlives it.
  final BuildContext outside;

  @override
  ConsumerState<_BookSheet> createState() => _BookSheetState();
}

class _BookSheetState extends ConsumerState<_BookSheet> {
  late int _chapter =
      widget.leeslint ??
      (widget.book.completed ? 1 : firstUnreadChapter(widget.book));

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final book = widget.book;
    final position = canonIndex[book.name]!;
    final chosen = StudyChapter(position, _chapter);
    final screen = MediaQuery.sizeOf(context).height;
    return SizedBox(
      // As high as the book needs, and no higher than the screen allows.
      height: math.min(
        ChapterGrid.heightFor(book.name) + 290,
        screen * .92 - 60,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              ArtPicture(bookArt[position], size: 64, ground: false),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(bookLabel(book.name), style: AppTheme.h2),
                    ),
                    Text(
                      book.completed
                          ? tr('profile.bible_book_sheet.helemaal-gelezen')
                          : tr('profile.bible_book_sheet.van-gelezen', {'readCount': book.readCount, 'chapters': book.chapters, 'hoofdstukken': book.chapters == 1 ? tr('profile.bible_book_sheet.hoofdstuk') : tr('profile.bible_book_sheet.hoofdstukken')}),
                      style: AppTheme.meta,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: ChapterGrid(
              book: book.name,
              read: book.readChapters.toSet(),
              studied: watchStudiedChapters(ref)[book.name] ?? const {},
              selected: _chapter,
              onPick: (chapter) => setState(() => _chapter = chapter),
            ),
          ),
          Divider(height: 1, thickness: 1, color: AppTheme.rule),
          const SizedBox(height: 10),
          const ChapterGridKey(),
          const SizedBox(height: 10),
          Text(
            chosen.title,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTheme.meta,
          ),
          const SizedBox(height: 8),
          LearnButton(
            label: tr('profile.bible_book_sheet.lees', {'reference': chosen.reference}),
            leadingWidget: const LucideIcon(
              LucideIcons.bookOpen,
              size: 18,
              color: Colors.white,
              strokeWidth: 2.2,
            ),
            onPressed: () {
              Navigator.of(context).pop();
              widget.onRead(_chapter);
            },
          ),
          const SizedBox(height: 8),
          LearnButton(
            label: tr('profile.bible_book_sheet.bestudeer', {'reference': chosen.reference}),
            kind: LearnBtnKind.secondary,
            leadingWidget: LucideIcon(
              LucideIcons.graduationCap,
              size: 19,
              color: AppTheme.ink,
            ),
            onPressed: () {
              Navigator.of(context).pop();
              if (widget.outside.mounted) {
                showChapterCard(widget.outside, chosen);
              }
            },
          ),
        ],
      ),
    );
  }
}
