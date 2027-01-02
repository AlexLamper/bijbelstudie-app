import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/data/account_scope.dart';
import '../../../core/db/content_cache.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_widgets.dart';
import '../../../core/ui/lucide_icon.dart';
import '../../../core/ui/page_header.dart';
import '../../notes/present/note_art.dart';
import '../../../core/ui/skeleton.dart';
import '../../auth/present/auth_controller.dart' show sessionAccountProvider;
import '../../bible/data/bible_repository.dart';
import '../../bible/domain/bible_models.dart';
import '../../bible/present/bible_providers.dart';
import '../../bible/present/read_screen.dart' show pendingVerseAnchorProvider;
import '../../../i18n/i18n.dart';

/// Server-side search with a local history.
///
/// The device only holds the chapters it has read, so searching locally would
/// silently miss most of the Bible. History is local because it is personal
/// and needs to work offline.
class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key, this.initialBook, this.scopeToBook = false});

  /// The book the caller was reading, used for the "alleen dit boek" scope.
  /// Falls back to the reader's own location when absent, which is what every
  /// caller that does not care about scope gets.
  final String? initialBook;

  /// Opens with the scope already narrowed to [initialBook] instead of the
  /// whole Bible. Ignored when no book is given.
  final bool scopeToBook;

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final TextEditingController _controller = TextEditingController();
  SearchResults? _results;
  bool _loading = false;
  String? _error;
  List<String> _history = const [];
  bool _wholeBible = true;

  /// What the shown results were asked for; it is marked in the verses.
  String _query = '';

  @override
  void initState() {
    super.initState();
    if (widget.scopeToBook && widget.initialBook != null) _wholeBible = false;
    _loadHistory();
  }

  /// The book the "alleen dit boek" scope means.
  String _scopeBook(ReaderLocation location) => widget.initialBook ?? location.book;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _loadHistory() async {
    final cache = ref.read(contentCacheProvider);
    if (cache == null) return;
    final history = await cache.recentSearches(account: await _account());
    if (mounted) setState(() => _history = history);
  }

  /// Search history is per account, not per device.
  Future<String?> _account() => AccountScope.resolve(ref.read(sessionAccountProvider));

  Future<void> _run(String query) async {
    final trimmed = query.trim();
    if (trimmed.length < 2) return;

    final location = ref.read(readerLocationProvider);
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final results = await ref
          .read(bibleRepositoryProvider)
          .search(
            query: trimmed,
            versionId: location.versionId,
            book: _wholeBible ? null : _scopeBook(location),
          );
      await ref
          .read(contentCacheProvider)
          ?.recordSearch(trimmed, account: await _account());
      await _loadHistory();
      if (mounted) {
        setState(() {
          _results = results;
          _query = trimmed;
        });
      }
    } on ContentNotLicensedException {
      if (mounted) {
        setState(() => _error = tr('search.search_screen.deze-vertaling-is-niet-beschikbaar-in'));
      }
    } catch (_) {
      if (mounted) setState(() => _error = tr('search.search_screen.zoeken-mislukt-controleer-je-verbinding'));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final location = ref.watch(readerLocationProvider);

    return Scaffold(
      backgroundColor: AppTheme.surface,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            PageHeader(
              title: tr('search.search_screen.zoeken'),
              onBack: context.canPop() ? () => context.pop() : null,
              topPadding: 10,
              bottomPadding: 6,
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 12),
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: AppTheme.rule)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: _controller,
                    textInputAction: TextInputAction.search,
                    onSubmitted: _run,
                    style: AppTheme.body.copyWith(color: AppTheme.ink),
                    decoration: InputDecoration(
                      hintText: tr('search.search_screen.zoek-in-de-bijbel'),
                      isDense: true,
                      prefixIcon: Center(
                        widthFactor: 1,
                        child: LucideIcon(LucideIcons.search, size: 18, color: AppTheme.inkMuted),
                      ),
                      prefixIconConstraints: const BoxConstraints.tightFor(width: 44, height: 44),
                      suffixIcon: IconButton(
                        tooltip: tr('search.search_screen.zoeken'),
                        padding: EdgeInsets.zero,
                        icon: LucideIcon(
                          LucideIcons.arrowRight,
                          size: 21,
                          color: AppTheme.inkMuted,
                          strokeWidth: 2.2,
                        ),
                        onPressed: () => _run(_controller.text),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      AppFilterPill(
                        label: tr('search.search_screen.hele-bijbel'),
                        selected: _wholeBible,
                        onTap: () => setState(() => _wholeBible = true),
                      ),
                      AppFilterPill(
                        label: tr('search.search_screen.alleen', {'book': _scopeBook(location)}),
                        selected: !_wholeBible,
                        onTap: () => setState(() => _wholeBible = false),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Expanded(child: Material(color: AppTheme.paper, child: _body(location))),
          ],
        ),
      ),
    );
  }

  Widget _body(ReaderLocation location) {
    if (_loading) return const SkeletonList(rows: 6);
    if (_error != null) {
      return _centered(ArtState(art: 'lamp', asleep: true, size: 116, title: tr('search.search_screen.zoeken-mislukt'), description: _error));
    }

    final results = _results;
    if (results == null) return _historyList();

    if (results.hits.isEmpty) {
      return _centered(
        ArtState(
          art: 'lamp',
          asleep: true,
          size: 116,
          title: tr('search.search_screen.niets-gevonden'),
          description: tr('search.search_screen.probeer-een-ander-woord-of-zoek'),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
      itemCount: results.hits.length + (results.truncated ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == results.hits.length) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Text(
              tr('search.search_screen.meer-resultaten-beschikbaar-verfijn-je-zoekopdra'),
              style: AppTheme.small,
            ),
          );
        }

        final hit = results.hits[index];
        return _row(
          onTap: () {
            ref.read(pendingVerseAnchorProvider.notifier).set(hit.verse);
            ref
                .read(readerLocationProvider.notifier)
                .openChapter(book: hit.book, chapter: hit.chapter);
            context.go('/read');
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(refLabel(hit.reference), style: AppTheme.link),
              const SizedBox(height: 2),
              Text.rich(
                _marked(hit.text),
                style: TextStyle(
                  fontFamily: AppTheme.serifFontName,
                  fontSize: 15.5,
                  height: 1.6,
                  color: AppTheme.readerInk,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  /// The verse with every occurrence of the search words marked.
  TextSpan _marked(String text) {
    final pattern = RegExp(RegExp.escape(_query), caseSensitive: false);
    final spans = <TextSpan>[];
    var at = 0;
    for (final m in pattern.allMatches(text)) {
      if (m.end == m.start) continue;
      spans
        ..add(TextSpan(text: text.substring(at, m.start)))
        ..add(
          TextSpan(
            text: m[0],
            style: TextStyle(
              fontWeight: FontWeight.w600,
              backgroundColor: AppTheme.tealSoft,
            ),
          ),
        );
      at = m.end;
    }
    spans.add(TextSpan(text: text.substring(at)));
    return TextSpan(children: spans);
  }

  Widget _row({required VoidCallback onTap, required Widget child}) {
    return InkWell(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: AppTheme.rule)),
        ),
        child: child,
      ),
    );
  }

  /// A drawing in the middle, scrollable when the keyboard leaves no room.
  Widget _centered(Widget child) =>
      Center(child: SingleChildScrollView(child: child));

  Widget _historyList() {
    if (_history.isEmpty) {
      return _centered(
        ArtState(
          art: 'lamp',
          size: 116,
          title: tr('search.search_screen.doorzoek-de-bijbel'),
          description: tr('search.search_screen.typ-een-woord-of-een-zinsdeel'),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 32),
      children: [
        Row(
          children: [
            Expanded(child: Text(tr('search.search_screen.recent-gezocht'), style: AppTheme.h3)),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () async {
                await ref
                    .read(contentCacheProvider)
                    ?.clearSearchHistory(account: await _account());
                await _loadHistory();
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(tr('search.search_screen.wissen'), style: AppTheme.link),
              ),
            ),
          ],
        ),
        for (final (i, query) in _history.indexed)
          InkWell(
            onTap: () {
              _controller.text = query;
              _run(query);
            },
            child: Container(
              constraints: const BoxConstraints(minHeight: 52),
              decoration: BoxDecoration(
                border: i == _history.length - 1
                    ? null
                    : Border(bottom: BorderSide(color: AppTheme.rule)),
              ),
              child: Row(
                children: [
                  LucideIcon(LucideIcons.history, size: 18, color: AppTheme.inkMuted),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      query,
                      style: AppTheme.bodyStrong.copyWith(fontSize: 15),
                    ),
                  ),
                  LucideIcon(LucideIcons.chevronRight, size: 17, color: AppTheme.inkFaint),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
