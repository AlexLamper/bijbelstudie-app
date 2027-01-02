import 'package:flutter/material.dart';
import '../../../../i18n/content.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/ui/app_widgets.dart';
import '../../../bible/present/bible_providers.dart';
import '../../../bible/present/reader_settings_sheet.dart';
import '../../../settings/data/reading_settings.dart';
import '../../../studies/present/study_settings_sheet.dart';
import '../../domain/lesson_models.dart';
import 'lesson_providers.dart';
import '../../../../i18n/i18n.dart';

/// The settings a reader can change without leaving the lesson.
///
/// The study flow is a full-screen route outside the tab shell, so nothing the
/// rest of the app offers for this was reachable from it: the translation
/// could only be changed from the chips on Lezen - invisible from every
/// other step - and the type controls not at all, because they live on the
/// reader bar and on Instellingen, both of which are behind the X. A reader
/// who wanted larger text had to abandon the lesson to get it.
///
/// Three sections, and the split between them is real rather than cosmetic:
///
///  * **Studievertaling** changes the enrollment itself - the same setting the
///    startup sheet ([showStudySettingsSheet]) collects, reusing its
///    [TranslationPicker] and writing through the same
///    [EnrollmentRepository.updateSettings] call, so a reader who picked the
///    wrong translation at the start is never stuck with it.
///  * **Vertaling** is scoped to this lesson only. It writes `viewTranslation`,
///    which the server stores per lesson, and deliberately does not touch the
///    enrollment's own translation - picking up NBG51 to compare one passage
///    must not silently re-set the whole study.
///  * **Weergave** is global, exactly as it is everywhere else. The same
///    [ReaderTypographyControls] the reader bar shows, writing straight
///    through to [ReadingSettingsController].
///
/// Both pickers read [openLessonTranslationsProvider] rather than a copy taken
/// when the sheet opened. A sheet is built once; copies went stale the moment
/// the other picker wrote, which is what made a switch look like it had
/// snapped back to the translation before it.
Future<void> showLessonSettingsSheet(
  BuildContext context, {
  required LessonPayload lesson,
  required ValueChanged<String> onTranslationChanged,
  required ValueChanged<String> onStudyTranslationChanged,
  String? commentaryId,
  ValueChanged<String>? onCommentaryChanged,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Theme.of(context).cardColor,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(AppTheme.radiusLg),
      ),
    ),
    builder: (_) => _LessonSettingsSheet(
      lesson: lesson,
      onTranslationChanged: onTranslationChanged,
      onStudyTranslationChanged: onStudyTranslationChanged,
      commentaryId: commentaryId,
      onCommentaryChanged: onCommentaryChanged,
    ),
  );
}

class _LessonSettingsSheet extends ConsumerWidget {
  const _LessonSettingsSheet({
    required this.lesson,
    required this.onTranslationChanged,
    required this.onStudyTranslationChanged,
    this.commentaryId,
    this.onCommentaryChanged,
  });

  final LessonPayload lesson;
  final ValueChanged<String> onTranslationChanged;
  final ValueChanged<String> onStudyTranslationChanged;

  /// The commentary Verdieping shows right now, and how to change it. The
  /// section is only offered when the lesson screen supplies the callback,
  /// because the pick has to reach the screen to take effect on the step.
  final String? commentaryId;
  final ValueChanged<String>? onCommentaryChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final choice = ref.watch(openLessonTranslationsProvider);
    final selected = choice.view ?? lesson.translation;
    final studySelected = choice.study ?? selected;

    void select(String id) {
      if (id == selected) return;
      onTranslationChanged(id);
    }

    void selectStudy(String id) {
      if (id == studySelected && id == selected) return;
      onStudyTranslationChanged(id);
    }

    // Dutch first, as everywhere else in the app. The one being read is always
    // in the row, even when the lesson does not offer it - the study-wide
    // picker can land on a translation this lesson never listed, and a row
    // with nothing selected reads as "the switch did not take".
    final offered = [
      ...lesson.translations.where((t) => t.isDutch),
      ...lesson.translations.where((t) => !t.isDutch),
    ];
    final translations = offered.any((t) => t.id == selected)
        ? offered
        : [
            ...offered,
            LessonTranslation(
              id: selected,
              name: _nameFor(ref, selected),
              language: 'nl',
            ),
          ];

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.82,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Eyebrow(tr('study.lesson.lesson_settings_sheet.instellingen')),
              ),
            ),
            const RuleLine(),
            Flexible(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                shrinkWrap: true,
                children: [
                  Text(tr('study.lesson.lesson_settings_sheet.studievertaling'), style: AppTheme.bodyStrong),
                  const SizedBox(height: 4),
                  Text(
                    tr('study.lesson.lesson_settings_sheet.geldt-voor-de-hele-studie-vanaf'),
                    style: AppTheme.caption,
                  ),
                  const SizedBox(height: 10),
                  Consumer(
                    builder: (context, ref, _) {
                      final versions = ref.watch(bibleVersionsProvider);
                      return versions.when(
                        loading: () => const Padding(
                          padding: EdgeInsets.symmetric(vertical: 8),
                          child: AppLoader(size: 20),
                        ),
                        error: (_, _) => Text(
                          tr('study.lesson.lesson_settings_sheet.de-vertalingen-konden-niet-worden-geladen'),
                          style: AppTheme.caption,
                        ),
                        data: (sources) => TranslationPicker(
                          sources: sources,
                          selected: studySelected,
                          onChanged: selectStudy,
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 20),
                  const RuleLine(),
                  const SizedBox(height: 20),
                  if (translations.isNotEmpty) ...[
                    Text(tr('study.lesson.lesson_settings_sheet.vertaling'), style: AppTheme.bodyStrong),
                    const SizedBox(height: 4),
                    Text(
                      tr('study.lesson.lesson_settings_sheet.geldt-voor-deze-les-de-studie'),
                      style: AppTheme.caption,
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final translation in translations)
                          ChoiceChip(
                            label: Text(translation.name),
                            selected: translation.id == selected,
                            onSelected: (_) => select(translation.id),
                          ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    const RuleLine(),
                    const SizedBox(height: 20),
                  ],
                  if (onCommentaryChanged != null && content.hasCommentaries) ...[
                    _CommentarySection(
                      initialId: commentaryId ?? lesson.commentaryId,
                      onChanged: onCommentaryChanged!,
                    ),
                    const SizedBox(height: 20),
                    const RuleLine(),
                    const SizedBox(height: 20),
                  ],
                  Text(tr('study.lesson.lesson_settings_sheet.weergave'), style: AppTheme.bodyStrong),
                  const SizedBox(height: 12),
                  const ReaderTypographyControls(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The display name of a translation the lesson itself does not list, out of
  /// the same catalogue the study-wide picker draws from. Falls back to the id
  /// rather than to nothing: an unlabelled chip is still a selected chip.
  static String _nameFor(WidgetRef ref, String id) {
    final sources = ref.read(bibleVersionsProvider).value;
    final match = sources?.where((source) => source.id == id).firstOrNull;
    return match?.name ?? id;
  }
}

/// Which commentary the Verdieping step shows. The choice is persisted like the
/// pane's own picker used to ([ReadingSettingsController.setLastCommentary]) and
/// handed to the lesson screen, which pins it over the payload's starting id.
class _CommentarySection extends ConsumerStatefulWidget {
  const _CommentarySection({required this.initialId, required this.onChanged});

  final String initialId;
  final ValueChanged<String> onChanged;

  @override
  ConsumerState<_CommentarySection> createState() => _CommentarySectionState();
}

class _CommentarySectionState extends ConsumerState<_CommentarySection> {
  late String _selected = widget.initialId;

  @override
  Widget build(BuildContext context) {
    final sources = ref.watch(commentarySourcesProvider).value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(tr('study.lesson.lesson_settings_sheet.commentaar'), style: AppTheme.bodyStrong),
        const SizedBox(height: 4),
        Text(
          tr('study.lesson.lesson_settings_sheet.de-uitleg-die-je-ziet-bij'),
          style: AppTheme.caption,
        ),
        const SizedBox(height: 10),
        if (sources == null)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: AppLoader(size: 20),
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final source in sources)
                ChoiceChip(
                  label: Text(source.name),
                  selected: source.id == _selected,
                  onSelected: (_) {
                    if (source.id == _selected) return;
                    setState(() => _selected = source.id);
                    ref
                        .read(readingSettingsProvider.notifier)
                        .setLastCommentary(source.id);
                    widget.onChanged(source.id);
                  },
                ),
            ],
          ),
      ],
    );
  }
}
