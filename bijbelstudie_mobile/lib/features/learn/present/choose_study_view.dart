import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/bible_books.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_button.dart';
import '../../../core/ui/app_widgets.dart';
import '../../../core/ui/lucide_icon.dart';
import '../../../core/ui/page_header.dart';
import '../../leerpad/data/leerpad_data.dart';
import '../../onboarding/present/tour_controller.dart';
import '../../studies/present/studies_providers.dart';
import '../data/chapter_query.dart';
import '../data/learn_models.dart';
import '../data/learn_repository.dart';
import 'book_tiles.dart';
import 'chapter_sheet.dart';
import 'learn_ui.dart';
import 'path_art/path_art_view.dart';
import 'study_banner_surface.dart';
import '../../../i18n/i18n.dart';

String _lessons(int n) => n == 1 ? tr('learn.choose_study_view.1-les') : tr('learn.choose_study_view.lessen', {'n': n});
String _chapters(_Book b) {
  final n = BibleBooks.chaptersIn(BibleBooks.all[b.position]);
  return '$n ${n == 1 ? tr('learn.choose_study_view.hoofdstuk') : tr('learn.choose_study_view.hoofdstukken')}';
}

/// A bible book as a study, with how far the reader is in it.
class _Book {
  _Book(this.study, this.position, int done)
    : done = done.clamp(0, study.lessonCount);

  final LearnStudyCard study;

  /// Its place in the Bible, from 0.
  final int position;
  final int done;

  String get title => bookLabel(study.shortName);
  String get art => bookArt[position];
  bool get old => position < 39;
  String get group =>
      bookGroups.firstWhere((g) => position >= g.$2 && position <= g.$3).$1;
  bool get complete => study.lessonCount > 0 && done == study.lessonCount;
  bool get busy => done > 0 && !complete;
  double get share => study.lessonCount == 0 ? 0 : done / study.lessonCount;
  String get lessons => _lessons(study.lessonCount);
  String get ready => tr('learn.choose_study_view.van-klaar', {'done': done, 'lessonCount': study.lessonCount});
  String get line => complete ? tr('learn.choose_study_view.klaar', {'lessons': lessons}) : (busy ? ready : lessons);

  /// As a book to follow, lesson by lesson.
  BookTileData asStudy({required bool now}) => BookTileData(
    title: title,
    art: art,
    line: line,
    share: share,
    complete: complete,
    spoken:
        '$title, ${done > 0 ? ready : lessons}'
        '${now ? tr('learn.choose_study_view.dit-boek-volg-je-nu') : ''}',
  );

  /// As a book to pick one chapter from.
  BookTileData get asChapters => BookTileData(
    title: title,
    art: art,
    line: _chapters(this),
    spoken: '$title, ${_chapters(this)}',
  );
}

/// "Wat wil je studeren?": a whole book for the path, or one chapter on its own.
///
/// For a book: the one being followed, four to begin with, and all sixty-six. A
/// tap on one tells about it first. For a chapter: the same books, and a tap
/// opens its chapters. The path stays where it is.
class ChooseStudyView extends ConsumerStatefulWidget {
  const ChooseStudyView({
    super.key,
    required this.suggestions,
    required this.following,
    required this.followingDone,
    required this.onBegin,
    this.onBack,
    this.single = false,
  });

  /// Opens on "Eén hoofdstuk".
  final bool single;

  /// What the server would start with; stands in for the list while that loads.
  final List<LearnStudyCard> suggestions;

  /// The book on the path now, and the lessons done in it.
  final LearnStudyCard? following;
  final int followingDone;

  /// False when choosing it did not work out.
  final Future<bool> Function(String studyId) onBegin;

  /// Back to the path, when one is already being followed.
  final VoidCallback? onBack;

  @override
  ConsumerState<ChooseStudyView> createState() => _ChooseStudyViewState();
}

class _ChooseStudyViewState extends ConsumerState<ChooseStudyView> {
  final _search = TextEditingController();

  /// 0 all, 1 the Old Testament, 2 the New.
  int _testament = 0;

  /// One chapter instead of a whole book.
  late bool _single = widget.single;

  /// The last place the guide asked for, once it has been followed.
  GuideLearnRequest? _guided;

  @override
  void initState() {
    super.initState();
    _tellGuide();
  }

  /// This screen is what Studie shows.
  void _tellGuide() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!mounted) return;
    ref.read(tourControllerProvider.notifier).signal(GuideSignal.choiceOpened);
  });

  void _setSingle(bool single) {
    setState(() => _single = single);
    if (!single) return;
    ref.read(tourControllerProvider.notifier).signal(GuideSignal.singleChosen);
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _clear() => setState(() {
    _search.clear();
    _testament = 0;
  });

  List<_Book> _all(List<LearnStudyCard> studies) {
    final lessons = ref.watch(serverStudyLessonsProvider).value ?? const {};
    final books = <_Book>[];
    for (final study in studies) {
      final position = BibleBooks.all.indexOf(
        BibleBooks.toCanonical(bookKey(study.shortName)),
      );
      if (position < 0) continue;
      books.add(
        _Book(
          study,
          position,
          // The path itself knows best how far its own book is.
          study.id == widget.following?.id
              ? widget.followingDone
              : lessons[study.id]?.length ?? 0,
        ),
      );
    }
    return books..sort((a, b) => a.position.compareTo(b.position));
  }

  Future<void> _open(_Book book) => showForGuide<void>(
    context,
    opened: GuideSignal.bookSheetOpened,
    closed: GuideSignal.bookSheetClosed,
    show: () => showLearnSheet<void>(
      context,
      label: book.title,
      builder: (_) => _BookSheet(
        book: book,
        following: widget.following,
        onBegin: () async {
          if (book.study.id == widget.following?.id && widget.onBack != null) {
            widget.onBack!();
            return true;
          }
          return widget.onBegin(book.study.id);
        },
      ),
    ),
  );

  void _tap(_Book book) => _single
      ? showChapterSheet(context, position: book.position)
      : _open(book);

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final asked = ref.watch(guideLearnRequestProvider);
    if (asked != null && !identical(asked, _guided)) {
      _guided = asked;
      _single = asked.single;
      // Asked for the path and still here: there is no path yet.
      _tellGuide();
    }
    final loaded = ref.watch(learnStudiesProvider);
    final books = _all(loaded.value ?? widget.suggestions);
    final now = widget.following == null
        ? null
        : books.where((b) => b.study.id == widget.following!.id).firstOrNull;

    // "openbaring 7" is a chapter in both modes, and its book below it.
    final exact = chaptersFor(_search.text);
    final typed = plainText(_search.text.trim());
    final q = exact.isEmpty
        ? typed
        : typed.replaceFirst(RegExp(r'\.?\s*\d+$'), '');
    // A book by its name first; without one, what it is about counts.
    var hits = books
        .where((b) => plainText(b.study.title).contains(q) || plainText(b.title).contains(q))
        .toList();
    if (q.isNotEmpty && hits.isEmpty) {
      hits = books.where((b) => plainText(b.study.search).contains(q)).toList();
    }
    hits = [
      for (final b in hits)
        if (_testament == 0 || b.old == (_testament == 1)) b,
    ];
    if (exact.isNotEmpty) {
      final found = {for (final c in exact) c.position};
      hits = books.where((b) => found.contains(b.position)).toList();
    }
    final lead = [
      for (final id in leerpadLeading)
        ?books.where((b) => b.study.id == id).firstOrNull,
    ];
    final waiting = !loaded.hasValue;

    return Column(
      children: [
        PageHeader(
          title: widget.onBack == null ? tr('learn.choose_study_view.studie') : tr('learn.choose_study_view.wat-wil-je-studeren'),
          onBack: widget.onBack,
          surface: true,
          hairline: true,
          topInset: MediaQuery.paddingOf(context).top,
        ),
        Expanded(
          child: CustomScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                sliver: SliverList.list(
                  children: [
                    if (widget.onBack == null) ...[
                      Text(tr('learn.choose_study_view.wat-wil-je-studeren'), style: AppTheme.h1),
                      const SizedBox(height: 12),
                    ],
                    _KindSwitch(
                      single: _single,
                      onChanged: _setSingle,
                    ),
                    if (!_single && now != null && widget.onBack != null) ...[
                      const SizedBox(height: 14),
                      _Following(book: now, onTap: widget.onBack!),
                      const SizedBox(height: StudyBannerSurface.edge),
                    ],
                    const SizedBox(height: 6),
                  ],
                ),
              ),
              PinnedHeaderSliver(child: _filters(hits)),
              if (exact.isNotEmpty)
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
                  sliver: SliverList.list(
                    children: [
                      for (final (i, chapter) in exact.indexed) ...[
                        if (i > 0) const SizedBox(height: 8),
                        _ChapterHit(
                          chapter: chapter,
                          onTap: () => showChapterCard(context, chapter),
                        ),
                      ],
                    ],
                  ),
                ),
              if (!_single && lead.isNotEmpty && q.isEmpty && _testament == 0)
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                  sliver: SliverList.list(
                    children: [
                      Text(tr('learn.choose_study_view.goed-om-mee-te-beginnen'), style: AppTheme.h2),
                      const SizedBox(height: 10),
                      BookPairs(
                        gap: 10,
                        children: [
                          for (final b in lead)
                            BookLeadTile(
                              book: b.asStudy(now: b == now),
                              onTap: () => _open(b),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              if (waiting)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 32, 20, 32),
                    child: loaded.hasError
                        ? Column(
                            children: [
                              Text(
                                tr('learn.choose_study_view.de-bijbelboeken-laden-niet-controleer-je'),
                                textAlign: TextAlign.center,
                                style: AppTheme.body,
                              ),
                              const SizedBox(height: 12),
                              LearnButton(
                                label: tr('learn.choose_study_view.opnieuw-proberen'),
                                kind: LearnBtnKind.secondary,
                                size: AppButtonSize.small,
                                expand: false,
                                onPressed: () =>
                                    ref.invalidate(learnStudiesProvider),
                              ),
                            ],
                          )
                        : const AppLoader(),
                  ),
                )
              else if (hits.isEmpty && exact.isEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 32, 20, 32),
                    child: Column(
                      children: [
                        const ArtPicture('lamp', size: 112),
                        const SizedBox(height: 12),
                        Text(
                          tr('learn.choose_study_view.niets-gevonden-probeer-de-naam-van'),
                          textAlign: TextAlign.center,
                          style: AppTheme.body,
                        ),
                        const SizedBox(height: 12),
                        LearnButton(
                          label: tr('learn.choose_study_view.laat-alle-bijbelboeken-zien'),
                          kind: LearnBtnKind.secondary,
                          size: AppButtonSize.small,
                          expand: false,
                          onPressed: _clear,
                        ),
                      ],
                    ),
                  ),
                )
              else
                for (final (name, old) in [
                  (tr('learn.choose_study_view.oude-testament'), true),
                  (tr('learn.choose_study_view.nieuwe-testament'), false),
                ])
                  if (hits.any((b) => b.old == old))
                    _testamentSliver(
                      name,
                      hits.where((b) => b.old == old).toList(),
                      now,
                    ),
              const SliverToBoxAdapter(child: SizedBox(height: 16)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _filters(List<_Book> hits) => Container(
    color: AppTheme.paper,
    padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
    child: Column(
      children: [
        BookSearchField(
          controller: _search,
          hint: _single ? tr('learn.choose_study_view.bijvoorbeeld-openbaring-7') : tr('learn.choose_study_view.zoek-een-bijbelboek'),
          onChanged: () => setState(() {}),
          onSubmit: () {
            final chapter = chaptersFor(_search.text).firstOrNull;
            if (chapter != null) {
              showChapterCard(context, chapter);
            } else if (_search.text.trim().isNotEmpty && hits.isNotEmpty) {
              _tap(hits.first);
            }
          },
        ),
        const SizedBox(height: 6),
        BookSegments(
          labels: [tr('learn.choose_study_view.alle'), tr('learn.choose_study_view.oude-testament'), tr('learn.choose_study_view.nieuwe-testament')],
          selected: _testament,
          onChanged: (i) => setState(() => _testament = i),
        ),
      ],
    ),
  );

  Widget _testamentSliver(String name, List<_Book> books, _Book? now) =>
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 0),
        sliver: SliverList.list(
          children: [
            TestamentHeading(name: name, count: books.length),
            for (final (group, from, to) in bookGroups)
              if (books.any((b) => b.position >= from && b.position <= to)) ...[
                const SizedBox(height: 12),
                BookGroupLine(group),
                const SizedBox(height: 8),
                BookPairs(
                  gap: 7,
                  children: [
                    for (final b in books)
                      if (b.position >= from && b.position <= to)
                        _anchored(
                          b.position == 0 ? TourAnchorIds.learnGenesis : null,
                          BookTile(
                            book: _single
                                ? b.asChapters
                                : b.asStudy(now: b == now),
                            onTap: () => _tap(b),
                          ),
                        ),
                  ],
                ),
              ],
          ],
        ),
      );
}

/// Something the guide can point at, when it has an [id].
Widget _anchored(String? id, Widget child) =>
    id == null ? child : TourAnchor(id: id, child: child);

/// "Heel boek" or "Eén hoofdstuk".
class _KindSwitch extends StatelessWidget {
  const _KindSwitch({required this.single, required this.onChanged});

  final bool single;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return BookPairs(
      gap: 10,
      children: [
        for (final (value, icon, title, text) in [
          (false, LucideIcons.library, tr('learn.choose_study_view.heel-boek'), tr('learn.choose_study_view.les-voor-les-op-je-pad')),
          (
            true,
            LucideIcons.fileText,
            tr('learn.choose_study_view.een-hoofdstuk'),
            tr('learn.choose_study_view.los-je-pad-blijft-staan'),
          ),
        ])
          _anchored(
            value ? TourAnchorIds.learnSingle : null,
            AppTile(
              selected: single == value,
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
              onTap: () => onChanged(value),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      LucideIcon(icon, size: 20, color: AppTheme.tealStrong),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(title, style: AppTheme.h3),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(text, style: AppTheme.small),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// A chapter found by its number.
class _ChapterHit extends StatelessWidget {
  const _ChapterHit({required this.chapter, required this.onTap});

  final StudyChapter chapter;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return AppTile(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      onTap: onTap,
      child: Row(
        children: [
          ArtPicture(
            bookArt[chapter.position],
            size: 48,
            ground: false,
            still: true,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(refLabel(chapter.reference), style: AppTheme.h3),
                if (chapter.title.isNotEmpty)
                  Text(chapter.title, style: AppTheme.meta),
              ],
            ),
          ),
          LucideIcon(
            LucideIcons.chevronRight,
            size: 18,
            color: AppTheme.inkFaint,
          ),
        ],
      ),
    );
  }
}

/// "Dit boek volg je nu", over its photo: the way back to the path.
class _Following extends StatelessWidget {
  const _Following({required this.book, required this.onTap});

  final _Book book;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: tr('learn.choose_study_view.volg-je-nu-terug-naar-je', {'book': book.title, 'ready': book.ready}),
      excludeSemantics: true,
      child: StudyBannerSurface(
        image: book.study.image,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: AppHaptics.tap(onTap),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 104),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 14, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            tr('learn.choose_study_view.dit-boek-volg-je-nu-2'),
                            style: AppTheme.eyebrow.copyWith(
                              height: 1.4,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            book.title,
                            style: AppTheme.h2.copyWith(
                              height: 1.3,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(99),
                                  child: LinearProgressIndicator(
                                    value: book.share,
                                    minHeight: 8,
                                    color: Colors.white,
                                    backgroundColor: const Color(0x4DFFFFFF),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Text(
                                book.ready,
                                style: AppTheme.meta.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 14),
                    Container(
                      width: 32,
                      height: 32,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(
                        color: Color(0x33FFFFFF),
                        shape: BoxShape.circle,
                      ),
                      child: const LucideIcon(
                        LucideIcons.chevronRight,
                        size: 18,
                        color: Colors.white,
                        strokeWidth: 2.6,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// What a book is about, before it goes on the path.
class _BookSheet extends StatefulWidget {
  const _BookSheet({
    required this.book,
    required this.following,
    required this.onBegin,
  });

  final _Book book;
  final LearnStudyCard? following;
  final Future<bool> Function() onBegin;

  @override
  State<_BookSheet> createState() => _BookSheetState();
}

class _BookSheetState extends State<_BookSheet> {
  bool _busy = false;
  bool _failed = false;

  Future<void> _begin() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _failed = false;
    });
    final navigator = Navigator.of(context);
    final done = await widget.onBegin();
    if (!mounted) return;
    if (done) {
      navigator.pop();
    } else {
      setState(() {
        _busy = false;
        _failed = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final book = widget.book;
    final study = book.study;
    final now = study.id == widget.following?.id;
    final count = study.lessonCount;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(child: ArtPicture(book.art, size: 124)),
        const SizedBox(height: 8),
        LearnEyebrow(
          tr('learn.choose_study_view.testament', {'nieuwe': book.old ? tr('learn.choose_study_view.oude') : tr('learn.choose_study_view.nieuwe'), 'group': book.group}),
          center: true,
        ),
        const SizedBox(height: 2),
        Text(book.title, textAlign: TextAlign.center, style: AppTheme.h1),
        const SizedBox(height: 2),
        Text(
          tr('learn.choose_study_view.min-per-les', {'lessons': book.lessons, 'avgMinutes': study.avgMinutes}),
          textAlign: TextAlign.center,
          style: AppTheme.meta,
        ),
        if (study.description.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(
            study.description,
            textAlign: TextAlign.center,
            style: AppTheme.body,
          ),
        ],
        const SizedBox(height: 16),
        if (book.done > 0) ...[
          Row(
            children: [
              Expanded(child: SiteProgressBar(value: book.share, height: 12)),
              const SizedBox(width: 12),
              Text(
                book.ready,
                style: AppTheme.meta.copyWith(fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 16),
        ],
        if (study.firstLessons.isNotEmpty) ...[
          Text(
            count > 3
                ? tr('learn.choose_study_view.de-eerste-lessen')
                : count == 1
                ? tr('learn.choose_study_view.de-les')
                : tr('learn.choose_study_view.de-lessen'),
            style: AppTheme.h3,
          ),
          const SizedBox(height: 2),
          for (final (i, title) in study.firstLessons.indexed) ...[
            if (i > 0) Divider(height: 1, thickness: 1, color: AppTheme.rule),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 9),
              child: Row(
                children: [
                  Container(
                    width: 24,
                    height: 24,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppTheme.tealTint,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      '${i + 1}',
                      style: AppTheme.small.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppTheme.tealStrong,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.body.copyWith(color: AppTheme.ink),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text('${book.title} ${i + 1}', style: AppTheme.small),
                ],
              ),
            ),
          ],
        ],
        if (_failed) ...[
          const SizedBox(height: 10),
          Semantics(
            liveRegion: true,
            child: Text(
              tr('learn.choose_study_view.kiezen-is-niet-gelukt-probeer-het'),
              textAlign: TextAlign.center,
              style: AppTheme.meta.copyWith(color: AppTheme.danger),
            ),
          ),
        ],
        const SizedBox(height: 14),
        LearnButton(
          label: tr('learn.choose_study_view.met', {'begin': book.busy ? tr('learn.choose_study_view.verder') : tr('learn.choose_study_view.begin'), 'book': book.title}),
          trailing: Icons.arrow_forward_rounded,
          onPressed: _busy ? null : _begin,
        ),
        const SizedBox(height: 4),
        TourAnchor(
          id: TourAnchorIds.learnBookChapters,
          child: LearnButton(
            label: tr('learn.choose_study_view.kies-een-hoofdstuk'),
            kind: LearnBtnKind.text,
            size: AppButtonSize.medium,
            onPressed: () {
              final navigator = Navigator.of(context);
              final outside = navigator.context;
              navigator.pop();
              showChapterSheet(outside, position: book.position);
            },
          ),
        ),
        const SizedBox(height: 2),
        Text(
          now
              ? tr('learn.choose_study_view.dit-boek-volg-je-nu-3')
              : tr('learn.choose_study_view.wisselen-kan-altijd-je-voortgang-blijft', {'following': widget.following == null ? '' : tr('learn.choose_study_view.je-volgt-nu', {'shortName': widget.following!.shortName})}),
          textAlign: TextAlign.center,
          style: AppTheme.small,
        ),
      ],
    );
  }
}
