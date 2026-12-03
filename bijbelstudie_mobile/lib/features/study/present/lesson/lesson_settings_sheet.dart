import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/ui/app_widgets.dart';
import '../../../bible/present/bible_providers.dart';
import '../../../bible/present/reader_settings_sheet.dart';
import '../../../studies/present/study_settings_sheet.dart';
import '../../domain/lesson_models.dart';
import 'lesson_providers.dart';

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
    ),
  );
}

class _LessonSettingsSheet extends ConsumerWidget {
  const _LessonSettingsSheet({
    required this.lesson,
    required this.onTranslationChanged,
    required this.onStudyTranslationChanged,
  });

  final LessonPayload lesson;
  final ValueChanged<String> onTranslationChanged;
  final ValueChanged<String> onStudyTranslationChanged;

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
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 16, 20, 12),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Eyebrow('Instellingen'),
              ),
            ),
            const RuleLine(),
            Flexible(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                shrinkWrap: true,
                children: [
                  Text('Studievertaling', style: AppTheme.bodyStrong),
                  const SizedBox(height: 4),
                  Text(
                    'Geldt voor de hele studie, vanaf nu.',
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
                          'De vertalingen konden niet worden geladen.',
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
                    Text('Vertaling', style: AppTheme.bodyStrong),
                    const SizedBox(height: 4),
                    Text(
                      'Geldt voor deze les. De studie zelf houdt de vertaling '
                      'waarmee je bent begonnen.',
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
                  Text('Weergave', style: AppTheme.bodyStrong),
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
