import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_widgets.dart';
import '../../../core/ui/lucide_icon.dart';
import '../../../core/ui/pressable.dart';
import '../../bible/domain/bible_models.dart';
import '../../bible/present/bible_providers.dart';
import '../../commentary/domain/commentary_note_anchor.dart';
import '../../commentary/present/commentary_note_target.dart';
import '../../commentary/present/commentary_pane.dart';
import '../../commentary/present/original_verse_sheet.dart';
import '../../learn/present/learn_ui.dart';
import '../../settings/data/reading_settings.dart';
import '../data/insights.dart';
import '../data/lesson_place_store.dart';
import '../domain/leerpad_models.dart';
import 'leerpad_widgets.dart';
import 'lesson_notes.dart';
import '../../../i18n/i18n.dart';

/// Hands the insights of the running lesson to the verse cards inside it.
class LessonInsightsScope extends InheritedWidget {
  const LessonInsightsScope({
    super.key,
    required this.book,
    required this.insights,
    required super.child,
  });

  final String book;
  final List<Insight> insights;

  /// The insights at the verses of [passage].
  static List<Insight> at(BuildContext context, LeerpadPassage passage) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<LessonInsightsScope>();
    if (scope == null || scope.book != passage.book) return const [];
    return [
      for (final i in scope.insights)
        if (i.chapter == passage.chapter &&
            i.verse >= passage.from &&
            i.verse <= passage.to)
          i,
    ];
  }

  @override
  bool updateShouldNotify(LessonInsightsScope old) =>
      old.insights != insights || old.book != book;
}

(Color, Color) _colours(InsightSource source) {
  final (light, lightInk, dark, darkInk) = switch (source) {
    InsightSource.original => (0xFFD9F3EE, 0xFF0F766E, 0xFF134E4A, 0xFF99F6E4),
    InsightSource.marginalNotes => (
      0xFFFBEFD2,
      0xFF805A0C,
      0xFF4A3508,
      0xFFFCD98A,
    ),
    InsightSource.henry => (0xFFE9E4F7, 0xFF5B45A5, 0xFF3A2D6B, 0xFFD5CBF7),
    InsightSource.calvin => (0xFFDCEBFA, 0xFF2A6496, 0xFF1E4566, 0xFFBBD9F5),
  };
  return AppTheme.isDark
      ? (Color(dark), Color(darkInk))
      : (Color(light), Color(lightInk));
}

class _Mark extends StatelessWidget {
  const _Mark(this.insight, {required this.size});

  final Insight insight;
  final double size;

  @override
  Widget build(BuildContext context) {
    final (background, ink) = _colours(insight.source);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: background, shape: BoxShape.circle),
      child: Text(
        insight.mark,
        textScaler: TextScaler.noScaling,
        style: TextStyle(
          fontFamily: insight.isWord ? null : AppTheme.sansFontName,
          fontSize: size * (insight.isWord ? .52 : .39),
          height: 1.1,
          fontWeight: FontWeight.w700,
          letterSpacing: insight.isWord ? 0 : -.2,
          color: ink,
        ),
      ),
    );
  }
}

/// The small round button beside the translation button of a verse card.
class InsightBadge extends StatelessWidget {
  const InsightBadge({super.key, required this.insight, required this.all});

  final Insight insight;
  final List<Insight> all;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: tr('leerpad.lesson_insights.bij', {'name': insight.source.name, 'reference': insight.reference}),
    excludeSemantics: true,
    onTap: () => showInsightSheet(context, all, insight),
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: AppHaptics.tap(() => showInsightSheet(context, all, insight)),
      child: SizedBox(
        width: 36,
        height: 44,
        child: Center(child: _Mark(insight, size: 27)),
      ),
    ),
  );
}

/// Opens [first], with the others of the same card one tap away.
Future<void> showInsightSheet(
  BuildContext context,
  List<Insight> all,
  Insight first,
) {
  final notes = LessonNotesScope.read(context);
  return showLearnSheet<void>(
    context,
    label: first.source.name,
    builder: (_) =>
        _InsightSheet(all: all, first: first, notes: notes, lesson: context),
  );
}

class _InsightSheet extends ConsumerStatefulWidget {
  const _InsightSheet({
    required this.all,
    required this.first,
    required this.notes,
    required this.lesson,
  });

  final List<Insight> all;
  final Insight first;
  final LessonNotes? notes;

  /// The lesson under the sheet, which outlives it.
  final BuildContext lesson;

  @override
  ConsumerState<_InsightSheet> createState() => _InsightSheetState();
}

class _InsightSheetState extends ConsumerState<_InsightSheet> {
  late Insight _now = widget.first;

  LessonNote get _note => LessonNote(
    reference: _now.reference,
    text: _now.isWord
        ? '${_now.words.firstOrNull ?? ''} (${_now.transliteration}, '
              '${_now.literal}). ${_now.text}'
        : _now.text,
  );

  void _more() {
    final insight = _now;
    final lesson = widget.lesson;
    Navigator.of(context).pop();
    if (!lesson.mounted) return;
    final book = _bookOf(insight);
    final commentary = insight.source.commentaryId;
    if (commentary == null) {
      showOriginalVerseSheet(
        context: lesson,
        chapter: ChapterContent(
          sourceId: 'stepbible',
          book: book,
          chapter: insight.chapter,
          verses: const [],
          attribution: '',
        ),
        verse: Verse(number: insight.originalVerse, text: ''),
      );
      return;
    }
    Navigator.of(lesson, rootNavigator: true).push<void>(
      MaterialPageRoute(
        builder: (_) => _FullCommentaryScreen(insight: insight, book: book),
      ),
    );
  }

  String _bookOf(Insight insight) =>
      widget.lesson
          .getInheritedWidgetOfExactType<LessonInsightsScope>()
          ?.book ??
      '';

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final now = _now;
    final notes = widget.notes;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.all.length > 1) ...[
          Wrap(
            spacing: 4,
            children: [
              for (final i in widget.all)
                Semantics(
                  button: true,
                  selected: i == now,
                  label: tr('leerpad.lesson_insights.bij', {'name': i.source.name, 'reference': i.reference}),
                  excludeSemantics: true,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: AppHaptics.tap(() => setState(() => _now = i)),
                    child: Container(
                      width: 44,
                      height: 44,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          width: 2,
                          color: i == now
                              ? AppTheme.lightTeal
                              : Colors.transparent,
                        ),
                      ),
                      child: _Mark(i, size: 34),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
        ],
        Row(
          children: [
            if (widget.all.length == 1) ...[
              _Mark(now, size: 44),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    header: true,
                    child: Text(now.source.name, style: AppTheme.h2),
                  ),
                  Text(
                    now.isWord
                        ? tr('leerpad.lesson_insights.het-woord-achter-de-vertaling', {'griekse': now.isHebrew ? tr('leerpad.lesson_insights.hebreeuwse') : tr('leerpad.lesson_insights.griekse')})
                        : now.source.who,
                    style: AppTheme.meta,
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (now.isWord) ..._word(now) else ..._commentary(now),
        const SizedBox(height: 18),
        LearnButton(
          label: tr('leerpad.lesson_insights.verder-met-de-les'),
          onPressed: () => Navigator.of(context).pop(),
        ),
        if (notes != null) ...[
          const SizedBox(height: 8),
          ValueListenableBuilder(
            valueListenable: notes,
            builder: (_, _, _) {
              final saved = notes.has(_note);
              final off = saved || notes.full;
              return LearnButton(
                label: saved
                    ? tr('leerpad.lesson_insights.bewaard-bij-je-notities')
                    : notes.full
                    ? tr('leerpad.lesson_insights.je-notities-bij-deze-les-zijn')
                    : tr('leerpad.lesson_insights.bewaar-bij-mijn-notities'),
                kind: off ? LearnBtnKind.off : LearnBtnKind.secondary,
                leadingWidget: LucideIcon(
                  saved ? LucideIcons.check : LucideIcons.notebookPen,
                  size: 18,
                  color: off ? AppTheme.inkMuted : AppTheme.ink,
                ),
                onPressed: off ? null : () => notes.add(_note),
              );
            },
          ),
        ],
        const SizedBox(height: 4),
        LearnButton(
          label: switch (now.source) {
            InsightSource.original => tr('leerpad.lesson_insights.bekijk-het-hele-vers-in-de'),
            InsightSource.marginalNotes =>
              tr('leerpad.lesson_insights.alle-kanttekeningen-bij-dit-hoofdstuk'),
            _ => tr('leerpad.lesson_insights.lees-de-hele-uitleg-van', {'name': now.source.name}),
          },
          kind: LearnBtnKind.text,
          onPressed: _more,
        ),
      ],
    );
  }

  TextStyle get _plain => LesText.p.copyWith(fontSize: 16, color: AppTheme.ink);
  TextStyle get _small => AppTheme.small.copyWith(fontWeight: FontWeight.w600);

  List<Widget> _commentary(Insight now) => [
    Text(now.text, style: _plain),
    const SizedBox(height: 14),
    Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: AppTheme.sunken,
        border: Border.all(color: AppTheme.rule),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '“${now.quote}”',
            style: TextStyle(
              fontFamily: 'Lora',
              fontSize: 15.5,
              height: 1.6,
              color: AppTheme.inkSoft,
            ),
          ),
          const SizedBox(height: 8),
          Text(refLabel(now.reference), style: _small),
        ],
      ),
    ),
  ];

  List<Widget> _word(Insight now) => [
    Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: _colours(InsightSource.original).$1.withValues(alpha: .4),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Text(
            now.original,
            textAlign: TextAlign.center,
            textDirection: now.isHebrew ? TextDirection.rtl : TextDirection.ltr,
            style: TextStyle(
              fontSize: 34,
              height: 1.4,
              color: AppTheme.tealStrong,
            ),
          ),
          Text(
            now.transliteration,
            style: AppTheme.meta.copyWith(fontStyle: FontStyle.italic),
          ),
        ],
      ),
    ),
    const SizedBox(height: 12),
    LearnCard(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Column(
        children: [
          for (final (i, (name, value)) in [
            (tr('leerpad.lesson_insights.betekent'), now.literal),
            (tr('leerpad.lesson_insights.vertaald-met'), now.words.firstOrNull ?? ''),
          ].indexed) ...[
            if (i > 0) Divider(height: 1, thickness: 1, color: AppTheme.rule),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(width: 100, child: Text(name, style: AppTheme.meta)),
                  Expanded(child: Text(value, style: LesText.strong)),
                ],
              ),
            ),
          ],
        ],
      ),
    ),
    const SizedBox(height: 14),
    Text(now.text, style: _plain),
    const SizedBox(height: 8),
    // CC BY 4.0: the name goes wherever the words are shown.
    Text(
      tr('leerpad.lesson_insights.grondtekst-van-stepbible-org-cc-by', {'reference': now.reference}),
      style: AppTheme.small,
    ),
  ];
}

/// The whole chapter of the commentator, opened at the verse. What is behind
/// Pro is decided by the pane, as everywhere else.
class _FullCommentaryScreen extends ConsumerStatefulWidget {
  const _FullCommentaryScreen({required this.insight, required this.book});

  final Insight insight;
  final String book;

  @override
  ConsumerState<_FullCommentaryScreen> createState() =>
      _FullCommentaryScreenState();
}

class _FullCommentaryScreenState extends ConsumerState<_FullCommentaryScreen> {
  @override
  void initState() {
    super.initState();
    final target = ref.read(pendingCommentaryNoteProvider.notifier);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      target.set(
        CommentaryNoteAnchor(
          commentaryId: widget.insight.source.commentaryId!,
          book: widget.book,
          chapter: widget.insight.chapter,
          section: widget.insight.verse,
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final insight = widget.insight;
    return Scaffold(
      backgroundColor: AppTheme.surface,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 16, 8),
              child: Row(
                children: [
                  LesIconButton(
                    icon: LucideIcons.chevronLeft,
                    size: 24,
                    tooltip: tr('leerpad.lesson_insights.terug-naar-de-les'),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(insight.source.name, style: AppTheme.h2),
                        Text(
                          refLabel('${widget.book} ${insight.chapter}'),
                          style: AppTheme.meta,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const RuleLine(),
            Expanded(
              child: CommentaryPane(
                location: ref
                    .watch(readerLocationProvider)
                    .copyWith(book: widget.book, chapter: insight.chapter),
                settings: ref
                    .watch(readingSettingsProvider)
                    .copyWith(lastCommentaryId: insight.source.commentaryId),
                showSourceBar: false,
                followNoteAnchor: true,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
