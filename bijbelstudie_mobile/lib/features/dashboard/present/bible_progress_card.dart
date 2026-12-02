import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_widgets.dart';
import '../../auth/present/auth_controller.dart';
import '../../profile/domain/bible_progress.dart';
import '../../profile/domain/bookcase.dart';
import '../../profile/present/bible_book_groups.dart';
import '../data/bible_progress_seen_store.dart';
import '../domain/bible_milestones.dart';

/// "Je Bijbel" on Start, under the tekst van de dag: the share of all 1189
/// chapters read and a grid of the 66 books (one spine-shaped cell each, in
/// canonical order, green in six shades by book group) with a legend. Built
/// from the `readChapters` map `/dashboard` already returns; a tap opens the
/// bookcase itself.
///
/// The first time it shows in a session the number counts up and the cells
/// fill in reading order, all in about 1.4 s.
class BibleProgressCard extends ConsumerStatefulWidget {
  const BibleProgressCard({super.key, required this.readChapters});

  final Map<String, List<int>> readChapters;

  @override
  ConsumerState<BibleProgressCard> createState() => _BibleProgressCardState();
}

class _BibleProgressCardState extends ConsumerState<BibleProgressCard>
    with TickerProviderStateMixin {
  /// The intro plays once per app session, not every time Start rebuilds.
  static bool _introPlayed = false;

  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );
  late BibleProgress _progress = BibleProgress.fromReadChapters(widget.readChapters);

  @override
  void initState() {
    super.initState();
    final playIntro = !_introPlayed;
    _introPlayed = true;
    if (!playIntro) _intro.value = 1;
    unawaited(_sync(playIntro: playIntro));
  }

  @override
  void didUpdateWidget(BibleProgressCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.readChapters, widget.readChapters)) return;
    final before = _progress.percent;
    _progress = BibleProgress.fromReadChapters(widget.readChapters);
    if (_progress.percent != before) unawaited(_sync(playIntro: false));
  }

  @override
  void dispose() {
    _intro.dispose();
    super.dispose();
  }

  /// Remembers the shown share (the store is shared with other screens) and
  /// starts the intro when it is due.
  Future<void> _sync({required bool playIntro}) async {
    final userId = ref.read(authControllerProvider).value?.id;
    final now = _progress.percent;
    final lastSeen = await BibleProgressSeenStore.read(userId);
    if (!mounted) return;
    if (lastSeen != now) unawaited(BibleProgressSeenStore.write(userId, now));

    if (MediaQuery.disableAnimationsOf(context)) {
      _intro.value = 1;
      return;
    }
    if (playIntro) unawaited(_intro.forward(from: 0));
  }

  void _open() => context.push('/profile/bijbel');

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final p = _progress;
    final inProgress = p.booksStarted - p.booksCompleted;

    // One screen-reader stop for the whole card; the 66 cells are decoration.
    return Semantics(
      button: true,
      label: 'Je Bijbel, ${formatBiblePercent(p.percent)} van alle hoofdstukken gelezen. '
          '${p.booksCompleted} van ${p.booksTotal} boeken gelezen'
          '${inProgress > 0 ? ', $inProgress bezig' : ''}.',
      onTap: _open,
      excludeSemantics: true,
      child: AppCard(
        padding: EdgeInsets.zero,
        clip: true,
        onTap: _open,
        child: AnimatedBuilder(
          animation: _intro,
          builder: (context, _) => _content(context),
        ),
      ),
    );
  }

  Widget _content(BuildContext context) {
    final p = _progress;
    final v = _intro.value;
    final count = p.percent * Curves.easeOutCubic.transform(const Interval(0, 0.6).transform(v));
    final shown = v >= 1 ? p.percent : count;
    final percentText = shown < 0.1 && shown < p.percent ? '0%' : formatBiblePercent(shown);
    final palette = _BookGridPalette.current;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(
                child: Text(
                  'Je Bijbel',
                  style: AppTheme.caption.copyWith(fontSize: 13, fontWeight: FontWeight.w600),
                ),
              ),
              Text(
                '${p.booksCompleted} van ${p.booksTotal} boeken',
                style: AppTheme.caption.copyWith(fontSize: 11.5, color: AppTheme.inkFaint),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            percentText,
            style: AppTheme.statNumber.copyWith(
              fontSize: 32,
              height: 1.1,
              letterSpacing: -0.5,
              color: AppTheme.teal,
            ),
          ),
          const SizedBox(height: 10),
          ExcludeSemantics(
            child: LayoutBuilder(
              builder: (context, box) {
                // Cell size follows the available width; height is 1.5x width.
                final cell = (box.maxWidth - _BookGridPainter.gap * (_BookGridPainter.columns - 1)) /
                    _BookGridPainter.columns;
                final rows = (p.books.length / _BookGridPainter.columns).ceil();
                final height = rows * cell * _BookGridPainter.aspect +
                    (rows - 1) * _BookGridPainter.gap;
                return CustomPaint(
                  size: Size(box.maxWidth, height),
                  painter: _BookGridPainter(
                    books: p.books,
                    intro: v,
                    palette: palette,
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 9),
          ExcludeSemantics(
            child: Wrap(
              spacing: 12,
              runSpacing: 4,
              children: [
                for (var g = 0; g < shelfPlaques.length; g++)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: palette.groups[g],
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        shelfPlaques[g],
                        style: AppTheme.caption.copyWith(fontSize: 10.5, height: 1.3),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Greens for the six book groups (same order as [BibleBookGroup.all]),
/// dark to light. Dark mode lifts every step one family step up, like
/// darkTeal / darkTealStrong relate to lightTeal / lightTealStrong, so the
/// deepest green still stands out from the dark card and the unread grey.
class _BookGridPalette {
  const _BookGridPalette(this.groups, this.unread);

  final List<Color> groups;
  final Color unread;

  static const _light = [
    Color(0xFF0B3D36), // De Wet
    Color(0xFF115E56), // Geschiedenis
    Color(0xFF0F766E), // Poëzie
    Color(0xFF0D9488), // Profeten
    Color(0xFF2DB4A6), // Evangeliën
    Color(0xFF5FCFC2), // Brieven
  ];
  static const _dark = [
    Color(0xFF0F766E),
    Color(0xFF0D9488),
    Color(0xFF14B8A6),
    Color(0xFF2DD4BF),
    Color(0xFF5EEAD4),
    Color(0xFF99F6E4),
  ];

  static _BookGridPalette get current => _BookGridPalette(
        AppTheme.isDark ? _dark : _light,
        AppTheme.paperSunkenStrong,
      );
}

/// 66 spine-shaped cells in 22 columns. A read book is solid green; a partly
/// read one is filled from the bottom in proportion to its chapters read
/// (at least a fifth of the cell, so one chapter stays visible).
class _BookGridPainter extends CustomPainter {
  _BookGridPainter({required this.books, required this.intro, required this.palette});

  static const columns = 22;
  static const gap = 3.0;
  static const aspect = 1.5;

  final List<BookProgress> books;
  final double intro;
  final _BookGridPalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    final w = (size.width - gap * (columns - 1)) / columns;
    final h = w * aspect;
    final radius = Radius.circular(1.5);
    final paint = Paint();
    final groupOf = <String, int>{
      for (var g = 0; g < BibleBookGroup.all.length; g++)
        for (final name in BibleBookGroup.all[g].books) name: g,
    };
    for (var i = 0; i < books.length; i++) {
      final b = books[i];
      final x = (i % columns) * (w + gap);
      final y = (i ~/ columns) * (h + gap);
      final rect = RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), radius);
      paint.color = palette.unread;
      canvas.drawRRect(rect, paint);
      if (!b.started) continue;

      // Reading-order stagger for the intro.
      final local = ((intro - i / books.length * 0.6) / 0.4).clamp(0.0, 1.0);
      final raw = b.chapters <= 0 ? 0.0 : b.readCount / b.chapters;
      final fill = (b.completed ? 1.0 : raw.clamp(0.2, 0.95)) * local;
      if (fill <= 0) continue;
      paint.color = palette.groups[groupOf[b.name] ?? 0];
      canvas.save();
      canvas.clipRRect(rect);
      canvas.drawRect(Rect.fromLTWH(x, y + h * (1 - fill), w, h * fill), paint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_BookGridPainter old) =>
      old.books != books || old.intro != intro || old.palette.unread != palette.unread ||
      old.palette.groups.first != palette.groups.first;
}
