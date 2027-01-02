import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_widgets.dart';
import '../../../core/ui/lucide_icon.dart';
import '../../learn/present/learn_ui.dart';
import '../data/lesson_place_store.dart';
import 'leerpad_widgets.dart';
import '../../../i18n/i18n.dart';

/// What the reader writes down during a lesson.
///
/// It stays on the phone until the lesson is finished. Then it goes with the
/// answer to the last question into the one note the server keeps for the
/// lesson (see [lessonNoteText]), so the list of notes does not fill up.
class LessonNotes extends ValueNotifier<List<LessonNote>> {
  LessonNotes(super.value);

  /// The server keeps 8000 characters per lesson, the answer included.
  static const _room = 5500;

  bool get full =>
      value.fold(0, (n, note) => n + note.text.length + note.reference.length) >
      _room;

  bool has(LessonNote note) => value.contains(note);

  void add(LessonNote note) => value = [...value, note];

  void remove(LessonNote note) =>
      value = value.where((n) => n != note).toList(growable: false);
}

/// Hands the notes of the running lesson to what is drawn inside it.
class LessonNotesScope extends InheritedNotifier<LessonNotes> {
  const LessonNotesScope({
    super.key,
    required LessonNotes notes,
    required super.child,
  }) : super(notifier: notes);

  /// Without listening, for a tap.
  static LessonNotes? read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<LessonNotesScope>()?.notifier;

  static LessonNotes? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<LessonNotesScope>()?.notifier;
}

final _notesHeading = tr('leerpad.lesson_notes.notities-bij-de-les');

/// The answer to the last question and the notes, as one text. [before] is what
/// an earlier time through this lesson left behind; it is kept.
String lessonNoteText({
  required String reflection,
  required List<LessonNote> notes,
  String before = '',
}) {
  final now = [
    if (reflection.trim().isNotEmpty) reflection.trim(),
    if (notes.isNotEmpty)
      [
        _notesHeading,
        for (final n in notes)
          n.reference.isEmpty ? '- ${n.text}' : '- ${refLabel(n.reference)}: ${n.text}',
      ].join('\n'),
  ].join('\n\n');
  final old = before.trim();
  if (now.isEmpty) return '';
  if (old.isEmpty || now.contains(old)) return now;
  if (old.contains(now)) return old;
  return '$old\n\n$now';
}

/// The notebook at the top of a lesson, with the number of notes on it.
class LessonNotesButton extends StatelessWidget {
  const LessonNotesButton({
    super.key,
    required this.notes,
    required this.onPressed,
  });

  final LessonNotes notes;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: notes,
    builder: (context, list, _) => Stack(
      clipBehavior: Clip.none,
      children: [
        LesIconButton(
          icon: LucideIcons.notebookPen,
          size: 21,
          tooltip: list.isEmpty
              ? tr('leerpad.lesson_notes.notitie-maken')
              : tr('leerpad.lesson_notes.notitie-maken-bij-deze-les', {'list': list.length}),
          onPressed: onPressed,
        ),
        if (list.isNotEmpty)
          Positioned(
            right: 1,
            top: 1,
            child: IgnorePointer(
              child: ExcludeSemantics(
                child: Container(
                  constraints: const BoxConstraints(minWidth: 17),
                  height: 17,
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppTheme.lightTeal,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Text(
                    '${list.length}',
                    textScaler: TextScaler.noScaling,
                    style: LesText.small.copyWith(
                      fontSize: 10.5,
                      height: 1,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

/// Write something down without leaving the lesson. [reference] is what is on
/// screen now.
Future<void> showLessonNoteSheet(
  BuildContext context, {
  required LessonNotes notes,
  required String reference,
}) => showLearnSheet<void>(
  context,
  label: tr('leerpad.lesson_notes.notitie-bij-de-les'),
  builder: (_) => _NoteSheet(notes: notes, reference: reference),
);

class _NoteSheet extends StatefulWidget {
  const _NoteSheet({required this.notes, required this.reference});

  final LessonNotes notes;
  final String reference;

  @override
  State<_NoteSheet> createState() => _NoteSheetState();
}

class _NoteSheetState extends State<_NoteSheet> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _save() {
    final text = _text.text.trim();
    if (text.isEmpty) return;
    widget.notes.add(LessonNote(reference: widget.reference, text: text));
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Padding(
      // Above the keyboard.
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: ValueListenableBuilder(
        valueListenable: widget.notes,
        builder: (context, list, _) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LesEyebrow(refLabel(widget.reference)),
            const SizedBox(height: 2),
            Text(tr('leerpad.lesson_notes.notitie'), style: LesText.title),
            const SizedBox(height: 10),
            if (widget.notes.full)
              Text(
                tr('leerpad.lesson_notes.deze-les-zit-vol-verwijder-een'),
                style: LesText.p,
              )
            else ...[
              TextField(
                controller: _text,
                autofocus: true,
                minLines: 3,
                maxLines: 6,
                maxLength: 600,
                textCapitalization: TextCapitalization.sentences,
                style: LesText.p.copyWith(color: AppTheme.ink),
                decoration: InputDecoration(
                  hintText: tr('leerpad.lesson_notes.wat-wil-je-onthouden'),
                  hintStyle: LesText.p.copyWith(color: AppTheme.inkFaint),
                  counterText: '',
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              ValueListenableBuilder(
                valueListenable: _text,
                builder: (_, value, _) => LearnButton(
                  label: tr('leerpad.lesson_notes.bewaren'),
                  kind: value.text.trim().isEmpty
                      ? LearnBtnKind.off
                      : LearnBtnKind.primary,
                  onPressed: value.text.trim().isEmpty ? null : _save,
                ),
              ),
            ],
            if (list.isNotEmpty) ...[
              const SizedBox(height: 18),
              Text(tr('leerpad.lesson_notes.bij-deze-les'), style: AppTheme.h3),
              for (final note in list)
                _Row(note, onRemove: widget.notes.remove),
            ],
            const SizedBox(height: 10),
            Text(
              tr('leerpad.lesson_notes.als-de-les-klaar-is-vind'),
              textAlign: TextAlign.center,
              style: LesText.small,
            ),
          ],
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.note, {required this.onRemove});

  final LessonNote note;
  final ValueChanged<LessonNote> onRemove;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 8),
    decoration: BoxDecoration(
      border: Border(bottom: BorderSide(color: AppTheme.rule)),
    ),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (note.reference.isNotEmpty)
                Text(
                  refLabel(note.reference),
                  style: LesText.small.copyWith(fontWeight: FontWeight.w700),
                ),
              Text(note.text, style: LesText.p.copyWith(color: AppTheme.ink)),
            ],
          ),
        ),
        const SizedBox(width: 8),
        LesIconButton(
          icon: LucideIcons.x,
          size: 18,
          tooltip: tr('leerpad.lesson_notes.notitie-verwijderen'),
          onPressed: AppHaptics.tap(() => onRemove(note)),
        ),
      ],
    ),
  );
}
