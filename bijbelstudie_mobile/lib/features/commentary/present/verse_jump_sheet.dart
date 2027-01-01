import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_button.dart';
import '../../bible/present/reader_kit.dart';
import 'commentary_jump.dart';
import '../../../i18n/i18n.dart';

/// "Ga naar vers": every verse of the chapter as a grid, styled like the
/// chapter grid in the book picker.
///
/// A verse the commentator has no entry of their own for is dimmed, not
/// hidden - tapping it still goes somewhere useful, the entry before it,
/// which is usually where that verse is being discussed. Resolves to the
/// tapped verse number (0 for the introduction), or null when dismissed.
///
/// [sharedVerses] holds the verses that are discussed under another number -
/// verse 2 of a "Verzen 1-3" entry - mapped to that entry's label. They are
/// not dimmed: the commentator did write about them, and the jump lands on the
/// paragraph that does.
Future<int?> showVerseJumpSheet({
  required BuildContext context,
  required List<int> entryNumbers,
  required int verseCount,
  int? currentEntry,
  Map<int, String> sharedVerses = const {},
}) {
  return showReaderSheet<int>(
    context: context,
    builder: (sheetContext) => VerseJumpSheet(
      entryNumbers: entryNumbers,
      verseCount: verseCount,
      currentEntry: currentEntry,
      sharedVerses: sharedVerses,
    ),
  );
}

class VerseJumpSheet extends StatelessWidget {
  const VerseJumpSheet({
    super.key,
    required this.entryNumbers,
    required this.verseCount,
    this.currentEntry,
    this.sharedVerses = const {},
  });

  /// Verse numbers that have an entry, ascending; 0 is the introduction.
  final List<int> entryNumbers;

  /// The last verse number to offer.
  final int verseCount;

  /// The entry currently at the top of the commentary, marked in the grid.
  final int? currentEntry;

  /// Verses discussed inside an entry filed under another number, mapped to
  /// that entry's label ('1-3'). Offered as covered, not dimmed.
  final Map<int, String> sharedVerses;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final hasEntry = entryNumbers.toSet();
    final hasIntro = hasEntry.contains(0);

    return ReaderSheetBody(
      title: tr('commentary.verse_jump_sheet.ga-naar-vers'),
      children: [
        LayoutBuilder(
          builder: (context, box) {
            const gap = 8.0;
            // Four in a row.
            final width = (box.maxWidth - 3 * gap) / 4 - 0.01;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                if (hasIntro)
                  _VerseCell(
                    label: tr('commentary.verse_jump_sheet.inleiding'),
                    semanticsLabel: tr('commentary.verse_jump_sheet.inleiding'),
                    width: width,
                    available: true,
                    current: currentEntry == 0,
                    onTap: () => Navigator.of(context).pop(0),
                  ),
                for (var verse = 1; verse <= verseCount; verse++)
                  _cellFor(context, verse, hasEntry, width),
              ],
            );
          },
        ),
        if (hasEntry.length + sharedVerses.length < verseCount + (hasIntro ? 1 : 0)) ...[
          const SizedBox(height: 14),
          Text(
            tr('commentary.verse_jump_sheet.lichte-nummers-hebben-geen-eigen-commentaar'),
            style: AppTheme.small,
          ),
        ],
      ],
    );
  }

  Widget _cellFor(BuildContext context, int verse, Set<int> hasEntry, double width) {
    final shared = sharedVerses[verse];
    final available = hasEntry.contains(verse) || shared != null;
    final String semanticsLabel;
    if (hasEntry.contains(verse)) {
      semanticsLabel = tr('commentary.verse_jump_sheet.vers', {'verse': verse});
    } else if (shared != null) {
      semanticsLabel = tr('commentary.verse_jump_sheet.vers-samen-met-vers', {'verse': verse, 'shared': shared});
    } else {
      final index = commentaryEntryIndexFor(entryNumbers, verse);
      final fallback = index == null ? null : entryNumbers[index];
      semanticsLabel = fallback == null
          ? tr('commentary.verse_jump_sheet.vers-geen-commentaar', {'verse': verse})
          : tr('commentary.verse_jump_sheet.vers-geen-eigen-commentaar-toont', {'verse': verse, 'deInleiding': fallback == 0 ? tr('commentary.verse_jump_sheet.de-inleiding') : tr('commentary.verse_jump_sheet.vers-2', {'fallback': fallback})});
    }
    return _VerseCell(
      label: tr('commentary.verse_jump_sheet.vers', {'verse': verse}),
      semanticsLabel: semanticsLabel,
      width: width,
      available: available,
      current: available && currentEntry == verse,
      onTap: () => Navigator.of(context).pop(verse),
    );
  }
}

class _VerseCell extends StatelessWidget {
  const _VerseCell({
    required this.label,
    required this.semanticsLabel,
    required this.available,
    required this.current,
    required this.onTap,
    required this.width,
  });

  final String label;
  final String semanticsLabel;
  final bool available;
  final bool current;
  final VoidCallback onTap;
  final double width;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Semantics(
      button: true,
      selected: current,
      label: semanticsLabel,
      onTap: onTap,
      excludeSemantics: true,
      child: SizedBox(
        width: width,
        child: AppTile(
          onTap: onTap,
          selected: current,
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              maxLines: 1,
              style: AppTheme.body.copyWith(
                fontWeight: FontWeight.w700,
                color: available ? AppTheme.ink : AppTheme.inkFaint,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
