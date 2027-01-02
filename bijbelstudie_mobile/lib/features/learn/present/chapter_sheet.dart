import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/data/bible_books.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_widgets.dart';
import '../../../core/ui/lucide_icon.dart';
import '../../bible/present/bible_providers.dart';
import '../../dashboard/present/dashboard_providers.dart';
import '../../leerpad/data/leerpad_data.dart';
import '../../leerpad/data/lesson_place_store.dart';
import '../../leerpad/domain/leerpad_models.dart';
import '../../onboarding/present/tour_controller.dart';
import '../../studies/data/study_models.dart';
import '../../studies/present/chapter_picker_sheet.dart'
    show studiedChaptersByBook;
import '../../studies/present/studies_providers.dart';
import '../../study/domain/chapter_study_models.dart';
import '../../study/present/study_pane_controller.dart';
import '../data/chapter_query.dart';
import '../data/learn_repository.dart';
import 'book_tiles.dart';
import 'learn_ui.dart';
import 'path_art/art_for.dart';
import 'path_art/path_art_view.dart';
import '../../../i18n/i18n.dart';

/// The chapters of one book. What is read has a green edge, what is studied is
/// green. A tap tells about the chapter first: [showChapterCard].
Future<void> showChapterSheet(BuildContext context, {required int position}) =>
    showForGuide<void>(
      context,
      opened: GuideSignal.chapterSheetOpened,
      closed: GuideSignal.chapterSheetClosed,
      show: () => showLearnSheet<void>(
        context,
        label: tr('learn.chapter_sheet.kies-een-hoofdstuk'),
        scroll: false,
        builder: (_) => _ChapterSheet(position: position, outside: context),
      ),
    );

/// One chapter before its lesson starts: what it is called and what it goes
/// through. With [fromGrid] an arrow leads back to the chapters of its book.
Future<void> showChapterCard(
  BuildContext context,
  StudyChapter chapter, {
  bool fromGrid = false,
}) => showForGuide<void>(
  context,
  opened: GuideSignal.chapterCardOpened,
  closed: GuideSignal.chapterCardClosed,
  show: () => showLearnSheet<void>(
    context,
    label: refLabel(chapter.reference),
    builder: (_) =>
        _ChapterCard(chapter: chapter, outside: context, fromGrid: fromGrid),
  ),
);

/// The chapters already studied, by the canonical name of their book.
Map<String, Set<int>> watchStudiedChapters(WidgetRef ref) =>
    studiedChaptersByBook(
      ref.watch(curatedStudiesProvider).value ?? const <CuratedStudy>[],
      ref.watch(serverStudyLessonsProvider).value ?? const {},
    );

class _ChapterSheet extends ConsumerWidget {
  const _ChapterSheet({required this.position, required this.outside});

  final int position;

  /// The screen under the sheet, which outlives it.
  final BuildContext outside;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    AppTheme.dependOn(context);
    final book = BibleBooks.all[position];
    final read = ref.watch(dashboardProvider).value?.readChapters ?? const {};
    final screen = MediaQuery.sizeOf(context).height;
    return SizedBox(
      // As high as the chapters need, and no higher than the screen allows.
      height: math.min(ChapterGrid.heightFor(book) + 122, screen * .92 - 60),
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
                    Text(bookLabel(book), style: AppTheme.h2),
                    Text(
                      tr('learn.chapter_sheet.welk-hoofdstuk-wil-je-bestuderen'),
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
              book: book,
              read: (read[book] ?? const <int>[]).toSet(),
              studied: watchStudiedChapters(ref)[book] ?? const {},
              onPick: (chapter) {
                Navigator.of(context).pop();
                if (!outside.mounted) return;
                showChapterCard(
                  outside,
                  StudyChapter(position, chapter),
                  fromGrid: true,
                );
              },
            ),
          ),
          Divider(height: 1, thickness: 1, color: AppTheme.rule),
          const SizedBox(height: 12),
          const ChapterGridKey(),
        ],
      ),
    );
  }
}

class _ChapterCard extends ConsumerWidget {
  const _ChapterCard({
    required this.chapter,
    required this.outside,
    required this.fromGrid,
  });

  final StudyChapter chapter;
  final BuildContext outside;
  final bool fromGrid;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    AppTheme.dependOn(context);
    final studyId = studyIdAt(chapter.position);
    final lesson = ref
        .watch(leerpadCourseProvider(studyId))
        .value
        ?.lessons[chapter.chapter];
    final scenes =
        lesson?.steps.whereType<JourneyStep>().firstOrNull?.scenes ??
        const <LeerpadScene>[];
    final done =
        watchStudiedChapters(ref)[chapter.book]?.contains(chapter.chapter) ??
        false;
    final begun = ref.watch(lessonPlacesProvider).contains((
      studyId,
      chapter.chapter,
    ));
    final following = ref.watch(learnStateProvider).value?.study;
    final art =
        artForChapter(chapter.book, chapter.chapter)?.names.firstOrNull ??
        bookArt[chapter.position];
    // A small phone keeps the button in view.
    final small = MediaQuery.sizeOf(context).height < 700;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Stack(
          children: [
            Center(child: ArtPicture(art, size: small ? 84 : 116)),
            if (fromGrid)
              Transform.translate(
                offset: const Offset(-10, -6),
                child: LearnIconButton(
                  icon: LucideIcons.arrowLeft,
                  size: 22,
                  label: tr('learn.chapter_sheet.alle-hoofdstukken'),
                  onTap: () {
                    Navigator.of(context).pop();
                    if (!outside.mounted) return;
                    showChapterSheet(outside, position: chapter.position);
                  },
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        LearnEyebrow(refLabel(chapter.reference), center: true),
        const SizedBox(height: 2),
        Semantics(
          header: true,
          child: Text(
            chapter.title.isEmpty ? refLabel(chapter.reference) : chapter.title,
            textAlign: TextAlign.center,
            style: AppTheme.h1,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          tr('learn.chapter_sheet.1-les', {'n15Xp': done ? tr('learn.chapter_sheet.al-bestudeerd') : tr('learn.chapter_sheet.15-xp')}),
          textAlign: TextAlign.center,
          style: AppTheme.meta,
        ),
        if (scenes.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(tr('learn.chapter_sheet.dit-ga-je-leren'), style: AppTheme.h3),
          const SizedBox(height: 8),
          LearnRows([
            for (final (i, scene) in scenes.indexed)
              LearnRow(
                padding: 9,
                leading: SizedBox(
                  width: 20,
                  child: Text(
                    '${i + 1}',
                    textAlign: TextAlign.center,
                    style: AppTheme.body.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppTheme.inkMuted,
                    ),
                  ),
                ),
                title: scene.title,
                text: refLabel(scene.ref),
              ),
          ]),
        ],
        const SizedBox(height: 16),
        TourAnchor(
          id: TourAnchorIds.learnStart,
          child: LearnButton(
            label: '${begun ? tr('learn.chapter_sheet.verder-met') : tr('learn.chapter_sheet.start')} ${refLabel(chapter.reference)}',
            leadingWidget: const LearnPlay(),
            onPressed: () {
              final router = GoRouter.of(context);
              Navigator.of(context).pop();
              router.push(chapterStudyRoute(chapter.book, chapter.chapter));
            },
          ),
        ),
        const SizedBox(height: 4),
        LearnButton(
          label: tr('learn.chapter_sheet.eerst-zelf-lezen'),
          kind: LearnBtnKind.text,
          size: AppButtonSize.medium,
          onPressed: () {
            final router = GoRouter.of(context);
            Navigator.of(context).pop();
            ref
                .read(readerLocationProvider.notifier)
                .openChapter(book: chapter.book, chapter: chapter.chapter);
            ref.read(studyPaneProvider.notifier).showReader();
            router.go('/study');
          },
        ),
        if (following != null) ...[
          const SizedBox(height: 2),
          Text(
            following.id == studyId
                ? tr('learn.chapter_sheet.dit-hoofdstuk-hoort-bij-je-pad')
                : tr('learn.chapter_sheet.je-pad-in-blijft-gewoon-staan', {'shortName': following.shortName}),
            textAlign: TextAlign.center,
            style: AppTheme.small,
          ),
        ],
      ],
    );
  }
}

/// The chapters of a book as numbers: read has a green edge, studied is green,
/// and [selected] stands out from both.
class ChapterGrid extends StatelessWidget {
  const ChapterGrid({
    super.key,
    required this.book,
    required this.read,
    required this.studied,
    required this.onPick,
    this.selected,
  });

  final String book;
  final Set<int> read;
  final Set<int> studied;
  final int? selected;
  final ValueChanged<int> onPick;

  /// How high the grid is without scrolling, the padding included.
  static double heightFor(String book) =>
      (BibleBooks.chaptersIn(book) / 7).ceil() * 50.0 + 6;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return GridView.builder(
      padding: const EdgeInsets.only(top: 2, bottom: 12),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 7,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
        mainAxisExtent: 42,
      ),
      itemCount: BibleBooks.chaptersIn(book),
      itemBuilder: (context, i) => _cell(i + 1),
    );
  }

  Widget _cell(int n) {
    final chosen = n == selected;
    final done = studied.contains(n);
    final seen = !done && read.contains(n);
    return Semantics(
      button: true,
      selected: chosen,
      label:
          '${refLabel('$book $n')}${done
              ? tr('learn.chapter_sheet.bestudeerd')
              : seen
              ? tr('learn.chapter_sheet.gelezen')
              : ''}',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: AppHaptics.tap(() => onPick(n)),
        child: Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: chosen
                ? AppTheme.tealTint
                : done
                ? AppTheme.lightTeal
                : null,
            borderRadius: BorderRadius.circular(11),
            border: Border.all(
              color: chosen
                  ? AppTheme.tealStrong
                  : done || seen
                  ? AppTheme.lightTeal
                  : AppTheme.rule,
              width: chosen
                  ? 2.5
                  : seen
                  ? 2
                  : 1,
            ),
          ),
          child: done && !chosen
              ? const LucideIcon(
                  LucideIcons.check,
                  size: 16,
                  color: Colors.white,
                  strokeWidth: 3,
                )
              : Text(
                  '$n',
                  style: AppTheme.body.copyWith(
                    fontWeight: FontWeight.w700,
                    color: seen || chosen
                        ? AppTheme.tealStrong
                        : AppTheme.inkSoft,
                  ),
                ),
        ),
      ),
    );
  }
}

/// What the colours of [ChapterGrid] say.
class ChapterGridKey extends StatelessWidget {
  const ChapterGridKey({super.key});

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Row(
      children: [
        _key(tr('learn.chapter_sheet.gelezen-2'), false),
        const SizedBox(width: 16),
        _key(tr('learn.chapter_sheet.bestudeerd-2'), true),
      ],
    );
  }

  Widget _key(String label, bool full) => Row(
    children: [
      Container(
        width: 14,
        height: 14,
        decoration: BoxDecoration(
          color: full ? AppTheme.lightTeal : null,
          borderRadius: BorderRadius.circular(5),
          border: Border.all(color: AppTheme.lightTeal, width: 2),
        ),
      ),
      const SizedBox(width: 6),
      Text(label, style: AppTheme.small),
    ],
  );
}
