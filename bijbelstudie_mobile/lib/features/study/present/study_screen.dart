import 'package:flutter/material.dart';
import '../../../i18n/content.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/lucide_icon.dart';
import '../../../core/ui/app_widgets.dart';
import '../../../core/ui/skeleton.dart';
import '../../ai/present/ai_assistant_pane.dart';
import '../../bible/present/read_screen.dart';
import '../../bible/present/reader_chrome.dart';
import '../../bible/present/reader_header.dart';
import '../../bible/present/bible_providers.dart';
import '../../commentary/present/commentary_pane.dart';
import '../../notes/present/note_row.dart';
import '../../notes/present/notes_providers.dart';
import '../../notes/present/verse_action_sheet.dart';
import '../../onboarding/present/tour_controller.dart';
import '../../premium/present/pro_access_provider.dart';
import '../../settings/data/reading_settings.dart';
import '../data/context_repository.dart';
import 'geo_image_view.dart';
import '../domain/summary_format.dart';
import 'study_pane_controller.dart';
import '../../../i18n/i18n.dart';

/// `/studie` on www.bijbelstudie.io.
///
/// The website shows the chapter and the study materials side by side on a
/// wide screen and a two-button pane switcher below `lg`. A phone is always
/// below `lg`, so this is the switcher variant: **Bijbel** and **Studie**,
/// with the materials pane carrying the site's five tabs. The two sides also
/// sit in a pager, so the switch is not the only way across - see [_panes].
class StudyScreen extends ConsumerStatefulWidget {
  const StudyScreen({super.key});

  @override
  ConsumerState<StudyScreen> createState() => _StudyScreenState();
}

class _StudyScreenState extends ConsumerState<StudyScreen> {
  /// Space under the title row while the Bijbel side's tool row is scrolled
  /// away. The tool row put 10 between this row and its 34px tool boxes (5 of
  /// padding plus 5 of tap slack); keeping that gap stops the chapter title and
  /// switch from sitting flush on the text once the row is gone.
  static const double _collapsedHeaderGap = 10;

  bool? _lastShowMaterials;

  /// The two sides sit side by side in a pager, so a horizontal drag moves
  /// between them and follows the finger across instead of the switch in the
  /// title row being the only way over. Bijbel is the first page because that
  /// is the order the switch itself reads in: drag left off the chapter to
  /// reach Studie, right off Studie to come back to the chapter.
  late final PageController _panes = PageController(
    initialPage: ref.read(studyPaneProvider).showMaterials ? 1 : 0,
  );

  @override
  void dispose() {
    _panes.dispose();
    super.dispose();
  }

  /// Walks the pager over to whatever else set [studyPaneProvider]: the switch
  /// in the title row, the guided tour, a verse sheet opening its commentary.
  /// A drag reports its own page change halfway across, so a sync that only
  /// confirms where the pager is already heading leaves the finger alone.
  void _followPane(bool showMaterials) {
    if (!_panes.hasClients) return;
    final target = showMaterials ? 1 : 0;
    final current = (_panes.page ?? _panes.initialPage.toDouble()).round();
    if (current == target) return;
    final reduced = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (reduced) {
      _panes.jumpToPage(target);
      return;
    }
    _panes.animateToPage(
      target,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    // Held in a provider rather than local state so the guided tour can walk
    // from the bible text to the study materials - see StudyPaneController.
    final showMaterials = ref.watch(
      studyPaneProvider.select((pane) => pane.showMaterials),
    );
    ref.listen(
      studyPaneProvider.select((pane) => pane.showMaterials),
      (_, next) => _followPane(next),
    );
    // The reader's tool row collapses on scroll; the title row above it stays.
    // The Studie side folds its own bars away and keeps its own 6.
    final toolRowHidden = !showMaterials && !ref.watch(readerChromeVisibleProvider);
    // Flipping panes hands the body over in one go - a drag carries both of
    // them with it - so the gap snaps with it rather than gliding over a pane
    // that has already moved on. Otherwise it follows
    // the tool row on the same duration and curve (ReaderChromeReveal's
    // easeOutCubic forward / easeInCubic reverse is easeOutCubic in time both
    // ways), and snaps under reduced motion just as the row does.
    final paneSwitched =
        _lastShowMaterials != null && _lastShowMaterials != showMaterials;
    _lastShowMaterials = showMaterials;
    final reducedMotion = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final headerGapDuration = paneSwitched || reducedMotion
        ? Duration.zero
        : ReaderChromeReveal.duration;
    // An IndexedStack builds every child, so the materials pane used to mount
    // during the brief window before the reader knows where it is - firing its
    // fetches at the Genesis 1 placeholder and then again at the real chapter.
    // `restored` always flips, even when hydration times out, so this defers
    // the pane rather than risking a tab that never appears.
    final restored = ref.watch(
      readerLocationProvider.select((location) => location.restored),
    );

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      // The chapter title and the Bijbel/Studie switch are the same row on
      // both sides, so this screen owns them and the panes draw only what is
      // theirs - the reading tools on one side, the materials tabs on the
      // other. Drawn by each pane instead, an IndexedStack would hold two live
      // copies of the same switch.
      body: Container(
        color: AppTheme.surface,
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              // Laid out above the reader, not over it: the text viewport
              // gives up these pixels in the same frames the tool row hands
              // its height back, so the scroll offset holds and nothing jumps.
              AnimatedPadding(
                duration: headerGapDuration,
                curve: Curves.easeOutCubic,
                padding: EdgeInsets.fromLTRB(
                  16,
                  6,
                  16,
                  toolRowHidden ? _collapsedHeaderGap : 0,
                ),
                child: TourAnchor(
                  id: TourAnchorIds.studyPaneSwitcher,
                  child: ReaderTitleBar(showMaterials: showMaterials),
                ),
              ),
              Expanded(
                // The header above has already cleared the status bar, so the
                // panes below it must not clear it a second time. [ReadScreen]
                // is also a screen in its own right at `/read`, where its own
                // SafeArea is exactly right.
                child: MediaQuery.removePadding(
                  context: context,
                  removeTop: true,
                  // Both pages stay mounted - see _LivePane - so switching
                  // panes does not lose the reader's scroll offset or an
                  // in-flight AI answer, which the IndexedStack the pager
                  // replaced did not either.
                  child: PageView(
                    controller: _panes,
                    // The switch in the title row reads the same provider, so
                    // writing the page back is what keeps the two in step
                    // whichever one moved first. A drag reports its page
                    // change halfway across, and the switch lights up there.
                    onPageChanged: (page) {
                      final panes = ref.read(studyPaneProvider.notifier);
                      if (page == 1) {
                        panes.showMaterials();
                      } else {
                        panes.showReader();
                      }
                    },
                    children: [
                      const _LivePane(child: ReadScreen(embedded: true)),
                      // The Bijbel side's tool row carries its own top
                      // padding; the materials tabs keep the 6 they always
                      // had under the shared title row.
                      if (restored)
                        const _LivePane(
                          child: Padding(
                            padding: EdgeInsets.only(top: 6),
                            child: StudyMaterialsPane(),
                          ),
                        )
                      else
                        const AppLoader(),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Holds one page of the section pager together while the other one is up.
/// A [PageView] lets go of the page it is not showing, which would send the
/// reader back to the top of the chapter and lose whatever the assistant was
/// part way through writing; the IndexedStack this replaced kept both.
class _LivePane extends StatefulWidget {
  const _LivePane({required this.child});

  final Widget child;

  @override
  State<_LivePane> createState() => _LivePaneState();
}

class _LivePaneState extends State<_LivePane>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

class StudyMaterialsPane extends ConsumerStatefulWidget {
  const StudyMaterialsPane({super.key});

  @override
  ConsumerState<StudyMaterialsPane> createState() => _StudyMaterialsPaneState();
}

class _StudyMaterialsPaneState extends ConsumerState<StudyMaterialsPane>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController = TabController(
    length: 5 - _skipped,
    vsync: this,
    initialIndex: _indexOf(ref.read(studyPaneProvider).materialsTab),
  );

  /// The pane's tab numbers count Commentaar, also where there is none.
  static int get _skipped => content.hasCommentaries ? 0 : 1;
  static int _indexOf(int tab) => tab < _skipped ? 0 : tab - _skipped;

  /// Which tab the label row marks. `index` alone only moves once a swipe has
  /// settled, so the header sat a tab behind the pane for the whole drag; the
  /// controller's animation carries the fractional position while the finger
  /// is down, and rounding it hands the mark over halfway across. A tap sets
  /// the index up front and animates afterwards, so that case reads the index
  /// and the new tab lights up at once instead of mid-animation.
  int get _headerTab => _tabController.indexIsChanging
      ? _tabController.index
      : _tabController.animation!.value.round();

  @override
  void initState() {
    super.initState();
    // Two-way: a swipe or a tap on the tab bar writes back, so the provider is
    // never stale when the tour reads it, and the tour writing to the provider
    // moves the tabs (see the listen in build).
    _tabController.addListener(() {
      if (_tabController.indexIsChanging) return;
      // Only Commentaar folds the header, so another tab opens with all of it.
      ref.read(materialsChromeVisibleProvider.notifier).show();
      ref
          .read(studyPaneProvider.notifier)
          .setMaterialsTab(_tabController.index + _skipped);
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  /// How far a drag has to pull past Commentaar before the section pager
  /// takes it over.
  static const double _handoffSlop = 28;

  double _pastFirstTab = 0;

  /// The tabs own every horizontal drag inside this pane, so Studie has none
  /// of its own to give the section pager. Commentaar is the leftmost tab and
  /// the Bijbel side sits to its left, so the drag that can only mean "back to
  /// the chapter" is the one pulling past Commentaar with nowhere left to go:
  /// once it has pulled far enough, the pager takes over and carries it.
  ///
  /// Clamping physics report that pull as overscroll and hold the offset in
  /// range, bouncing physics let the offset leave the range instead, so both
  /// are measured. Only the tabs' own viewport counts: `depth` keeps the photo
  /// carousel on Info and the lists inside the tabs out of it, and a fling
  /// settling into the edge has no drag on it to read.
  bool _handleTabOverscroll(ScrollNotification notification) {
    if (notification.depth != 0 ||
        notification.metrics.axis != Axis.horizontal) {
      return false;
    }
    if (notification is ScrollStartNotification ||
        notification is ScrollEndNotification) {
      _pastFirstTab = 0;
      return false;
    }
    if (notification is OverscrollNotification) {
      if (notification.dragDetails == null || notification.overscroll >= 0) {
        return false;
      }
      _pastFirstTab -= notification.overscroll;
    } else if (notification is ScrollUpdateNotification) {
      if (notification.dragDetails == null) return false;
      final beyond =
          notification.metrics.minScrollExtent - notification.metrics.pixels;
      if (beyond > _pastFirstTab) _pastFirstTab = beyond;
    } else {
      return false;
    }
    if (_pastFirstTab >= _handoffSlop) {
      _pastFirstTab = 0;
      ref.read(studyPaneProvider.notifier).showReader();
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(studyPaneProvider.select((pane) => pane.materialsTab), (_, tab) {
      final index = _indexOf(tab);
      if (index != _tabController.index) _tabController.animateTo(index);
    });

    final location = ref.watch(readerLocationProvider);
    final settings = ref.watch(readingSettingsProvider);
    final isPro = ref.watch(hasProProvider);

    return Column(
      children: [
        Container(
          // No horizontal padding of its own: the tab row runs to both screen
          // edges so its rule does, and the row insets its own first label to
          // the page margin instead. Padding here as well put the first tab
          // 32px in while the chapter title above it sat at 16.
          color: AppTheme.surface,
          padding: const EdgeInsets.fromLTRB(0, 8, 0, 0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: EdgeInsets.zero,
                child: Container(
                  decoration: BoxDecoration(
                    border: Border(bottom: BorderSide(color: AppTheme.rule)),
                  ),
                  child: TourAnchor(
                    id: TourAnchorIds.studyMaterialsTabs,
                    child: AnimatedBuilder(
                      // The animation, not the controller itself: the
                      // controller only notifies on a settled index change,
                      // the animation ticks along with the drag.
                      animation: _tabController.animation!,
                      builder: (context, _) => AppUnderlineTabs(
                        // "AI-assistent" spelled out does not fit beside the
                        // other four at 390px; the robot is what marks it as
                        // the tab that is not a source of its own.
                        labels: [
                          if (content.hasCommentaries) tr('study.study_screen.commentaar'),
                          tr('study.study_screen.grondtekst'),
                          tr('study.study_screen.info'),
                          tr('study.study_screen.notities'),
                          tr('study.study_screen.assistent'),
                        ],
                        // 14 rather than 20, purely so all five fit. The row
                        // stays scrollable for larger text settings.
                        gap: 14,
                        leadingIcons: {
                          // Kept from the old inline Tab: without it the only
                          // sign Grondtekst is Pro-gated is the paywall you
                          // hit after tapping.
                          if (!isPro) 1 - _skipped: Icons.lock_outline,
                          4 - _skipped: Icons.smart_toy_outlined,
                        },
                        // The row runs to both screen edges, so it is inset
                        // back out of the 16px page margin.
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        selectedIndex: _headerTab,
                        onChanged: _tabController.animateTo,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          // Pulling past the first tab leaves Studie for Bijbel - see
          // _handleTabOverscroll.
          child: NotificationListener<ScrollNotification>(
            onNotification: _handleTabOverscroll,
            child: TabBarView(
              controller: _tabController,
              children: [
                if (content.hasCommentaries) CommentaryPane(
                  location: location,
                  settings: settings,
                  followReader: true,
                ),
                // The server already truncates this to the free preview and
                // reports `locked` when it did, so the pane itself decides
                // what to show - see the doc comment on OriginalTextPane.
                OriginalTextPane(location: location),
                _GeneralInfoPane(book: location.book, chapter: location.chapter),
                _ChapterNotesPane(
                  book: location.book,
                  chapter: location.chapter,
                  versionId: location.versionId,
                ),
                AiAssistantPane(tabs: _tabController, tabIndex: 4 - _skipped),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// The book introduction plus the place photographs, matching
/// `components/study/HistoricalContext.tsx`.
class _GeneralInfoPane extends ConsumerWidget {
  const _GeneralInfoPane({required this.book, required this.chapter});

  final String book;
  final int chapter;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(bookSummaryProvider(book));
    final images = ref.watch(geoImagesProvider(GeoRef(book, chapter)));
    final scheme = Theme.of(context).colorScheme;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
      children: [
        Row(
          children: [
            LucideIcon(
              LucideIcons.bookOpen,
              size: 16,
              color: AppTheme.inkMuted,
            ),
            const SizedBox(width: 8),
            Text(
              book,
              style: AppTheme.bodyStrong.copyWith(color: scheme.onSurface),
            ),
          ],
        ),
        const SizedBox(height: 16),

        images.maybeWhen(
          data: (list) => list.isEmpty
              ? const SizedBox.shrink()
              : SizedBox(
                  height: 138,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: list.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 10),
                    itemBuilder: (context, index) {
                      final image = list[index];
                      return SizedBox(
                        width: 160,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Semantics(
                              button: true,
                              label: tr('study.study_screen.foto-van-vergroten', {'placeName': image.placeName}),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(
                                  AppTheme.radiusSm,
                                ),
                                onTap: () =>
                                    openGeoImageLightbox(context, list, index),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(
                                    AppTheme.radiusSm,
                                  ),
                                  child: SizedBox(
                                    width: 160,
                                    height: 100,
                                    child: GeoImageView(
                                      image: image,
                                      width: 320,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              image.placeName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTheme.caption.copyWith(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: scheme.onSurface,
                              ),
                            ),
                            // The CC licence requires the credit line to be
                            // visible next to the image, not buried.
                            Text(
                              '${image.credit} · ${image.license}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTheme.caption.copyWith(
                                fontSize: 10,
                                color: AppTheme.inkFaint,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
          orElse: () => const SizedBox.shrink(),
        ),

        summary.when(
          loading: () => const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: AppLoader(size: 22),
          ),
          error: (_, __) => Text(
            tr('study.study_screen.informatie-kon-niet-worden-geladen'),
            style: AppTheme.bodyMuted,
          ),
          data: (text) {
            final paragraphs = formatSummary(text);
            if (paragraphs.isEmpty) {
              return AppEmptyState(
                icon: Icons.info_outline,
                title: tr('study.study_screen.geen-achtergrondinformatie'),
                description: tr('study.study_screen.voor-dit-boek-is-nog-geen'),
              );
            }
            return Padding(
              padding: const EdgeInsets.only(top: 16),
              child: _SummaryBody(paragraphs: paragraphs),
            );
          },
        ),
      ],
    );
  }
}

/// The book introduction, set as paragraphs.
///
/// This used to be one `SelectableText` holding the API's raw string. The
/// separators in that string are bare carriage returns, which buy no vertical
/// space in a Flutter paragraph, so several thousand words arrived as a single
/// unbroken block - readable in the sense that the glyphs were on screen, and
/// in no other sense. Paragraphs are laid out individually here so the gap
/// between them is a real gap, matching what the website does with the same
/// text.
class _SummaryBody extends StatelessWidget {
  const _SummaryBody({required this.paragraphs});

  final List<SummaryParagraph> paragraphs;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bodyStyle = TextStyle(
      fontFamily: AppTheme.sansFontName,
      fontSize: 15,
      height: 1.75,
      color: scheme.onSurface.withValues(alpha: 0.88),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < paragraphs.length; i++)
          Padding(
            padding: EdgeInsets.only(
              // A heading needs room above it to read as a break in the text,
              // but not when it opens the section.
              top: i == 0
                  ? 0
                  : (paragraphs[i].kind == SummaryParagraphKind.heading
                        ? 26
                        : 16),
              bottom: paragraphs[i].kind == SummaryParagraphKind.heading
                  ? 2
                  : 0,
            ),
            child: _SummaryParagraphText(
              paragraph: paragraphs[i],
              bodyStyle: bodyStyle,
            ),
          ),
      ],
    );
  }
}

class _SummaryParagraphText extends StatelessWidget {
  const _SummaryParagraphText({
    required this.paragraph,
    required this.bodyStyle,
  });

  final SummaryParagraph paragraph;
  final TextStyle bodyStyle;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    switch (paragraph.kind) {
      case SummaryParagraphKind.heading:
        // A teal rule down the left, as on the website, so a section title is
        // structure rather than a shouted sentence.
        return Container(
          padding: const EdgeInsets.only(left: 10),
          decoration: BoxDecoration(
            border: Border(left: BorderSide(color: AppTheme.teal, width: 3)),
          ),
          child: SelectableText(
            paragraph.text,
            style: bodyStyle.copyWith(
              fontWeight: FontWeight.w700,
              fontSize: 14,
              height: 1.5,
            ),
          ),
        );
      case SummaryParagraphKind.numbered:
        return Padding(
          padding: const EdgeInsets.only(left: 18),
          child: _referenceRichText(paragraph.text, bodyStyle),
        );
      case SummaryParagraphKind.body:
        return _referenceRichText(paragraph.text, bodyStyle);
    }
  }

  /// Scripture references are tinted and kept on one line, so `(Gen 1:1)`
  /// cannot wrap across a line break mid-citation.
  Widget _referenceRichText(String text, TextStyle style) {
    final spans = <TextSpan>[];
    var index = 0;
    for (final match in summaryReferencePattern.allMatches(text)) {
      if (match.start > index) {
        spans.add(TextSpan(text: text.substring(index, match.start)));
      }
      spans.add(
        TextSpan(
          text: match.group(0),
          style: TextStyle(color: AppTheme.teal, fontWeight: FontWeight.w600),
        ),
      );
      index = match.end;
    }
    if (index < text.length) spans.add(TextSpan(text: text.substring(index)));

    return SelectableText.rich(TextSpan(style: style, children: spans));
  }
}

/// Every note the reader has on the open chapter - `ChapterNotes.tsx`.
///
/// The empty state's `+ Nieuwe notitie` button matches the create-note
/// affordance `ChapterNotes.tsx` shows in the same spot, so an empty tab is
/// not a dead end on mobile either.
class _ChapterNotesPane extends ConsumerWidget {
  const _ChapterNotesPane({
    required this.book,
    required this.chapter,
    required this.versionId,
  });

  final String book;
  final int chapter;

  /// The open Bible version, used as the note's `translation` when the
  /// reader creates one here rather than off a specific verse.
  final String versionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notes = ref.watch(notesListProvider);

    return notes.when(
      loading: () => const SkeletonList(),
      error: (_, __) => AppEmptyState(
        icon: Icons.wifi_off_outlined,
        title: tr('study.study_screen.notities-niet-geladen'),
        description: tr('study.study_screen.controleer-je-verbinding-en-probeer-het'),
      ),
      data: (all) {
        final mine =
            all.where((n) => n.book == book && n.chapter == chapter).toList()
              ..sort((a, b) => (a.verse ?? 0).compareTo(b.verse ?? 0));

        if (mine.isEmpty) {
          return AppEmptyState(
            icon: Icons.sticky_note_2_outlined,
            title: tr('study.study_screen.nog-geen-notities'),
            description:
                tr('study.study_screen.houd-een-vers-lang-ingedrukt-in'),
            action: SiteButton(
              label: tr('study.study_screen.nieuwe-notitie'),
              expand: false,
              onPressed: () => showAddNoteDialog(
                context: context,
                ref: ref,
                book: book,
                chapter: chapter,
                translation: versionId,
              ),
            ),
          );
        }

        // The same rows as the Notities screen: reference, date and menu on
        // one meta line, the note under it, the verse it hangs off at a rule.
        // Tapping does not leave for the reader here - the chapter is already
        // open in the pane next to this tab.
        return ListView.builder(
          padding: const EdgeInsets.only(bottom: 40),
          itemCount: mine.length,
          itemBuilder: (context, index) =>
              NoteRow(note: mine[index], tapOpensReader: false),
        );
      },
    );
  }
}
