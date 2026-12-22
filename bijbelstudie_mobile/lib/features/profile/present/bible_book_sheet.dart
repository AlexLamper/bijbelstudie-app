import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_widgets.dart';
import '../../learn/present/learn_ui.dart';
import '../domain/bible_progress.dart';
import '../domain/bookcase.dart';
import 'bible_book_groups.dart';

/// Opens the sheet for one book: how far along it is, a button to carry on
/// reading, and every chapter as a tappable cell. [leeslint] is the chapter the
/// reading ribbon lies at when this is the current book. [onRead] gets the
/// chapter to open after the sheet has closed itself.
Future<void> showShelfBookSheet(
  BuildContext context, {
  required BookProgress book,
  int? leeslint,
  required void Function(int chapter) onRead,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    // Above the tab bar, so the grid gets the whole height.
    useRootNavigator: true,
    builder: (sheetContext) => _BookSheet(
      book: book,
      leeslint: leeslint,
      onRead: (chapter) {
        Navigator.of(sheetContext).pop();
        onRead(chapter);
      },
    ),
  );
}

class _BookSheet extends StatelessWidget {
  const _BookSheet({required this.book, required this.leeslint, required this.onRead});

  final BookProgress book;
  final int? leeslint;
  final void Function(int chapter) onRead;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final group = BibleBookGroup.all.firstWhere((g) => g.books.contains(book.name)).label;
    final share = book.readCount / math.max(1, book.chapters);
    final next = leeslint ?? (book.completed ? 1 : firstUnreadChapter(book));
    final cta = book.completed ? 'Lees ${book.name} opnieuw' : 'Lees ${book.name} $next';
    final status = book.completed
        ? 'Uit: alle ${book.chapters} hoofdstukken gelezen'
        : book.started
            ? '${book.readCount} van ${book.chapters} hoofdstukken gelezen'
            : 'Nog niet begonnen, ${book.chapters} ${book.chapters == 1 ? 'hoofdstuk' : 'hoofdstukken'}';
    final media = MediaQuery.of(context);
    final scale = media.textScaler.scale(1).clamp(1.0, 1.8);

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: media.size.height * 0.86),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + media.padding.bottom),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(group.toUpperCase(), style: AppTheme.groupLabel),
            const SizedBox(height: 2),
            Semantics(
              header: true,
              child: Text(book.name, style: AppTheme.screenTitle.copyWith(fontSize: 26)),
            ),
            const SizedBox(height: 4),
            Text(status, style: AppTheme.caption.copyWith(fontSize: 13)),
            const SizedBox(height: 12),
            SiteProgressBar(value: share, height: 8),
            const SizedBox(height: 16),
            LearnButton(
              label: cta,
              leading: Icons.play_arrow_rounded,
              raised: true,
              onPressed: () => onRead(next),
            ),
            const SizedBox(height: 18),
            Semantics(header: true, child: Text('Hoofdstukken', style: AppTheme.displayTitle)),
            const SizedBox(height: 10),
            LayoutBuilder(
              builder: (context, constraints) {
                // As many cells as fit, then stretched to the edge.
                const gap = 8.0;
                final cols = math.max(1, ((constraints.maxWidth + gap) / (44 * scale + gap)).floor());
                final cell = (constraints.maxWidth - gap * (cols - 1)) / cols;
                return Wrap(
                  spacing: gap,
                  runSpacing: 6,
                  children: [
                    for (var n = 1; n <= book.chapters; n++)
                      _ChapterCell(
                        number: n,
                        width: cell,
                        height: 40 * scale,
                        read: book.isRead(n),
                        next: n == leeslint,
                        onTap: () => onRead(n),
                        bookName: book.name,
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _ChapterCell extends StatelessWidget {
  const _ChapterCell({
    required this.number,
    required this.width,
    required this.height,
    required this.read,
    required this.next,
    required this.onTap,
    required this.bookName,
  });

  final int number;
  final double width;
  final double height;
  final bool read;
  final bool next;
  final VoidCallback onTap;
  final String bookName;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    const readFill = Color(0xFF0F766E);
    final face = read ? readFill : AppTheme.surface;
    final line = next ? AppTheme.flame : (read ? readFill : AppTheme.rule);
    final edge = next
        ? edgeOf(AppTheme.flame)
        : read
            ? const Color(0xFF0A4F49)
            : AppTheme.ruleStrong;
    final radius = BorderRadius.circular(10);
    return Semantics(
      button: true,
      excludeSemantics: true,
      label: '$bookName $number, ${read ? 'gelezen' : 'nog niet gelezen'}'
          '${next ? ', hier ligt je leeslint' : ''}',
      onTap: onTap,
      child: SizedBox(
        width: width,
        child: PressDown(
          depth: 3,
          radius: radius,
          edge: edge,
          onTap: AppHaptics.tap(onTap),
          child: Container(
            height: height,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: face,
              borderRadius: radius,
              border: Border.all(color: line, width: next ? 2 : 1),
            ),
            child: Text(
              '$number',
              style: AppTheme.bodyStrong.copyWith(
                fontSize: 13.5,
                color: read ? Colors.white : AppTheme.ink,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
