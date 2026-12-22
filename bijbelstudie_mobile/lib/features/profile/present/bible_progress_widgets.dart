import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_widgets.dart';
import '../../dashboard/domain/bible_milestones.dart';
import '../../learn/present/learn_ui.dart';
import '../domain/bible_progress.dart';
import '../domain/bookcase.dart';

/// The building blocks of the "Je boekenkast" page. Kept bare on purpose: one
/// accent colour, and the same white cards as Start and Profiel.

const _tabular = [FontFeature.tabularFigures()];

/// How far along the whole Bible the reader is, and the one button to carry on.
class ProgressSummary extends StatelessWidget {
  const ProgressSummary({
    super.key,
    required this.progress,
    required this.actionLabel,
    required this.onRead,
    this.fresh = const [],
  });

  final BibleProgress progress;
  final String actionLabel;
  final VoidCallback onRead;

  /// Books finished since the last visit, named in one quiet line.
  final List<String> fresh;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final p = progress;
    final books = '${p.booksCompleted} ${p.booksCompleted == 1 ? 'boek' : 'boeken'} uit';
    return AppCard(
      child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          excludeSemantics: true,
          label: '${formatBiblePercent(p.percent)} van de Bijbel gelezen. '
              '${p.chaptersRead} van ${p.chaptersTotal} hoofdstukken, $books.',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                formatBiblePercent(p.percent),
                style: AppTheme.statNumber.copyWith(fontSize: 48, height: 1.1, letterSpacing: -1.2),
              ),
              Text(
                '${formatShelfCount(p.chaptersRead)} van ${formatShelfCount(p.chaptersTotal)} '
                'hoofdstukken, $books',
                style: AppTheme.bodyMuted,
              ),
              const SizedBox(height: 14),
              SiteProgressBar(value: p.chaptersRead / math.max(1, p.chaptersTotal), height: 6),
            ],
          ),
        ),
        if (fresh.isNotEmpty) ...[
          const SizedBox(height: 10),
          Semantics(
            liveRegion: true,
            child: Text(
              'Nieuw uit: ${joinBookNames(fresh)}',
              style: AppTheme.bodyStrong.copyWith(color: AppTheme.tealStrong),
            ),
          ),
        ],
        const SizedBox(height: 20),
        LearnButton(label: actionLabel, raised: true, onPressed: onRead),
      ],
      ),
    );
  }
}

/// Oude or Nieuwe Testament.
class TestamentSwitch extends StatelessWidget {
  const TestamentSwitch({super.key, required this.newTestament, required this.onChanged});

  final bool newTestament;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppTheme.isDark ? AppTheme.paperSunken : AppTheme.paperSunkenStrong,
        borderRadius: BorderRadius.circular(12),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final isNew in const [false, true])
              Expanded(
                child: Semantics(
                  button: true,
                  selected: isNew == newTestament,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onChanged(isNew),
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 40),
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                      decoration: BoxDecoration(
                        // A step above the track in both themes.
                        color: isNew != newTestament
                            ? Colors.transparent
                            : AppTheme.isDark
                                ? AppTheme.ruleStrong
                                : AppTheme.surface,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Text(
                        isNew ? 'Nieuwe Testament' : 'Oude Testament',
                        textAlign: TextAlign.center,
                        style: AppTheme.bodyStrong.copyWith(
                          fontSize: 13,
                          height: 1.25,
                          color: isNew == newTestament ? AppTheme.ink : AppTheme.inkMuted,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The name of a group of the canon above its card.
class BookGroupHeading extends StatelessWidget {
  const BookGroupHeading(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 24, 4, 8),
      child: Semantics(
        header: true,
        child: Text(label, style: AppTheme.caption.copyWith(fontSize: 13, fontWeight: FontWeight.w600)),
      ),
    );
  }
}

/// One book: its name and, once started, how far along it is. A finished book
/// gets a check.
class BookRow extends StatelessWidget {
  const BookRow({super.key, required this.book, required this.onTap});

  final BookProgress book;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Semantics(
      button: true,
      excludeSemantics: true,
      label: '${book.name}, ${book.completed ? 'uit, ' : ''}'
          '${book.readCount} van ${book.chapters} hoofdstukken gelezen',
      onTap: onTap,
      // Its own material, so the ripple shows on top of the card.
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
        onTap: AppHaptics.tap(onTap),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(book.name, style: AppTheme.bodyStrong.copyWith(fontSize: 16, fontWeight: FontWeight.w500)),
                ),
                const SizedBox(width: 12),
                if (book.completed)
                  Icon(Icons.check, size: 20, color: AppTheme.teal)
                else if (book.started) ...[
                  Text(
                    '${book.readCount}/${book.chapters}',
                    style: AppTheme.caption.copyWith(fontSize: 13, fontFeatures: _tabular),
                  ),
                  const SizedBox(width: 12),
                  SizedBox(
                    width: 48,
                    child: SiteProgressBar(value: book.readCount / math.max(1, book.chapters), height: 4),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      ),
    );
  }
}
