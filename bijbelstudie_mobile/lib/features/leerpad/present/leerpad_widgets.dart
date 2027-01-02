import 'package:flutter/gestures.dart' show TapGestureRecognizer;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/lucide_icon.dart';
import '../../../core/ui/pressable.dart';
import '../../../core/ui/skeleton.dart';
import '../../bible/present/bible_providers.dart';
import '../../bible/present/read_screen.dart';
import '../../learn/present/learn_ui.dart';
import '../../settings/data/reading_settings.dart';
import '../../study/data/context_repository.dart';
import '../../study/present/geo_image_view.dart';
import '../data/insights.dart';
import '../domain/leerpad_models.dart';
import 'leerpad_reader_panel.dart';
import 'lesson_insights.dart';
import '../../../i18n/i18n.dart';

/// The icon names the lesson content may use, as Lucide paths: the same faces
/// the website gives them (components/leerpad/ui.tsx).
String leerpadIcon(String name) => switch (name) {
  'pen' => LucideIcons.pencil,
  'people' || 'crowd' || 'family' => LucideIcons.users,
  'calendar' => LucideIcons.calendar,
  'water' => _waves,
  'dove' => _droplet,
  'desert' => _mountainSnow,
  'mountain' => _mountain,
  'fish' => _fish,
  'heal' => _handHeart,
  'pray' => _sunrise,
  'house' => LucideIcons.house,
  'road' => _route,
  'crown' => LucideIcons.trophy,
  'cross' => _church,
  'food' => _utensils,
  'warning' => _triangleAlert,
  'question' => _circleHelp,
  'hand' => _hand,
  'scroll' => _scrollText,
  'search' => LucideIcons.search,
  'heart' => LucideIcons.heart,
  'grain' => _sprout,
  'bed' => _bedDouble,
  'star' => LucideIcons.star,
  _ => LucideIcons.bookOpen,
};

const _waves =
    '<path d="M2 6c.6.5 1.2 1 2.5 1C7 7 7 5 9.5 5c2.6 0 2.4 2 5 2 2.5 0 2.5-2 5-2 1.3 0 1.9.5 2.5 1"/>'
    '<path d="M2 12c.6.5 1.2 1 2.5 1 2.5 0 2.5-2 5-2 2.6 0 2.4 2 5 2 2.5 0 2.5-2 5-2 1.3 0 1.9.5 2.5 1"/>'
    '<path d="M2 18c.6.5 1.2 1 2.5 1 2.5 0 2.5-2 5-2 2.6 0 2.4 2 5 2 2.5 0 2.5-2 5-2 1.3 0 1.9.5 2.5 1"/>';
const _droplet =
    '<path d="M12 22a7 7 0 0 0 7-7c0-2-1-3.9-3-5.5s-3.5-4-4-6.5c-.5 2.5-2 4.9-4 6.5C6 11.1 5 13 5 15a7 7 0 0 0 7 7z"/>';
const _mountain = '<path d="m8 3 4 8 5-5 5 15H2L8 3z"/>';
const _mountainSnow =
    '$_mountain<path d="M4.14 15.08c2.62-1.57 5.24-1.43 7.86.42 2.74 1.94 5.49 2 8.23.19"/>';
const _fish =
    '<path d="M6.5 12c.94-3.46 4.94-6 8.5-6 3.56 0 6.06 2.54 7 6-.94 3.47-3.44 6-7 6s-7.56-2.53-8.5-6Z"/>'
    '<path d="M18 12v.5"/><path d="M16 17.93a9.77 9.77 0 0 1 0-11.86"/>'
    '<path d="M7 10.67C7 8 5.58 5.97 2.73 5.5c-1 1.5-1 5 .23 6.5-1.24 1.5-1.24 5-.23 6.5C5.58 18.03 7 16 7 13.33"/>'
    '<path d="M10.46 7.26C10.2 5.88 9.17 4.24 8 3h5.8a2 2 0 0 1 1.98 1.67l.23 1.4"/>'
    '<path d="m16.01 17.93-.23 1.4A2 2 0 0 1 13.8 21H9.5a5.96 5.96 0 0 0 1.49-3.98"/>';
const _handHeart =
    '<path d="M11 14h2a2 2 0 1 0 0-4h-3c-.6 0-1.1.2-1.4.6L3 16"/>'
    '<path d="m7 20 1.6-1.4c.3-.4.8-.6 1.4-.6h4c1.1 0 2.1-.4 2.8-1.2l4.6-4.4a2 2 0 0 0-2.75-2.91l-4.2 3.9"/>'
    '<path d="m2 15 6 6"/>'
    '<path d="M19.5 8.5c.7-.7 1.5-1.6 1.5-2.7A2.73 2.73 0 0 0 16 4a2.78 2.78 0 0 0-5 1.8c0 1.2.8 2 1.5 2.8L16 12Z"/>';
const _sunrise =
    '<path d="M12 2v8"/><path d="m4.93 10.93 1.41 1.41"/><path d="M2 18h2"/><path d="M20 18h2"/>'
    '<path d="m19.07 10.93-1.41 1.41"/><path d="M22 22H2"/><path d="m8 6 4-4 4 4"/><path d="M16 18a4 4 0 0 0-8 0"/>';
const _route =
    '<circle cx="6" cy="19" r="3"/><path d="M9 19h8.5a3.5 3.5 0 0 0 0-7h-11a3.5 3.5 0 0 1 0-7H15"/><circle cx="18" cy="5" r="3"/>';
const _church =
    '<path d="M10 9h4"/><path d="M12 7v5"/><path d="M14 22v-4a2 2 0 0 0-4 0v4"/>'
    '<path d="M18 22V5.618a1 1 0 0 0-.553-.894l-4.553-2.277a2 2 0 0 0-1.788 0L6.553 4.724A1 1 0 0 0 6 5.618V22"/>'
    '<path d="m18 7 3.447 1.724a1 1 0 0 1 .553.894V20a2 2 0 0 1-2 2H4a2 2 0 0 1-2-2V9.618a1 1 0 0 1 .553-.894L6 7"/>';
const _utensils =
    '<path d="M3 2v7c0 1.1.9 2 2 2h4a2 2 0 0 0 2-2V2"/><path d="M7 2v20"/>'
    '<path d="M21 15V2a5 5 0 0 0-5 5v6c0 1.1.9 2 2 2h3Zm0 0v7"/>';
const _triangleAlert =
    '<path d="m21.73 18-8-14a2 2 0 0 0-3.48 0l-8 14A2 2 0 0 0 4 21h16a2 2 0 0 0 1.73-3"/>'
    '<path d="M12 9v4"/><path d="M12 17h.01"/>';
const _circleHelp =
    '<circle cx="12" cy="12" r="10"/><path d="M9.09 9a3 3 0 0 1 5.83 1c0 2-3 3-3 3"/><path d="M12 17h.01"/>';
const _hand =
    '<path d="M18 11V6a2 2 0 0 0-4 0"/><path d="M14 10V4a2 2 0 0 0-4 0v2"/><path d="M10 10.5V6a2 2 0 0 0-4 0v8"/>'
    '<path d="M18 8a2 2 0 1 1 4 0v6a8 8 0 0 1-8 8h-2c-2.8 0-4.5-.86-5.99-2.34l-3.6-3.6a2 2 0 0 1 2.83-2.82L7 15"/>';
const _scrollText =
    '<path d="M15 12h-5"/><path d="M15 8h-5"/><path d="M19 17V5a2 2 0 0 0-2-2H4"/>'
    '<path d="M8 21h12a2 2 0 0 0 2-2v-1a1 1 0 0 0-1-1H11a1 1 0 0 0-1 1v1a2 2 0 1 1-4 0V5a2 2 0 1 0-4 0v2a1 1 0 0 0 1 1h3"/>';
const _sprout =
    '<path d="M7 20h10"/><path d="M10 20c5.5-2.5.8-6.4 3-10"/>'
    '<path d="M9.5 9.4c1.1.8 1.8 2.2 2.3 3.7-2 .4-3.5.4-4.8-.3-1.2-.6-2.3-1.9-3-4.2 2.8-.5 4.4 0 5.5.8z"/>'
    '<path d="M14.1 6a7 7 0 0 0-1.1 4c1.9-.1 3.3-.6 4.3-1.4 1-1 1.6-2.3 1.7-4.6-2.7.1-4 1-4.9 2z"/>';
const _bedDouble =
    '<path d="M2 20v-8a2 2 0 0 1 2-2h16a2 2 0 0 1 2 2v8"/><path d="M4 10V6a2 2 0 0 1 2-2h12a2 2 0 0 1 2 2v4"/>'
    '<path d="M12 4v6"/><path d="M2 18h20"/>';

/// The lesson's type, by the names of the design (`.les .t`, `.q`, `.p`).
/// Leading is split evenly above and below a line, as on the website.
abstract final class LesText {
  static TextStyle _style(
    double size,
    FontWeight weight,
    double height,
    Color color, [
    double spacing = 0,
  ]) => TextStyle(
    fontFamily: AppTheme.sansFontName,
    fontSize: size,
    fontWeight: weight,
    height: height,
    letterSpacing: spacing,
    leadingDistribution: TextLeadingDistribution.even,
    color: color,
  );

  static TextStyle get title =>
      _style(20, FontWeight.w700, 1.25, AppTheme.ink, -0.4);
  static TextStyle get question =>
      _style(19, FontWeight.w700, 1.28, AppTheme.ink, -0.3);
  static TextStyle get p => _style(15, FontWeight.w400, 1.5, AppTheme.inkSoft);
  static TextStyle get strong =>
      _style(15, FontWeight.w700, 1.35, AppTheme.ink);
  static TextStyle get option =>
      _style(15, FontWeight.w600, 1.35, AppTheme.ink);
  static TextStyle get meta =>
      _style(13, FontWeight.w400, 1.45, AppTheme.inkMuted);
  static TextStyle get small =>
      _style(12, FontWeight.w400, 1.4, AppTheme.inkMuted);
  static TextStyle get eyebrow =>
      _style(11, FontWeight.w700, 1.4, AppTheme.tealStrong, 0.88);
}

/// The part of the lesson above a step, with the kind of question behind it.
class LesEyebrow extends StatelessWidget {
  const LesEyebrow(this.text, {super.key, this.kind});

  final String text;
  final String? kind;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Text.rich(
      TextSpan(
        text: text.toUpperCase(),
        children: [
          if (kind != null && kind!.isNotEmpty)
            TextSpan(
              text: ' - ${kind!.toUpperCase()}',
              style: TextStyle(color: AppTheme.inkMuted),
            ),
        ],
      ),
      style: LesText.eyebrow,
    );
  }
}

/// The handle on top of a bottom sheet.
class LesGrab extends StatelessWidget {
  const LesGrab({super.key});

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Center(
      child: Container(
        width: 38,
        height: 5,
        margin: const EdgeInsets.only(bottom: 14),
        decoration: BoxDecoration(
          color: AppTheme.ruleStrong,
          borderRadius: BorderRadius.circular(9),
        ),
      ),
    );
  }
}

/// The small round mark that carries a verdict, so the cards stay quiet.
class LesMark extends StatelessWidget {
  const LesMark({
    super.key,
    required this.right,
    this.size = 26,
    this.icon = 15,
    this.stroke = 3.2,
  });

  final bool right;
  final double size;
  final double icon;
  final double stroke;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: right ? AppTheme.positiveFill : AppTheme.lightDestructive,
      shape: BoxShape.circle,
    ),
    child: LucideIcon(
      right ? LucideIcons.check : LucideIcons.x,
      size: icon,
      strokeWidth: stroke,
      color: Colors.white,
    ),
  );
}

/// A square button with only an icon: `.icon-btn`.
class LesIconButton extends StatelessWidget {
  const LesIconButton({
    super.key,
    required this.icon,
    required this.size,
    required this.tooltip,
    required this.onPressed,
  });

  final String icon;
  final double size;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return IconButton(
      tooltip: tooltip,
      onPressed: AppHaptics.tap(onPressed),
      style: IconButton.styleFrom(
        fixedSize: const Size.square(40),
        minimumSize: const Size.square(40),
        padding: EdgeInsets.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      icon: LucideIcon(icon, size: size, color: AppTheme.inkMuted),
    );
  }
}

/// The reader's own type: family, size, spacing and verse numbers exactly as
/// set on the Bijbel tab.
TextStyle leerpadReaderStyle(ReadingSettings s) => TextStyle(
  fontFamily: s.fontFamily.fontName,
  fontSize: s.fontSize.points,
  height: s.lineHeight.factor,
  letterSpacing: s.letterSpacing.points,
  color: AppTheme.readerInk,
);

/// The verses of one passage as reader text, in the translation and type the
/// reader has set for the Bijbel tab. Always plain text, never selectable:
/// licensed translations may be read, not copied.
class PassageText extends ConsumerStatefulWidget {
  const PassageText({super.key, required this.passage});

  final LeerpadPassage passage;

  @override
  ConsumerState<PassageText> createState() => _PassageTextState();
}

class _PassageTextState extends ConsumerState<PassageText> {
  /// One for every underlined word, by its insight.
  final _taps = <Insight, TapGestureRecognizer>{};

  @override
  void dispose() {
    for (final tap in _taps.values) {
      tap.dispose();
    }
    super.dispose();
  }

  /// The verse, with the words that have something behind them underlined.
  List<InlineSpan> _verse(
    String text,
    List<(Insight, ({int start, int end}))> found,
    List<Insight> all,
  ) {
    final spans = <InlineSpan>[];
    var at = 0;
    for (final (insight, place) in found) {
      if (place.start < at) continue;
      if (place.start > at) {
        spans.add(TextSpan(text: text.substring(at, place.start)));
      }
      final tap = _taps.putIfAbsent(insight, TapGestureRecognizer.new)
        ..onTap = AppHaptics.tap(() => showInsightSheet(context, all, insight));
      spans.add(
        TextSpan(
          text: text.substring(place.start, place.end),
          recognizer: tap,
          semanticsLabel:
              tr('leerpad.leerpad_widgets.grondtekst', {'end': text.substring(place.start, place.end)}),
          style: TextStyle(
            decoration: TextDecoration.underline,
            decorationStyle: TextDecorationStyle.dotted,
            decorationColor: AppTheme.lightTeal,
            decorationThickness: 2,
          ),
        ),
      );
      at = place.end;
    }
    spans.add(TextSpan(text: '${text.substring(at)} '));
    return spans;
  }

  @override
  Widget build(BuildContext context) {
    final passage = widget.passage;
    AppTheme.dependOn(context);
    final location = ref.watch(readerLocationProvider);
    // Until the stored translation is known, a skeleton: painting the default
    // one first would show the reader a translation they did not choose.
    if (!location.restored) return const SkeletonText(lines: 3, lineHeight: 14);
    final settings = ref.watch(readingSettingsProvider);
    final pieces = passage.piecesIn(location.versionId);
    final keys = [
      for (final p in pieces)
        ChapterRef(location.versionId, passage.book, p.chapter),
    ];
    final loaded = [
      for (final key in keys) ref.watch(chapterContentProvider(key)),
    ];
    if (loaded.any((c) => c.hasError && !c.hasValue)) {
      return Row(
        children: [
          Expanded(
            child: Text(tr('leerpad.leerpad_widgets.de-tekst-laadt-niet'), style: AppTheme.bodyMuted),
          ),
          TextButton(
            onPressed: () {
              for (final key in keys) {
                ref.invalidate(chapterContentProvider(key));
              }
            },
            child: Text(tr('leerpad.leerpad_widgets.opnieuw')),
          ),
        ],
      );
    }
    if (loaded.any((c) => !c.hasValue)) {
      return const SkeletonText(lines: 3, lineHeight: 14);
    }
    final verses = [
      for (final (i, p) in pieces.indexed)
        for (final v in loaded[i].requireValue.verses)
          if (v.number >= p.from && v.number <= p.to)
            (
              number: pieces.length > 1
                  ? '${p.chapter}:${v.number}'
                  : '${v.number}',
              chapter: p.chapter,
              verse: v.number,
              text: v.text.trim(),
            ),
    ];
    if (verses.isEmpty) {
      return Text(
        tr('leerpad.leerpad_widgets.deze-verzen-staan-niet-in-deze'),
        style: AppTheme.bodyMuted,
      );
    }
    final all = settings.showInsights
        ? LessonInsightsScope.at(context, passage)
        : const <Insight>[];
    return Text.rich(
      TextSpan(
        children: [
          for (final v in verses) ...[
            if (settings.showVerseNumbers)
              TextSpan(
                text: '${v.number} ',
                style: TextStyle(
                  fontFamily: AppTheme.sansFontName,
                  fontSize: settings.fontSize.points * 0.62,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.tealStrong,
                ),
              ),
            ..._verse(
              v.text,
              wordsIn(
                all,
                location.versionId,
                passage.book,
                v.chapter,
                v.verse,
                v.text,
              ),
              all,
            ),
          ],
        ],
      ),
      style: leerpadReaderStyle(settings),
    );
  }
}

/// The insights whose word stands in this verse, in the order of the text.
List<(Insight, ({int start, int end}))> wordsIn(
  List<Insight> all,
  String versionId,
  String book,
  int chapter,
  int verse,
  String text,
) {
  final found = <(Insight, ({int start, int end}))>[];
  for (final i in all) {
    if (!i.isWord) continue;
    final here = i
        .piecesIn(versionId, book)
        .any((p) => p.chapter == chapter && verse >= p.from && verse <= p.to);
    if (!here) continue;
    final place = i.findIn(text);
    if (place == null ||
        found.any((f) => f.$2.start < place.end && place.start < f.$2.end)) {
      continue;
    }
    found.add((i, place));
  }
  return found..sort((a, b) => a.$2.start.compareTo(b.$2.start));
}

/// What gets a badge on the card: the commentators, and a word this
/// translation writes another way.
List<Insight> _badgesFor(
  WidgetRef ref,
  LeerpadPassage passage,
  List<Insight> all,
) {
  if (all.isEmpty) return const [];
  final location = ref.watch(readerLocationProvider);
  if (!location.restored) return const [];
  final shown = <Insight>{};
  for (final p in passage.piecesIn(location.versionId)) {
    final verses = ref
        .watch(
          chapterContentProvider(
            ChapterRef(location.versionId, passage.book, p.chapter),
          ),
        )
        .value
        ?.verses;
    // The words are only known once the text is there.
    if (verses == null) return const [];
    for (final v in verses) {
      if (v.number < p.from || v.number > p.to) continue;
      for (final (i, _) in wordsIn(
        all,
        location.versionId,
        passage.book,
        p.chapter,
        v.number,
        v.text.trim(),
      )) {
        shown.add(i);
      }
    }
  }
  return [
    for (final i in all)
      if (!shown.contains(i)) i,
  ];
}

/// The reference of a passage as the reader's translation numbers it.
String _labelFor(WidgetRef ref, LeerpadPassage passage) {
  final location = ref.watch(readerLocationProvider);
  return location.restored
      ? refLabel(passage.labelIn(location.versionId))
      : refLabel(passage.label);
}

/// A passage with its reference on top and the reading settings beside it, in a
/// card or straight on a sheet.
class PassageCard extends ConsumerWidget {
  const PassageCard({
    super.key,
    required this.passage,
    this.padding = const EdgeInsets.fromLTRB(16, 5, 16, 14),
    this.bare = false,
  });

  final LeerpadPassage passage;
  final EdgeInsets padding;

  /// Without the card, for a sheet that is a surface of its own.
  final bool bare;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    AppTheme.dependOn(context);
    final label = _labelFor(ref, passage);
    final all = ref.watch(readingSettingsProvider.select((s) => s.showInsights))
        ? LessonInsightsScope.at(context, passage)
        : const <Insight>[];
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // The button's padding hangs over the edge, so its face lines up.
        Row(
          children: [
            Expanded(child: LesEyebrow(label)),
            const SizedBox(width: 8),
            for (final i in _badgesFor(ref, passage, all))
              InsightBadge(insight: i, all: all),
            if (all.isNotEmpty) const SizedBox(width: 4),
            Transform.translate(
              offset: const Offset(6, 0),
              child: const ReaderPanelButton(),
            ),
          ],
        ),
        PassageText(passage: passage),
        if (label != refLabel(passage.label)) ...[
          const SizedBox(height: 8),
          Text(
            tr('leerpad.leerpad_widgets.in-de-les-deze-vertaling-telt', {'label': refLabel(passage.label)}),
            style: LesText.small,
          ),
        ],
      ],
    );
    return ReaderPanelCard(
      child: bare ? content : LearnCard(padding: padding, child: content),
    );
  }
}

/// `.btn-s.btn-sm` with a Lucide icon.
class _SmallButton extends StatelessWidget {
  const _SmallButton({
    required this.icon,
    required this.iconSize,
    required this.label,
    required this.onTap,
  });

  final String icon;
  final double iconSize;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final radius = BorderRadius.circular(10);
    return Semantics(
      button: true,
      child: PressDown(
        depth: 3,
        radius: radius,
        edge: AppTheme.ruleStrong,
        onTap: AppHaptics.tap(onTap),
        child: Container(
          constraints: const BoxConstraints(minHeight: 36),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          decoration: BoxDecoration(
            color: AppTheme.surface,
            borderRadius: radius,
            border: Border.all(color: AppTheme.ruleStrong),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              LucideIcon(icon, size: iconSize, color: AppTheme.ink),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.buttonLabel.copyWith(
                    fontSize: 13.5,
                    height: 1.3,
                    color: AppTheme.ink,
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

/// A tappable reference that opens the verses in a sheet.
class PassageChip extends ConsumerWidget {
  const PassageChip({super.key, required this.passage});

  final LeerpadPassage passage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    AppTheme.dependOn(context);
    return _SmallButton(
      icon: LucideIcons.bookOpen,
      iconSize: 16,
      label: tr('leerpad.leerpad_widgets.lees', {'passage': _labelFor(ref, passage)}),
      onTap: () => showPassageSheet(context, passage),
    );
  }
}

void showPassageSheet(BuildContext context, LeerpadPassage passage) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppTheme.surface,
    builder: (sheetContext) => Consumer(
      builder: (_, ref, _) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.8,
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const LesGrab(),
                Flexible(
                  child: SingleChildScrollView(
                    child: PassageCard(passage: passage, bare: true),
                  ),
                ),
                const SizedBox(height: 14),
                LearnButton(
                  label: tr('leerpad.leerpad_widgets.sluiten'),
                  onPressed: () => Navigator.of(sheetContext).pop(),
                ),
                const SizedBox(height: 2),
                LearnButton(
                  label: tr('leerpad.leerpad_widgets.open-in-de-bijbel'),
                  kind: LearnBtnKind.text,
                  onPressed: () {
                    final start = passage
                        .piecesIn(ref.read(readerLocationProvider).versionId)
                        .first;
                    ref
                        .read(pendingVerseAnchorProvider.notifier)
                        .set(start.from);
                    ref
                        .read(readerLocationProvider.notifier)
                        .openChapter(
                          book: passage.book,
                          chapter: start.chapter,
                        );
                    final router = GoRouter.of(context);
                    Navigator.of(sheetContext).pop();
                    router.go('/read');
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// The photograph of a place, only when the photo data really has this place:
/// a picture of somewhere else would teach the reader something untrue.
class PlacePhoto extends ConsumerWidget {
  const PlacePhoto({
    super.key,
    required this.book,
    required this.chapter,
    required this.place,
    this.height = 170,
    this.orElse = const SizedBox.shrink(),
  });

  final String book;
  final int chapter;
  final String place;
  final double height;

  /// Shown when there is no photograph of this place.
  final Widget orElse;

  static String _fold(String s) => s
      .toLowerCase()
      .replaceAll(RegExp('[üû]'), 'u')
      .replaceAll(RegExp('[ëé]'), 'e')
      .replaceAll(RegExp('^(meer|zee) van '), '')
      .replaceAll('capernaum', 'kapernaum')
      .trim();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    AppTheme.dependOn(context);
    final async = ref.watch(geoImagesProvider(GeoRef(book, chapter)));
    if (async.isLoading && !async.hasValue) {
      return Skeleton(height: height, radius: 16);
    }
    final images = async.value;
    final wanted = _fold(place);
    final image = images
        ?.where((i) => _fold(i.placeName) == wanted)
        .firstOrNull;
    if (image == null) return orElse;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: SizedBox(
            height: height,
            width: double.infinity,
            child: GeoImageView(image: image, width: 900),
          ),
        ),
        const SizedBox(height: 5),
        Text(
          tr('leerpad.leerpad_widgets.foto', {'placeName': image.placeName, 'credit': image.credit, 'license': image.license}),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: LesText.small.copyWith(fontSize: 11),
        ),
      ],
    );
  }
}
