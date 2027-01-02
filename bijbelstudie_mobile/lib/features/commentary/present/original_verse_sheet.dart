import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_widgets.dart';
import '../../../core/ui/skeleton.dart';
import '../../bible/domain/bible_models.dart';
import '../../bible/present/bible_providers.dart';
import '../../bible/present/reader_kit.dart';
import '../../learn/present/path_art/path_art_view.dart';
import '../../premium/present/upgrade_prompt.dart';
import '../../../i18n/i18n.dart';

/// "Grondtekst" for one verse, from the verse action sheet: the STEPBible
/// Hebrew/Greek of that verse alone, word by word.
///
/// The app's counterpart of the per-verse grondtekst panel `ChapterViewer.tsx`
/// opens under a verse. It reads the same chapter as the Grondtekst tab
/// ([originalChapterProvider]), so a verse opened here is already cached when
/// the reader moves on to the tab, and the other way round.
///
/// No client-side Pro gate: the server truncates the chapter to the free
/// allowance, so a verse inside it simply renders and one past it is missing
/// from a `locked` chapter - which is when the upgrade prompt shows instead.
Future<void> showOriginalVerseSheet({
  required BuildContext context,
  required ChapterContent chapter,
  required Verse verse,
}) {
  return showReaderSheet<void>(
    context: context,
    useSafeArea: true,
    builder: (_) => _OriginalVerseSheet(chapter: chapter, verse: verse),
  );
}

class _OriginalVerseSheet extends ConsumerWidget {
  const _OriginalVerseSheet({required this.chapter, required this.verse});

  final ChapterContent chapter;
  final Verse verse;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    AppTheme.dependOn(context);
    final async = ref.watch(
      originalChapterProvider(
        ChapterRef('stepbible', chapter.book, chapter.chapter),
      ),
    );

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.56,
      minChildSize: 0.35,
      maxChildSize: 0.95,
      builder: (context, controller) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ReaderSheetHeader(title: tr('commentary.original_verse_sheet.grondtekst')),
          Expanded(
            child: ListView(
              controller: controller,
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
              children: [
                Text(
                  refLabel('${chapter.book} ${chapter.chapter}:${verse.number}'),
                  style: AppTheme.h3.copyWith(color: AppTheme.tealStrong),
                ),
                const SizedBox(height: 14),
                ...async.when(
                  loading: () => const [SkeletonText(lines: 4, lineHeight: 14)],
                  error: (_, __) => const [_Unavailable()],
                  data: _body,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _body(OriginalChapter original) {
    final match = original.verses.where((v) => v.number == verse.number);
    if (match.isEmpty) {
      return [original.locked ? const _Paywall() : const _Unavailable()];
    }
    return [
      _WordCards(verse: match.first),
      const SizedBox(height: 18),
      const RuleLine(),
      const SizedBox(height: 12),
      // CC BY 4.0: the attribution goes wherever the words are shown.
      Text(original.attribution, style: AppTheme.small),
    ];
  }
}

/// The words of the verse as small cards, in the order they are read.
class _WordCards extends StatelessWidget {
  const _WordCards({required this.verse});

  final OriginalVerse verse;

  static final _hebrew = RegExp('[\u0590-\u05FF]');

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    TextDirection of(String word) =>
        _hebrew.hasMatch(word) ? TextDirection.rtl : TextDirection.ltr;
    return SizedBox(
      width: double.infinity,
      child: Wrap(
        textDirection: of(verse.words.map((w) => w.original).join()),
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final word in verse.words)
            Semantics(
              label:
                  tr('commentary.original_verse_sheet.strong', {'transliteration': word.transliteration, 'gloss': word.gloss, 'strongs': word.strongs}),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                decoration: BoxDecoration(
                  color: AppTheme.sunken,
                  borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                  border: Border.all(color: AppTheme.rule),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      word.original,
                      textDirection: of(word.original),
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 19, height: 1.45, color: AppTheme.ink),
                    ),
                    Text(
                      word.transliteration,
                      textAlign: TextAlign.center,
                      style: AppTheme.small.copyWith(fontStyle: FontStyle.italic),
                    ),
                    if (word.gloss.isNotEmpty)
                      Text(
                        word.gloss,
                        textAlign: TextAlign.center,
                        style: AppTheme.meta.copyWith(
                          color: AppTheme.ink,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    if (word.strongs.isNotEmpty)
                      Text(word.strongs, style: AppTheme.small),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Unavailable extends StatelessWidget {
  const _Unavailable();

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(tr('commentary.original_verse_sheet.geen-grondtekst'), style: AppTheme.h3),
        const SizedBox(height: 4),
        Text(
          tr('commentary.original_verse_sheet.de-hebreeuwse-griekse-tekst-is-voor'),
          style: AppTheme.body,
        ),
      ],
    );
  }
}

class _Paywall extends StatelessWidget {
  const _Paywall();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const ArtPicture('letter', size: 112),
        const SizedBox(height: 10),
        UpgradePrompt(
          surface: 'original_text',
          title: tr('commentary.original_verse_sheet.bekijk-de-grondtekst-van-dit-vers'),
          body:
              tr('commentary.original_verse_sheet.met-pro-open-je-elk-vers'),
          cta: tr('commentary.original_verse_sheet.ontgrendel-met-pro'),
        ),
      ],
    );
  }
}
