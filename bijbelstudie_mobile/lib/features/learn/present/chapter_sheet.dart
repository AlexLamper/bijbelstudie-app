import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/data/bible_books.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_widgets.dart';
import '../../../core/ui/lucide_icon.dart';
import '../../dashboard/present/dashboard_providers.dart';
import '../../studies/data/study_models.dart';
import '../../studies/present/chapter_picker_sheet.dart'
    show studiedChaptersByBook;
import '../../studies/present/studies_providers.dart';
import '../../study/domain/chapter_study_models.dart';
import 'learn_ui.dart';

/// "Kies een hoofdstuk": a book, then a chapter, then straight into the study
/// of that one chapter. What is read has a green edge, what is studied is
/// green.
Future<void> showChapterSheet(BuildContext context, {String? book}) =>
    showLearnSheet<void>(
      context,
      label: 'Kies een hoofdstuk',
      scroll: false,
      builder: (_) => _ChapterSheet(book: book),
    );

class _ChapterSheet extends ConsumerStatefulWidget {
  const _ChapterSheet({this.book});

  final String? book;

  @override
  ConsumerState<_ChapterSheet> createState() => _ChapterSheetState();
}

class _ChapterSheetState extends ConsumerState<_ChapterSheet> {
  late String? _book = widget.book;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final read = ref.watch(dashboardProvider).value?.readChapters ?? const {};
    final studied = studiedChaptersByBook(
      ref.watch(curatedStudiesProvider).value ?? const <CuratedStudy>[],
      ref.watch(serverStudyLessonsProvider).value ?? const {},
    );
    final book = _book;
    final screen = MediaQuery.sizeOf(context).height;
    return SizedBox(
      height: (screen * .92 - 60).clamp(0, 620).toDouble(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (book != null)
                Transform.translate(
                  offset: const Offset(-10, 0),
                  child: LearnIconButton(
                    icon: LucideIcons.arrowLeft,
                    size: 22,
                    label: 'Alle boeken',
                    onTap: () => setState(() => _book = null),
                  ),
                ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(book ?? 'Kies een hoofdstuk', style: AppTheme.h2),
                    Text(
                      book == null
                          ? 'Kies eerst een bijbelboek.'
                          : 'Bestudeer één hoofdstuk, zonder een hele studie te starten.',
                      style: AppTheme.meta,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: book == null
                ? _BookList(
                    studied: studied,
                    onPick: (name) => setState(() => _book = name),
                  )
                : _Chapters(
                    book: book,
                    read: (read[book] ?? const <int>[]).toSet(),
                    studied: studied[book] ?? const {},
                  ),
          ),
        ],
      ),
    );
  }
}

class _BookList extends StatelessWidget {
  const _BookList({required this.studied, required this.onPick});

  final Map<String, Set<int>> studied;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return ListView(
      children: [
        for (final (name, books) in [
          ('Oude Testament', BibleBooks.oldTestament),
          ('Nieuwe Testament', BibleBooks.newTestament),
        ]) ...[
          LearnEyebrow(name),
          for (final (i, book) in books.indexed) ...[
            if (i > 0) Divider(height: 1, thickness: 1, color: AppTheme.rule),
            Semantics(
              button: true,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: AppHaptics.tap(() => onPick(book)),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 46),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          book,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTheme.body.copyWith(
                            fontWeight: FontWeight.w600,
                            color: AppTheme.ink,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        studied[book]?.isNotEmpty ?? false
                            ? '${studied[book]!.length}/${BibleBooks.chaptersIn(book)}'
                            : '${BibleBooks.chaptersIn(book)}',
                        style: AppTheme.meta,
                      ),
                      const SizedBox(width: 8),
                      LucideIcon(
                        LucideIcons.chevronRight,
                        size: 18,
                        color: AppTheme.inkFaint,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: 16),
        ],
      ],
    );
  }
}

class _Chapters extends StatelessWidget {
  const _Chapters({
    required this.book,
    required this.read,
    required this.studied,
  });

  final String book;
  final Set<int> read;
  final Set<int> studied;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Column(
      children: [
        Expanded(
          child: GridView.builder(
            padding: const EdgeInsets.only(top: 2, bottom: 12),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
              mainAxisExtent: 42,
            ),
            itemCount: BibleBooks.chaptersIn(book),
            itemBuilder: (context, i) {
              final n = i + 1;
              final done = studied.contains(n);
              final seen = !done && read.contains(n);
              return Semantics(
                button: true,
                label:
                    '$book $n${done
                        ? ', bestudeerd'
                        : seen
                        ? ', gelezen'
                        : ''}',
                excludeSemantics: true,
                child: GestureDetector(
                  onTap: AppHaptics.tap(() {
                    final router = GoRouter.of(context);
                    Navigator.of(context).pop();
                    router.push(chapterStudyRoute(book, n));
                  }),
                  child: Container(
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: done ? AppTheme.lightTeal : null,
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(
                        color: done || seen
                            ? AppTheme.lightTeal
                            : AppTheme.rule,
                        width: seen ? 2 : 1,
                      ),
                    ),
                    child: done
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
                              color: seen
                                  ? AppTheme.tealStrong
                                  : AppTheme.inkSoft,
                            ),
                          ),
                  ),
                ),
              );
            },
          ),
        ),
        Divider(height: 1, thickness: 1, color: AppTheme.rule),
        const SizedBox(height: 12),
        Row(
          children: [
            _key('Gelezen', false),
            const SizedBox(width: 16),
            _key('Bestudeerd', true),
          ],
        ),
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
