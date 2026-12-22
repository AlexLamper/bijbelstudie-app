import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderAbstractViewport;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/data/bible_books.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_widgets.dart';
import '../../../core/ui/skeleton.dart';
import '../../auth/present/auth_controller.dart';
import '../../bible/present/bible_providers.dart';
import '../../dashboard/data/dashboard_models.dart';
import '../../dashboard/data/resume_link.dart';
import '../../dashboard/present/dashboard_providers.dart';
import '../../study/present/study_pane_controller.dart';
import '../data/finished_books_store.dart';
import '../domain/bible_progress.dart';
import '../domain/bookcase.dart';
import 'bible_book_groups.dart';
import 'bible_book_sheet.dart';
import 'bible_progress_widgets.dart';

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

/// "Je boekenkast" at `/profile/bijbel`, reached from the "Je Bijbel" card on
/// Start and the Bijbelboeken tile on Profiel.
///
/// Top to bottom: how far along the reader is with one button to carry on, the
/// other books underway, then the 66 books as tiles per testament and group
/// (with a status filter), and the next milestones. A tile opens the book's
/// sheet with every chapter.
///
/// Read-only: every number comes from `/api/v1/dashboard`. Inside the tab
/// shell, so the bottom bar stays put.
class BibleProgressScreen extends ConsumerStatefulWidget {
  const BibleProgressScreen({super.key});

  @override
  ConsumerState<BibleProgressScreen> createState() => _BibleProgressScreenState();
}

class _BibleProgressScreenState extends ConsumerState<BibleProgressScreen> {
  final _scroll = ScrollController();

  /// Sits just above the pinned filters, so switching can scroll back to them.
  final _filtersAnchor = GlobalKey();

  /// Null until the reader picks one: the page opens on the testament the
  /// leeslint lies in.
  bool? _newTestament;
  BookFilter _filter = BookFilter.all;

  bool _checkedFinished = false;

  /// Books finished since the page was last seen on this device.
  List<String> _fresh = const [];

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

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

  /// Applies a testament or filter change. A reader who is down in the list is
  /// brought back to the top of the new one.
  void _select(VoidCallback change) {
    AppHaptics.selection();
    final box = _filtersAnchor.currentContext?.findRenderObject();
    if (box != null && box.attached && _scroll.hasClients) {
      final top = RenderAbstractViewport.of(box).getOffsetToReveal(box, 0).offset;
      if (_scroll.offset > top) _scroll.jumpTo(top);
    }
    setState(change);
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
          _Header(subtitle: progress.hasValue ? shelfSummary(progress.requireValue) : null),
          Expanded(
            child: progress.when(
              loading: () => const BibleProgressSkeleton(),
              error: (_, __) => Center(
                child: SingleChildScrollView(
                  child: AppEmptyState(
                    icon: Icons.wifi_off_outlined,
                    title: 'Leesvoortgang niet geladen',
                    description: 'Controleer je verbinding en probeer het opnieuw.',
                    action: SiteButton(
                      label: 'Opnieuw proberen',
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

  Widget _content(BibleProgress p) {
    final data = ref.watch(dashboardProvider).value;
    final next = ref.watch(nextChapterProvider);
    final byName = {for (final b in p.books) b.name: b};
    final current = next == null ? null : byName[next.book];
    final allRead = p.chaptersRead >= p.chaptersTotal;
    final restart = NextChapter(book: BibleBooks.oldTestament.first, chapter: 1);
    final others = readingTable(p, current: next?.book)
        .where((b) => b.name != next?.book)
        .toList(growable: false);
    final steps = ladderSteps(
      chaptersRead: p.chaptersRead,
      chaptersTotal: p.chaptersTotal,
      booksStarted: p.booksStarted,
      streak: ref.watch(currentStreakProvider)?.streak ?? data?.streak ?? 0,
    );
    final newTestament = _newTestament ?? current?.isNewTestament ?? false;
    final groups = [
      for (final group in BibleBookGroup.forTestament(newTestament: newTestament))
        (
          group: group,
          books: [for (final name in group.books) byName[name]!],
        ),
    ];
    final visible = [
      for (final g in groups)
        if (g.books.any(_filter.matches)) g,
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        // One column of at most 640, centred on a tablet.
        final side = math.max(16.0, (constraints.maxWidth - 640) / 2);
        final inset = EdgeInsets.symmetric(horizontal: side);

        return RefreshIndicator(
          color: AppTheme.teal,
          onRefresh: _refresh,
          child: CustomScrollView(
            controller: _scroll,
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverPadding(
                padding: inset.copyWith(top: 16),
                sliver: SliverList.list(
                  children: [
                    if (_fresh.isNotEmpty) ...[
                      FreshBooksBanner(names: _fresh),
                      const SizedBox(height: 12),
                    ],
                    ProgressHero(
                      progress: p,
                      current: allRead ? null : current,
                      chapter: allRead ? null : next?.chapter,
                      actionLabel: allRead || next == null
                          ? 'Begin opnieuw bij ${restart.reference}'
                          : 'Lees ${next.reference}',
                      onRead: () => _openChapter(allRead || next == null ? restart : next),
                      onShowBook: allRead || current == null ? null : () => _showBook(current, next),
                    ),
                    if (others.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      AlsoReading(books: others, onTap: (book) => _showBook(book, next)),
                    ],
                  ],
                ),
              ),
              SliverToBoxAdapter(child: SizedBox(key: _filtersAnchor, height: 8)),
              SliverMainAxisGroup(
                slivers: [
                  PinnedHeaderSliver(
                    child: BookFilters(
                      horizontalPadding: side,
                      books: p.books,
                      newTestament: newTestament,
                      filter: _filter,
                      onTestament: (value) => _select(() => _newTestament = value),
                      onFilter: (value) => _select(() => _filter = value),
                    ),
                  ),
                  SliverPadding(
                    padding: inset,
                    sliver: SliverList.list(
                      children: [
                        if (visible.isEmpty)
                          NoBooksInFilter(
                            filter: _filter,
                            onShowAll: () => _select(() => _filter = BookFilter.all),
                          )
                        else
                          for (final g in visible)
                            BookGroupSection(
                              key: ValueKey(g.group.label),
                              label: g.group.label,
                              books: g.books,
                              filter: _filter,
                              current: allRead ? null : next?.book,
                              onTap: (book) => _showBook(book, next),
                            ),
                      ],
                    ),
                  ),
                ],
              ),
              SliverPadding(
                padding: inset.copyWith(top: 28, bottom: 32),
                sliver: SliverToBoxAdapter(
                  child: steps.isEmpty ? const SizedBox.shrink() : Milestones(steps: steps),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Back arrow, title and the shelf summary, in the style of `PageHeader`.
class _Header extends StatelessWidget {
  const _Header({required this.subtitle});

  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surface,
        border: Border(bottom: BorderSide(color: AppTheme.rule)),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(6, 8, 20, 8),
          child: Row(
            children: [
              IconButton(
                tooltip: 'Terug',
                onPressed: () => context.canPop() ? context.pop() : context.go('/dashboard'),
                icon: Icon(Icons.arrow_back, size: 22, color: AppTheme.ink),
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        'Je boekenkast',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.displaySmall,
                      ),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.caption.copyWith(fontSize: 12.5),
                      ),
                  ],
                ),
              ),
            ],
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
      label: 'Leesvoortgang laden',
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          const Skeleton(height: 210, radius: 18),
          const SizedBox(height: 20),
          const Skeleton(height: 46, radius: 12),
          const SizedBox(height: 24),
          for (var i = 0; i < 3; i++) ...[
            const Row(
              children: [
                Expanded(child: Skeleton(height: 84, radius: 14)),
                SizedBox(width: 10),
                Expanded(child: Skeleton(height: 84, radius: 14)),
                SizedBox(width: 10),
                Expanded(child: Skeleton(height: 84, radius: 14)),
              ],
            ),
            const SizedBox(height: 14),
          ],
        ],
      ),
    );
  }
}
