import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_widgets.dart';
import '../../../core/ui/lucide_icon.dart';
import '../../dashboard/domain/bible_milestones.dart';
import '../../learn/present/learn_ui.dart';
import '../domain/bible_progress.dart';
import '../domain/bookcase.dart';

/// The building blocks of the "Je boekenkast" page.

/// The deep teal of the hero and of a finished book, the same in both themes so
/// white text always reads on it. Matches `StudyBannerSurface`.
const Color _deepTeal = Color(0xFF0F766E);
const Color _deepTealEdge = Color(0xFF0A4F49);

const _tabular = [FontFeature.tabularFigures()];

/// How far along the whole Bible the reader is, and the one button to carry on.
class ProgressHero extends StatelessWidget {
  const ProgressHero({
    super.key,
    required this.progress,
    required this.current,
    required this.chapter,
    required this.actionLabel,
    required this.onRead,
    required this.onShowBook,
  });

  final BibleProgress progress;

  /// The book the leeslint lies in; null once everything is read.
  final BookProgress? current;
  final int? chapter;
  final String actionLabel;
  final VoidCallback onRead;
  final VoidCallback? onShowBook;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final p = progress;
    final share = p.chaptersRead / math.max(1, p.chaptersTotal);
    final fresh = p.chaptersRead == 0;
    final book = current;
    final kicker = book == null
        ? 'Je hebt de hele Bijbel gelezen'
        : fresh
            ? 'Hier begin je: ${book.name}'
            : 'Je leeslint ligt in ${book.name}';
    const soft = Color(0xE6FFFFFF);

    return Container(
      margin: const EdgeInsets.only(bottom: 5),
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      decoration: BoxDecoration(
        color: _deepTeal,
        borderRadius: BorderRadius.circular(18),
        boxShadow: const [BoxShadow(color: _deepTealEdge, offset: Offset(0, 5))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            excludeSemantics: true,
            label: '${p.chaptersRead} van ${p.chaptersTotal} hoofdstukken gelezen, '
                '${formatBiblePercent(p.percent)} van de Bijbel. '
                '${p.booksCompleted} van ${p.booksTotal} boeken uit.',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.end,
                  spacing: 16,
                  runSpacing: 8,
                  children: [
                    _HeroFigure(
                      value: formatBiblePercent(p.percent),
                      size: 40,
                      label: 'van de Bijbel gelezen',
                    ),
                    _HeroFigure(
                      value: '${p.booksCompleted}/${p.booksTotal}',
                      size: 22,
                      label: 'boeken uit',
                      // Wrapped under the percentage at large text, where it
                      // lines up on the left.
                      end: MediaQuery.textScalerOf(context).scale(1) <= 1.3,
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                _QuarterBar(value: share),
                const SizedBox(height: 8),
                Text(
                  '${formatShelfCount(p.chaptersRead)} van ${formatShelfCount(p.chaptersTotal)} hoofdstukken',
                  style: AppTheme.caption.copyWith(color: soft, fontSize: 12.5, fontFeatures: _tabular),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          const SizedBox(height: 1, child: ColoredBox(color: Color(0x33FFFFFF))),
          Semantics(
            button: onShowBook != null,
            label: book == null
                ? kicker
                : '$kicker. ${book.readCount} van ${book.chapters} hoofdstukken. Alle hoofdstukken bekijken',
            excludeSemantics: true,
            onTap: onShowBook,
            child: InkWell(
              onTap: AppHaptics.tap(onShowBook),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 44),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      Icon(
                        book == null ? Icons.emoji_events_outlined : Icons.bookmark,
                        size: 18,
                        color: book == null || fresh ? Colors.white : const Color(0xFFFDBA74),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              kicker,
                              style: AppTheme.bodyStrong.copyWith(color: Colors.white, fontSize: 13.5),
                            ),
                            if (book != null)
                              Text(
                                '${book.readCount} van ${book.chapters} hoofdstukken',
                                style: AppTheme.caption.copyWith(color: soft, fontFeatures: _tabular),
                              ),
                          ],
                        ),
                      ),
                      if (book != null) const Icon(Icons.chevron_right, size: 20, color: soft),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 2),
          Semantics(
            button: true,
            label: actionLabel,
            excludeSemantics: true,
            onTap: onRead,
            child: PressDown(
              depth: 4,
              radius: BorderRadius.circular(12),
              edge: const Color(0xFF99D5CC),
              onTap: AppHaptics.tap(onRead),
              child: Container(
                constraints: const BoxConstraints(minHeight: 48),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.play_arrow_rounded, size: 22, color: _deepTeal),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        actionLabel,
                        textAlign: TextAlign.center,
                        style: AppTheme.bodyStrong.copyWith(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: _deepTeal,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroFigure extends StatelessWidget {
  const _HeroFigure({required this.value, required this.label, required this.size, this.end = false});

  final String value;
  final String label;
  final double size;
  final bool end;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: end ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: AppTheme.statNumber.copyWith(
            fontSize: size,
            height: 1.1,
            letterSpacing: -0.8,
            color: Colors.white,
          ),
        ),
        Text(label, style: AppTheme.caption.copyWith(color: const Color(0xE6FFFFFF), fontSize: 12.5)),
      ],
    );
  }
}

/// The whole-Bible bar, notched at each quarter - the milestones.
class _QuarterBar extends StatelessWidget {
  const _QuarterBar({required this.value});

  final double value;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: value.clamp(0.0, 1.0)),
      duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 800),
      curve: Curves.easeOutCubic,
      builder: (context, shown, _) => CustomPaint(
        size: const Size(double.infinity, 10),
        painter: _QuarterBarPainter(shown),
      ),
    );
  }
}

class _QuarterBarPainter extends CustomPainter {
  _QuarterBarPainter(this.value);

  final double value;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = Radius.circular(size.height / 2);
    final track = RRect.fromRectAndRadius(Offset.zero & size, radius);
    canvas.drawRRect(track, Paint()..color = const Color(0x40000000));
    if (value > 0) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(0, 0, math.max(size.width * value, size.height), size.height),
          radius,
        ),
        Paint()..color = const Color(0xFF99F6E4),
      );
    }
    for (final x in const [0.25, 0.5, 0.75]) {
      canvas.drawRect(Rect.fromLTWH(size.width * x - 1, 0, 2, size.height), Paint()..color = _deepTeal);
    }
  }

  @override
  bool shouldRepaint(_QuarterBarPainter old) => old.value != value;
}

/// "Nieuw uit: Exodus", for books finished since the last visit.
class FreshBooksBanner extends StatelessWidget {
  const FreshBooksBanner({super.key, required this.names});

  final List<String> names;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final label = names.length > 3
        ? '${joinBookNames(names)} nieuw uit'
        : 'Nieuw uit: ${joinBookNames(names)}';
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: AppTheme.positiveTint,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppTheme.positive.withValues(alpha: 0.4)),
        ),
        child: Row(
          children: [
            Icon(Icons.celebration_outlined, size: 20, color: AppTheme.positive),
            const SizedBox(width: 10),
            Expanded(child: Text(label, style: AppTheme.bodyStrong)),
          ],
        ),
      ),
    );
  }
}

/// The other books underway, next to the one the leeslint lies in. Scrolls
/// sideways, so any number of them takes one row.
class AlsoReading extends StatelessWidget {
  const AlsoReading({super.key, required this.books, required this.onTap});

  final List<BookProgress> books;
  final void Function(BookProgress book) onTap;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final width = 136 * MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.5);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(header: true, child: Text('Ook bezig', style: AppTheme.displayTitle)),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          child: Row(
            children: [
              for (var i = 0; i < books.length; i++) ...[
                if (i > 0) const SizedBox(width: 10),
                SizedBox(width: width, child: _ReadingCard(book: books[i], onTap: () => onTap(books[i]))),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _ReadingCard extends StatelessWidget {
  const _ReadingCard({required this.book, required this.onTap});

  final BookProgress book;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Semantics(
      button: true,
      excludeSemantics: true,
      label: '${book.name}, ${book.readCount} van ${book.chapters} hoofdstukken gelezen',
      onTap: onTap,
      child: AppCard(
        radius: 14,
        padding: const EdgeInsets.all(12),
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: MediaQuery.textScalerOf(context).scale(14) * 1.45,
              width: double.infinity,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(book.name, style: AppTheme.bodyStrong),
              ),
            ),
            const SizedBox(height: 8),
            SiteProgressBar(value: book.readCount / math.max(1, book.chapters), height: 5),
            const SizedBox(height: 4),
            Text(
              '${book.readCount} van ${book.chapters}',
              style: AppTheme.caption.copyWith(fontFeatures: _tabular),
            ),
          ],
        ),
      ),
    );
  }
}

/// Testament switch and status filter. Pinned while the books scroll under it.
class BookFilters extends StatelessWidget {
  const BookFilters({
    super.key,
    required this.books,
    required this.newTestament,
    required this.filter,
    required this.onTestament,
    required this.onFilter,
    this.horizontalPadding = 16,
  });

  final List<BookProgress> books;
  final bool newTestament;
  final BookFilter filter;
  final ValueChanged<bool> onTestament;
  final ValueChanged<BookFilter> onFilter;
  final double horizontalPadding;

  static const _labels = {
    BookFilter.all: 'Alle',
    BookFilter.started: 'Bezig',
    BookFilter.completed: 'Uit',
    BookFilter.notStarted: 'Nog niet',
  };

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final inTestament = books.where((b) => b.isNewTestament == newTestament).toList();

    String share(bool isNew) {
      var read = 0;
      var total = 0;
      for (final b in books) {
        if (b.isNewTestament != isNew) continue;
        read += b.readCount;
        total += b.chapters;
      }
      final percent = total == 0 ? 0.0 : read / total * 100;
      return formatBiblePercent(read >= total ? 100 : percent);
    }

    return ColoredBox(
      color: AppTheme.paper,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(horizontalPadding, 8, horizontalPadding, 0),
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: AppTheme.paperSunkenStrong,
                borderRadius: BorderRadius.circular(14),
              ),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final isNew in const [false, true])
                      Expanded(
                        child: _Segment(
                          label: isNew ? 'Nieuwe Testament' : 'Oude Testament',
                          detail: '${share(isNew)} gelezen',
                          selected: isNew == newTestament,
                          onTap: () => onTestament(isNew),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.fromLTRB(horizontalPadding, 10, horizontalPadding, 10),
            child: Row(
              children: [
                for (final f in BookFilter.values) ...[
                  if (f.index > 0) const SizedBox(width: 8),
                  AppFilterPill(
                    label: '${_labels[f]} ${inTestament.where(f.matches).length}',
                    selected: f == filter,
                    onTap: () => onFilter(f),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Segment extends StatelessWidget {
  const _Segment({
    required this.label,
    required this.detail,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String detail;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: '$label, $detail',
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          decoration: BoxDecoration(
            color: selected ? AppTheme.surface : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            boxShadow: selected
                ? const [BoxShadow(color: Color(0x1F000000), blurRadius: 4, offset: Offset(0, 1))]
                : null,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                label,
                textAlign: TextAlign.center,
                style: AppTheme.bodyStrong.copyWith(
                  fontSize: 13,
                  height: 1.25,
                  color: selected ? AppTheme.ink : AppTheme.inkMuted,
                ),
              ),
              Text(
                detail,
                textAlign: TextAlign.center,
                style: AppTheme.caption.copyWith(
                  fontSize: 11,
                  height: 1.3,
                  color: selected ? AppTheme.tealStrong : AppTheme.inkMuted,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One group of the canon: its name, how far along it is and its books.
class BookGroupSection extends StatelessWidget {
  const BookGroupSection({
    super.key,
    required this.label,
    required this.books,
    required this.filter,
    required this.current,
    required this.onTap,
  });

  final String label;

  /// All books of the group; [filter] picks the ones shown, the count in the
  /// header stays that of the whole group.
  final List<BookProgress> books;
  final BookFilter filter;
  final String? current;
  final void Function(BookProgress book) onTap;

  static const _gap = 10.0;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final done = books.where((b) => b.completed).length;
    final shown = books.where(filter.matches).toList(growable: false);
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.5);

    return Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(label.toUpperCase(), style: AppTheme.groupLabel),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                '$done van ${books.length} uit',
                style: AppTheme.caption.copyWith(fontSize: 11.5, fontFeatures: _tabular),
              ),
            ],
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = ((constraints.maxWidth + _gap) / (88 * scale + _gap)).floor().clamp(2, 6);
              final width = (constraints.maxWidth - _gap * (columns - 1)) / columns;
              return Wrap(
                spacing: _gap,
                runSpacing: _gap,
                children: [
                  for (final book in shown)
                    SizedBox(
                      width: width,
                      child: BookTile(book: book, current: book.name == current, onTap: () => onTap(book)),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

/// One book: its short title, its name and how much is read. Finished books
/// turn solid teal, the one with the leeslint gets a marker.
class BookTile extends StatelessWidget {
  const BookTile({super.key, required this.book, required this.current, required this.onTap});

  final BookProgress book;
  final bool current;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final done = book.completed;
    final face = done ? _deepTeal : AppTheme.surface;
    final line = done
        ? _deepTeal
        : current || book.started
            ? AppTheme.teal
            : AppTheme.rule;
    final edge = done
        ? _deepTealEdge
        : current || book.started
            ? edgeOf(AppTheme.teal)
            : AppTheme.ruleStrong;
    final titleColor = done
        ? Colors.white
        : book.started || current
            ? AppTheme.ink
            : AppTheme.inkMuted;
    final nameColor = done ? const Color(0xE6FFFFFF) : AppTheme.inkMuted;
    final radius = BorderRadius.circular(14);
    final textScaler = MediaQuery.textScalerOf(context);

    return Semantics(
      button: true,
      excludeSemantics: true,
      label: '${book.name}, ${done ? 'uit, ' : ''}${book.readCount} van ${book.chapters} '
          'hoofdstukken gelezen${current ? ', hier ligt je leeslint' : ''}',
      onTap: onTap,
      child: PressDown(
        depth: 3,
        radius: radius,
        edge: edge,
        onTap: AppHaptics.tap(onTap),
        child: Container(
          decoration: BoxDecoration(
            color: face,
            borderRadius: radius,
            border: Border.all(color: line, width: current ? 2 : 1),
          ),
          child: Stack(
            children: [
              Padding(
                // The border is part of the box, so the thicker one takes its
                // extra point out of the padding and all tiles stay level.
                padding: EdgeInsets.all(current ? 7 : 8),
                child: Column(
                  children: [
                    const SizedBox(height: 4),
                    _Fitted(
                      height: textScaler.scale(19) * 1.3,
                      child: Text(
                        spineLabels[book.name] ?? book.name,
                        style: AppTheme.displaySmall.copyWith(fontSize: 19, color: titleColor),
                      ),
                    ),
                    _Fitted(
                      height: textScaler.scale(11) * 1.45,
                      child: Text(book.name, style: AppTheme.caption.copyWith(fontSize: 11, color: nameColor)),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 5,
                      child: done
                          ? null
                          : SiteProgressBar(value: book.readCount / math.max(1, book.chapters), height: 5),
                    ),
                  ],
                ),
              ),
              if (done || current)
                Positioned(
                  top: current ? 3 : 5,
                  right: current ? 4 : 5,
                  child: Icon(
                    current ? Icons.bookmark : Icons.check_circle,
                    size: 15,
                    color: current
                        ? (done ? const Color(0xFFFDBA74) : AppTheme.flame)
                        : Colors.white,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One centred line that shrinks rather than breaks, so long book names keep
/// the tiles level.
class _Fitted extends StatelessWidget {
  const _Fitted({required this.height, required this.child});

  final double height;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: FittedBox(fit: BoxFit.scaleDown, child: child),
    );
  }
}

/// A filter that leaves nothing to show in this testament.
class NoBooksInFilter extends StatelessWidget {
  const NoBooksInFilter({super.key, required this.filter, required this.onShowAll});

  final BookFilter filter;
  final VoidCallback onShowAll;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final (title, text) = switch (filter) {
      BookFilter.started => ('Geen boeken onderweg', 'Een boek waarin je leest, verschijnt hier.'),
      BookFilter.completed => ('Nog geen boek uit', 'Lees alle hoofdstukken van een boek en het staat hier.'),
      BookFilter.notStarted => ('Elk boek is geopend', 'Je bent in alle boeken van dit testament begonnen.'),
      BookFilter.all => ('Geen boeken', 'Hier is niets te zien.'),
    };
    return AppEmptyState(
      icon: Icons.menu_book_outlined,
      title: title,
      description: text,
      action: SiteOutlineButton(label: 'Toon alle boeken', expand: false, onPressed: onShowAll),
    );
  }
}

/// The next step on the Bible, book and streak tracks.
class Milestones extends StatelessWidget {
  const Milestones({super.key, required this.steps});

  final List<LadderStep> steps;

  // Lucide `flag` and `flame`; `book-open` comes from [LucideIcons].
  static const _flag =
      '<path d="M4 22V4a1 1 0 0 1 .4-.8A6 6 0 0 1 8 2c3 0 5 2 7.333 2q2 0 3.067-.8A1 1 0 0 1 20 4v10a1 1 0 0 1-.4.8A6 6 0 0 1 16 16c-3 0-5-2-8-2a6 6 0 0 0-4 1.528"/>';
  static const _flame =
      '<path d="M8.5 14.5A2.5 2.5 0 0 0 11 12c0-1.38-.5-2-1-3-1.072-2.143-.224-4.054 2-6 .5 2.5 2 4.9 4 6.5 2 1.6 3 3.5 3 5.5a7 7 0 1 1-14 0c0-1.153.433-2.294 1-3a2.5 2.5 0 0 0 2.5 2.5z"/>';

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(header: true, child: Text('Volgende mijlpalen', style: AppTheme.displayTitle)),
        const SizedBox(height: 10),
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
          child: Column(
            children: [
              for (var i = 0; i < steps.length; i++) ...[
                if (i > 0) Divider(height: 1, color: AppTheme.rule),
                _row(steps[i]),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _row(LadderStep step) {
    final streak = step.track == LadderTrack.streak;
    final icon = switch (step.track) {
      LadderTrack.bible => _flag,
      LadderTrack.books => LucideIcons.bookOpen,
      LadderTrack.streak => _flame,
    };
    return Semantics(
      excludeSemantics: true,
      label: '${step.title}, ${step.subtitle}',
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: streak ? AppTheme.flameTint : AppTheme.tealTint,
                borderRadius: BorderRadius.circular(10),
              ),
              child: LucideIcon(icon, size: 19, color: streak ? AppTheme.flame : AppTheme.teal),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(step.title, style: AppTheme.bodyStrong),
                  Text(step.subtitle, style: AppTheme.caption),
                  const SizedBox(height: 6),
                  SiteProgressBar(
                    value: step.fraction,
                    height: 5,
                    color: streak ? AppTheme.flame : null,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
