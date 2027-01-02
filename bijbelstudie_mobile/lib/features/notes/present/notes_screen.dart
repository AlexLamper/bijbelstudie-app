import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_widgets.dart';
import '../../../core/ui/page_header.dart';
import '../../../core/ui/skeleton.dart';
import '../../../core/ui/timed_snack_bar.dart';
import '../../bible/present/bible_providers.dart';
import '../../dashboard/present/dashboard_providers.dart';
import '../../onboarding/present/tour_controller.dart';
import '../data/notes_repository.dart';
import '../domain/note_models.dart';
import 'note_row.dart';
import 'notes_providers.dart';
import 'sync_rejection_notice.dart';
import 'verse_action_sheet.dart';
import '../../../core/ui/haptics.dart';
import '../../../core/ui/lucide_icon.dart';
import '../../../core/ui/press_down.dart';
import '../../../core/ui/pressable.dart';
import 'note_art.dart';
import '../../../i18n/i18n.dart';

/// Everything the reader has written down, as a list they can scan.
///
/// Rows rather than cards, and no date headings: a note is three short lines,
/// and wrapping each one in a bordered card on a grey page turned a page of
/// text into a page of boxes. One hairline between rows is enough separation,
/// and it gives every note the full width to be read in.
class NotesScreen extends ConsumerStatefulWidget {
  const NotesScreen({super.key});

  @override
  ConsumerState<NotesScreen> createState() => _NotesScreenState();
}

class _NotesScreenState extends ConsumerState<NotesScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController = TabController(
    length: 3,
    vsync: this,
    initialIndex: _takePendingTab()?.index ?? 0,
  );

  /// Reads [pendingNotesTabProvider] and clears it after this frame - a
  /// provider cannot be written while the tree is building.
  NotesTab? _takePendingTab() {
    final tab = ref.read(pendingNotesTabProvider);
    if (tab != null) {
      final pending = ref.read(pendingNotesTabProvider.notifier);
      WidgetsBinding.instance.addPostFrameCallback((_) => pending.set(null));
    }
    return tab;
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  /// A note on the chapter the reader last had open, with no verse attached -
  /// which the model already allows and [showAddNoteDialog] already writes.
  Future<void> _addLooseNote() async {
    final location = ref.read(readerLocationProvider);
    await showAddNoteDialog(
      context: context,
      ref: ref,
      book: location.book,
      chapter: location.chapter,
      translation: location.versionId,
    );
  }

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    // A note queued offline can be refused by /sync on a flush the reader
    // never awaited - the free note limit, most of all. This is the screen the
    // note would otherwise vanish from, so the notice belongs here.
    listenForSyncRejections(context, ref);

    return Scaffold(
      backgroundColor: AppTheme.surface,
      floatingActionButton: _NewNoteButton(onTap: _addLooseNote),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _Header(controller: _tabController),
            Expanded(
              child: Material(
                color: AppTheme.paper,
                child: TabBarView(
                  controller: _tabController,
                  children: const [
                    _NotesTab(),
                    _HighlightsTab(),
                    _BookmarksTab(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The shared [PageHeader] title row with the counts on the right, and the
/// three tabs underneath.
class _Header extends ConsumerWidget {
  const _Header({required this.controller});

  final TabController controller;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    AppTheme.dependOn(context);
    final notes = ref.watch(notesListProvider).value?.length ?? 0;
    final highlights = ref.watch(highlightsListProvider).value?.length ?? 0;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        PageHeader(
          title: tr('notes.notes_screen.notities'),
          meta: '${_plural(notes, tr('notes.notes_screen.notitie'), tr('notes.notes_screen.notities-2'))} · '
              '${_plural(highlights, tr('notes.notes_screen.markering'), tr('notes.notes_screen.markeringen'))}',
          bottomPadding: 12,
        ),
        TourAnchor(
          id: TourAnchorIds.notesTabs,
          child: _Tabs(controller: controller),
        ),
      ],
    );
  }

  static String _plural(int count, String one, String many) =>
      '$count ${count == 1 ? one : many}';
}

/// The three lists as equal tabs; the green line follows the swipe.
class _Tabs extends StatelessWidget {
  const _Tabs({required this.controller});

  final TabController controller;

  static final _labels = [tr('notes.notes_screen.notities'), tr('notes.notes_screen.markeringen-2'), tr('notes.notes_screen.bladwijzers')];

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final animation = controller.animation!;
    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: AppTheme.rule)),
      ),
      child: AnimatedBuilder(
        animation: animation,
        builder: (context, _) {
          final at = animation.value;
          return Stack(
            children: [
              Row(
                children: [
                  for (var i = 0; i < _labels.length; i++)
                    Expanded(
                      child: Semantics(
                        button: true,
                        selected: at.round() == i,
                        child: InkWell(
                          onTap: () => controller.animateTo(i),
                          child: SizedBox(
                            height: 48,
                            child: Center(
                              child: Text(
                                _labels[i],
                                maxLines: 1,
                                style: AppTheme.bodyStrong.copyWith(
                                  fontSize: 14.5,
                                  fontWeight: at.round() == i
                                      ? FontWeight.w700
                                      : FontWeight.w600,
                                  color: at.round() == i
                                      ? AppTheme.tealStrong
                                      : AppTheme.inkMuted,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              Positioned.fill(
                top: null,
                child: Align(
                  alignment: Alignment(at - 1, 0),
                  child: const FractionallySizedBox(
                    widthFactor: 1 / 3,
                    child: SizedBox(
                      height: 3,
                      child: ColoredBox(color: AppTheme.lightTeal),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// The round green plus on its edge (`.node`).
class _NewNoteButton extends StatelessWidget {
  const _NewNoteButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppTheme.radiusPill);
    return Tooltip(
      message: tr('notes.notes_screen.nieuwe-notitie'),
      child: Semantics(
        button: true,
        label: tr('notes.notes_screen.nieuwe-notitie'),
        child: PressDown(
          depth: 6,
          radius: radius,
          edge: AppTheme.tealEdge,
          onTap: AppHaptics.tap(onTap),
          child: Container(
            width: 56,
            height: 56,
            decoration: const BoxDecoration(
              color: AppTheme.lightTeal,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: const LucideIcon(
              LucideIcons.plus,
              size: 26,
              color: Colors.white,
              strokeWidth: 2.4,
            ),
          ),
        ),
      ),
    );
  }
}

class _NotesTab extends ConsumerWidget {
  const _NotesTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notesAsync = ref.watch(notesListProvider);

    return _Refreshable(
      child: notesAsync.when(
        loading: () => const SkeletonList(),
        error: (_, _) => const _Fill(child: _LoadError()),
        data: (notes) {
          if (notes.isEmpty) {
            return _Fill(
              child: ArtState(
                art: 'letter',
                title: tr('notes.notes_screen.nog-geen-notities'),
                description:
                    tr('notes.notes_screen.houd-een-vers-ingedrukt-in-de'),
              ),
            );
          }
          final sorted = [...notes]
            ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
          return ListView.builder(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 96),
            itemCount: sorted.length,
            itemBuilder: (context, index) => NoteRow(note: sorted[index]),
          );
        },
      ),
    );
  }
}

class _HighlightsTab extends ConsumerWidget {
  const _HighlightsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final highlightsAsync = ref.watch(highlightsListProvider);

    return _Refreshable(
      child: highlightsAsync.when(
        loading: () => const SkeletonList(),
        error: (_, _) => const _Fill(child: _LoadError()),
        data: (highlights) {
          if (highlights.isEmpty) {
            return _Fill(
              child: ArtState(
                art: 'wisdom',
                title: tr('notes.notes_screen.nog-geen-markeringen'),
                description: tr('notes.notes_screen.houd-een-vers-ingedrukt-en-kies'),
              ),
            );
          }
          final sorted = [...highlights]
            ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
          return ListView.builder(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 96),
            itemCount: sorted.length,
            itemBuilder: (context, index) => NoteRow(note: sorted[index]),
          );
        },
      ),
    );
  }
}

class _BookmarksTab extends ConsumerWidget {
  const _BookmarksTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    AppTheme.dependOn(context);
    final bookmarksAsync = ref.watch(bookmarksProvider);

    return _Refreshable(
      child: bookmarksAsync.when(
        loading: () => const SkeletonList(),
        error: (_, _) => const _Fill(child: _LoadError()),
        data: (bookmarks) {
          if (bookmarks.isEmpty) {
            return _Fill(
              child: ArtState(
                art: 'tent',
                title: tr('notes.notes_screen.nog-geen-bladwijzers'),
                description: tr('notes.notes_screen.bewaar-een-vers-om-er-later'),
              ),
            );
          }
          return ListView.builder(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 96),
            itemCount: bookmarks.length,
            itemBuilder: (context, index) {
              final bookmark = bookmarks[index];
              return NoteListRow(
                onMenu: () => _handleMenu(context, ref, bookmark),
                onTap: () {
                  ref
                      .read(readerLocationProvider.notifier)
                      .openChapter(
                        versionId: bookmark.version,
                        book: bookmark.book,
                        chapter: bookmark.chapter,
                      );
                  context.go('/read');
                },
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    NoteMetaLine(
                      reference: refLabel(bookmark.reference),
                      date: dutchRelativeDate(bookmark.updatedAt),
                    ),
                    if (bookmark.label != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        bookmark.label!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.body.copyWith(color: AppTheme.ink),
                      ),
                    ],
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _handleMenu(
    BuildContext context,
    WidgetRef ref,
    Bookmark bookmark,
  ) async {
    final picked = await showNoteRowMenu(context, canShare: true);
    if (picked == null || !context.mounted) return;

    if (picked == NoteRowAction.share) {
      // Bookmark carries no verseText/noteText of its own - label is the
      // verse excerpt _addBookmark saved at creation time, so it doubles as
      // the quoted text when there is one.
      final label = bookmark.label?.trim();
      final text = (label == null || label.isEmpty)
          ? refLabel(bookmark.reference)
          : '$label\n\n${refLabel(bookmark.reference)}';
      await shareRowText(context, text: text, subject: refLabel(bookmark.reference));
      return;
    }

    final confirmed = await confirmNoteDelete(
      context,
      title: tr('notes.notes_screen.bladwijzer-verwijderen'),
      message:
          tr('notes.notes_screen.weet-je-zeker-dat-je-de', {'reference': bookmark.reference}),
    );
    if (!confirmed || !context.mounted) return;

    // Captured before the delete invalidates the list and this row is gone -
    // by the time "Ongedaan maken" is tapped, ref (tied to this row) would
    // already be disposed, but the container and messenger outlive the row.
    final container = ProviderScope.containerOf(context, listen: false);
    final messenger = ScaffoldMessenger.of(context);

    try {
      await ref.read(notesRepositoryProvider).deleteBookmark(bookmark.id);
      ref.invalidate(bookmarksProvider);
      await Haptics.selectionClick();
      showTimedSnackBar(
        messenger,
        SnackBar(
          content: Text(tr('notes.notes_screen.bladwijzer-verwijderd')),
          duration: kActionSnackBarDuration,
          action: SnackBarAction(
            label: tr('notes.notes_screen.ongedaan-maken'),
            onPressed: () async {
              try {
                // A fresh id: the server tombstoned the old one on delete and
                // answers 409 to anything that tries to bring it back.
                await container
                    .read(notesRepositoryProvider)
                    .saveBookmark(
                      Bookmark(
                        id: newClientId(),
                        book: bookmark.book,
                        chapter: bookmark.chapter,
                        verse: bookmark.verse,
                        version: bookmark.version,
                        label: bookmark.label,
                        updatedAt: DateTime.now(),
                      ),
                    );
                container.invalidate(bookmarksProvider);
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

/// Pull to refresh, from any of the three tabs.
///
/// All three lists are fetched again, not just the visible one: the header
/// counts read two of them, and a reader who pulls expects the whole screen to
/// be current. Offline edits are pushed first so the fresh lists include them.
/// A failed request keeps the list already on screen.
class _Refreshable extends ConsumerWidget {
  const _Refreshable({required this.child});

  final Widget child;

  Future<void> _refresh(WidgetRef ref) async {
    Future<void> quiet(Future<Object?> request) async {
      try {
        await request;
      } catch (_) {}
    }

    await quiet(ref.read(notesRepositoryProvider).flushPendingChanges());
    await Future.wait<void>([
      quiet(ref.refresh(notesListProvider.future)),
      quiet(ref.refresh(highlightsListProvider.future)),
      quiet(ref.refresh(bookmarksProvider.future)),
    ]);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    AppTheme.dependOn(context);
    return RefreshIndicator(
      color: AppTheme.teal,
      backgroundColor: AppTheme.paperRaised,
      onRefresh: () => _refresh(ref),
      child: child,
    );
  }
}

/// A non-scrolling state - empty, or failed to load - made scrollable at full
/// height, so it can be pulled down like the list it stands in for.
class _Fill extends StatelessWidget {
  const _Fill({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: Center(child: child),
        ),
      ),
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError();

  @override
  Widget build(BuildContext context) {
    return ArtState(
      art: 'boat',
      asleep: true,
      title: tr('notes.notes_screen.niet-geladen'),
      description: tr('notes.notes_screen.controleer-je-verbinding-en-probeer-het'),
    );
  }
}
