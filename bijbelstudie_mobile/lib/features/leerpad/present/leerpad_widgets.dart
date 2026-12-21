import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../bible/present/bible_providers.dart';
import '../../bible/present/read_screen.dart';
import '../../study/data/context_repository.dart';
import '../../study/present/geo_image_view.dart';
import '../data/leerpad_data.dart';
import '../domain/leerpad_models.dart';
import '../../learn/present/learn_ui.dart';

/// Verses of one passage, in whichever translation the reader has chosen.
/// Always plain [Text]: licensed translations may be read, never selected.
class PassageView extends ConsumerWidget {
  const PassageView({super.key, required this.passage, this.compact = false});

  final LeerpadPassage passage;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    AppTheme.dependOn(context);
    final versionId = ref.watch(readerLocationProvider.select((l) => l.versionId));
    final chapter = ref.watch(
      chapterContentProvider(ChapterRef(versionId, passage.book, passage.chapter)),
    );
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.rule),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(passage.label.toUpperCase(), style: AppTheme.groupLabel),
          const SizedBox(height: 8),
          chapter.when(
            loading: () => const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: LinearProgressIndicator(minHeight: 2),
            ),
            error: (_, _) => Text(
              'De tekst kon niet worden geladen. Controleer je verbinding.',
              style: AppTheme.caption,
            ),
            data: (content) {
              final verses = content.verses
                  .where((v) => v.number >= passage.from && v.number <= passage.to)
                  .toList();
              if (verses.isEmpty) {
                return Text('Deze verzen staan niet in deze vertaling.', style: AppTheme.caption);
              }
              return Text.rich(
                TextSpan(
                  children: [
                    for (final v in verses) ...[
                      TextSpan(text: '${v.number} ', style: AppTheme.verseNumber),
                      TextSpan(text: '${v.text} '),
                    ],
                  ],
                ),
                style: AppTheme.readerBody.copyWith(fontSize: compact ? 15 : 17),
              );
            },
          ),
        ],
      ),
    );
  }
}

/// A tappable reference chip that opens the passage and a way into the reader.
class PassageChip extends StatelessWidget {
  const PassageChip({super.key, required this.passage});

  final LeerpadPassage passage;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return GestureDetector(
      onTap: () => showPassageSheet(context, passage),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: AppTheme.tealSoft,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.menu_book_outlined, size: 14, color: AppTheme.tealStrong),
            const SizedBox(width: 6),
            Text(
              passage.label,
              style: AppTheme.caption.copyWith(
                color: AppTheme.tealStrong,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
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
      builder: (context, ref, _) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: SingleChildScrollView(child: PassageView(passage: passage)),
              ),
              const SizedBox(height: 12),
              LearnButton(
                label: 'Open in de Bijbel',
                kind: LearnBtnKind.secondary,
                onPressed: () {
                  ref.read(pendingVerseAnchorProvider.notifier).set(passage.from);
                  ref
                      .read(readerLocationProvider.notifier)
                      .openChapter(book: passage.book, chapter: passage.chapter);
                  Navigator.of(sheetContext).pop();
                  GoRouter.of(context).go('/read');
                },
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// The photograph of a place, from the same Wikimedia data as the study tab.
class PlacePhoto extends ConsumerWidget {
  const PlacePhoto({
    super.key,
    required this.book,
    required this.chapter,
    required this.place,
  });

  final String book;
  final int chapter;
  final String place;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    AppTheme.dependOn(context);
    final images = ref.watch(geoImagesProvider(GeoRef(book, chapter)));
    return images.when(
      loading: () => _frame(const Center(child: CircularProgressIndicator(strokeWidth: 2))),
      error: (_, _) => const SizedBox.shrink(),
      data: (list) {
        if (list.isEmpty) return const SizedBox.shrink();
        final wanted = place.toLowerCase();
        final image = list.firstWhere(
          (i) => i.placeName.toLowerCase().contains(wanted) ||
              wanted.contains(i.placeName.toLowerCase()),
          orElse: () => list.first,
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _frame(GeoImageView(image: image, width: 900)),
            const SizedBox(height: 6),
            Text(
              '${image.placeName} - ${image.credit} (${image.license}), Wikimedia Commons',
              style: AppTheme.caption.copyWith(fontSize: 11),
            ),
          ],
        );
      },
    );
  }

  Widget _frame(Widget child) => ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: SizedBox(height: 200, width: double.infinity, child: child),
      );
}

/// A real map of the places the chapter names, from OpenBible.info's
/// coordinates on OpenStreetMap tiles.
class ChapterMap extends ConsumerStatefulWidget {
  const ChapterMap({super.key, required this.book, required this.chapter, required this.step});

  final String book;
  final int chapter;
  final MapStep step;

  @override
  ConsumerState<ChapterMap> createState() => _ChapterMapState();
}

class _ChapterMapState extends ConsumerState<ChapterMap> {
  String? _selected;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final index = ref.watch(placesIndexProvider);
    return index.when(
      loading: () => const SizedBox(height: 280, child: Center(child: CircularProgressIndicator(strokeWidth: 2))),
      error: (_, _) => const SizedBox.shrink(),
      data: (places) {
        final step = widget.step;
        final focus = <BiblePlace>[];
        for (final name in {...step.focus, ...step.also}) {
          final p = places.byName(name);
          if (p != null) focus.add(p);
        }
        if (focus.isEmpty) return const SizedBox.shrink();
        final focusNames = focus.map((p) => p.name).toSet();
        final others = places
            .forChapter(widget.book, widget.chapter)
            .where((p) => !focusNames.contains(p.name))
            .take(12)
            .toList();
        final points = focus.map((p) => p.point).toList();
        final chips = focus.where((p) => step.notes.containsKey(p.name)).toList();
        final selected = _selected == null ? null : step.notes[_selected];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: SizedBox(
                height: 300,
                child: FlutterMap(
                  options: MapOptions(
                    initialCenter: points.first,
                    initialZoom: 8,
                    initialCameraFit: points.length > 1
                        ? CameraFit.coordinates(
                            coordinates: points,
                            padding: const EdgeInsets.all(48),
                            maxZoom: 9,
                          )
                        : null,
                    interactionOptions: const InteractionOptions(
                      flags: InteractiveFlag.drag | InteractiveFlag.pinchZoom | InteractiveFlag.doubleTapZoom,
                    ),
                  ),
                  children: [
                    TileLayer(
                      urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.bijbelstudie.app',
                    ),
                    MarkerLayer(
                      markers: [
                        for (final p in others)
                          Marker(
                            point: p.point,
                            width: 10,
                            height: 10,
                            child: Container(
                              decoration: BoxDecoration(
                                color: Colors.grey.shade600,
                                shape: BoxShape.circle,
                                border: Border.all(color: Colors.white, width: 1.5),
                              ),
                            ),
                          ),
                        for (final p in focus)
                          Marker(
                            point: p.point,
                            width: 110,
                            height: 52,
                            alignment: Alignment.topCenter,
                            child: GestureDetector(
                              onTap: () => setState(() => _selected = p.name),
                              child: _Pin(label: p.name, active: _selected == p.name),
                            ),
                          ),
                      ],
                    ),
                    RichAttributionWidget(
                      showFlutterMapAttribution: false,
                      attributions: [
                        TextSourceAttribution('OpenStreetMap-bijdragers'),
                        TextSourceAttribution('Plaatsen: OpenBible.info (CC BY 4.0)'),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final p in chips)
                  ChoiceChip(
                    label: Text(p.name),
                    selected: _selected == p.name,
                    onSelected: (_) => setState(() => _selected = p.name),
                  ),
              ],
            ),
            if (selected != null) ...[
              const SizedBox(height: 10),
              LearnCard(child: Text(selected, style: AppTheme.bodyStrong.copyWith(fontWeight: FontWeight.w400))),
            ] else
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text('Tik op een plaats voor meer.', style: AppTheme.caption),
              ),
          ],
        );
      },
    );
  }
}

class _Pin extends StatelessWidget {
  const _Pin({required this.label, required this.active});

  final String label;
  final bool active;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
          decoration: BoxDecoration(
            color: active ? AppTheme.teal : Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppTheme.teal, width: 1.5),
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: active ? Colors.white : AppTheme.tealStrong,
            ),
          ),
        ),
        Icon(Icons.location_on, size: 24, color: AppTheme.teal),
      ],
    );
  }
}
