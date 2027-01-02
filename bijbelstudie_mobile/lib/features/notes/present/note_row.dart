import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_button.dart';
import '../../../core/ui/lucide_icon.dart';
import '../../../core/ui/kring_share_action.dart';
import '../../../core/ui/timed_snack_bar.dart';
import '../../bible/present/bible_providers.dart';
import '../../commentary/domain/commentary_copy_policy.dart';
import '../../commentary/domain/commentary_note_anchor.dart';
import '../../commentary/present/commentary_note_target.dart';
import '../../dashboard/present/dashboard_providers.dart';
import '../../friends/data/friend_models.dart' show FriendPostKind;
import '../../settings/data/reading_settings.dart';
import '../data/notes_repository.dart';
import '../domain/note_models.dart';
import 'notes_providers.dart';
import 'verse_action_sheet.dart' show SheetGrab, showEditNoteDialog;
import '../../../core/ui/haptics.dart';
import '../../../i18n/i18n.dart';

/// One note: where it is from and when, the note itself, then the verse it
/// hangs off, told apart by the serif face and the muted ink alone. A highlight
/// has no note to tell apart, so its verse is in the app's own face.
///
/// Kept short: the note stops after four lines, the verse after four too (two
/// under a study's reflection, which can carry a whole chapter). A row that is
/// cut off opens up on a tap and folds again on the next.
class NoteRow extends ConsumerStatefulWidget {
  const NoteRow({super.key, required this.note, this.tapOpensReader = true});

  final StudyNote note;

  /// Whether tapping the row jumps the reader to the note's chapter.
  ///
  /// True on the Notities screen, where the note is the only way back to the
  /// passage. False in the study screen's Notities tab: the chapter is
  /// already open in the pane beside it, so a tap that navigated away would
  /// throw the reader out of the study they are in.
  final bool tapOpensReader;

  @override
  ConsumerState<NoteRow> createState() => _NoteRowState();
}

class _NoteRowState extends ConsumerState<NoteRow> {
  final _noteKey = GlobalKey();
  final _verseKey = GlobalKey();
  bool _open = false;

  StudyNote get note => widget.note;

  bool _isCut(GlobalKey key) {
    final text = key.currentContext?.findRenderObject();
    return text is RenderParagraph && text.didExceedMaxLines;
  }

  void _tap() {
    if (_open || _isCut(_noteKey) || _isCut(_verseKey)) {
      setState(() => _open = !_open);
    } else if (widget.tapOpensReader) {
      _openPassage();
    }
  }

  void _openPassage() {
    final anchor = _anchor;
    if (anchor != null) {
      _openCommentary(context, ref, anchor);
      return;
    }
    ref
        .read(readerLocationProvider.notifier)
        .openChapter(book: note.book, chapter: note.chapter);
    context.go('/read');
  }

  /// The commentary section this note hangs off, or null for a note on a bible
  /// verse. Read out of the note's own tags - see `CommentaryNoteAnchor`.
  CommentaryNoteAnchor? get _anchor => CommentaryNoteAnchor.fromTags(
    note.tags,
    book: note.book,
    chapter: note.chapter,
  );

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final anchor = _anchor;

    return NoteListRow(
      onMenu: () => _menu(context, ref),
      onTap: _tap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          NoteMetaLine(
            reference: refLabel(note.reference),
            date: dutchRelativeDate(note.updatedAt),
            swatch: note.isHighlight
                ? AppTheme.highlightDot(note.color.name)
                : null,
            onReference: widget.tapOpensReader ? _openPassage : null,
          ),
          if (anchor != null) CommentaryNoteLine(anchor: anchor),
          if (note.isStudyReflection)
            ReflectionNoteBody(
              note: note,
              answerKey: _noteKey,
              maxLines: _open ? null : 4,
            )
          else if (note.noteText.trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              note.noteText,
              key: _noteKey,
              maxLines: _open ? null : 4,
              overflow: _open ? null : TextOverflow.ellipsis,
              style: AppTheme.body.copyWith(color: AppTheme.ink),
            ),
          ],
          if (note.verseText.trim().isNotEmpty &&
              note.verseText.trim() != note.reference) ...[
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Text(
                note.verseText,
                key: _verseKey,
                maxLines: _open || note.isHighlight
                    ? null
                    : note.isStudyReflection
                    ? 2
                    : 4,
                overflow: _open || note.isHighlight
                    ? null
                    : TextOverflow.ellipsis,
                style: note.isHighlight
                    ? AppTheme.body.copyWith(color: AppTheme.inkMuted)
                    : TextStyle(
                        fontFamily: AppTheme.serifFontName,
                        fontSize: 14.5,
                        height: 1.6,
                        color: AppTheme.inkMuted,
                      ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Puts the reader back in the commentary this note was written in: the
  /// chapter, the commentator, and the section the anchor names.
  ///
  /// The source is set first, because the pane on `/commentary` loads whatever
  /// commentary the reader last chose; the anchor is what it scrolls to once
  /// that chapter is up.
  void _openCommentary(
    BuildContext context,
    WidgetRef ref,
    CommentaryNoteAnchor anchor,
  ) {
    ref
        .read(readerLocationProvider.notifier)
        .openChapter(book: anchor.book, chapter: anchor.chapter);
    ref
        .read(readingSettingsProvider.notifier)
        .setLastCommentary(anchor.commentaryId);
    ref.read(pendingCommentaryNoteProvider.notifier).set(anchor);
    context.go('/commentary');
  }

  /// The note as text, without the reference: a reflection is its question and
  /// its answer, anything else the verse it hangs off and what the reader
  /// wrote. Shared by both share actions so the kring reads the same note the
  /// system sheet would hand out.
  ///
  /// One exception, and it is the whole point of the copy guard: a note on a
  /// licensed commentary shares what the reader wrote and where they wrote it,
  /// never the commentary's own words. Keeping that fragment in the reader's
  /// private note is fine; putting it on the clipboard or in the kring is the
  /// redistribution no licence here covers.
  String _body() {
    final anchor = _anchor;
    final quoteStaysHere =
        anchor != null && isCommentaryCopyRestricted(anchor.commentaryId);

    return [
      if (note.isStudyReflection) ...[
        note.reflectionParts.question,
        note.reflectionParts.answer,
      ] else ...[
        if (!quoteStaysHere) note.verseText.trim(),
        note.noteText.trim(),
      ],
    ].where((part) => part.isNotEmpty).join('\n\n');
  }

  /// The line a share signs off with. A commentary note names its commentator,
  /// which is attribution rather than text and travels freely.
  String _shareReference() {
    final anchor = _anchor;
    if (anchor == null) return refLabel(note.reference);
    return '${refLabel(note.reference)} - ${commentaryDisplayName(anchor.commentaryId)}';
  }

  Future<void> _menu(BuildContext context, WidgetRef ref) async {
    final picked = await showNoteRowMenu(
      context,
      canShare: true,
      canShareToKring: true,
      canEdit: !note.isHighlight,
    );
    if (picked == null || !context.mounted) return;

    if (picked == NoteRowAction.edit) {
      await showEditNoteDialog(context: context, ref: ref, note: note);
      return;
    }

    final kind = note.isHighlight ? tr('notes.note_row.markering') : tr('notes.note_row.notitie');

    if (picked == NoteRowAction.share) {
      final reference = _shareReference();
      final text = [_body(), reference]
          .where((part) => part.isNotEmpty)
          .join('\n\n');
      await shareRowText(context, text: text, subject: reference);
      return;
    }

    if (picked == NoteRowAction.shareToKring) {
      // A copy, not a view: the text as it reads at this tap. Editing the
      // note afterwards leaves the post in the kring exactly as the kring
      // read it, which is what VRIENDENKRING_PLAN.md §8 promises. The note's
      // id travels as sourceId so the server can dedupe a double tap and so
      // deleting the note can find the post again.
      await shareIntoKring(
        context,
        ref,
        kind: FriendPostKind.note,
        body: _body(),
        reference: _shareReference(),
        sourceId: note.id,
      );
      return;
    }

    final confirmed = await confirmNoteDelete(
      context,
      title: tr('notes.note_row.verwijderen', {'kind': kind}),
      message:
          tr('notes.note_row.weet-je-zeker-dat-je-de', {'kind': kind.toLowerCase(), 'reference': note.reference}),
    );
    if (!confirmed || !context.mounted) return;

    // Captured before the delete invalidates the list and this row is gone -
    // by the time "Ongedaan maken" is tapped, ref (tied to this row) would
    // already be disposed, but the container and messenger outlive the row.
    final container = ProviderScope.containerOf(context, listen: false);
    final messenger = ScaffoldMessenger.of(context);
    final listProvider = note.isHighlight ? highlightsListProvider : notesListProvider;

    try {
      await ref.read(notesRepositoryProvider).deleteNote(note);
      ref.invalidate(listProvider);
      await Haptics.selectionClick();
      showTimedSnackBar(
        messenger,
        SnackBar(
          content: Text(tr('notes.note_row.verwijderd', {'kind': kind})),
          duration: kActionSnackBarDuration,
          action: SnackBarAction(
            label: tr('notes.note_row.ongedaan-maken'),
            onPressed: () async {
              try {
                // A fresh id: the server tombstoned the old one on delete and
                // answers 409 to anything that tries to bring it back.
                await container
                    .read(notesRepositoryProvider)
                    .saveNote(note.withNewId(newClientId()));
                container.invalidate(listProvider);
              } on SyncRejectedException catch (e) {
                messenger.showSnackBar(SnackBar(content: Text(e.message)));
              }
            },
          ),
        ),
      );
    } on SyncRejectedException catch (e) {
      if (context.mounted) {
        messenger.showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }
}

/// A note from a study lesson's reflection step: a small mark that says where
/// it came from, the lesson's question, and the reader's answer right under it.
///
/// No scripture here. The server copies the whole lesson passage into these -
/// for a chapter study, the entire chapter - which buried a two-line answer
/// under a wall of text. [NoteRow] adds two lines of it, to open with a tap.
class ReflectionNoteBody extends StatelessWidget {
  const ReflectionNoteBody({
    super.key,
    required this.note,
    this.answerKey,
    this.maxLines,
  });

  final StudyNote note;
  final Key? answerKey;

  /// Where the answer is cut off; null shows all of it.
  final int? maxLines;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final (:question, :answer) = note.reflectionParts;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 4),
        Row(
          children: [
            LucideIcon(LucideIcons.bookOpen, size: 13, color: AppTheme.tealStrong),
            const SizedBox(width: 5),
            Text(
              tr('notes.note_row.reflectie-uit-je-studie'),
              style: AppTheme.small.copyWith(color: AppTheme.tealStrong),
            ),
          ],
        ),
        if (question.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            question,
            style: AppTheme.meta.copyWith(fontStyle: FontStyle.italic),
          ),
        ],
        if (answer.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            answer,
            key: answerKey,
            maxLines: maxLines,
            overflow: maxLines == null ? null : TextOverflow.ellipsis,
            style: AppTheme.body.copyWith(color: AppTheme.ink),
          ),
        ],
      ],
    );
  }
}

/// Says a note hangs off a commentary rather than off the bible text, and which
/// commentator and section - the same two words the pane pills that entry with,
/// so the row names the spot the way the reader saw it.
///
/// Kept to one quiet line, like "Reflectie uit je studie" above: the note the
/// reader wrote is still the row's subject.
class CommentaryNoteLine extends StatelessWidget {
  const CommentaryNoteLine({super.key, required this.anchor});

  final CommentaryNoteAnchor anchor;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);

    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        children: [
          LucideIcon(LucideIcons.bookOpen, size: 13, color: AppTheme.tealStrong),
          const SizedBox(width: 5),
          Expanded(
            child: Text(
              tr('notes.note_row.commentaar', {'commentaryId': commentaryDisplayName(anchor.commentaryId), 'sectionLabel': anchor.sectionLabel.toLowerCase()}),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTheme.small.copyWith(color: AppTheme.tealStrong),
            ),
          ),
        ],
      ),
    );
  }
}

enum NoteRowAction { edit, share, shareToKring, delete }

/// Delen and Verwijderen, behind the row's `more_vert`. They used to be two
/// always-visible icon buttons, which put two tap targets the reader almost
/// never wants at the top right of every single row.
///
/// [canShareToKring] adds the second, quite different share: "Delen" hands the
/// note to the apps on the phone, "Deel met je vrienden" places a copy of it
/// in the reader's vriendenkring. It is off unless a caller asks for it, so a
/// screen that does not handle [NoteRowAction.shareToKring] can never be given
/// it.
Future<NoteRowAction?> showNoteRowMenu(
  BuildContext context, {
  required bool canShare,
  bool canShareToKring = false,
  bool canEdit = false,
}) {
  return showModalBottomSheet<NoteRowAction>(
    context: context,
    backgroundColor: AppTheme.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(AppTheme.radiusSheet),
      ),
    ),
    builder: (sheetContext) {
      Widget act(
        NoteRowAction action,
        String icon,
        String label, {
        String? sub,
        Color? iconColor,
        Color? color,
      }) {
        return InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => Navigator.of(sheetContext).pop(action),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
              child: Row(
                children: [
                  LucideIcon(icon, size: 20, color: iconColor ?? color ?? AppTheme.ink),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          label,
                          style: AppTheme.body.copyWith(
                            fontWeight: FontWeight.w700,
                            color: color ?? AppTheme.ink,
                          ),
                        ),
                        if (sub != null) Text(sub, style: AppTheme.meta),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }

      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SheetGrab(),
              if (canEdit) act(NoteRowAction.edit, LucideIcons.pencil, tr('notes.note_row.bewerken')),
              if (canShare)
                act(
                  NoteRowAction.share,
                  LucideIcons.share,
                  tr('notes.note_row.delen'),
                  sub: canShareToKring ? tr('notes.note_row.via-de-apps-op-je-telefoon') : null,
                ),
              if (canShareToKring)
                act(
                  NoteRowAction.shareToKring,
                  LucideIcons.users,
                  tr('notes.note_row.deel-met-je-vrienden'),
                  sub: tr('notes.note_row.in-je-vriendenkring-in-de-app'),
                  iconColor: AppTheme.tealStrong,
                ),
              Divider(height: 13, color: AppTheme.rule),
              act(
                NoteRowAction.delete,
                LucideIcons.trash2,
                tr('notes.note_row.verwijderen-2'),
                color: AppTheme.danger,
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// Confirms before deleting anything - the sheet used to hand back
/// [NoteRowAction.delete] and the caller deleted on the spot, with no reminder
/// of which row a tap had actually landed on and no way back.
Future<bool> confirmNoteDelete(
  BuildContext context, {
  required String title,
  required String message,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => Dialog(
      backgroundColor: AppTheme.surface,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: AppTheme.h2),
            const SizedBox(height: 8),
            Text(message, style: AppTheme.body),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: AppButton(
                    label: tr('notes.note_row.annuleren'),
                    kind: AppButtonKind.secondary,
                    onPressed: () => Navigator.of(dialogContext).pop(false),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: AppButton(
                    label: tr('notes.note_row.verwijderen-2'),
                    kind: AppButtonKind.danger,
                    onPressed: () => Navigator.of(dialogContext).pop(true),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
  return confirmed ?? false;
}

/// Shares [text] through the system sheet.
///
/// Anchored on the row's own on-screen rect: on iPad share_plus pops the
/// sheet from [sharePositionOrigin] and has nothing to anchor to without it,
/// which is one way this used to fail silently. The call is also wrapped
/// rather than fired-and-forgotten as before, so a platform failure lands as
/// a SnackBar instead of nothing happening at all.
Future<void> shareRowText(BuildContext context, {required String text, String? subject}) async {
  final box = context.findRenderObject() as RenderBox?;
  final origin = box != null ? box.localToGlobal(Offset.zero) & box.size : null;
  try {
    await Share.share(text, subject: subject, sharePositionOrigin: origin);
  } on Exception {
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(tr('notes.note_row.delen-is-niet-gelukt'))));
    }
  }
}

/// Source, date and the row menu.
class NoteMetaLine extends StatelessWidget {
  const NoteMetaLine({
    super.key,
    required this.reference,
    required this.date,
    this.swatch,
    this.onReference,
  });

  final String reference;
  final String date;

  /// The highlight's colour, on the Markeringen tab.
  final Color? swatch;

  /// Opens the passage, on rows whose own tap may do something else.
  final VoidCallback? onReference;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);

    return Row(
      children: [
        if (swatch != null) ...[
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(color: swatch, shape: BoxShape.circle),
          ),
          const SizedBox(width: 8),
        ],
        Flexible(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onReference,
            child: Text(
              reference,
              style: AppTheme.body.copyWith(
                fontWeight: FontWeight.w700,
                color: AppTheme.tealStrong,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Container(
          width: 3,
          height: 3,
          decoration: BoxDecoration(
            color: AppTheme.ruleStrong,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 8),
        // Takes the rest of the line, so the dot stays by the reference it
        // belongs to instead of drifting out to the menu.
        Expanded(
          child: Text(
            date,
            style: AppTheme.meta,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

/// An edge-to-edge row under one hairline. No card, no margin, no radius.
///
/// The row owns the overflow menu rather than the meta line inside it, so the
/// glyph lands in the same corner on every row - note, highlight or bookmark -
/// whatever the reference and date underneath it happen to be.
class NoteListRow extends StatelessWidget {
  const NoteListRow({super.key, required this.child, required this.onMenu, this.onTap});

  final Widget child;

  /// Null when the row has nowhere to go - the row then only answers its menu.
  final VoidCallback? onTap;
  final VoidCallback onMenu;

  /// The menu's tap target, at Apple's 44x44 minimum.
  static const double _menuWidth = 44;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);

    return InkWell(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: AppTheme.rule)),
        ),
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
              // Only the first line has to stay clear of the menu.
              child: child,
            ),
            Positioned(
              top: 5,
              right: 6,
              width: _menuWidth,
              height: _menuWidth,
              child: Semantics(
                button: true,
                label: tr('notes.note_row.acties'),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onMenu,
                  child: Center(
                    child: LucideIcon(
                      LucideIcons.ellipsisVertical,
                      size: 18,
                      color: AppTheme.inkMuted,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
