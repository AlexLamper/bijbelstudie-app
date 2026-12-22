import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_widgets.dart';
import '../../learn/present/learn_ui.dart';
import '../domain/bible_progress.dart';
import '../domain/bookcase.dart';

/// Opens the sheet for one book: how far along it is, a button to carry on
/// reading, and every chapter as a tappable number. [leeslint] is the chapter the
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
    final next = leeslint ?? (book.completed ? 1 : firstUnreadChapter(book));
    final cta = book.completed ? 'Lees ${book.name} opnieuw' : 'Lees ${book.name} $next';
    final chapters = '${book.chapters} ${book.chapters == 1 ? 'hoofdstuk' : 'hoofdstukken'}';
    final status = book.completed
        ? 'Uit, $chapters'
        : book.started
            ? '${book.readCount} van $chapters gelezen'
            : chapters;
    final media = MediaQuery.of(context);
    final scale = media.textScaler.scale(1).clamp(1.0, 1.8);

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: media.size.height * 0.86),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(24, 0, 24, 24 + media.padding.bottom),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(book.name, style: AppTheme.displayMedium),
            ),
            Text(status, style: AppTheme.bodyMuted),
            const SizedBox(height: 20),
            LearnButton(label: cta, raised: true, onPressed: () => onRead(next)),
            const SizedBox(height: 16),
            LayoutBuilder(
              builder: (context, constraints) {
                // As many cells as fit, then stretched to the edge.
                const gap = 6.0;
                final cols = math.max(1, ((constraints.maxWidth + gap) / (44 * scale + gap)).floor());
                final cell = (constraints.maxWidth - gap * (cols - 1)) / cols;
                return Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: [
                    for (var n = 1; n <= book.chapters; n++)
                      _ChapterCell(
                        number: n,
                        width: cell,
                        height: 44 * scale,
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
    final radius = BorderRadius.circular(10);
    return Semantics(
      button: true,
      excludeSemantics: true,
      label: '$bookName $number, ${read ? 'gelezen' : 'nog niet gelezen'}'
          '${next ? ', hier ligt je leeslint' : ''}',
      onTap: onTap,
      child: Material(
        color: read ? AppTheme.tealSoft : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: next ? BorderSide(color: AppTheme.teal, width: 1.5) : BorderSide.none,
        ),
        child: InkWell(
          borderRadius: radius,
          onTap: AppHaptics.tap(onTap),
          child: SizedBox(
            width: width,
            height: height,
            child: Center(
              child: Text(
                '$number',
                style: AppTheme.bodyStrong.copyWith(
                  fontWeight: read || next ? FontWeight.w600 : FontWeight.w400,
                  color: AppTheme.ink,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
