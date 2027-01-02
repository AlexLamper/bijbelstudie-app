import 'package:flutter/material.dart';
import '../../../i18n/content.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/haptics.dart';
import '../../../core/ui/lucide_icon.dart';
import '../../commentary/present/commentary_jump.dart';
import '../../commentary/present/original_verse_sheet.dart';
import '../../crossrefs/present/crossref_providers.dart';
import '../../crossrefs/present/crossref_sheet.dart';
import '../../notes/data/notes_repository.dart';
import '../../notes/domain/note_models.dart';
import '../../notes/present/notes_providers.dart';
import '../../notes/present/verse_action_sheet.dart' show showAddNoteDialog;
import '../../onboarding/present/tour_controller.dart';
import '../../study/present/study_pane_controller.dart';
import '../domain/bible_models.dart';
import '../domain/copy_policy.dart';
import 'bible_providers.dart';
import 'reader_kit.dart';
import '../../../i18n/i18n.dart';

/// What the sheet was dismissed with: only what opens something of its own.
/// Everything else the sheet offers is done before it closes.
enum _VerseSheetResult { note, commentary, original, crossRefs }

/// Tap or long-press on a verse: highlight, commentary, grondtekst, note,
/// bookmark, cross-references, copy.
///
/// Whatever the sheet leads to is opened by *this* function, after the sheet
/// has closed, with the reader's [context] and [ref]. The sheet's own are gone
/// by the time a note is saved seconds later, and `ref.read` on an unmounted
/// element throws - which is how notes once vanished without a word.
Future<void> showVerseSheet({
  required BuildContext context,
  required WidgetRef ref,
  required ChapterContent chapter,
  required Verse verse,

  /// Called after "Commentaar bij vers N" has pointed the study page at this
  /// verse, for a caller that is not already inside `/studie` and has to
  /// navigate there. Null inside `/studie`, where flipping the pane is enough.
  VoidCallback? onOpenCommentary,
}) async {
  // The onboarding guide watches this sheet: opening it is the press it asks
  // for, and it keeps its card clear of the sheet until the whole sequence -
  // the note editor or grondtekst it may lead to included - is over. Captured
  // up front: the notifier outlives this call's context.
  final guide = ref.read(tourControllerProvider.notifier);
  guide.signal(GuideSignal.verseSheetOpened, verse: verse.number);
  try {
    final result = await showReaderSheet<_VerseSheetResult>(
      context: context,
      useSafeArea: true,
      builder: (_) => _VerseSheet(chapter: chapter, verse: verse),
    );
    if (!context.mounted) return;
    switch (result) {
      case null:
        return;
      case _VerseSheetResult.commentary:
        onOpenCommentary?.call();
      case _VerseSheetResult.original:
        await showOriginalVerseSheet(context: context, chapter: chapter, verse: verse);
      case _VerseSheetResult.crossRefs:
        await showCrossRefSheet(context: context, ref: ref, chapter: chapter, verse: verse);
      case _VerseSheetResult.note:
        await showAddNoteDialog(
          context: context,
          ref: ref,
          book: chapter.book,
          chapter: chapter.chapter,
          verse: verse.number,
          verseText: verse.text,
          translation: chapter.sourceId,
        );
    }
  } finally {
    guide.signal(GuideSignal.verseSheetClosed);
  }
}

class _VerseSheet extends ConsumerWidget {
  const _VerseSheet({required this.chapter, required this.verse});

  final ChapterContent chapter;
  final Verse verse;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    AppTheme.dependOn(context);
    final reference = '${chapter.book} ${chapter.chapter}:${verse.number}';
    final existing = ref.watch(
      highlightIndexProvider,
    )[VerseKey(chapter.book, chapter.chapter, verse.number)];
    // The count is a courtesy, not a gate. It reads the cache only, so opening
    // the sheet costs no request: the row opens either way and simply says
    // nothing until this chapter's references have been fetched once.
    final crossRefCount =
        ref
            .watch(
              cachedCrossRefChapterProvider(
                ChapterRef(chapter.sourceId, chapter.book, chapter.chapter),
              ),
            )
            .value
            ?.countFor(verse.number) ??
        0;

    return ReaderSheetBody(
      title: refLabel(reference),
      children: [
        Text(
          verse.text,
          maxLines: 4,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontFamily: AppTheme.serifFontName,
            fontSize: 17,
            height: 1.6,
            color: AppTheme.inkSoft,
          ),
        ),
        const SizedBox(height: 16),
        TourAnchor(
          id: TourAnchorIds.sheetColours,
          child: _Colours(
            selected: existing,
            onSelected: (color) => _toggleHighlight(context, ref, color, existing),
          ),
        ),
        const SizedBox(height: 16),
        Divider(height: 1, thickness: 1, color: AppTheme.rule),
        if (content.hasCommentaries) TourAnchor(
          id: TourAnchorIds.sheetCommentary,
          child: ReaderSheetRow(
            icon: LucideIcons.bookOpen,
            label: tr('bible.verse_sheet.commentaar-bij-vers', {'number': verse.number}),
            onTap: () => _openCommentary(context, ref),
          ),
        ),
        ReaderSheetRow(
          icon: LucideIcons.languages,
          label: tr('bible.verse_sheet.grondtekst-bij-vers', {'number': verse.number}),
          onTap: () {
            ref.read(tourControllerProvider.notifier).signal(GuideSignal.originalOpened);
            Navigator.of(context).pop(_VerseSheetResult.original);
          },
        ),
        TourAnchor(
          id: TourAnchorIds.sheetNote,
          child: ReaderSheetRow(
            icon: LucideIcons.notebookPen,
            label: tr('bible.verse_sheet.notitie-toevoegen'),
            onTap: () => Navigator.of(context).pop(_VerseSheetResult.note),
          ),
        ),
        ReaderSheetRow(
          icon: LucideIcons.bookmarkPlus,
          label: tr('bible.verse_sheet.bladwijzer-plaatsen'),
          onTap: () => _addBookmark(context, ref),
        ),
        ReaderSheetRow(
          icon: LucideIcons.link,
          label: tr('bible.verse_sheet.kruisverwijzingen'),
          trailing: crossRefCount == 0 ? null : ReaderTag('$crossRefCount'),
          onTap: () {
            ref.read(tourControllerProvider.notifier).signal(GuideSignal.crossRefsOpened);
            Navigator.of(context).pop(_VerseSheetResult.crossRefs);
          },
        ),
        ReaderSheetRow(
          icon: LucideIcons.copy,
          label: tr('bible.verse_sheet.kopieren'),
          ruled: false,
          onTap: () => _copy(context, reference),
        ),
      ],
    );
  }

  Future<void> _toggleHighlight(
    BuildContext context,
    WidgetRef ref,
    HighlightColor color,
    HighlightColor? existing,
  ) async {
    await Haptics.lightImpact();
    final repo = ref.read(notesRepositoryProvider);
    final guide = ref.read(tourControllerProvider.notifier);

    try {
      if (existing == color) {
        // Tapping the active colour clears the highlight.
        final match = (ref.read(highlightsListProvider).value ?? const <StudyNote>[]).where(
          (h) =>
              h.book == chapter.book &&
              h.chapter == chapter.chapter &&
              h.verse == verse.number,
        );
        if (match.isNotEmpty) await repo.deleteNote(match.first);
      } else {
        await repo.saveNote(
          StudyNote(
            id: newClientId(),
            book: chapter.book,
            chapter: chapter.chapter,
            verse: verse.number,
            verseText: verse.text,
            noteText: '',
            translation: chapter.sourceId,
            color: color,
            isHighlight: true,
            updatedAt: DateTime.now(),
          ),
        );
        guide.signal(GuideSignal.highlightSaved);
      }
      ref.invalidate(highlightsListProvider);
    } on SyncRejectedException catch (e) {
      // Refused (a limit, a lapsed session): the guide still moves on.
      if (existing != color) guide.signal(GuideSignal.highlightFailed);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    }

    if (context.mounted) Navigator.of(context).pop();
  }

  /// Points the Commentaar tab of `/studie` at this verse and shows it. The
  /// navigation, when the reader is not already inside `/studie`, is left to
  /// [showVerseSheet]'s caller once this sheet has closed.
  void _openCommentary(BuildContext context, WidgetRef ref) {
    ref
        .read(pendingCommentaryVerseProvider.notifier)
        .jumpTo(ChapterVerse(chapter.book, chapter.chapter, verse.number));
    ref.read(studyPaneProvider.notifier).apply(showMaterials: true, materialsTab: 0);
    ref.read(tourControllerProvider.notifier).signal(GuideSignal.commentaryOpened);
    Navigator.of(context).pop(_VerseSheetResult.commentary);
  }

  Future<void> _addBookmark(BuildContext context, WidgetRef ref) async {
    final location = ref.read(readerLocationProvider);
    try {
      await ref
          .read(notesRepositoryProvider)
          .saveBookmark(
            Bookmark(
              id: newClientId(),
              book: chapter.book,
              chapter: chapter.chapter,
              verse: verse.number,
              version: location.versionId,
              label: verse.text.length > 60
                  ? '${verse.text.substring(0, 57)}…'
                  : verse.text,
              updatedAt: DateTime.now(),
            ),
          );
      ref.invalidate(bookmarksProvider);
      await Haptics.lightImpact();
    } on SyncRejectedException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
    if (context.mounted) Navigator.of(context).pop();
  }

  /// One verse, cited. This row is allowed on every translation, including the
  /// copy-restricted ones (`copy_policy.dart`): a single verse with its source
  /// named is the thing a reader actually wants, and the thing no licence
  /// objects to. The attribution is part of the payload, not a nice touch -
  /// for licensed text it is the condition the quotation rests on.
  Future<void> _copy(BuildContext context, String reference) async {
    await Clipboard.setData(
      ClipboardData(
        text: formatVerseForCopy(
          text: verse.text,
          reference: reference,
          attribution: chapter.attribution,
        ),
      ),
    );
    if (!context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    messenger.showSnackBar(SnackBar(content: Text(tr('bible.verse_sheet.gekopieerd'))));
  }
}

/// The marker colours as round dots; the one on this verse has a ring and a
/// check, and tapping it again takes the mark away.
class _Colours extends StatelessWidget {
  const _Colours({required this.selected, required this.onSelected});

  final HighlightColor? selected;
  final ValueChanged<HighlightColor> onSelected;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (final color in HighlightColor.values)
          Semantics(
            label: tr('bible.verse_sheet.markeer', {'label': color.label}),
            selected: selected == color,
            button: true,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onSelected(color),
              child: SizedBox(
                width: 44,
                height: 44,
                child: Center(
                  child: Container(
                    width: 40,
                    height: 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppTheme.highlightDot(color.name),
                      shape: BoxShape.circle,
                      boxShadow: selected == color
                          ? [
                              BoxShadow(color: AppTheme.teal, spreadRadius: 4),
                              BoxShadow(color: AppTheme.surface, spreadRadius: 2),
                            ]
                          : null,
                    ),
                    child: selected == color
                        ? const LucideIcon(
                            LucideIcons.check,
                            size: 20,
                            color: Color(0xFF1F2937),
                            strokeWidth: 3,
                          )
                        : null,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
