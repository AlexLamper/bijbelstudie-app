import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter/material.dart';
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
/// Deliberately bare: how far along the reader is with one button to carry on,
/// a testament switch and a plain list of books per group. A row opens the
/// book's sheet with every chapter.
///
/// Read-only: every number comes from `/api/v1/dashboard`. Inside the tab
/// shell, so the bottom bar stays put.
class BibleProgressScreen extends ConsumerStatefulWidget {
  const BibleProgressScreen({super.key});

  @override
  ConsumerState<BibleProgressScreen> createState() => _BibleProgressScreenState();
}

class _BibleProgressScreenState extends ConsumerState<BibleProgressScreen> {
  /// Null until the reader picks one: the page opens on the testament the
  /// leeslint lies in.
  bool? _newTestament;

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
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Terug',
          onPressed: () => context.canPop() ? context.pop() : context.go('/dashboard'),
          icon: const Icon(Icons.arrow_back),
        ),
        title: const Text('Je boekenkast'),
      ),
      body: progress.when(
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
    );
  }

  Widget _content(BibleProgress p) {
    final next = ref.watch(nextChapterProvider);
    final byName = {for (final b in p.books) b.name: b};
    final allRead = p.chaptersRead >= p.chaptersTotal;
    final restart = NextChapter(book: BibleBooks.oldTestament.first, chapter: 1);
    final target = allRead || next == null ? restart : next;
    final newTestament =
        _newTestament ?? (allRead || next == null ? false : byName[next.book]!.isNewTestament);

    return LayoutBuilder(
      builder: (context, constraints) {
        // One column of at most 560, centred on a tablet.
        final side = math.max(16.0, (constraints.maxWidth - 560) / 2);

        return RefreshIndicator(
          color: AppTheme.teal,
          onRefresh: _refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(side, 14, side, 40),
            children: [
              ProgressSummary(
                progress: p,
                fresh: _fresh,
                actionLabel: allRead || next == null
                    ? 'Begin opnieuw bij ${restart.reference}'
                    : 'Lees ${next.reference}',
                onRead: () => _openChapter(target),
              ),
              if (p.books.any((b) => b.started && !b.completed)) ...[
                const SizedBox(height: 24),
                Text('Mee bezig', style: AppTheme.h3),
                const SizedBox(height: 12),
                RuleGrid(
                  children: [
                    for (final book in p.books.where((b) => b.started && !b.completed).take(4))
                      BookRow(book: book, onTap: () => _showBook(book, next)),
                  ],
                ),
              ],
              const SizedBox(height: 24),
              Text('Alle boeken', style: AppTheme.h3),
              const SizedBox(height: 4),
              Text('Tik op een boek om de hoofdstukken te zien.', style: AppTheme.meta),
              const SizedBox(height: 12),
              TestamentSwitch(
                newTestament: newTestament,
                onChanged: (value) {
                  AppHaptics.selection();
                  setState(() => _newTestament = value);
                },
              ),
              for (final group in BibleBookGroup.forTestament(newTestament: newTestament)) ...[
                BookGroupHeading(group.label),
                RuleGrid(
                  children: [
                    for (final name in group.books)
                      BookRow(book: byName[name]!, onTap: () => _showBook(byName[name]!, next)),
                  ],
                ),
              ],
            ],
          ),
        );
      },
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
