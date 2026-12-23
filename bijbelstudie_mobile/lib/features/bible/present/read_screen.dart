import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/config/preview_config.dart';
import '../../../core/notifications/notification_scheduler.dart';
import '../../../core/notifications/permission_moment.dart';
import '../../../core/notifications/retention_store.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_widgets.dart';
import '../../../core/ui/lazy_scroll.dart';
import '../../../core/ui/lucide_icon.dart';
import '../../../core/ui/press_down.dart';
import '../../../core/ui/skeleton.dart';
import '../../commentary/present/commentary_jump.dart';
import '../../dashboard/data/dashboard_repository.dart';
import '../../learn/present/path_art/path_art_view.dart';
import '../../notes/data/notes_repository.dart';
import '../../notes/domain/note_models.dart';
import '../../notes/present/notes_providers.dart';
import '../../notes/present/sync_rejection_notice.dart';
import '../../onboarding/present/tour_controller.dart';
import '../../settings/data/reading_settings.dart';
import '../../study/domain/chapter_study_models.dart';
import '../domain/bible_models.dart';
import '../domain/copy_policy.dart';
import '../domain/version_catalog.dart';
import 'bible_providers.dart';
import 'reader_chrome.dart';
import 'reader_header.dart';
import 'reader_kit.dart';
import 'reader_more_menu.dart';
import 'reader_settings_sheet.dart';
import 'source_picker_sheet.dart';
import 'verse_sheet.dart';
import '../../../core/ui/haptics.dart';

/// Set by [DailyVerseCard] immediately before it navigates here, naming the
/// verse this screen should scroll to and briefly highlight once its chapter
/// has rendered - instead of always landing at the top of the chapter.
///
/// Consumed (reset to null) the moment it is acted on, so a later chapter
/// change (next-chapter button, book picker) never re-triggers it.
final pendingVerseAnchorProvider = NotifierProvider<PendingVerseAnchor, int?>(
  PendingVerseAnchor.new,
);

class PendingVerseAnchor extends Notifier<int?> {
  @override
  int? build() => null;

  void set(int? verse) => state = verse;
}

/// The reader. Everything else in the app exists to get someone here.
class ReadScreen extends ConsumerStatefulWidget {
  const ReadScreen({super.key, this.embedded = false});

  /// True when mounted inside `/studie`, where the Bijbel/Studie switch in
  /// the header only flips panes instead of navigating.
  final bool embedded;

  @override
  ConsumerState<ReadScreen> createState() => _ReadScreenState();
}

class _ReadScreenState extends ConsumerState<ReadScreen> {
  final ScrollController _scrollController = ScrollController();
  Timer? _positionDebounce;
  String? _restoredFor;
  String? _recordedFor;

  /// One [GlobalKey] per verse number in the chapter currently on screen, so
  /// [_scrollToPendingVerse] can find its target's [BuildContext]. Cleared
  /// whenever the chapter changes - verse numbers repeat between chapters and
  /// a [GlobalKey] must never be attached to more than one live element.
  final Map<int, GlobalKey> _verseKeys = {};
  String? _verseKeysFor;

  /// The verse [_scrollToPendingVerse] most recently landed on, while its
  /// highlight is still fading. Null the rest of the time.
  int? _pulsingVerse;
  Timer? _pulseTimer;

  /// The verse whose sheet is open: it stays marked in the text behind it.
  int? _openVerse;

  /// True between [_scrollToPendingVerse] accepting an anchor and the frame in
  /// which it clears it, so the anchor is acted on once however many times
  /// build runs in between.
  bool _consumingAnchor = false;

  GlobalKey _verseKey(String locationKey, int number) {
    if (_verseKeysFor != locationKey) {
      _verseKeys.clear();
      _verseKeysFor = locationKey;
    }
    return _verseKeys.putIfAbsent(number, () => GlobalKey());
  }

  /// Scrolled distance in one direction since the chrome last changed. The
  /// bars only move once it passes [_chromeDeadzone], so a few pixels of
  /// jitter, a bounce, or a fingertip wobble cannot flicker them.
  double _scrollAccum = 0;
  static const double _chromeDeadzone = 28;

  /// Below this the chapter is barely taller than the screen and hiding the
  /// chrome would only cost the reader their navigation.
  static const double _chromeMinExtent = 160;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);

    // The reader always opens with its chrome. Doing it on mount rather than
    // on teardown keeps the provider write out of the dispose path, where
    // notifying listeners would land in the middle of a build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _setChromeVisible(true);
    });
  }

  @override
  void dispose() {
    _positionDebounce?.cancel();
    _pulseTimer?.cancel();
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  /// "Verder lezen" needs the scroll offset, but writing it on every frame
  /// would mean hundreds of requests per chapter, so it is debounced.
  void _onScroll() {
    _positionDebounce?.cancel();
    _positionDebounce = Timer(const Duration(seconds: 2), _persistPosition);
  }

  void _setChromeVisible(bool visible) {
    _scrollAccum = 0;
    ref.read(readerChromeVisibleProvider.notifier).setVisible(visible);
  }

  /// Hides the top bar and the shell's tab bar while the reader scrolls down
  /// through the chapter, and gives them straight back on the way up.
  bool _onScrollNotification(ScrollNotification notification) {
    if (notification.depth != 0) return false;
    final metrics = notification.metrics;
    if (metrics.axis != Axis.vertical) return false;

    if (notification is ScrollEndNotification) {
      _publishTopVerse(metrics.pixels);
      // Resting at either end of the chapter always shows the chrome: there is
      // nothing left to read into, and the user needs a way onward.
      if (metrics.pixels <= metrics.minScrollExtent + 4 ||
          metrics.pixels >= metrics.maxScrollExtent - 4) {
        _setChromeVisible(true);
      }
      return false;
    }

    if (notification is! ScrollUpdateNotification) return false;

    if (metrics.maxScrollExtent < _chromeMinExtent) {
      _setChromeVisible(true);
      return false;
    }

    // At the very top, or bouncing past either end: never a deliberate move.
    if (metrics.pixels <= metrics.minScrollExtent + 4) {
      _setChromeVisible(true);
      return false;
    }
    if (metrics.pixels > metrics.maxScrollExtent) return false;

    final delta = notification.scrollDelta ?? 0;
    if (delta == 0) return false;
    // A change of direction starts the deadzone over.
    if (delta.isNegative != _scrollAccum.isNegative) _scrollAccum = 0;
    _scrollAccum += delta;

    if (_scrollAccum > _chromeDeadzone) {
      _setChromeVisible(false);
    } else if (_scrollAccum < -_chromeDeadzone) {
      _setChromeVisible(true);
    }
    return false;
  }

  /// Tells [readerTopVerseProvider] which verse is at the top of the text, so
  /// switching to Studie can line the commentary up with it. Runs when a
  /// scroll comes to rest, never per frame.
  void _publishTopVerse(double pixels) {
    final location = ref.read(readerLocationProvider);
    final locationKey =
        '${location.versionId}/${location.book}/${location.chapter}';
    if (_verseKeysFor != locationKey) return;

    final numbers = _verseKeys.keys.toList()..sort();
    for (final number in numbers) {
      final box = _verseKeys[number]?.currentContext?.findRenderObject();
      if (box is! RenderBox || !box.attached || !box.hasSize) continue;
      final viewport = RenderAbstractViewport.maybeOf(box);
      if (viewport == null) continue;
      final top = viewport.getOffsetToReveal(box, 0).offset;
      // The first verse with more than a sliver of it still below the top edge.
      if (top + box.size.height > pixels + 12) {
        ref
            .read(readerTopVerseProvider.notifier)
            .set(ChapterVerse(location.book, location.chapter, number));
        return;
      }
    }
  }

  void _persistPosition() {
    if (!mounted || !_scrollController.hasClients) return;
    final max = _scrollController.position.maxScrollExtent;
    final progress = max <= 0
        ? 0.0
        : (_scrollController.offset / max).clamp(0.0, 1.0);
    final location = ref.read(readerLocationProvider);

    unawaited(
      ref
          .read(notesRepositoryProvider)
          .recordReadingPosition(
            version: location.versionId,
            book: location.book,
            chapter: location.chapter,
            scrollProgress: progress,
          )
          .catchError((_) {
            // Offline: the position is not worth surfacing an error for.
          }),
    );
  }

  /// Tells the server the chapter was opened, once per chapter.
  ///
  /// `/reading-history` only carries the scroll offset. `POST /last-read` is
  /// what fills `readChapters` (the 66-book map), writes a `ReadingSession`
  /// (the weekly bars) and moves `lastReadChapter` (the "ga verder" card), so
  /// without this call the whole dashboard stays empty for anyone who only
  /// ever uses the app. It deliberately does *not* touch the streak: that is
  /// earned by finishing the day's task, not by opening a chapter.
  ///
  /// It fires from the rendered chapter on purpose: this is what claims the
  /// chapter as read. Remembering the position is a separate job and belongs to
  /// [ReaderLocationController], which writes it the moment the user navigates,
  /// whether or not the text ever arrives.
  void _recordChapterOpen(ReaderLocation location) {
    // Preview runs on canned data; it must never write a chapter onto whatever
    // account happens to be signed in.
    if (PreviewConfig.enabled) return;

    final key = '${location.versionId}/${location.book}/${location.chapter}';
    if (_recordedFor == key) return;
    _recordedFor = key;

    // This runs from `build` and the call below touches a provider, so the work
    // waits until the frame is done.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      unawaited(
        ref
            .read(dashboardRepositoryProvider)
            .recordRead(
              version: location.versionId,
              book: location.book,
              chapter: location.chapter,
            ),
      );

      // A recorded chapter read is a "completion" for retention purposes
      // (RETENTION_PLAN §2) - mirror it locally and re-derive the ladder so a
      // reminder for today is cancelled.
      unawaited(
        ref.read(retentionStoreProvider.notifier).markCompleted().then((_) {
          if (!mounted) return;
          // Throttled: paging through chapters records one read after another,
          // and each would otherwise refetch the schedule.
          ref.read(notificationReschedulerProvider).requestReschedule(throttle: true);
          // The reader who never opens a study still earns the ask here
          // (`AVATAR_NOTIFICATIONS_PLAN.md` §7). Both moments are no-ops
          // until they are earned, and the ask is only ever spent once.
          unawaited(maybeAskAfterReading(context, ref));
        }, onError: (_) {}),
      );
    });
  }

  /// Puts the reader back where they stopped inside the chapter.
  ///
  /// [positions] is fetched over the network, so on the first frames after this
  /// screen mounts it is usually still in flight. Marking the chapter done then
  /// would spend the single attempt this mount gets and leave anyone who tabs
  /// away and back at the top of the chapter, so the key is only recorded once
  /// there is an answer to act on.
  void _restoreScrollIfNeeded(
    ReaderLocation location,
    List<ReadingPosition>? positions,
  ) {
    if (positions == null) return;

    final key = '${location.versionId}/${location.book}/${location.chapter}';
    if (_restoredFor == key) return;
    _restoredFor = key;

    final match = positions.where(
      (p) =>
          p.version == location.versionId &&
          p.book == location.book &&
          p.chapter == location.chapter,
    );
    final progress = match.isEmpty ? 0.0 : match.first.scrollProgress;
    if (progress <= 0.01) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      final max = _scrollController.position.maxScrollExtent;
      if (max > 0) _scrollController.jumpTo(max * progress);
    });
  }

  /// Scrolls to the verse [pendingVerseAnchorProvider] names and briefly
  /// highlights it, once the chapter it belongs to has rendered - whether the
  /// chapter came from the sqflite cache or the network, since both arrive
  /// through the same `chapterAsync.data` branch this is called from.
  ///
  /// Takes priority over [_restoreScrollIfNeeded]: an explicit verse target and
  /// a remembered scroll fraction would otherwise fight over the same
  /// controller, so this also marks the chapter as already restored.
  void _scrollToPendingVerse(ReaderLocation location, ChapterContent chapter) {
    final verseNumber = ref.read(pendingVerseAnchorProvider);
    if (verseNumber == null) return;
    if (!chapter.verses.any((v) => v.number == verseNumber)) return;
    // Called from inside build, and the anchor is watched there, so a second
    // build before the frame ends would start this over.
    if (_consumingAnchor) return;
    _consumingAnchor = true;

    final key = '${location.versionId}/${location.book}/${location.chapter}';
    _restoredFor = key;

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      // Cleared here rather than above: this runs during build, where writing
      // to a provider this widget also watches is a modify-during-build and
      // Riverpod throws. The frame has ended by the time this fires.
      _consumingAnchor = false;
      if (!mounted) return;
      ref.read(pendingVerseAnchorProvider.notifier).set(null);
      final index = chapter.verses.indexWhere((v) => v.number == verseNumber);
      // `ensureVisible` alone needs the verse's row to be built, and the list
      // only builds rows near the viewport - so a far verse (Psalm 119:150
      // from the top) used to find no context and silently go nowhere.
      final landed = await scrollToLazyItem(
        controller: _scrollController,
        index: index,
        itemCount: chapter.verses.length,
        contextFor: (i) => _verseKeys[chapter.verses[i].number]?.currentContext,
        alignment: 0.2,
        animate: !(MediaQuery.maybeDisableAnimationsOf(context) ?? false),
        duration: const Duration(milliseconds: 420),
      );
      if (!mounted || !landed) return;
      setState(() => _pulsingVerse = verseNumber);
      _pulseTimer?.cancel();
      _pulseTimer = Timer(const Duration(milliseconds: 1300), () {
        if (mounted) setState(() => _pulsingVerse = null);
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final location = ref.watch(readerLocationProvider);
    // Notes are written here, and a note queued offline is refused by /sync on
    // a later flush nobody awaited. See `sync_rejection_notice.dart`.
    listenForSyncRejections(context, ref);

    // Nothing is painted until the stored location is known. Opening on Genesis
    // 1 and swapping it out a moment later is the reset being fixed here, and a
    // faster version of it would still be one.
    if (!location.restored) {
      return Scaffold(
        backgroundColor: AppTheme.surface,
        body: const SafeArea(child: ReaderSkeleton()),
      );
    }

    final settings = ref.watch(readingSettingsProvider);
    final chapterAsync = ref.watch(chapterContentProvider(location.ref));
    final chaptersAsync = ref.watch(
      bibleChaptersProvider(BookRef(location.versionId, location.book)),
    );
    // Watched, not read: the offset arrives after the chapter does, and
    // _restoreScrollIfNeeded needs a rebuild to act on it.
    final positions = ref.watch(readingHistoryProvider).value;

    final chromeVisible = ref.watch(readerChromeVisibleProvider);
    // The tab bar carries the bottom inset while it is there; once it slides
    // away the reader has to carry it itself, in step, or the chapter nav ends
    // up under the home indicator. Read from the view, not the context: the
    // shell Scaffold has a bottomNavigationBar, so it strips the bottom padding
    // from its body even while that bar is collapsed - the context says 0 and
    // on Android 15+ edge-to-edge the nav row sat under the system buttons.
    final bottomInset = MediaQueryData.fromView(
      View.of(context),
    ).padding.bottom;
    // Reduced motion: the padding snaps, exactly as the bars themselves do.
    final chromeDuration =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false
        ? Duration.zero
        : ReaderChromeReveal.duration;

    return Scaffold(
      backgroundColor: AppTheme.surface,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // Inside `/studie` the screen above owns this row for both panes.
            // Standalone `/read` IS the bible, so it never reads
            // `studyPaneProvider` here - see ReaderTitleBar.embedded.
            if (!widget.embedded)
              ColoredBox(
                color: AppTheme.surface,
                child: AnimatedPadding(
                  duration: chromeDuration,
                  curve: Curves.easeOutCubic,
                  padding: EdgeInsets.fromLTRB(16, 6, 16, chromeVisible ? 0 : 10),
                  child: const ReaderTitleBar(showMaterials: false, embedded: false),
                ),
              ),
            ReaderChromeReveal(
              visible: chromeVisible,
              axisAlignment: -1,
              child: TourAnchor(
                id: TourAnchorIds.readerBar,
                child: _ReaderBar(location: location),
              ),
            ),
            RuleLine(color: AppTheme.rule),
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: NotificationListener<ScrollNotification>(
                      onNotification: _onScrollNotification,
                      child: TourAnchor(
                        id: TourAnchorIds.readerText,
                        child: chapterAsync.when(
                          loading: () => const ReaderSkeleton(),
                          error: (error, _) => ReaderChapterError(error: error),
                          data: (chapter) {
                            _recordChapterOpen(location);
                            // Watched, not read: the chapter-marks sheet sets this
                            // while this same screen is already on the target
                            // chapter, so a rebuild has to come from the provider
                            // itself rather than from a fresh navigation.
                            if (ref.watch(pendingVerseAnchorProvider) != null) {
                              _scrollToPendingVerse(location, chapter);
                            } else {
                              _restoreScrollIfNeeded(location, positions);
                            }
                            final locationKey =
                                '${location.versionId}/${location.book}/${location.chapter}';
                            // Keyed per chapter so the next chapter starts with
                            // a fresh subtree.
                            return ReaderChapterBody(
                              key: ValueKey(locationKey),
                              chapter: chapter,
                              book: location.book,
                              chapterNumber: location.chapter,
                              settings: settings,
                              scrollController: _scrollController,
                              onVerseLongPress: (verse) =>
                                  _openVerseActions(chapter, verse),
                              verseKey: (number) => _verseKey(locationKey, number),
                              pulsingVerse: _pulsingVerse,
                              openVerse: _openVerse,
                              bottomPadding: 84,
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    // Measured so the background-music pill can float above it.
                    child: ReaderPagerMeasure(
                      onHeight: (height) {
                        if (mounted) {
                          ref.read(readerPagerHeightProvider.notifier).set(height);
                        }
                      },
                      child: AnimatedPadding(
                        duration: chromeDuration,
                        curve: Curves.easeOutCubic,
                        padding: EdgeInsets.only(bottom: chromeVisible ? 0 : bottomInset),
                        child: ReaderChromeReveal(
                          visible: chromeVisible,
                          axisAlignment: 1,
                          child: _ChapterArrows(
                            chapters: chaptersAsync.value ?? const [],
                            current: location.chapter,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openVerseActions(ChapterContent chapter, Verse verse) async {
    await Haptics.selectionClick();
    if (!mounted) return;
    setState(() => _openVerse = verse.number);
    try {
      await showVerseSheet(
        context: context,
        ref: ref,
        chapter: chapter,
        verse: verse,
        // Inside `/studie` the sheet only flips the pane; the standalone reader
        // has no commentary beside it and has to go there.
        onOpenCommentary: widget.embedded ? null : () => context.push('/study'),
      );
    } finally {
      if (mounted) setState(() => _openVerse = null);
    }
  }
}

/// The tool row under the title: which translation, then search, display and
/// "meer" ([ReaderMoreButton]).
class _ReaderBar extends ConsumerWidget {
  const _ReaderBar({required this.location});

  final ReaderLocation location;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    AppTheme.dependOn(context);
    final versions =
        ref.watch(bibleVersionsProvider).value ?? const <BibleSource>[];
    final version = versions
        .where((v) => v.id == location.versionId)
        .firstOrNull;

    // A translation can leave the app between releases - Luther 1912 was
    // dropped from the mobile allowlist - and the id the reader last used is
    // stored on the device. Without this, such a device opens on "Niet
    // beschikbaar in de app" every launch and stays there until the reader
    // works out that the answer is hidden behind the translation pill. Falling
    // back to the first translation the server does offer costs nothing when
    // the stored one is still valid, because then `version` is not null.
    if (versions.isNotEmpty && version == null) {
      // Captured now: a post-frame callback must not reach back through `ref`,
      // which is unsafe the moment this widget is gone.
      final controller = ref.read(readerLocationProvider.notifier);
      final fallback = versions.first.id;
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => controller.applyPreferredVersion(fallback),
      );
    }

    final versionName = version?.name ?? location.versionId;

    return ColoredBox(
      color: AppTheme.surface,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: SizedBox(
          height: 52,
          child: Row(
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: ReaderPickerButton(
                    height: 34,
                    code: VersionCatalog.shortCodeFor(
                      id: location.versionId,
                      name: versionName,
                    ),
                    label: versionName,
                    semanticLabel: 'Vertaling: $versionName. Vertaling kiezen',
                    onTap: () => showVersionPickerSheet(context, ref),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              // Shifted as one group, so the last glyph and not its box ends
              // near the edge the switch above it ends on.
              Transform.translate(
                offset: const Offset(8, 0),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ReaderIconButton(
                      icon: LucideIcons.search,
                      tooltip: 'Zoeken in de Bijbel',
                      onTap: () => context.push(
                        '/search?book=${Uri.encodeComponent(location.book)}',
                      ),
                    ),
                    ReaderIconButton.glyph(
                      glyph: 'Aa',
                      tooltip: 'Weergave',
                      onTap: () => showReaderSettingsSheet(context, ref),
                    ),
                    ReaderMoreButton(
                      location: location,
                      child: SizedBox(
                        width: ReaderIconButton.width,
                        height: ReaderIconButton.height,
                        child: Center(
                          child: LucideIcon(
                            LucideIcons.ellipsis,
                            size: 21,
                            color: AppTheme.inkMuted,
                          ),
                        ),
                      ),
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

/// The text of one chapter: verses, then the study link and attribution.
class ReaderChapterBody extends StatelessWidget {
  const ReaderChapterBody({
    super.key,
    required this.chapter,
    required this.book,
    required this.chapterNumber,
    required this.settings,
    this.scrollController,
    required this.onVerseLongPress,
    this.verseKey,
    this.pulsingVerse,
    this.openVerse,
    this.showStudyLink = true,
    this.bottomPadding = 48,
  });

  final ChapterContent chapter;

  /// The chapter as the reader names it - highlights and note markers are
  /// keyed on it.
  final String book;
  final int chapterNumber;
  final ReadingSettings settings;
  final ScrollController? scrollController;
  final void Function(Verse verse) onVerseLongPress;

  /// A stable [GlobalKey] for a verse number, used to scroll it into view.
  final GlobalKey Function(int verseNumber)? verseKey;

  /// The verse [_scrollToPendingVerse] just landed on, or null.
  final int? pulsingVerse;

  /// The verse whose sheet is open, or null.
  final int? openVerse;

  /// Room under the last line, for whatever floats over the text there.
  final double bottomPadding;

  /// "Bestudeer dit hoofdstuk" under the text; off in the plan reader, whose
  /// way onward is its own button.
  final bool showStudyLink;

  @override
  Widget build(BuildContext context) {
    // Dynamic Type: the OS text-size setting scales the reader on top of the
    // user's in-app choice, capped so the layout cannot break outright.
    final textScale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.6);
    final fontSize = settings.fontSize.points * textScale;

    return ListView(
      controller: scrollController,
      padding: EdgeInsets.fromLTRB(16, 14, 16, bottomPadding),
      children: [
        if (chapter.fromCache) ...[
          const _OfflineNotice(),
          const SizedBox(height: 16),
        ],
        for (final (index, verse) in chapter.verses.indexed)
          _anchorFirst(
            index == 0,
            _VerseRow(
              key: verseKey?.call(verse.number),
              book: book,
              chapter: chapterNumber,
              verse: verse,
              fontSize: fontSize,
              settings: settings,
              onLongPress: () => onVerseLongPress(verse),
              pulse: verse.number == pulsingVerse,
              open: verse.number == openVerse,
            ),
          ),
        // The end of the chapter is the natural moment to go deeper into it.
        if (showStudyLink && canStudyChapter(chapter.book))
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 20, 4, 20),
            child: Column(
              children: [
                ArtPicture(chapterDrawing(book, chapterNumber), size: 128),
                const SizedBox(height: 12),
                ReaderButton(
                  label: 'Bestudeer dit hoofdstuk',
                  icon: LucideIcons.graduationCap,
                  onPressed: () =>
                      context.push(chapterStudyRoute(chapter.book, chapter.chapter)),
                ),
              ],
            ),
          )
        else
          const SizedBox(height: 24),
        const RuleLine(),
        const SizedBox(height: 12),
        Text(chapter.attribution, style: AppTheme.small),
        // Said once, under the chapter, beside the notice it belongs with -
        // not as a dialog over the text a reader is trying to read. The verse
        // sheet's Kopiëren row is what it points at.
        if (chapter.copyRestricted) ...[
          const SizedBox(height: 6),
          Text(copyRestrictedNotice, style: AppTheme.small),
        ],
      ],
    );
  }
}

/// The onboarding guide's hand presses on the first verse. The anchor adds
/// nothing to the row itself.
Widget _anchorFirst(bool first, Widget row) =>
    first ? TourAnchor(id: TourAnchorIds.firstVerse, child: row) : row;

class _VerseRow extends ConsumerWidget {
  const _VerseRow({
    super.key,
    required this.book,
    required this.chapter,
    required this.verse,
    required this.fontSize,
    required this.settings,
    required this.onLongPress,
    this.pulse = false,
    this.open = false,
  });

  final String book;
  final int chapter;
  final Verse verse;
  final double fontSize;
  final ReadingSettings settings;
  final VoidCallback onLongPress;

  /// True for one verse, right after the reader has scrolled to it from the
  /// daily-verse card: draws a brief, fading tint so it also reads as the
  /// target rather than just where the scroll happened to stop.
  final bool pulse;

  /// Its sheet is open: marked for as long as that lasts.
  final bool open;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final highlights = ref.watch(highlightIndexProvider);
    final key = VerseKey(book, chapter, verse.number);
    final highlight = highlights[key];
    final noteMarkers = ref.watch(
      chapterNoteMarkersProvider(ChapterKey(book, chapter)),
    );
    final hasNote = noteMarkers.contains(verse.number);

    Widget body = Padding(
      padding: const EdgeInsets.fromLTRB(4, 2, 4, 2),
      child: _VerseText(
        number: settings.showVerseNumbers ? verse.number : null,
        text: verse.text,
        style: TextStyle(
          fontFamily: settings.fontFamily.fontName,
          fontSize: fontSize,
          height: settings.lineHeight.factor,
          letterSpacing: settings.letterSpacing.points,
          color: AppTheme.readerInk,
          // Marked and open at once: the mark stays, a line says which one.
          decoration: open && highlight != null ? TextDecoration.underline : null,
          decorationColor: AppTheme.teal,
          decorationThickness: 2,
        ),
        numberColor: highlight == null ? AppTheme.tealStrong : AppTheme.inkSoft,
        mark: highlight != null
            ? AppTheme.highlight(highlight.name)
            : open
            ? AppTheme.tealTint
            : null,
        noteMarker: !hasNote
            ? null
            : Semantics(
                button: true,
                label: 'Notitie bij dit vers bekijken',
                child: GestureDetector(
                  onTap: onLongPress,
                  behavior: HitTestBehavior.opaque,
                  child: SizedBox(
                    width: _VerseText.markerWidth,
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: LucideIcon(
                        LucideIcons.notebookPen,
                        size: 16,
                        color: AppTheme.teal,
                      ),
                    ),
                  ),
                ),
              ),
      ),
    );

    if (pulse) {
      // Independent of the persisted highlight above: this is a transient
      // "you are here" cue, not a saved marking, so it fades to nothing.
      body = TweenAnimationBuilder<double>(
        tween: Tween(begin: 1, end: 0),
        duration: const Duration(milliseconds: 1200),
        curve: Curves.easeOut,
        builder: (context, t, child) => DecoratedBox(
          decoration: BoxDecoration(
            color: AppTheme.teal.withValues(alpha: 0.22 * t),
            borderRadius: BorderRadius.circular(AppTheme.radiusSm),
          ),
          child: child,
        ),
        child: body,
      );
    }

    return Semantics(
      label: hasNote
          ? 'Vers ${verse.number}. ${verse.text} Heeft een notitie.'
          : 'Vers ${verse.number}. ${verse.text}',
      button: true,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppTheme.radiusSm),
          onTap: onLongPress,
          onLongPress: onLongPress,
          child: body,
        ),
      ),
    );
  }
}

/// The words of one verse: the number, then the text with its [mark] behind it
/// line by line, and the note marker floating at the right of the first line.
class _VerseText extends StatelessWidget {
  const _VerseText({
    required this.number,
    required this.text,
    required this.style,
    required this.numberColor,
    required this.mark,
    required this.noteMarker,
  });

  static const double markerWidth = 24;

  final int? number;
  final String text;
  final TextStyle style;
  final Color numberColor;
  final Color? mark;
  final Widget? noteMarker;

  TextSpan _span(String words) => TextSpan(
    style: style,
    children: [
      if (number != null)
        TextSpan(
          text: '$number',
          style: TextStyle(
            fontFamily: AppTheme.sansFontName,
            fontSize: math.max(11, style.fontSize! * 0.66),
            fontWeight: FontWeight.w700,
            letterSpacing: 0,
            color: numberColor,
            decoration: TextDecoration.none,
          ),
        ),
      // 8px between the number and the words, whatever the text size.
      if (number != null)
        const TextSpan(
          text: ' ',
          style: TextStyle(
            fontFamily: AppTheme.sansFontName,
            fontSize: 11,
            letterSpacing: 5,
            decoration: TextDecoration.none,
          ),
        ),
      TextSpan(text: words),
    ],
  );

  /// Where the words start in the paragraph.
  int get _start => number == null ? 0 : '$number '.length;

  Widget _paragraph(BuildContext context, String words) => _LineMarks(
    color: mark,
    start: _start,
    child: RichText(
      text: _span(words),
      textScaler: MediaQuery.textScalerOf(context),
    ),
  );

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final marker = noteMarker;
    if (marker == null) {
      return SizedBox(width: double.infinity, child: _paragraph(context, text));
    }
    return LayoutBuilder(
      builder: (context, box) {
        // The first line gives the marker its room, as beside a float: measured
        // at the narrower width, and broken there.
        final scaler = MediaQuery.textScalerOf(context);
        final painter = TextPainter(
          text: _span(text),
          textDirection: Directionality.of(context),
          textScaler: scaler,
        )..layout(maxWidth: math.max(0, box.maxWidth - markerWidth));
        final cut =
            painter.getLineBoundary(const TextPosition(offset: 0)).end - _start;
        final lineHeight = painter.preferredLineHeight;
        painter.dispose();
        final words = cut > 0 && cut < text.length
            ? '${text.substring(0, cut).trimRight()}\n${text.substring(cut).trimLeft()}'
            : text;
        return Stack(
          children: [
            SizedBox(width: double.infinity, child: _paragraph(context, words)),
            Positioned(top: 0, right: 0, height: lineHeight, child: marker),
          ],
        );
      },
    );
  }
}

/// Paints [color] behind the words of its paragraph, one rounded slab per
/// line, from character [start] on - the way a marker pen covers text.
class _LineMarks extends SingleChildRenderObjectWidget {
  const _LineMarks({required this.color, required this.start, required RichText child})
    : super(child: child);

  final Color? color;
  final int start;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderLineMarks(color, start);

  @override
  void updateRenderObject(BuildContext context, _RenderLineMarks renderObject) {
    renderObject
      ..color = color
      ..start = start;
  }
}

class _RenderLineMarks extends RenderProxyBox {
  _RenderLineMarks(this._color, this._start);

  Color? _color;
  set color(Color? value) {
    if (value == _color) return;
    _color = value;
    markNeedsPaint();
  }

  int _start;
  set start(int value) {
    if (value == _start) return;
    _start = value;
    markNeedsPaint();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final color = _color;
    final paragraph = child;
    if (color != null && paragraph is RenderParagraph) {
      final end = paragraph.text.toPlainText().length;
      final lines = <Rect>[];
      for (final box in paragraph.getBoxesForSelection(
        TextSelection(baseOffset: _start, extentOffset: end),
      )) {
        final rect = box.toRect();
        if (rect.width < 1) continue;
        if (lines.isNotEmpty && (lines.last.center.dy - rect.center.dy).abs() < 4) {
          lines.last = lines.last.expandToInclude(rect);
        } else {
          lines.add(rect);
        }
      }
      final paint = Paint()..color = color;
      for (final line in lines) {
        context.canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTRB(line.left - 4, line.top - 2, line.right + 4, line.bottom + 2)
                .shift(offset),
            const Radius.circular(5),
          ),
          paint,
        );
      }
    }
    super.paint(context, offset);
  }
}

class _OfflineNotice extends StatelessWidget {
  const _OfflineNotice();

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    // Deliberately a quiet note, not an error: reading from cache is the
    // feature working, not failing.
    return Row(
      children: [
        LucideIcon(LucideIcons.cloudDownload, size: 15, color: AppTheme.inkMuted),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            'Offline gelezen uit je opgeslagen tekst',
            style: AppTheme.small,
          ),
        ),
      ],
    );
  }
}

class ReaderChapterError extends StatelessWidget {
  const ReaderChapterError({super.key, required this.error});

  final Object error;

  @override
  Widget build(BuildContext context) {
    if (error is ContentNotLicensedException) {
      return const ReaderEmptyState(
        size: 128,
        title: 'Niet beschikbaar in de app',
        description:
            'Deze vertaling mag alleen op de website worden aangeboden. '
            'Kies een andere vertaling.',
      );
    }
    // Reaching this means the chapter is not on the device either - the
    // repository hands back cached text before it ever throws. So it points at
    // the fix rather than claiming the reader already has something offline.
    return const ReaderEmptyState(
      size: 128,
      title: 'Hoofdstuk niet geladen',
      description:
          'Dit hoofdstuk staat niet op je apparaat. Controleer je verbinding, of '
          'bewaar boeken vooraf via het menu bovenaan.',
    );
  }
}

/// Previous and next chapter: two small arrows over the foot of the text. The
/// strip between them lets touches through to the verses.
class _ChapterArrows extends ConsumerWidget {
  const _ChapterArrows({required this.chapters, required this.current});

  final List<int> chapters;
  final int current;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final index = chapters.indexOf(current);
    final hasPrevious = index > 0;
    final hasNext = index >= 0 && index + 1 < chapters.length;
    final controller = ref.read(readerLocationProvider.notifier);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _ArrowButton(
            icon: LucideIcons.arrowLeft,
            label: 'Vorig hoofdstuk',
            onTap: hasPrevious ? () => controller.previousChapter(chapters) : null,
          ),
          _ArrowButton(
            icon: LucideIcons.arrowRight,
            label: 'Volgend hoofdstuk',
            onTap: hasNext ? () => controller.nextChapter(chapters) : null,
          ),
        ],
      ),
    );
  }
}

class _ArrowButton extends StatelessWidget {
  const _ArrowButton({required this.icon, required this.label, required this.onTap});

  final String icon;
  final String label;

  /// Null at the first and the last chapter: nothing to point at, so no arrow.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    if (onTap == null) return const SizedBox.square(dimension: 40);
    final radius = BorderRadius.circular(AppTheme.radiusMd);
    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        child: PressDown(
          depth: 2,
          radius: radius,
          edge: AppTheme.ruleStrong,
          onTap: AppHaptics.tap(onTap),
          child: Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppTheme.surface,
              borderRadius: radius,
              border: Border.all(color: AppTheme.ruleStrong),
            ),
            child: LucideIcon(icon, size: 18, color: AppTheme.inkMuted),
          ),
        ),
      ),
    );
  }
}

/// Shares a whole chapter through the system share sheet.
///
/// A copy-restricted translation (`copy_policy.dart`) has no whole-chapter
/// text to give: `shareText` returns null and what goes out is the reference
/// alone, which is what the reader's correspondent needs in order to look the
/// passage up in that translation themselves.
Future<void> shareChapter(ChapterContent chapter) {
  final text = chapter.shareText();
  return Share.share(text ?? chapter.reference, subject: chapter.reference);
}
