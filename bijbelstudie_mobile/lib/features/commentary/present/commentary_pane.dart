import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_widgets.dart';
import '../../../core/ui/lazy_scroll.dart';
import '../../../core/ui/lucide_icon.dart';
import '../../../core/ui/skeleton.dart';
import '../../bible/domain/bible_models.dart';
import '../../bible/present/bible_providers.dart';
import '../../bible/present/reader_chrome.dart';
import '../../bible/present/reader_kit.dart';
import '../../notes/present/verse_action_sheet.dart';
import '../../premium/present/upgrade_prompt.dart';
import '../../settings/data/reading_settings.dart';
import '../data/commentary_entries.dart';
import '../domain/commentary_copy_policy.dart';
import '../domain/commentary_note_anchor.dart';
import 'commentary_body.dart';
import 'commentary_format.dart';
import 'commentary_jump.dart';
import 'commentary_note_target.dart';
import 'verse_jump_sheet.dart';
import '../../premium/domain/personal_plan.dart';
import '../../premium/present/pro_access_provider.dart';
import '../../../i18n/i18n.dart';

/// The Commentaar tab of the study page, locked to whatever the reader shows.
///
/// Its source picker stands in for the site's commentary `<select>`; the choice
/// is persisted so reopening the app keeps the same commentator.
///
/// A chapter of Matthew Henry runs to many screens, so the pane can jump to a
/// verse: from the "Vers N" chip beside the source, and - when
/// [followReader] is set - from [pendingCommentaryVerseProvider], which the
/// verse action sheet and the Bijbel -> Studie switch write to.
class CommentaryPane extends ConsumerStatefulWidget {
  const CommentaryPane({
    super.key,
    required this.location,
    required this.settings,
    this.onSourceSelected,
    this.followReader = false,
    this.followNoteAnchor = false,
    this.showSourceBar = true,
  });

  /// False where the source picker lives elsewhere (the lesson's settings).
  final bool showSourceBar;

  final ReaderLocation location;
  final ReadingSettings settings;

  /// Fired after the choice is persisted, for callers that pin the source
  /// themselves - the lesson seeds it from the payload, so it has to hear
  /// about a pick to stop re-applying that seed.
  final ValueChanged<String>? onSourceSelected;

  /// True for the one pane that sits beside the reader in `/studie`. Only that
  /// pane consumes [pendingCommentaryVerseProvider]; the lesson and the
  /// standalone commentary screen would otherwise swallow a target meant for it.
  final bool followReader;

  /// True for the pane on the standalone `/commentary` screen, the one a tap on
  /// a commentary note in the Notities list lands on. Only that pane consumes
  /// [pendingCommentaryNoteProvider], for the same reason [followReader] is not
  /// everyone's.
  final bool followNoteAnchor;

  @override
  ConsumerState<CommentaryPane> createState() => _CommentaryPaneState();
}

class _CommentaryPaneState extends ConsumerState<CommentaryPane> {
  final ScrollController _scrollController = ScrollController();

  /// One [GlobalKey] per entry's verse number, so a jump can find its row.
  /// Reset whenever the source or chapter changes: verse numbers repeat
  /// between chapters and a key must never sit on two live elements.
  final Map<int, GlobalKey> _entryKeys = {};
  String? _entryKeysFor;

  /// The chapter [_entries] was built from, so the work runs once per
  /// chapter rather than on every build.
  ChapterContent? _entriesOf;
  CommentaryEntries _entryList = CommentaryEntries.empty;
  List<Verse> _entries = const [];

  /// The entry at the top of the list once scrolling last came to rest. Null
  /// until then, which reads as the first entry.
  int? _topEntry;

  /// The entry a jump just landed on, while its label is still pulsing.
  int? _pulsingEntry;
  Timer? _pulseTimer;

  /// True between accepting a pending target and the post-frame callback that
  /// clears it, so a second build in between does not act on it twice.
  bool _consumingPending = false;
  bool _consumingPendingNote = false;

  static const double _listTopPadding = 18;

  /// Folds the source bar away on the way down, beside the reader only. A jump
  /// to a verse leaves it alone.
  final ChromeScrollTracker _chromeScroll = ChromeScrollTracker(dragsOnly: true);

  void _setBarVisible(bool visible) {
    if (!widget.followReader) return;
    _chromeScroll.reset();
    ref.read(materialsChromeVisibleProvider.notifier).setVisible(visible);
  }

  @override
  void dispose() {
    _pulseTimer?.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  String get _chapterKey =>
      '${widget.settings.lastCommentaryId}/${widget.location.book}/${widget.location.chapter}';

  /// Forgets the keys, chip label and pulse of the previous chapter. Called at
  /// the top of every build, before anything reads them.
  void _resetForChapter() {
    final chapterKey = _chapterKey;
    if (_entryKeysFor == chapterKey) return;
    _entryKeys.clear();
    _entryKeysFor = chapterKey;
    _topEntry = null;
    _pulsingEntry = null;
    _pulseTimer?.cancel();
    // Another chapter or source starts with its pickers in view.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _setBarVisible(true);
    });
  }

  GlobalKey _keyFor(int verseNumber) =>
      _entryKeys.putIfAbsent(verseNumber, () => GlobalKey());

  List<Verse> _entriesFor(ChapterContent chapter) {
    if (!identical(chapter, _entriesOf)) {
      _entriesOf = chapter;
      // Which verses a payload really covers is not the same as its keys:
      // KingComments keys chunks and carries the verse boundaries inside the
      // markup. Empty entries are dropped there too, which keeps list index
      // and entry index the same thing. See commentary_entries.dart.
      _entryList = commentaryEntriesOf(
        chapter,
        commentaryId: widget.settings.lastCommentaryId,
      );
      _entries = _entryList.entries;
    }
    return _entries;
  }

  @override
  Widget build(BuildContext context) {
    _resetForChapter();
    final commentaryId = widget.settings.lastCommentaryId;
    final chapterAsync = ref.watch(
      commentaryChapterProvider(
        ChapterRef(commentaryId, widget.location.book, widget.location.chapter),
      ),
    );
    final sources =
        ref.watch(commentarySourcesProvider).value ?? const <BibleSource>[];
    // Watched so a target set while this pane is already on screen (the
    // Bijbel/Studie switch) still gets a rebuild to act on.
    final pending = widget.followReader
        ? ref.watch(pendingCommentaryVerseProvider)
        : null;
    final pendingNote = widget.followNoteAnchor
        ? ref.watch(pendingCommentaryNoteProvider)
        : null;

    final chapter = chapterAsync.value;
    final entries = chapter == null ? const <Verse>[] : _entriesFor(chapter);
    if (chapterAsync.hasValue && chapter != null && pending != null) {
      _schedulePendingJump(entries);
    }
    if (chapterAsync.hasValue && chapter != null && pendingNote != null) {
      _schedulePendingNoteJump();
    }

    final topEntry = entries.isEmpty
        ? null
        : (_topEntry != null && entries.any((e) => e.number == _topEntry))
        ? _topEntry
        : entries.first.number;

    return Column(
      children: [
        if (widget.showSourceBar && (sources.isNotEmpty || topEntry != null))
          ReaderChromeReveal(
            visible:
                !widget.followReader || ref.watch(materialsChromeVisibleProvider),
            axisAlignment: -1,
            child: _SourceBar(
              sources: sources,
              selectedId: sources.any((s) => s.id == commentaryId)
                  ? commentaryId
                  : (sources.isEmpty ? commentaryId : sources.first.id),
              onSelected: (value) {
                ref
                    .read(readingSettingsProvider.notifier)
                    .setLastCommentary(value);
                widget.onSourceSelected?.call(value);
              },
              currentEntry: topEntry,
              onVerseChipTap: topEntry == null
                  ? null
                  : () => _openVerseSheet(entries, topEntry),
            ),
          ),
        Expanded(
          child: chapterAsync.when(
            loading: () => const ReaderSkeleton(),
            error: (error, _) => ReaderEmptyState(
              title: error is ContentNotLicensedException
                  ? tr('commentary.commentary_pane.niet-beschikbaar-in-de-app')
                  : tr('commentary.commentary_pane.geen-commentaar-gevonden'),
              description: error is ContentNotLicensedException
                  ? tr('commentary.commentary_pane.dit-commentaar-mag-alleen-op-de')
                  : tr('commentary.commentary_pane.voor-dit-hoofdstuk-is-geen-commentaar'),
            ),
            data: (chapter) => _buildList(chapter, _entriesFor(chapter)),
          ),
        ),
      ],
    );
  }

  Widget _buildList(ChapterContent chapter, List<Verse> entries) {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    // The commentary envelope says nothing about copying yet, so this is the
    // local list's answer - with the envelope's flag honoured the moment the
    // API starts sending one. See `commentary_copy_policy.dart`.
    final restricted = isCommentaryCopyRestricted(
      chapter.sourceId,
      serverRestricted: chapter.copyRestricted ? true : null,
    );

    // The words the entry is about, from the chapter the reader beside this
    // pane already has. Never fetched for it: a pane on its own shows none.
    final bibleRef = widget.location.ref;
    final bible = widget.followReader && ref.exists(chapterContentProvider(bibleRef))
        ? ref.watch(chapterContentProvider(bibleRef)).value
        : null;
    final quotes = <int, String>{
      if (bible != null &&
          bible.book == widget.location.book &&
          bible.chapter == widget.location.chapter)
        for (final v in bible.verses) v.number: v.text,
    };

    Widget entry(int index) {
      final verse = entries[index];
      return _CommentaryEntry(
        quote: quotes[verse.number],
        key: _keyFor(verse.number),
        entry: verse,
        settings: widget.settings,
        isLast: index == entries.length - 1,
        pulse: _pulsingEntry == verse.number,
        reduceMotion: reduceMotion,
        copyRestricted: restricted,
        onAddNote: (excerpt) => _addNote(chapter, verse, excerpt),
      );
    }

    final footer = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (chapter.locked) const _CommentaryPaywall(),
        const SizedBox(height: 20),
        const RuleLine(),
        const SizedBox(height: 12),
        Text(chapter.attribution, style: AppTheme.small),
        // Said once, at the foot, beside the attribution it belongs with -
        // rather than as a refusal sprung on the reader when they reach for a
        // selection handle that is not there.
        if (restricted) ...[
          const SizedBox(height: 6),
          Text(
            commentaryCopyRestrictedNotice(chapter.sourceId),
            style: AppTheme.small,
          ),
        ],
      ],
    );

    // Locked: the free excerpt is a handful of entries under one fade, so it
    // stays a single item - every entry is built and a jump resolves at once.
    final itemCount = chapter.locked ? 2 : entries.length + 1;

    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        if (notification is ScrollEndNotification && notification.depth == 0) {
          _updateTopEntry(entries);
        }
        final visible = _chromeScroll.read(notification);
        if (visible != null) _setBarVisible(visible);
        return false;
      },
      child: ListView.builder(
        controller: _scrollController,
        padding: const EdgeInsets.fromLTRB(20, _listTopPadding, 20, 40),
        itemCount: itemCount,
        itemBuilder: (context, index) {
          if (index == itemCount - 1) return footer;
          if (!chapter.locked) return entry(index);
          // Mirrors CommentaryComponent.tsx lines ~503-508: the server
          // already withholds everything past the free excerpt, so this
          // mask is cosmetic - it makes the truncation read as "the text
          // trails off" rather than "the text stops dead".
          return ShaderMask(
            shaderCallback: (bounds) => const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.black, Colors.black, Colors.transparent],
              stops: [0.0, 0.82, 1.0],
            ).createShader(bounds),
            blendMode: BlendMode.dstIn,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [for (var i = 0; i < entries.length; i++) entry(i)],
            ),
          );
        },
      ),
    );
  }

  void _schedulePendingJump(List<Verse> entries) {
    if (_consumingPending) return;
    _consumingPending = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // Consumed here, not in build: writing a provider this widget watches
      // during its own build is a modify-during-build.
      _consumingPending = false;
      if (!mounted) return;
      final target = ref.read(pendingCommentaryVerseProvider);
      if (target == null) return;
      ref.read(pendingCommentaryVerseProvider.notifier).consume();
      // The location is the reader's, so a target for another chapter is
      // stale - left behind by a chapter change before it could be used.
      if (!target.sameChapter(widget.location.book, widget.location.chapter)) {
        return;
      }
      unawaited(_jumpToVerse(_entries, target.verse));
    });
  }

  /// The same one-shot dance as [_schedulePendingJump], for a tap on a
  /// commentary note in the Notities list.
  ///
  /// The anchor names its own commentary, and the source the pane is showing is
  /// the reader's persisted choice. When the two disagree the anchor is left
  /// pending and the choice is changed instead: the rebuild that follows loads
  /// the right commentary, and this runs again with a chapter the anchor
  /// actually points into.
  void _schedulePendingNoteJump() {
    if (_consumingPendingNote) return;
    _consumingPendingNote = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _consumingPendingNote = false;
      if (!mounted) return;
      final anchor = ref.read(pendingCommentaryNoteProvider);
      if (anchor == null) return;
      if (anchor.book != widget.location.book ||
          anchor.chapter != widget.location.chapter) {
        ref.read(pendingCommentaryNoteProvider.notifier).consume();
        return;
      }
      if (anchor.commentaryId != widget.settings.lastCommentaryId) {
        ref
            .read(readingSettingsProvider.notifier)
            .setLastCommentary(anchor.commentaryId);
        return;
      }
      ref.read(pendingCommentaryNoteProvider.notifier).consume();
      unawaited(_jumpToVerse(_entries, anchor.section));
    });
  }

  /// Opens the app's one note editor on a passage of this commentary.
  ///
  /// [excerpt] is what the reader picked out - a selection on a public-domain
  /// commentary, one block on a licensed one - and null when they asked for the
  /// whole entry from its label. Either way it is cut to
  /// [maxCommentaryExcerptChars] before it is stored, and the anchor in the
  /// tags is what brings them back here.
  Future<void> _addNote(
    ChapterContent chapter,
    Verse entry,
    String? excerpt,
  ) async {
    final commentaryId = chapter.sourceId;
    final restricted = isCommentaryCopyRestricted(
      commentaryId,
      serverRestricted: chapter.copyRestricted ? true : null,
    );
    final anchor = CommentaryNoteAnchor(
      commentaryId: commentaryId,
      book: chapter.book,
      chapter: chapter.chapter,
      section: entry.number,
    );

    await showAddNoteDialog(
      context: context,
      ref: ref,
      book: chapter.book,
      chapter: chapter.chapter,
      // Entry 0 is the chapter introduction, not a verse. A note on it hangs
      // off the chapter, so its reference reads "Genesis 1" rather than the
      // nonsense "Genesis 1:0"; the section still travels in the tags.
      verse: entry.number == 0 ? null : entry.number,
      // A selection and a long-pressed block arrive as text already; the whole
      // entry arrives as the source the parser is given, markup and all, so it
      // goes through the parser before it is cut.
      verseText: commentaryExcerpt(excerpt ?? commentaryPlainText(entry.text)),
      translation: commentaryId,
      tags: anchor.toTags(),
      headerLabel:
          '${commentaryDisplayName(commentaryId)} - ${anchor.sectionLabel}',
      excerptNotice: restricted ? commentaryNoteExcerptNotice : null,
    );
  }

  /// Scrolls to the entry covering [verse] and pulses its label.
  Future<void> _jumpToVerse(List<Verse> entries, int verse) async {
    final index = commentaryEntryIndexFor([
      for (final e in entries) e.number,
    ], verse);
    if (index == null || !_scrollController.hasClients) return;
    final number = entries[index].number;
    // A pane that is not on screen (the other half of `/studie`) has its
    // tickers muted, and an animation there would never finish.
    final animate =
        !(MediaQuery.maybeDisableAnimationsOf(context) ?? false) &&
        TickerMode.of(context);

    final landed = await scrollToLazyItem(
      controller: _scrollController,
      index: index,
      itemCount: entries.length,
      contextFor: (i) => i < entries.length
          ? _entryKeys[entries[i].number]?.currentContext
          : null,
      leadingPadding: 12,
      animate: animate,
    );
    if (!mounted) return;
    if (!landed) {
      // Should not happen, but a pane that cannot find the entry must still
      // end up somewhere sensible rather than mid-chapter.
      if (_scrollController.hasClients) _scrollController.jumpTo(0);
      return;
    }
    _pulseTimer?.cancel();
    setState(() {
      _pulsingEntry = number;
      _topEntry = number;
    });
    _pulseTimer = Timer(const Duration(milliseconds: 1400), () {
      if (mounted) setState(() => _pulsingEntry = null);
    });
  }

  /// Which entry is at the top of the viewport, for the chip's label. Runs
  /// when a scroll comes to rest, not on every frame.
  void _updateTopEntry(List<Verse> entries) {
    if (!_scrollController.hasClients || entries.isEmpty) return;
    final pixels = _scrollController.position.pixels;
    int? top;
    for (final entry in entries) {
      final box = _entryKeys[entry.number]?.currentContext?.findRenderObject();
      if (box is! RenderBox || !box.attached || !box.hasSize) continue;
      final viewport = RenderAbstractViewport.maybeOf(box);
      if (viewport == null) continue;
      final entryTop = viewport.getOffsetToReveal(box, 0).offset;
      // The first entry still showing more than a sliver below the top edge.
      if (entryTop + box.size.height > pixels + 48) {
        top = entry.number;
        break;
      }
    }
    if (top == null || top == _topEntry) return;
    final phase = SchedulerBinding.instance.schedulerPhase;
    if (phase == SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _topEntry = top);
      });
    } else {
      setState(() => _topEntry = top);
    }
  }

  Future<void> _openVerseSheet(List<Verse> entries, int currentEntry) async {
    final numbers = [for (final e in entries) e.number];
    // The Bible chapter knows how many verses there are; commentators often
    // stop short of the last one. Only used if it is already loaded - the
    // lesson's pane must not start a fetch just to size a grid.
    final bibleRef = widget.location.ref;
    var verseCount = numbers.isEmpty ? 0 : numbers.last;
    if (ref.exists(chapterContentProvider(bibleRef))) {
      final bible = ref.read(chapterContentProvider(bibleRef)).value;
      if (bible != null &&
          bible.book == widget.location.book &&
          bible.chapter == widget.location.chapter &&
          bible.verses.isNotEmpty) {
        verseCount = bible.verses.last.number > verseCount
            ? bible.verses.last.number
            : verseCount;
      }
    }

    final picked = await showVerseJumpSheet(
      context: context,
      entryNumbers: numbers,
      sharedVerses: _entryList.sharedVerses,
      verseCount: verseCount,
      currentEntry: currentEntry,
    );
    if (picked == null || !mounted) return;
    await _jumpToVerse(_entries, picked);
  }
}

/// Which commentary is being read, and where in it: two raised pickers side by
/// side, the source on the left and "Vers N" on the right.
class _SourceBar extends StatelessWidget {
  const _SourceBar({
    required this.sources,
    required this.selectedId,
    required this.onSelected,
    this.currentEntry,
    this.onVerseChipTap,
  });

  final List<BibleSource> sources;
  final String selectedId;
  final ValueChanged<String> onSelected;

  /// Verse number of the entry at the top of the list (0 is the introduction),
  /// or null when there is nothing to jump between.
  final int? currentEntry;
  final VoidCallback? onVerseChipTap;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final current =
        sources.where((source) => source.id == selectedId).firstOrNull ??
        sources.firstOrNull;
    final entry = currentEntry;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 9),
          child: Row(
            children: [
              if (current != null)
                Expanded(
                  child: ReaderPickerButton(
                    icon: LucideIcons.bookOpen,
                    label: current.name,
                    expand: true,
                    // One source is not a choice; the button then only says
                    // whose commentary this is.
                    onTap: sources.length < 2
                        ? null
                        : () => _openSheet(context, current.id),
                    semanticLabel: sources.length > 1
                        ? tr('commentary.commentary_pane.commentaar-kies-een-andere-bron', {'name': current.name})
                        : tr('commentary.commentary_pane.commentaar', {'name': current.name}),
                  ),
                ),
              if (current != null && entry != null) const SizedBox(width: 10),
              if (entry != null)
                ReaderPickerButton(
                  label: _entryLabel(entry),
                  onTap: onVerseChipTap,
                  semanticLabel: tr('commentary.commentary_pane.ga-naar-een-ander-vers', {'entry': _entryLabel(entry)}),
                ),
            ],
          ),
        ),
        const RuleLine(),
      ],
    );
  }

  static String _entryLabel(int number) =>
      number == 0 ? tr('commentary.commentary_pane.inleiding') : tr('commentary.commentary_pane.vers', {'number': number});

  Future<void> _openSheet(BuildContext context, String currentId) async {
    final picked = await showReaderSheet<String>(
      context: context,
      builder: (_) => _SourceSheet(sources: sources, selectedId: currentId),
    );
    if (picked != null && picked != currentId) onSelected(picked);
  }
}

/// The source list, in the same sheet the translation picker uses.
class _SourceSheet extends StatelessWidget {
  const _SourceSheet({required this.sources, required this.selectedId});

  final List<BibleSource> sources;
  final String selectedId;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return ReaderSheetBody(
      title: tr('commentary.commentary_pane.commentaar-2'),
      children: [
        for (final (index, source) in sources.indexed)
          Semantics(
            button: true,
            selected: source.id == selectedId,
            child: InkWell(
              onTap: AppHaptics.select(() => Navigator.of(context).pop(source.id)),
              child: Container(
                constraints: const BoxConstraints(minHeight: 54),
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  border: index == 0
                      ? null
                      : Border(top: BorderSide(color: AppTheme.rule)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            source.name,
                            style: TextStyle(
                              fontFamily: AppTheme.sansFontName,
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              height: 1.35,
                              color: AppTheme.ink,
                            ),
                          ),
                          if (source.attribution.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(source.attribution, style: AppTheme.small),
                          ],
                        ],
                      ),
                    ),
                    if (source.id == selectedId) ...[
                      const SizedBox(width: 10),
                      LucideIcon(
                        LucideIcons.check,
                        size: 20,
                        color: AppTheme.teal,
                        strokeWidth: 2.8,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _CommentaryEntry extends StatelessWidget {
  const _CommentaryEntry({
    super.key,
    required this.entry,
    required this.settings,
    required this.isLast,
    this.pulse = false,
    this.reduceMotion = false,
    this.copyRestricted = false,
    this.onAddNote,
    this.quote,
  });

  /// The bible verse this entry is about, when it is at hand.
  final String? quote;

  final Verse entry;
  final ReadingSettings settings;
  final bool isLast;

  /// True right after a jump landed here.
  final bool pulse;
  final bool reduceMotion;

  /// Licensed commentary: the text is not selectable, so a note is made from a
  /// block rather than from a selection.
  final bool copyRestricted;

  /// Called with the fragment the reader picked out, or null for "this whole
  /// entry" - which is what the button beside the label asks for.
  final ValueChanged<String?>? onAddNote;

  @override
  Widget build(BuildContext context) {
    // Matthew Henry keys the chapter introduction as verse 0 - confirmed
    // against the live API. Labelling it "Vers 0" would be nonsense.
    final label = entry.number == 0 ? tr('commentary.commentary_pane.inleiding') : tr('commentary.commentary_pane.vers', {'number': entry.number});
    if (entry.text.trim().isEmpty) return const SizedBox.shrink();

    AppTheme.dependOn(context);
    final quote = this.quote;
    return Container(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 24),
      margin: EdgeInsets.only(bottom: isLast ? 0 : 22),
      decoration: BoxDecoration(
        border: isLast ? null : Border(bottom: BorderSide(color: AppTheme.rule)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: _VerseLabel(label, pulse: pulse, reduceMotion: reduceMotion),
                ),
              ),
              // The one affordance that is visible. On a licensed commentary
              // it is the only one a tap can find, so it is not optional
              // there; on a public-domain commentary it stands beside the
              // selection toolbar's own "Aantekening maken" for a reader who
              // wants the entry whole.
              if (onAddNote != null)
                _AddNoteButton(onPressed: () => onAddNote!(null)),
            ],
          ),
          const SizedBox(height: 12),
          if (quote != null && quote.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                quote,
                style: TextStyle(
                  fontFamily: AppTheme.serifFontName,
                  fontSize: 15,
                  height: 1.6,
                  color: AppTheme.inkMuted,
                ),
              ),
            ),
          CommentaryBody(
            text: entry.text,
            settings: settings,
            selectable: !copyRestricted,
            onQuote: onAddNote == null
                ? null
                : (excerpt) => onAddNote!(excerpt),
          ),
        ],
      ),
    );
  }
}

/// "Aantekening", beside an entry's label.
///
/// A labelled button rather than a bare icon: the gesture that makes a note
/// out of part of the text is a long press on a licensed commentary and a
/// selection on a free one, and neither is something a reader finds by
/// guessing. This says the feature is here, and takes the whole entry for the
/// reader who does not want to aim.
class _AddNoteButton extends StatelessWidget {
  const _AddNoteButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);

    return Semantics(
      button: true,
      child: InkWell(
        onTap: AppHaptics.tap(onPressed),
        borderRadius: BorderRadius.circular(AppTheme.radiusPill),
        child: Container(
          constraints: const BoxConstraints(minHeight: 32),
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 4),
          decoration: BoxDecoration(
            color: AppTheme.surface,
            borderRadius: BorderRadius.circular(AppTheme.radiusPill),
            border: Border.all(color: AppTheme.rule),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              LucideIcon(LucideIcons.notebookPen, size: 15, color: AppTheme.teal),
              const SizedBox(width: 6),
              Text(
                tr('commentary.commentary_pane.aantekening'),
                style: AppTheme.pillLabel.copyWith(color: AppTheme.inkSoft),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The `Inleiding` / `Vers N` heading of an entry.
///
/// A heading for screen readers, so the entries can be skimmed by heading.
/// After a jump it briefly glows, so it reads as the target rather than just
/// where the scroll happened to stop; under reduced motion the glow is a
/// plain tint that is simply removed again.
class _VerseLabel extends StatelessWidget {
  const _VerseLabel(
    this.label, {
    this.pulse = false,
    this.reduceMotion = false,
  });

  final String label;
  final bool pulse;
  final bool reduceMotion;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);

    Widget heading(double glow) => Container(
      // The glow hangs outside the text, so the heading itself never moves.
      transform: Matrix4.translationValues(-8, 0, 0),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: glow <= 0
          ? null
          : BoxDecoration(
              color: AppTheme.teal.withValues(alpha: 0.22 * glow),
              borderRadius: BorderRadius.circular(AppTheme.radiusSm),
            ),
      child: Text(label, style: AppTheme.h2),
    );

    final Widget child;
    if (!pulse) {
      child = heading(0);
    } else if (reduceMotion) {
      child = heading(1);
    } else {
      child = TweenAnimationBuilder<double>(
        tween: Tween(begin: 1, end: 0),
        duration: const Duration(milliseconds: 1300),
        curve: Curves.easeIn,
        builder: (context, t, _) => heading(t),
      );
    }

    return Semantics(header: true, child: child);
  }
}

/// The Grondtekst tab: the STEPBible Hebrew/Greek, word by word.
///
/// The server already truncates this chapter to the free allowance and
/// reports `locked` when it did (see `gateOriginal` in `lib/proContent.ts`),
/// so the pane never gates on the client - it renders whatever verses arrived
/// and, when locked, fades the tail and shows the upgrade prompt beneath it.
/// Mirrors how [CommentaryPane] above handles its own `locked` flag.
///
/// The CC BY 4.0 attribution at the foot is a licence condition, not a
/// footnote, so it renders even when the word list is short, including in
/// the free preview.
class OriginalTextPane extends ConsumerWidget {
  const OriginalTextPane({super.key, required this.location});

  final ReaderLocation location;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final originalAsync = ref.watch(
      originalChapterProvider(
        ChapterRef('stepbible', location.book, location.chapter),
      ),
    );

    return originalAsync.when(
      loading: () => const ReaderSkeleton(),
      error: (_, __) => ReaderEmptyState(
        drawing: 'letter',
        title: tr('commentary.commentary_pane.geen-grondtekst'),
        description:
            tr('commentary.commentary_pane.de-hebreeuwse-griekse-tekst-is-voor'),
      ),
      data: (original) => ListView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 40),
        children: [
          // Mirrors CommentaryPane above: the server already withholds
          // everything past the free preview, so this mask is cosmetic - it
          // makes the truncation read as "the text trails off" rather than
          // "the text stops dead".
          if (original.locked)
            ShaderMask(
              shaderCallback: (bounds) => const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.black, Colors.black, Colors.transparent],
                stops: [0.0, 0.82, 1.0],
              ).createShader(bounds),
              blendMode: BlendMode.dstIn,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final verse in original.verses)
                    OriginalVerseBlock(verse: verse),
                ],
              ),
            )
          else
            for (final verse in original.verses)
              OriginalVerseBlock(verse: verse),
          if (original.locked) const _OriginalTextPaywall(),
          const SizedBox(height: 20),
          const RuleLine(),
          const SizedBox(height: 12),
          Text(original.attribution, style: AppTheme.small),
        ],
      ),
    );
  }
}

/// One verse, word by word, right to left for Hebrew and left to right for
/// Greek: four to a line, each centred over its sound, meaning and number.
class OriginalVerseBlock extends StatelessWidget {
  const OriginalVerseBlock({super.key, required this.verse, this.heading = true});

  final OriginalVerse verse;

  /// Off in the sheet of one verse, whose title already names it.
  final bool heading;

  static final _hebrew = RegExp('[\u0590-\u05FF]');

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final direction =
        verse.words.any((w) => _hebrew.hasMatch(w.original))
        ? TextDirection.rtl
        : TextDirection.ltr;
    return Padding(
      padding: const EdgeInsets.only(bottom: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (heading) ...[
            Semantics(
              header: true,
              child: Text(tr('commentary.commentary_pane.vers', {'number': verse.number}), style: AppTheme.h3),
            ),
            const SizedBox(height: 10),
          ],
          LayoutBuilder(
            builder: (context, box) {
              const gap = 6.0;
              // Four no longer fit once the reader has set large system text.
              final columns = MediaQuery.textScalerOf(context).scale(10) > 13 ? 3 : 4;
              final width = (box.maxWidth - (columns - 1) * gap) / columns - 0.01;
              return Wrap(
                textDirection: direction,
                spacing: gap,
                runSpacing: 13,
                children: [
                  for (final word in verse.words)
                    SizedBox(width: width, child: _OriginalWord(word: word)),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _OriginalWord extends StatelessWidget {
  const _OriginalWord({required this.word});

  final OriginalWord word;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: tr('commentary.commentary_pane.strong', {'transliteration': word.transliteration, 'gloss': word.gloss, 'strongs': word.strongs}),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // A long word shrinks to its column instead of breaking in two.
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              word.original,
              textDirection: OriginalVerseBlock._hebrew.hasMatch(word.original)
                  ? TextDirection.rtl
                  : TextDirection.ltr,
              style: TextStyle(fontSize: 18, height: 1.4, color: AppTheme.ink),
            ),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              word.transliteration,
              style: AppTheme.small.copyWith(fontSize: 10.5, fontStyle: FontStyle.italic),
            ),
          ),
          if (word.gloss.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              word.gloss,
              textAlign: TextAlign.center,
              style: AppTheme.meta.copyWith(fontSize: 11.5, color: AppTheme.inkSoft),
            ),
          ],
          if (word.strongs.isNotEmpty) ...[
            const SizedBox(height: 4),
            ReaderTag(word.strongs),
          ],
        ],
      ),
    );
  }
}

/// Shown under the preview when the server withheld the rest of the chapter.
///
/// The entries above are real commentary, not a teaser: the free allowance is
/// the opening of the chapter, so the reader can see what they would be buying
/// before being asked to buy it.
///
/// Mirrors how `CommentaryComponent.tsx` invokes `UpgradePrompt` (around
/// lines 536-546): same title, body and CTA copy, same `commentary` surface.
class _CommentaryPaywall extends ConsumerWidget {
  const _CommentaryPaywall();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Study material as the personal limit after the reverse trial: today's
    // chapter was opened elsewhere, so this one shows no preview at all.
    if (ref.watch(limitedFeatureProvider) == ProFeature.study) {
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: UpgradePrompt(
          surface: 'commentary',
          title: tr('commentary.commentary_pane.je-studiehoofdstuk-voor-vandaag-is-gebruikt'),
          body: PersonalPlanCopy.reason(ProFeature.study),
          cta: tr('commentary.commentary_pane.verder-lezen-met-pro'),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: UpgradePrompt(
        surface: 'commentary',
        title: tr('commentary.commentary_pane.lees-het-volledige-commentaar'),
        body:
            tr('commentary.commentary_pane.je-leest-nu-het-begin-met'),
        cta: tr('commentary.commentary_pane.verder-lezen-met-pro'),
      ),
    );
  }
}

/// Shown under the preview when the server withheld the rest of the chapter.
///
/// The verses above are the real grondtekst, not a teaser: the free allowance
/// is the opening of the chapter, so the reader sees what they would be
/// buying before being asked to buy it.
///
/// Mirrors `_CommentaryPaywall` above and how `OriginalText.tsx` invokes
/// `UpgradePrompt`, on the same `original_text` surface.
class _OriginalTextPaywall extends ConsumerWidget {
  const _OriginalTextPaywall();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(limitedFeatureProvider) == ProFeature.study) {
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: UpgradePrompt(
          surface: 'original_text',
          title: tr('commentary.commentary_pane.je-studiehoofdstuk-voor-vandaag-is-gebruikt'),
          body: PersonalPlanCopy.reason(ProFeature.study),
          cta: tr('commentary.commentary_pane.verder-lezen-met-pro'),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: UpgradePrompt(
        surface: 'original_text',
        title: tr('commentary.commentary_pane.bekijk-de-volledige-grondtekst'),
        body:
            tr('commentary.commentary_pane.je-ziet-nu-het-begin-van'),
        cta: tr('commentary.commentary_pane.verder-lezen-met-pro'),
      ),
    );
  }
}
