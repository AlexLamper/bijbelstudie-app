import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_button.dart';
import '../../../core/ui/app_widgets.dart';
import '../../../core/ui/lucide_icon.dart';
import '../../../core/ui/page_header.dart';
import '../../../core/ui/skeleton.dart';
import '../../learn/present/path_art/path_art_view.dart';
import '../domain/bronnen_models.dart';
import 'bronnen_parts.dart';
import 'bronnen_providers.dart';
import '../../../i18n/i18n.dart';

/// `/bronnen` - the confessions, catechism booklets and liturgical forms of
/// the Dutch Reformed tradition, read in the app itself rather than linked
/// out to. One tile with its own drawing per work, under the group it belongs
/// to; searching or picking a group shows only what fits.
class BronnenScreen extends ConsumerWidget {
  const BronnenScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    AppTheme.dependOn(context);
    final index = ref.watch(bronnenIndexProvider);

    return Scaffold(
      backgroundColor: AppTheme.canvas,
      body: Column(
        children: [
          PageHeader(
            title: tr('bronnen.bronnen_screen.bibliotheek'),
            surface: true,
            hairline: true,
            topInset: MediaQuery.paddingOf(context).top,
            onBack: () =>
                context.canPop() ? context.pop() : context.go('/dashboard'),
          ),
          Expanded(
            child: index.when(
              loading: () => const SkeletonList(rows: 6),
              error: (error, _) => AppEmptyState(
                icon: Icons.wifi_off_outlined,
                title: tr('bronnen.bronnen_screen.bibliotheek-niet-geladen'),
                description: '$error'.replaceFirst('Exception: ', ''),
                action: AppButton(
                  label: tr('bronnen.bronnen_screen.opnieuw-proberen'),
                  expand: false,
                  onPressed: () => ref.invalidate(bronnenIndexProvider),
                ),
              ),
              data: (data) {
                if (data.grouped.isEmpty) {
                  return AppEmptyState(
                    icon: Icons.menu_book_outlined,
                    title: tr('bronnen.bronnen_screen.nog-niets-in-de-bibliotheek'),
                    description: tr('bronnen.bronnen_screen.er-zijn-nog-geen-teksten-beschikbaar'),
                  );
                }
                return _Library(index: data);
              },
            ),
          ),
        ],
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
  final haystack = _fold(
    '${work.title} ${work.shortTitle} ${work.author ?? ''} ${work.year}',
  );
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
  List<({String id, String label, List<BronWorkSummary> works})> get _groups =>
      [
        for (final (group, works) in widget.index.grouped)
          (
            id: group.id.isEmpty ? _otherId : group.id,
            label: group.label,
            works: works,
          ),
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
            works: g.works
                .where((w) => _matches(w, query))
                .toList(growable: false),
          ),
    ].where((g) => g.works.isNotEmpty).toList(growable: false);

    final flat = [for (final g in visible) ...g.works];
    final gridMode = query.isNotEmpty || selected != null;

    int countFor(String? id) => [
      for (final g in groups)
        if (id == null || g.id == id)
          ...g.works.where((w) => _matches(w, query)),
    ].length;

    String gridLabel() {
      if (query.isNotEmpty) {
        final n = flat.length;
        return tr('bronnen.bronnen_screen.voor', {'n1Resultaat': n == 1 ? tr('bronnen.bronnen_screen.1-resultaat') : tr('bronnen.bronnen_screen.resultaten', {'n': n}), 'raw': _raw.trim()});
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
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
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
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
              child: Row(
                children: [
                  _Chip(
                    label: tr('bronnen.bronnen_screen.alles'),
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
            SliverToBoxAdapter(child: _NothingFound(onReset: _reset))
          else if (gridMode)
            SliverToBoxAdapter(
              child: BronRise(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        gridLabel(),
                        style: AppTheme.meta.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 10),
                      _WorkGrid(works: flat),
                    ],
                  ),
                ),
              ),
            )
          else
            SliverList.builder(
              itemCount: visible.length,
              itemBuilder: (context, i) => Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(visible[i].label, style: AppTheme.h2),
                    ),
                    const SizedBox(height: 10),
                    _WorkGrid(works: visible[i].works),
                  ],
                ),
              ),
            ),
          SliverPadding(
            padding: EdgeInsets.only(
              bottom: 24 + MediaQuery.paddingOf(context).bottom,
            ),
          ),
        ],
      ),
    );
  }
}

class _NothingFound extends StatelessWidget {
  const _NothingFound({required this.onReset});

  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 48),
      child: Column(
        children: [
          const ArtPicture('tablets', size: 110),
          const SizedBox(height: 6),
          Text(tr('bronnen.bronnen_screen.niets-gevonden'), style: AppTheme.h3),
          const SizedBox(height: 6),
          Text(
            tr('bronnen.bronnen_screen.probeer-een-andere-titel-auteur-of'),
            textAlign: TextAlign.center,
            style: AppTheme.meta,
          ),
          const SizedBox(height: 16),
          AppButton(
            label: tr('bronnen.bronnen_screen.alles-tonen'),
            kind: AppButtonKind.secondary,
            expand: false,
            onPressed: onReset,
          ),
        ],
      ),
    );
  }
}

/// `.field` with the search icon and, once something is typed, a way to clear it.
class _SearchField extends StatefulWidget {
  const _SearchField({
    required this.controller,
    required this.onChanged,
    required this.onClear,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  State<_SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends State<_SearchField> {
  final _focus = FocusNode();

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final style = AppTheme.body.copyWith(height: 1.3, color: AppTheme.ink);
    return ListenableBuilder(
      listenable: _focus,
      builder: (context, child) => Container(
        constraints: const BoxConstraints(minHeight: 44),
        padding: const EdgeInsets.only(left: 14, right: 2),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(AppTheme.radiusMd),
          border: Border.all(
            color: _focus.hasFocus ? AppTheme.lightTeal : AppTheme.ruleStrong,
          ),
          boxShadow: [
            if (_focus.hasFocus)
              BoxShadow(color: AppTheme.tealTint, spreadRadius: 3),
          ],
        ),
        child: child,
      ),
      child: Row(
        children: [
          LucideIcon(LucideIcons.search, size: 18, color: AppTheme.inkMuted),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: widget.controller,
              focusNode: _focus,
              onChanged: widget.onChanged,
              textInputAction: TextInputAction.search,
              cursorColor: AppTheme.teal,
              style: style,
              decoration: InputDecoration(
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                filled: false,
                hintText: tr('bronnen.bronnen_screen.zoek-op-titel-auteur-of-jaar'),
                hintStyle: style.copyWith(color: AppTheme.inkFaint),
              ),
            ),
          ),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: widget.controller,
            builder: (context, value, _) => value.text.isEmpty
                ? const SizedBox(width: 12)
                : IconButton(
                    tooltip: tr('bronnen.bronnen_screen.wis-zoekopdracht'),
                    onPressed: widget.onClear,
                    icon: LucideIcon(
                      LucideIcons.x,
                      size: 18,
                      color: AppTheme.ink,
                    ),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints.tightFor(
                      width: 40,
                      height: 40,
                    ),
                    style: IconButton.styleFrom(
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

/// `.chip`: a group with how many works in it fit the search.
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
    final style = AppTheme.pillLabel.copyWith(
      color: selected ? Colors.white : AppTheme.inkSoft,
    );
    return Semantics(
      button: true,
      selected: selected,
      label: '$label, $count',
      excludeSemantics: true,
      onTap: onTap,
      child: Pressable(
        scale: 0.94,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: AppHaptics.select(onTap),
          child: Container(
            constraints: const BoxConstraints(minHeight: 34),
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
            decoration: BoxDecoration(
              color: selected ? AppTheme.tealFill : AppTheme.surface,
              borderRadius: BorderRadius.circular(AppTheme.radiusPill),
              border: Border.all(
                color: selected ? AppTheme.tealFill : AppTheme.rule,
              ),
            ),
            child: Row(
              children: [
                Text(label, style: style),
                const SizedBox(width: 6),
                Opacity(
                  opacity: .75,
                  child: Text(
                    '$count',
                    style: style.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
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

/// The tiles, two beside each other (more on a tablet). A work left alone on
/// the last row of two gets the full width.
class _WorkGrid extends StatelessWidget {
  const _WorkGrid({required this.works});

  final List<BronWorkSummary> works;

  static const _gap = 12.0;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final columns = (box.maxWidth / 240).floor().clamp(2, 4);
        final width = (box.maxWidth - _gap * (columns - 1)) / columns;
        return Column(
          children: [
            for (var at = 0; at < works.length; at += columns) ...[
              if (at > 0) const SizedBox(height: 11),
              if (columns == 2 && at == works.length - 1)
                _WorkTile(work: works[at], width: box.maxWidth, wide: true)
              else
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = at; i < at + columns; i++) ...[
                        if (i > at) const SizedBox(width: _gap),
                        SizedBox(
                          width: width,
                          child: i < works.length
                              ? _WorkTile(work: works[i], width: width)
                              : null,
                        ),
                      ],
                    ],
                  ),
                ),
            ],
          ],
        );
      },
    );
  }
}

/// One work: its book or scroll, title, author and size, and how far the reader is.
class _WorkTile extends ConsumerWidget {
  const _WorkTile({required this.work, required this.width, this.wide = false});

  final BronWorkSummary work;
  final double width;

  /// The drawing beside the words instead of above them.
  final bool wide;

  static const _art = 112.0;
  static const _artAbove = 128.0;
  static const _padding = EdgeInsets.symmetric(horizontal: 14, vertical: 12);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    AppTheme.dependOn(context);
    final done = ref.watch(bronDoneProvider(work.slug)).value ?? false;
    final progress = bronProgress(
      sections: work.sections,
      position: ref.watch(bronPositionProvider(work.slug)).value,
      done: done,
    );

    Future<void> open() async {
      await context.push('/bronnen/${work.slug}');
      // The reader may have moved the bookmark.
      ref
        ..invalidate(bronPositionProvider(work.slug))
        ..invalidate(bronDoneProvider(work.slug));
    }

    final title = work.shortTitle.isEmpty ? work.title : work.shortTitle;
    final textWidth = width - _padding.horizontal - 2 - (wide ? _art + 14 : 0);
    final words = [
      Text(
        title,
        style: _fitted(title, textWidth, MediaQuery.textScalerOf(context)),
      ),
      if (work.byline.isNotEmpty) ...[
        const SizedBox(height: 2),
        Text(work.byline, style: AppTheme.small),
      ],
      if (!wide) const Spacer(),
      const SizedBox(height: 6),
      Text(
        work.countLabel,
        style: AppTheme.small.copyWith(
          fontWeight: FontWeight.w600,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
      if (done) ...[
        const SizedBox(height: 6),
        Row(
          children: [
            LucideIcon(
              LucideIcons.check,
              size: 14,
              strokeWidth: 3,
              color: AppTheme.tealStrong,
            ),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                tr('bronnen.bronnen_screen.gelezen'),
                style: AppTheme.small.copyWith(
                  fontWeight: FontWeight.w700,
                  height: 1.5,
                  color: AppTheme.tealStrong,
                ),
              ),
            ),
          ],
        ),
      ] else if (progress > 0) ...[
        const SizedBox(height: 8),
        SiteProgressBar(value: progress),
      ],
    ];
    final art = ArtPicture(
      artForWork(work.slug),
      size: wide ? _art : math.min(_artAbove, textWidth),
    );

    return Semantics(
      button: true,
      label: [
        work.title,
        work.countLabel,
        if (progress > 0) tr('bronnen.bronnen_screen.gelezen-2', {'progress': (progress * 100).round()}),
      ].join(', '),
      excludeSemantics: true,
      onTap: open,
      child: AppTile(
        padding: _padding,
        onTap: open,
        child: wide
            ? Row(
                children: [
                  art,
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: words,
                    ),
                  ),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(child: art),
                  const SizedBox(height: 8),
                  ...words,
                ],
              ),
      ),
    );
  }

  /// Shrinks the title until its longest word fits, so a word like
  /// "Geloofsbelijdenis" is never cut in the middle on a narrow phone.
  static TextStyle _fitted(String text, double width, TextScaler scaler) {
    final style = AppTheme.h3.copyWith(height: 1.3);
    final painter = TextPainter(
      textDirection: TextDirection.ltr,
      textScaler: scaler,
      maxLines: 1,
    );
    var size = style.fontSize!;
    // Large text may shrink to the same size on screen, not only to 11 before scaling.
    final least = 11 * 11 / scaler.scale(11);
    for (final word in text.split(RegExp(r'\s+'))) {
      for (; size > least; size -= .5) {
        painter
          ..text = TextSpan(
            text: word,
            style: style.copyWith(fontSize: size),
          )
          ..layout();
        if (painter.width <= width) break;
      }
    }
    painter.dispose();
    return style.copyWith(fontSize: size);
  }
}
