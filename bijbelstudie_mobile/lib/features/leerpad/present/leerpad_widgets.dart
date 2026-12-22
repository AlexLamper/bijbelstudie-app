import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/pressable.dart';
import '../../../core/ui/skeleton.dart';
import '../../bible/present/bible_providers.dart';
import '../../bible/present/read_screen.dart';
import '../../bible/present/reader_settings_sheet.dart';
import '../../bible/present/source_picker_sheet.dart';
import '../../learn/present/learn_ui.dart';
import '../../settings/data/reading_settings.dart';
import '../../study/data/context_repository.dart';
import '../../study/present/geo_image_view.dart';
import '../domain/leerpad_models.dart';

/// The icon names the lesson content may use.
IconData leerpadIcon(String name) => switch (name) {
  'pen' => Icons.edit_outlined,
  'people' => Icons.groups_outlined,
  'crowd' => Icons.groups_outlined,
  'family' => Icons.family_restroom_outlined,
  'calendar' => Icons.event_outlined,
  'water' => Icons.water_outlined,
  'dove' => Icons.water_drop_outlined,
  'desert' => Icons.landscape_outlined,
  'mountain' => Icons.terrain_outlined,
  'fish' => Icons.phishing_outlined,
  'heal' => Icons.volunteer_activism_outlined,
  'pray' => Icons.wb_twilight_outlined,
  'house' => Icons.home_outlined,
  'road' => Icons.route_outlined,
  'crown' => Icons.emoji_events_outlined,
  'cross' => Icons.church_outlined,
  'food' => Icons.restaurant_outlined,
  'warning' => Icons.warning_amber_rounded,
  'question' => Icons.help_outline_rounded,
  'hand' => Icons.back_hand_outlined,
  'scroll' => Icons.history_edu_outlined,
  'search' => Icons.search_rounded,
  'heart' => Icons.favorite_border_rounded,
  'grain' => Icons.grass_outlined,
  'bed' => Icons.bed_outlined,
  'star' => Icons.star_border_rounded,
  _ => Icons.menu_book_outlined,
};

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
class PassageText extends ConsumerWidget {
  const PassageText({super.key, required this.passage});

  final LeerpadPassage passage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    AppTheme.dependOn(context);
    final location = ref.watch(readerLocationProvider);
    // Until the stored translation is known, a skeleton: painting the default
    // one first would show the reader a translation they did not choose.
    if (!location.restored) return const SkeletonText(lines: 3, lineHeight: 14);
    final settings = ref.watch(readingSettingsProvider);
    final key = ChapterRef(location.versionId, passage.book, passage.chapter);
    return ref
        .watch(chapterContentProvider(key))
        .when(
          loading: () => const SkeletonText(lines: 3, lineHeight: 14),
          error: (_, _) => Row(
            children: [
              Expanded(
                child: Text('De tekst laadt niet.', style: AppTheme.bodyMuted),
              ),
              TextButton(
                onPressed: () => ref.invalidate(chapterContentProvider(key)),
                child: const Text('Opnieuw'),
              ),
            ],
          ),
          data: (content) {
            final verses = content.verses
                .where(
                  (v) => v.number >= passage.from && v.number <= passage.to,
                )
                .toList(growable: false);
            if (verses.isEmpty) {
              return Text(
                'Deze verzen staan niet in deze vertaling.',
                style: AppTheme.bodyMuted,
              );
            }
            final style = leerpadReaderStyle(settings);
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
                          color: AppTheme.teal,
                        ),
                      ),
                    TextSpan(text: '${v.text.trim()} '),
                  ],
                ],
              ),
              style: style,
            );
          },
        );
  }
}

/// A passage in a card, with its reference on top.
class PassageCard extends StatelessWidget {
  const PassageCard({super.key, required this.passage});

  final LeerpadPassage passage;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return LearnCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LearnEyebrow(passage.label),
          const SizedBox(height: 8),
          PassageText(passage: passage),
        ],
      ),
    );
  }
}

/// Translation and type, the same two controls the Bijbel tab has.
class ReaderControls extends ConsumerWidget {
  const ReaderControls({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    AppTheme.dependOn(context);
    final id = ref.watch(readerLocationProvider.select((l) => l.versionId));
    final name = ref
        .watch(bibleVersionsProvider)
        .value
        ?.where((s) => s.id == id)
        .firstOrNull
        ?.name;
    return Row(
      children: [
        Expanded(
          child: _ControlButton(
            icon: Icons.menu_book_outlined,
            label: name ?? 'Vertaling',
            semantics: 'Vertaling kiezen',
            trailing: Icons.expand_more_rounded,
            onTap: () => showVersionPickerSheet(context, ref),
          ),
        ),
        const SizedBox(width: 8),
        _ControlButton(
          icon: Icons.text_fields_rounded,
          label: 'Weergave',
          semantics: 'Lettertype en grootte',
          onTap: () => showReaderSettingsSheet(context, ref),
        ),
      ],
    );
  }
}

class _ControlButton extends StatelessWidget {
  const _ControlButton({
    required this.icon,
    required this.label,
    required this.semantics,
    required this.onTap,
    this.trailing,
  });

  final IconData icon;
  final String label;
  final String semantics;
  final VoidCallback onTap;
  final IconData? trailing;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semantics,
      child: Material(
        color: AppTheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: AppTheme.rule),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: AppHaptics.tap(onTap),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            child: Row(
              mainAxisSize: trailing == null
                  ? MainAxisSize.min
                  : MainAxisSize.max,
              children: [
                Icon(icon, size: 18, color: AppTheme.tealStrong),
                const SizedBox(width: 8),
                Flexible(
                  fit: trailing == null ? FlexFit.loose : FlexFit.tight,
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.bodyStrong,
                  ),
                ),
                if (trailing != null) ...[
                  Icon(trailing, size: 18, color: AppTheme.inkMuted),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A tappable reference that opens the verses in a sheet.
class PassageChip extends StatelessWidget {
  const PassageChip({super.key, required this.passage});

  final LeerpadPassage passage;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Material(
      color: AppTheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: AppTheme.ruleStrong),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: AppHaptics.tap(() => showPassageSheet(context, passage)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.menu_book_outlined, size: 16, color: AppTheme.ink),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  'Lees ${passage.label}',
                  style: AppTheme.bodyStrong.copyWith(color: AppTheme.ink),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

void showPassageSheet(BuildContext context, LeerpadPassage passage) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppTheme.paper,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetContext) => Consumer(
      builder: (_, ref, _) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.8,
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const ReaderControls(),
                const SizedBox(height: 12),
                Flexible(
                  child: SingleChildScrollView(
                    child: PassageCard(passage: passage),
                  ),
                ),
                const SizedBox(height: 12),
                LearnButton(
                  label: 'Sluiten',
                  onPressed: () => Navigator.of(sheetContext).pop(),
                ),
                LearnButton(
                  label: 'Open in de Bijbel',
                  kind: LearnBtnKind.text,
                  onPressed: () {
                    ref
                        .read(pendingVerseAnchorProvider.notifier)
                        .set(passage.from);
                    ref
                        .read(readerLocationProvider.notifier)
                        .openChapter(
                          book: passage.book,
                          chapter: passage.chapter,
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
          '${image.placeName} · foto: ${image.credit} (${image.license})',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTheme.caption.copyWith(
            fontSize: 11,
            color: AppTheme.inkFaint,
          ),
        ),
      ],
    );
  }
}
