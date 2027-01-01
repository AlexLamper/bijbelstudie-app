import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_button.dart';
import '../../../core/ui/app_widgets.dart';
import '../../../core/ui/lucide_icon.dart';
import '../../../core/ui/page_header.dart';
import '../../../core/ui/skeleton.dart';
import '../../bible/present/bible_providers.dart' show readerLocationProvider;
import '../../bible/present/read_screen.dart' show pendingVerseAnchorProvider;
import '../../bible/present/reader_kit.dart';
import '../../settings/data/reading_settings.dart';
import '../../settings/present/settings_controls.dart' show SettingsSwitch;
import '../data/bronnen_prefs.dart';
import '../domain/bronnen_models.dart';
import 'bronnen_blocks.dart';
import 'bronnen_providers.dart';
import 'bronnen_toc.dart';
import '../../../i18n/i18n.dart';

/// `/bronnen/:slug/:sectionId` - the reader. One page per section, swiped
/// sideways; the section the reader is on is remembered per work so the work
/// page can offer "Verder lezen".
class BronSectionReaderScreen extends ConsumerWidget {
  const BronSectionReaderScreen({super.key, required this.slug, required this.sectionId});

  final String slug;
  final String sectionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    AppTheme.dependOn(context);
    final work = ref.watch(bronWorkProvider(slug));
    return work.when(
      loading: () => _Waiting(slug: slug, child: const SkeletonList(rows: 6)),
      error: (error, _) => _Waiting(
        slug: slug,
        child: AppEmptyState(
          icon: Icons.wifi_off_outlined,
          title: tr('bronnen.section_reader_screen.tekst-niet-geladen'),
          description: '$error'.replaceFirst('Exception: ', ''),
          action: AppButton(
            label: tr('bronnen.section_reader_screen.opnieuw-proberen'),
            expand: false,
            onPressed: () => ref.invalidate(bronWorkProvider(slug)),
          ),
        ),
      ),
      data: (work) => BronSectionPager(work: work, initialSectionId: sectionId),
    );
  }
}

/// The pager itself, split out so a test can pump it with a work in hand.
void _back(BuildContext context, String slug) =>
    context.canPop() ? context.pop() : context.go('/bronnen/$slug');

/// The page while its text is not there yet: only the way back.
class _Waiting extends StatelessWidget {
  const _Waiting({required this.slug, required this.child});

  final String slug;
  final Widget child;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppTheme.surface,
    body: Column(
      children: [
        PageHeader(
          title: '',
          topInset: MediaQuery.paddingOf(context).top,
          onBack: () => _back(context, slug),
        ),
        Expanded(child: child),
      ],
    ),
  );
}

class BronSectionPager extends ConsumerStatefulWidget {
  const BronSectionPager({super.key, required this.work, required this.initialSectionId});

  final BronWork work;
  final String initialSectionId;

  @override
  ConsumerState<BronSectionPager> createState() => _BronSectionPagerState();
}

class _BronSectionPagerState extends ConsumerState<BronSectionPager> {
  late int _index;
  late final PageController _controller;

  BronWork get _work => widget.work;

  @override
  void initState() {
    super.initState();
    _index = _work.indexOfSection(widget.initialSectionId).clamp(0, _work.sections.length - 1);
    _controller = PageController(initialPage: _index);
    _remember();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _remember() {
    final slug = _work.slug;
    final id = _work.sections[_index].id;
    unawaited(
      BronnenPrefs.setPosition(slug, id).then((_) {
        if (mounted) ref.invalidate(bronPositionProvider(slug));
      }),
    );
  }

  void _onPageChanged(int index) {
    setState(() => _index = index);
    _remember();
    _markDone();
  }

  /// The last section has been seen down to its end; it may still be sliding in.
  bool _endSeen = false;
  bool _done = false;

  bool _onScroll(int index, Notification notification) {
    final metrics = switch (notification) {
      ScrollMetricsNotification(:final metrics) => metrics,
      ScrollNotification(:final metrics) => metrics,
      _ => null,
    };
    if (metrics != null &&
        metrics.axis == Axis.vertical &&
        index == _work.sections.length - 1 &&
        metrics.extentAfter < 40) {
      _endSeen = true;
      _markDone();
    }
    return false;
  }

  /// The work counts as read once its last section has been read to the end.
  void _markDone() {
    if (_done || !_endSeen || _index != _work.sections.length - 1) return;
    _done = true;
    final slug = _work.slug;
    unawaited(
      BronnenPrefs.setDone(slug).then((_) {
        if (mounted) ref.invalidate(bronDoneProvider(slug));
      }),
    );
  }

  Future<void> _showContents() async {
    final picked = await showBronTocSheet(
      context,
      title: _work.shortTitle,
      sections: [for (final s in _work.sections) s.head],
      currentId: _work.sections[_index].id,
    );
    if (picked == null || !mounted) return;
    final target = _work.indexOfSection(picked);
    if (target < 0 || target == _index) return;
    _controller.jumpToPage(target);
  }

  void _goTo(int target) {
    if (target < 0 || target >= _work.sections.length) return;
    _controller.animateToPage(
      target,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _showOptions() {
    return showReaderSheet<void>(
      context: context,
      builder: (sheetContext) => Consumer(
        builder: (context, ref, _) {
          AppTheme.dependOn(context);
          final expandAll = ref.watch(bronExpandAllProvider);
          void toggle() => ref.read(bronExpandAllProvider.notifier).set(!expandAll);
          return Padding(
            padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.paddingOf(context).bottom),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const ReaderSheetGrab(),
                Text(tr('bronnen.section_reader_screen.leesopties'), style: AppTheme.h2),
                Semantics(
                  toggled: expandAll,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: AppHaptics.select(toggle),
                    child: Padding(
                      padding: const EdgeInsets.only(top: 14, bottom: 6),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  tr('bronnen.section_reader_screen.schriftteksten-voluit'),
                                  style: AppTheme.body.copyWith(
                                    fontWeight: FontWeight.w600,
                                    height: 1.5,
                                    color: AppTheme.ink,
                                  ),
                                ),
                                const SizedBox(height: 1),
                                Text(
                                  tr('bronnen.section_reader_screen.toon-de-bijbelverzen-direct-onder-de'),
                                  style: AppTheme.small,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          SettingsSwitch(value: expandAll),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _openRef(BronRef r) {
    if (!r.isResolved) return;
    final verses = r.verses;
    ref
        .read(pendingVerseAnchorProvider.notifier)
        .set(verses == null || verses.isEmpty ? null : verses.first);
    ref.read(readerLocationProvider.notifier).openChapter(book: r.readerBook, chapter: r.chapter);
    context.go('/read');
  }

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final expandAll = ref.watch(bronExpandAllProvider);
    final fontSize = ref.watch(readingSettingsProvider.select((s) => s.fontSize.points));
    final section = _work.sections[_index];

    return Scaffold(
      backgroundColor: AppTheme.surface,
      body: Column(
        children: [
          _ReaderHeader(
            work: _work.shortTitle,
            section: section.label,
            onBack: () => _back(context, _work.slug),
            onContents: _showContents,
            onOptions: _showOptions,
          ),
          Expanded(
            child: PageView.builder(
              controller: _controller,
              itemCount: _work.sections.length,
              onPageChanged: _onPageChanged,
              itemBuilder: (context, i) => NotificationListener<Notification>(
                onNotification: (notification) => _onScroll(i, notification),
                child: BronSectionView(
                  key: PageStorageKey('bron:${_work.slug}:${_work.sections[i].id}'),
                  section: _work.sections[i],
                  fontSize: fontSize,
                  expandAll: expandAll,
                  onOpenRef: _openRef,
                  previous: i > 0 ? _work.sections[i - 1].head : null,
                  next: i < _work.sections.length - 1 ? _work.sections[i + 1].head : null,
                  onPrevious: () => _goTo(i - 1),
                  onNext: () => _goTo(i + 1),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The work above the section, on the white of the text below it.
class _ReaderHeader extends StatelessWidget {
  const _ReaderHeader({
    required this.work,
    required this.section,
    required this.onBack,
    required this.onContents,
    required this.onOptions,
  });

  final String work;
  final String section;
  final VoidCallback onBack;
  final VoidCallback onContents;
  final VoidCallback onOptions;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Container(
      padding: EdgeInsets.fromLTRB(10, 14 + MediaQuery.paddingOf(context).top, 12, 8),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        border: Border(bottom: BorderSide(color: AppTheme.rule)),
      ),
      child: Row(
        children: [
          ReaderIconButton(
            icon: LucideIcons.chevronLeft,
            size: 25,
            tooltip: tr('bronnen.section_reader_screen.terug'),
            onTap: onBack,
          ),
          const SizedBox(width: 2),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(work, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTheme.small),
                Semantics(
                  header: true,
                  child: Text(
                    section,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.h2,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 2),
          ReaderIconButton(icon: LucideIcons.list, size: 22, tooltip: tr('bronnen.section_reader_screen.inhoud'), onTap: onContents),
          const SizedBox(width: 2),
          ReaderIconButton(
            icon: LucideIcons.slidersHorizontal,
            tooltip: tr('bronnen.section_reader_screen.leesopties'),
            onTap: onOptions,
          ),
        ],
      ),
    );
  }
}
