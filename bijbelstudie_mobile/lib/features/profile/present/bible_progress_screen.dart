import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/data/bible_books.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_widgets.dart';
import '../../../core/ui/lucide_icon.dart';
import '../../../core/ui/page_header.dart';
import '../../../core/ui/skeleton.dart';
import '../../auth/present/auth_controller.dart';
import '../../bible/present/bible_providers.dart';
import '../../dashboard/data/dashboard_models.dart';
import '../../dashboard/data/resume_link.dart';
import '../../dashboard/domain/bible_milestones.dart';
import '../../dashboard/present/dashboard_providers.dart';
import '../../learn/data/chapter_query.dart';
import '../../learn/data/learn_repository.dart';
import '../../learn/present/book_tiles.dart';
import '../../learn/present/study_banner_surface.dart';
import '../../study/present/study_pane_controller.dart';
import '../data/finished_books_store.dart';
import '../domain/bible_progress.dart';
import '../domain/bookcase.dart';
import 'bible_book_sheet.dart';
import '../../../i18n/i18n.dart';

/// Every book with the reader's progress, derived from `/dashboard`.
final bibleProgressProvider = Provider.autoDispose<AsyncValue<BibleProgress>>((ref) {
  return ref
      .watch(dashboardProvider)
      .whenData((data) => BibleProgress.fromReadChapters(data.readChapters));
});

/// Where the leeslint lies: the chapter the page's main button offers. Null
/// while `/dashboard` is still in flight, and once every chapter is read.
final nextChapterProvider = Provider.autoDispose<NextChapter?>((ref) {
  final data = ref.watch(dashboardProvider).value;
  final progress = ref.watch(bibleProgressProvider).value;
  if (data == null || progress == null) return null;
  final anchor = resumeAnchor(data);
  return nextUnreadChapter(
    progress: progress,
    book: anchor.book,
    chapter: anchor.chapter,
    version: anchor.version,
  );
});

/// One chapter to open, the way the page's main button and a book's sheet hand it
/// to the reader.
class NextChapter {
  const NextChapter({required this.book, required this.chapter, this.version});

  final String book;
  final int chapter;

  /// The translation to open it in; null keeps the reader's current one.
  final String? version;

  /// "Psalmen 91".
  String get reference => '$book $chapter';
}

/// Where the reader left off: the server's own resume answer when it points at
/// a chapter, else the last chapter read, else where a new reader starts.
///
/// Reuses `resumeTargetFor`, so this page and the "Verder waar je gebleven was"
/// card on Start read the same `resume` object the same way.
({String book, int chapter, String? version}) resumeAnchor(DashboardData data) {
  final href = data.resume?.primary.href;
  if (href != null) {
    final target = resumeTargetFor(href);
    if (target is ResumeChapter) {
      return (
        book: BibleBooks.toCanonical(target.book),
        chapter: target.chapter,
        version: target.version,
      );
    }
  }
  final last = data.lastRead;
  if (last != null) {
    return (
      book: BibleBooks.toCanonical(last.book),
      chapter: last.chapter,
      version: last.version,
    );
  }
  return (book: BibleBooks.startBook, chapter: 1, version: null);
}

/// The first chapter not yet read at or after [book] [chapter], walking the
/// canon forward and wrapping round to Genesis so the anchor book's earlier
/// chapters are offered too. Null once the whole Bible is read.
NextChapter? nextUnreadChapter({
  required BibleProgress progress,
  required String book,
  required int chapter,
  String? version,
}) {
  final byName = {for (final b in progress.books) b.name: b};
  final order = BibleBooks.all;
  final start = math.max(0, order.indexOf(book));

  // One extra step so the anchor book comes round again from chapter 1.
  for (var step = 0; step <= order.length; step++) {
    final name = order[(start + step) % order.length];
    final entry = byName[name];
    if (entry == null) continue;
    final from = step == 0 ? chapter.clamp(1, math.max(1, entry.chapters)).toInt() : 1;
    for (var n = from; n <= entry.chapters; n++) {
      if (!entry.isRead(n)) {
        return NextChapter(book: name, chapter: n, version: version);
      }
    }
  }
  return null;
}

/// "Je Bijbel" at `/profile/bijbel`, reached from the card of that name on
/// Start and the Bijbelboeken tile on Profiel.
///
/// The same tiles as the choice of a study, here with what has been read: how
/// far along the reader is with the way on, the books underway and all
/// sixty-six. A tap on a book opens its chapters, to read or to study.
///
/// Read-only: every number comes from `/api/v1/dashboard`. Inside the tab
/// shell, so the bottom bar stays put.
class BibleProgressScreen extends ConsumerStatefulWidget {
  const BibleProgressScreen({super.key});

  @override
  ConsumerState<BibleProgressScreen> createState() => _BibleProgressScreenState();
}

class _BibleProgressScreenState extends ConsumerState<BibleProgressScreen> {
  final _search = TextEditingController();

  /// 0 all, 1 the Old Testament, 2 the New.
  int _testament = 0;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool _checkedFinished = false;

  /// Books finished since the page was last seen on this device.
  List<String> _fresh = const [];

  /// Compares the finished books with the ones the page last showed and
  /// remembers the new set.
  Future<void> _checkFinished(BibleProgress progress) async {
    final userId = ref.read(authControllerProvider).value?.id;
    final before = await FinishedBooksStore.read(userId);
    if (!mounted) return;
    final now = {for (final b in progress.books) if (b.completed) b.name};
    if (before == null || !setEquals(before, now)) {
      unawaited(FinishedBooksStore.write(userId, now));
    }
    final fresh = newlyFinishedBooks(before: before, now: progress);
    if (fresh.isEmpty) return;
    AppHaptics.light();
    setState(() => _fresh = fresh);
  }

  void _openChapter(NextChapter target) {
    // Same hand-off as the dashboard's book map: pin the reader, show the
    // reader half of the split screen, go.
    ref.read(readerLocationProvider.notifier).openChapter(
          versionId: target.version,
          book: target.book,
          chapter: target.chapter,
        );
    ref.read(studyPaneProvider.notifier).showReader();
    context.go('/study');
  }

  Future<void> _showBook(BookProgress book, NextChapter? next) async {
    AppHaptics.selection();
    final isCurrent = next != null && next.book == book.name;
    await showShelfBookSheet(
      context,
      book: book,
      leeslint: isCurrent ? next.chapter : null,
      onRead: (chapter) => _openChapter(
        NextChapter(book: book.name, chapter: chapter, version: isCurrent ? next.version : null),
      ),
    );
  }

  Future<void> _refresh() async {
    ref.invalidate(dashboardProvider);
    try {
      await ref.read(dashboardProvider.future);
    } catch (_) {
      // The page shows the error state itself.
    }
  }

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final progress = ref.watch(bibleProgressProvider);
    if (progress.hasValue && !_checkedFinished) {
      _checkedFinished = true;
      unawaited(_checkFinished(progress.requireValue));
    }

    return Scaffold(
      backgroundColor: AppTheme.paper,
      body: Column(
        children: [
          PageHeader(
            title: tr('profile.bible_progress_screen.je-bijbel'),
            onBack: () => context.canPop() ? context.pop() : context.go('/dashboard'),
            surface: true,
            hairline: true,
            topInset: MediaQuery.paddingOf(context).top,
          ),
          Expanded(
            child: progress.when(
              loading: () => const BibleProgressSkeleton(),
              error: (_, __) => Center(
                child: SingleChildScrollView(
                  child: AppEmptyState(
                    icon: Icons.wifi_off_outlined,
                    title: tr('profile.bible_progress_screen.leesvoortgang-niet-geladen'),
                    description: tr('profile.bible_progress_screen.controleer-je-verbinding-en-probeer-het'),
                    action: SiteButton(
                      label: tr('profile.bible_progress_screen.opnieuw-proberen'),
                      expand: false,
                      onPressed: () => ref.invalidate(dashboardProvider),
                    ),
                  ),
                ),
              ),
              data: _content,
            ),
          ),
        ],
      ),
    );
  }

  BookTileData _tile(BookProgress book) => BookTileData(
        title: bookLabel(book.name),
        art: bookArt[canonIndex[book.name]!],
        line: book.completed
            ? tr('profile.bible_progress_screen.helemaal-gelezen')
            : book.started
                ? tr('profile.bible_progress_screen.van-gelezen', {'readCount': book.readCount, 'chapters': book.chapters})
                : '${book.chapters} ${book.chapters == 1 ? tr('profile.bible_progress_screen.hoofdstuk') : tr('profile.bible_progress_screen.hoofdstukken')}',
        share: book.readCount / math.max(1, book.chapters),
        complete: book.completed,
        spoken: tr('profile.bible_progress_screen.van-hoofdstukken-gelezen', {'book': book.name, 'uit': book.completed ? tr('profile.bible_progress_screen.uit') : '', 'readCount': book.readCount, 'chapters': book.chapters}),
      );

  Widget _content(BibleProgress p) {
    final next = ref.watch(nextChapterProvider);
    final allRead = p.chaptersRead >= p.chaptersTotal;
    final restart = NextChapter(book: BibleBooks.oldTestament.first, chapter: 1);
    final again = allRead || next == null;
    final target = again ? restart : next;

    final q = plainText(_search.text.trim());
    final hits = [
      for (final b in p.books)
        if ((plainText(b.name).contains(q) || plainText(bookLabel(b.name)).contains(q)) &&
            (_testament == 0 || b.isNewTestament == (_testament == 2)))
          b,
    ];
    final busy = [
      for (final b in p.books)
        if (b.started && !b.completed) b,
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        // One column of at most 560, centred on a tablet.
        final side = math.max(20.0, (constraints.maxWidth - 560) / 2);
        return RefreshIndicator(
          color: AppTheme.teal,
          onRefresh: _refresh,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              SliverPadding(
                padding: EdgeInsets.fromLTRB(side, 14, side, 0),
                sliver: SliverList.list(
                  children: [
                    _ProgressBanner(
                      progress: p,
                      image: ref.watch(learnStateProvider).value?.study?.image ?? '',
                      action: again
                          ? tr('profile.bible_progress_screen.begin-opnieuw-bij', {'reference': restart.reference})
                          : tr('profile.bible_progress_screen.lees', {'reference': target.reference}),
                      onTap: () => _openChapter(target),
                    ),
                    const SizedBox(height: StudyBannerSurface.edge),
                    if (_fresh.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          tr('profile.bible_progress_screen.nieuw-uit', {'fresh': joinBookNames(_fresh)}),
                          style: AppTheme.bodyStrong.copyWith(color: AppTheme.tealStrong),
                        ),
                      ),
                    ],
                    const SizedBox(height: 4),
                  ],
                ),
              ),
              PinnedHeaderSliver(
                child: Container(
                  color: AppTheme.paper,
                  padding: EdgeInsets.fromLTRB(side, 10, side, 10),
                  child: Column(
                    children: [
                      BookSearchField(
                        controller: _search,
                        onChanged: () => setState(() {}),
                        onSubmit: () {
                          if (q.isNotEmpty && hits.isNotEmpty) _showBook(hits.first, next);
                        },
                      ),
                      const SizedBox(height: 6),
                      BookSegments(
                        labels: [tr('profile.bible_progress_screen.alle'), tr('profile.bible_progress_screen.oude-testament'), tr('profile.bible_progress_screen.nieuwe-testament')],
                        selected: _testament,
                        onChanged: (i) => setState(() => _testament = i),
                      ),
                    ],
                  ),
                ),
              ),
              if (busy.isNotEmpty && q.isEmpty && _testament == 0)
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(side, 8, side, 0),
                  sliver: SliverList.list(
                    children: [
                      Text(tr('profile.bible_progress_screen.mee-bezig'), style: AppTheme.h2),
                      const SizedBox(height: 10),
                      BookPairs(
                        gap: 10,
                        children: [
                          for (final book in busy.take(4))
                            BookLeadTile(book: _tile(book), onTap: () => _showBook(book, next)),
                        ],
                      ),
                    ],
                  ),
                ),
              if (hits.isEmpty)
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(side, 32, side, 32),
                  sliver: SliverToBoxAdapter(
                    child: Text(
                      tr('profile.bible_progress_screen.niets-gevonden-probeer-de-naam-van'),
                      textAlign: TextAlign.center,
                      style: AppTheme.body,
                    ),
                  ),
                ),
              for (final (name, isNew) in [
                (tr('profile.bible_progress_screen.oude-testament'), false),
                (tr('profile.bible_progress_screen.nieuwe-testament'), true),
              ])
                if (hits.any((b) => b.isNewTestament == isNew))
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(side, 22, side, 0),
                    sliver: SliverList.list(
                      children: [
                        TestamentHeading(
                          name: name,
                          count: hits.where((b) => b.isNewTestament == isNew).length,
                        ),
                        for (final (group, from, to) in bookGroups)
                          if (hits.any((b) => b.isNewTestament == isNew && _in(b, from, to))) ...[
                            const SizedBox(height: 12),
                            BookGroupLine(group),
                            const SizedBox(height: 8),
                            BookPairs(
                              gap: 7,
                              children: [
                                for (final book in hits)
                                  if (_in(book, from, to))
                                    BookTile(
                                      book: _tile(book),
                                      onTap: () => _showBook(book, next),
                                    ),
                              ],
                            ),
                          ],
                      ],
                    ),
                  ),
              const SliverToBoxAdapter(child: SizedBox(height: 24)),
            ],
          ),
        );
      },
    );
  }

  static bool _in(BookProgress book, int from, int to) {
    final at = canonIndex[book.name]!;
    return at >= from && at <= to;
  }
}

/// How far along the whole Bible the reader is; a tap reads on.
class _ProgressBanner extends StatelessWidget {
  const _ProgressBanner({
    required this.progress,
    required this.image,
    required this.action,
    required this.onTap,
  });

  final BibleProgress progress;
  final String image;
  final String action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = progress;
    final read = tr('profile.bible_progress_screen.van-hoofdstukken', {'chaptersRead': formatShelfCount(p.chaptersRead), 'chaptersTotal': formatShelfCount(p.chaptersTotal)});
    final books = tr('profile.bible_progress_screen.van-boeken', {'booksCompleted': p.booksCompleted, 'booksTotal': p.booksTotal});
    return Semantics(
      button: true,
      label: tr('profile.bible_progress_screen.van-de-bijbel-gelezen-uit', {'percent': formatBiblePercent(p.percent), 'read': read, 'books': books, 'action': action}),
      excludeSemantics: true,
      child: StudyBannerSurface(
        image: image,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: AppHaptics.tap(onTap),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 13, 14, 13),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          read.toUpperCase(),
                          style: AppTheme.eyebrow.copyWith(height: 1.4, color: Colors.white),
                        ),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Text(
                              formatBiblePercent(p.percent),
                              style: AppTheme.h1.copyWith(
                                fontSize: 30,
                                letterSpacing: -.8,
                                height: 1.3,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                books,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTheme.meta.copyWith(
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFFCCFBF1),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(99),
                          child: LinearProgressIndicator(
                            value: p.chaptersRead / math.max(1, p.chaptersTotal),
                            minHeight: 8,
                            color: Colors.white,
                            backgroundColor: const Color(0x4DFFFFFF),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            const LucideIcon(
                              LucideIcons.bookOpen,
                              size: 17,
                              color: Colors.white,
                              strokeWidth: 2.2,
                            ),
                            const SizedBox(width: 7),
                            Flexible(
                              child: Text(
                                action,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTheme.body.copyWith(
                                  fontWeight: FontWeight.w700,
                                  height: 1.35,
                                  color: Colors.white,
                                ),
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
                    decoration: const BoxDecoration(color: Color(0x33FFFFFF), shape: BoxShape.circle),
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
    );
  }
}

/// The page's shape while `/dashboard` is still on its way.
class BibleProgressSkeleton extends StatelessWidget {
  const BibleProgressSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: tr('profile.bible_progress_screen.leesvoortgang-laden'),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 40),
        children: const [
          Skeleton(height: 190, radius: AppTheme.radiusLg),
          SizedBox(height: 16),
          Skeleton(height: 48, radius: AppTheme.radiusMd),
          SizedBox(height: 28),
          Skeleton(height: 250, radius: AppTheme.radiusLg),
        ],
      ),
    );
  }
}
