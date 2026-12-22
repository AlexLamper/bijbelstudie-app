import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_widgets.dart';
import '../../../core/ui/skeleton.dart';
import '../domain/bronnen_models.dart';
import 'bronnen_providers.dart';

/// `/bronnen` - the confessions, catechism booklets and liturgical forms of
/// the Dutch Reformed tradition, read in the app itself rather than linked
/// out to. Shown as shelves of typographic book covers, one shelf per group;
/// searching or picking a group switches to a grid of larger covers.
class BronnenScreen extends ConsumerWidget {
  const BronnenScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    AppTheme.dependOn(context);
    final index = ref.watch(bronnenIndexProvider);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        top: false,
        bottom: false,
        child: Column(
          children: [
            Container(
              width: double.infinity,
              color: AppTheme.paper,
              padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(left: 8, top: 4),
                    child: IconButton(
                      tooltip: 'Terug',
                      onPressed: () =>
                          context.canPop() ? context.pop() : context.go('/dashboard'),
                      icon: Icon(Icons.arrow_back_ios_new, size: 20, color: AppTheme.inkSoft),
                      constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.fromLTRB(20, 2, 20, 0),
                    child: GradientHeader(
                      title: 'Bibliotheek',
                      subtitle: 'Belijdenis, catechismus, formulieren en kerkorde',
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: index.when(
                loading: () => const SkeletonList(rows: 6),
                error: (error, _) => AppEmptyState(
                  icon: Icons.wifi_off_outlined,
                  title: 'Bibliotheek niet geladen',
                  description: '$error'.replaceFirst('Exception: ', ''),
                  action: SiteButton(
                    label: 'Opnieuw proberen',
                    expand: false,
                    onPressed: () => ref.invalidate(bronnenIndexProvider),
                  ),
                ),
                data: (data) {
                  if (data.grouped.isEmpty) {
                    return const AppEmptyState(
                      icon: Icons.menu_book_outlined,
                      title: 'Nog niets in de bibliotheek',
                      description: 'Er zijn nog geen teksten beschikbaar.',
                    );
                  }
                  return _Library(index: data);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Folds case and the accents that Dutch titles carry, so "geloofsbelijdenis"
/// finds "Geloofsbelijdenis" and "voor" finds "vóór".
String _fold(String value) {
  const from = 'àáâäèéêëìíîïòóôöùúûüç';
  const to = 'aaaaeeeeiiiioooouuuuc';
  final lower = value.toLowerCase();
  final out = StringBuffer();
  for (final rune in lower.runes) {
    final ch = String.fromCharCode(rune);
    final at = from.indexOf(ch);
    out.write(at >= 0 ? to[at] : ch);
  }
  return out.toString();
}

bool _matches(BronWorkSummary work, String query) {
  if (query.isEmpty) return true;
  final haystack = _fold('${work.title} ${work.shortTitle} ${work.author ?? ''} ${work.year}');
  return query.split(RegExp(r'\s+')).every(haystack.contains);
}

class _Library extends ConsumerStatefulWidget {
  const _Library({required this.index});

  final BronnenIndex index;

  @override
  ConsumerState<_Library> createState() => _LibraryState();
}

class _LibraryState extends ConsumerState<_Library> {
  final _controller = TextEditingController();

  /// The selected group id, or null for "Alles".
  String? _group;
  String _raw = '';

  /// Group id used for works whose group the app does not know ("Overig").
  static const _otherId = '__other__';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String get _query => _fold(_raw.trim());

  /// (id, label, works) per non-empty group; works are unfiltered.
  List<({String id, String label, List<BronWorkSummary> works})> get _groups => [
    for (final (group, works) in widget.index.grouped)
      (id: group.id.isEmpty ? _otherId : group.id, label: group.label, works: works),
  ];

  void _setQuery(String value) => setState(() => _raw = value);

  void _reset() {
    _controller.clear();
    setState(() {
      _raw = '';
      _group = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final query = _query;
    final groups = _groups;
    // A group that vanished after a refresh falls back to "Alles".
    final selected = groups.any((g) => g.id == _group) ? _group : null;

    final visible = [
      for (final g in groups)
        if (selected == null || g.id == selected)
          (
            id: g.id,
            label: g.label,
            works: g.works.where((w) => _matches(w, query)).toList(growable: false),
          ),
    ].where((g) => g.works.isNotEmpty).toList(growable: false);

    final flat = [for (final g in visible) ...g.works];
    final gridMode = query.isNotEmpty || selected != null;

    int countFor(String? id) => [
      for (final g in groups)
        if (id == null || g.id == id) ...g.works.where((w) => _matches(w, query)),
    ].length;

    String gridLabel() {
      if (query.isNotEmpty) {
        final n = flat.length;
        return '${n == 1 ? '1 resultaat' : '$n resultaten'} voor "${_raw.trim()}"';
      }
      return '${visible.first.label} \u00b7 ${flat.length}';
    }

    return RefreshIndicator(
      color: AppTheme.teal,
      onRefresh: () => ref.refresh(bronnenIndexProvider.future),
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              child: _SearchField(
                controller: _controller,
                onChanged: _setQuery,
                onClear: () {
                  _controller.clear();
                  _setQuery('');
                },
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: SizedBox(
              height: 60,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                children: [
                  _Chip(
                    label: 'Alles',
                    count: countFor(null),
                    selected: selected == null,
                    onTap: () => setState(() => _group = null),
                  ),
                  for (final g in groups) ...[
                    const SizedBox(width: 8),
                    _Chip(
                      label: g.label,
                      count: countFor(g.id),
                      selected: selected == g.id,
                      onTap: () => setState(() => _group = g.id),
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (flat.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: AppEmptyState(
                icon: Icons.search_off_outlined,
                title: 'Niets gevonden',
                description: 'Probeer een andere titel, auteur of jaartal.',
                action: SiteButton(label: 'Alles tonen', expand: false, onPressed: _reset),
              ),
            )
          else if (gridMode) ...[
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
                child: Text(
                  gridLabel(),
                  style: AppTheme.caption.copyWith(fontWeight: FontWeight.w500),
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 40),
              sliver: SliverGrid.builder(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 16,
                  mainAxisSpacing: 24,
                  mainAxisExtent: 204 + 10 + 18,
                ),
                itemCount: flat.length,
                itemBuilder: (context, i) => BronCover(work: flat[i], large: true),
              ),
            ),
          ] else
            SliverPadding(
              padding: const EdgeInsets.only(top: 12, bottom: 40),
              sliver: SliverList.builder(
                itemCount: visible.length,
                itemBuilder: (context, i) => _Shelf(label: visible[i].label, works: visible[i].works),
              ),
            ),
        ],
      ),
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({required this.controller, required this.onChanged, required this.onClear});

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final scheme = Theme.of(context).colorScheme;
    return Container(
      height: 48,
      padding: const EdgeInsets.only(left: 14, right: 4),
      decoration: BoxDecoration(
        color: AppTheme.paperRaised,
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        border: Border.all(color: scheme.outline),
      ),
      child: Row(
        children: [
          Icon(Icons.search, size: 20, color: AppTheme.inkFaint),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: controller,
              onChanged: onChanged,
              textInputAction: TextInputAction.search,
              cursorColor: AppTheme.teal,
              style: TextStyle(fontSize: 16, color: AppTheme.ink),
              decoration: InputDecoration(
                isDense: true,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                filled: false,
                hintText: 'Zoek op titel, auteur of jaar',
                hintStyle: TextStyle(fontSize: 16, color: AppTheme.inkFaint),
              ),
            ),
          ),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: controller,
            builder: (context, value, _) => value.text.isEmpty
                ? const SizedBox(width: 40)
                : IconButton(
                    tooltip: 'Wis zoekopdracht',
                    onPressed: onClear,
                    icon: Icon(Icons.close, size: 18, color: AppTheme.inkMuted),
                    constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                  ),
          ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final fg = selected ? AppTheme.tealStrong : AppTheme.inkSoft;
    return Semantics(
      button: true,
      selected: selected,
      label: '$label, $count',
      child: Material(
        color: selected ? AppTheme.tealSoft : AppTheme.paperRaised,
        shape: StadiumBorder(
          side: BorderSide(color: selected ? AppTheme.teal : Theme.of(context).colorScheme.outline),
        ),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Container(
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            alignment: Alignment.center,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: fg),
                ),
                const SizedBox(width: 6),
                Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: selected ? fg : AppTheme.inkFaint,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Shelf extends StatelessWidget {
  const _Shelf({required this.label, required this.works});

  final String label;
  final List<BronWorkSummary> works;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 18,
                height: 24 / 18,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.18,
                color: AppTheme.ink,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Stack(
            children: [
              // The shelf board the covers stand on.
              Positioned(
                left: 0,
                right: 0,
                top: 170,
                height: 8,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: AppTheme.paperRaised,
                    border: Border(top: BorderSide(color: scheme.outline)),
                  ),
                ),
              ),
              SizedBox(
                height: 168 + 18 + 18,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  itemCount: works.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 14),
                  itemBuilder: (context, i) => SizedBox(
                    width: 120,
                    child: BronCover(work: works[i], large: false),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Calm, distinct cover tones. Kept dark with cream lettering so a cover reads
/// the same on a light and a dark page.
const _coverPalette = <Color>[
  Color(0xFF1D3B37),
  Color(0xFF4A2329),
  Color(0xFF213049),
  Color(0xFF3B3820),
  Color(0xFF1E3747),
  Color(0xFF44252F),
  Color(0xFF2C3A29),
  Color(0xFF4A3923),
  Color(0xFF342A45),
  Color(0xFF2F3A3F),
];

/// Deterministic colour for a work: FNV-1a over its slug, so it never changes
/// between launches or when the list is filtered.
Color coverColorFor(String slug) {
  var hash = 0x811c9dc5;
  for (final unit in slug.codeUnits) {
    hash = ((hash ^ unit) * 0x01000193) & 0xFFFFFFFF;
  }
  return _coverPalette[hash % _coverPalette.length];
}

const _cream = Color(0xFFF4EEE3);

/// A typographic book cover with its caption; opens the work.
class BronCover extends ConsumerWidget {
  const BronCover({super.key, required this.work, required this.large});

  final BronWorkSummary work;
  final bool large;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    AppTheme.dependOn(context);
    final position = ref.watch(bronPositionProvider(work.slug)).value;
    double? progress;
    if (position != null && work.sections.isNotEmpty) {
      final at = work.sections.indexWhere((s) => s.id == position);
      if (at >= 0) progress = (at + 1) / work.sections.length;
    }

    final height = large ? 204.0 : 168.0;
    final titleSize = large ? 18.0 : 15.0;
    final padding = large
        ? const EdgeInsets.fromLTRB(22, 16, 14, 16)
        : const EdgeInsets.fromLTRB(16, 12, 8, 12);

    return Semantics(
      button: true,
      label: '${work.title}, ${work.countLabel}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () async {
          await context.push('/bronnen/${work.slug}');
          // The reader may have moved the bookmark.
          ref.invalidate(bronPositionProvider(work.slug));
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              height: height,
              width: double.infinity,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: coverColorFor(work.slug),
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(3),
                  bottomLeft: Radius.circular(3),
                  topRight: Radius.circular(8),
                  bottomRight: Radius.circular(8),
                ),
                boxShadow: const [
                  BoxShadow(color: Color(0x66000000), blurRadius: 14, offset: Offset(0, 6)),
                ],
              ),
              child: Stack(
                children: [
                  // Spine shade.
                  const Positioned(
                    left: 0,
                    top: 0,
                    bottom: 0,
                    width: 8,
                    child: ColoredBox(color: Color(0x40000000)),
                  ),
                  Padding(
                    padding: padding,
                    child: LayoutBuilder(
                      builder: (context, box) {
                        final style = TextStyle(
                          fontFamily: AppTheme.serifFontName,
                          fontWeight: FontWeight.w500,
                          letterSpacing: -0.01 * titleSize,
                          color: _cream,
                          height: large ? 23 / 18 : 19 / 15,
                        );
                        final size = _fitSize(work.shortTitle.isEmpty ? work.title : work.shortTitle, style, titleSize, box.maxWidth);
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (work.year.isNotEmpty)
                              Text(
                                work.year,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  height: 16 / 12,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: 0.36,
                                  color: Color(0xB3F4EEE3),
                                ),
                              ),
                            const SizedBox(height: 6),
                            Flexible(
                              child: Text(
                                work.shortTitle.isEmpty ? work.title : work.shortTitle,
                                maxLines: large ? 6 : 5,
                                overflow: TextOverflow.ellipsis,
                                style: style.copyWith(fontSize: size),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                  if (progress != null)
                    Positioned(
                      left: 8,
                      right: 0,
                      bottom: 0,
                      height: 3,
                      child: Stack(
                        children: [
                          const Positioned.fill(child: ColoredBox(color: Color(0x59000000))),
                          FractionallySizedBox(
                            widthFactor: progress,
                            child: const ColoredBox(color: Color(0xFF2DD4BF)),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            SizedBox(height: large ? 10 : 18),
            Text(
              work.countLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTheme.caption.copyWith(fontWeight: FontWeight.w500),
            ),
          ],
        ),
      ),
    );
  }

  /// Shrinks the title until its longest word fits the cover, so a word like
  /// "Geloofsbelijdenis" is never cut mid-word.
  static double _fitSize(String text, TextStyle style, double max, double width) {
    var size = max;
    final words = text.split(RegExp(r'\s+'));
    while (size > 11) {
      var fits = true;
      for (final word in words) {
        final painter = TextPainter(
          text: TextSpan(text: word, style: style.copyWith(fontSize: size)),
          textDirection: TextDirection.ltr,
          maxLines: 1,
        )..layout();
        if (painter.width > width) {
          fits = false;
          break;
        }
      }
      if (fits) break;
      size -= 0.5;
    }
    return size;
  }
}

class BronWorkCard extends StatelessWidget {
  const BronWorkCard({super.key, required this.work, required this.onOpen});

  final BronWorkSummary work;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return AppCard(
      radius: AppTheme.radiusMd,
      padding: const EdgeInsets.all(16),
      onTap: onOpen,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(work.title, style: AppTheme.displayTitle),
          if (work.byline.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(work.byline, style: AppTheme.caption),
          ],
          if (work.description.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              work.description,
              style: AppTheme.bodyMuted,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          const SizedBox(height: 10),
          Text(
            work.countLabel,
            style: AppTheme.caption.copyWith(
              fontWeight: FontWeight.w600,
              color: AppTheme.tealStrong,
            ),
          ),
        ],
      ),
    );
  }
}
