import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/lucide_icon.dart';
import '../../../core/ui/pressable.dart';
import '../../../core/ui/segmented_track.dart';
import '../../bible/domain/version_catalog.dart';
import '../../bible/present/bible_providers.dart';
import '../../bible/present/reader_kit.dart';
import '../../bible/present/source_picker_sheet.dart';
import '../../settings/data/reading_settings.dart';
import '../../settings/present/settings_controls.dart';
import '../../../i18n/i18n.dart';

/// "Leesinstellingen" in a lesson: translation, text size, typeface, verse
/// numbers and insights in one low panel, so the verses stay in view above it. Opened from
/// the button on every verse card and from "Aa" in the bar. Line height and
/// letter spacing stay on the Instellingen screen.

/// Room under the content of the lesson while the panel is open: a card near
/// the end can be lifted, and stays put while another translation loads.
final lessonPanelRoomProvider =
    NotifierProvider<LessonPanelRoomController, double>(
      LessonPanelRoomController.new,
    );

class LessonPanelRoomController extends Notifier<double> {
  @override
  double build() => 0;

  void set(double room) => state = room;
}

/// The last child of a lesson's scrolling content.
class LessonPanelRoom extends ConsumerWidget {
  const LessonPanelRoom({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      SizedBox(height: ref.watch(lessonPanelRoomProvider));
}

/// Opens the panel. With [card], the context of a verse card, the lesson moves
/// that card to the top first and puts everything back afterwards.
Future<void> showLessonReaderPanel(
  BuildContext context, {
  BuildContext? card,
}) async {
  final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  final time = still ? Duration.zero : const Duration(milliseconds: 280);
  final room = ProviderScope.containerOf(
    context,
  ).read(lessonPanelRoomProvider.notifier);
  final scroll = card == null ? null : Scrollable.maybeOf(card)?.position;
  final before = scroll?.pixels;

  if (card != null) {
    room.set(MediaQuery.sizeOf(context).height);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (card.mounted) {
        Scrollable.ensureVisible(
          card,
          duration: time,
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppTheme.surface,
    // Light, so the verses above it can still be read.
    barrierColor: const Color(0x1F000000),
    clipBehavior: Clip.antiAlias,
    sheetAnimationStyle: AnimationStyle(
      duration: time,
      curve: const Cubic(.32, .72, 0, 1),
    ),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(AppTheme.radiusSheet),
      ),
    ),
    builder: (_) => const _ReaderPanel(),
  );

  if (card == null) return;
  if (card.mounted && scroll != null && before != null) {
    if (still) {
      scroll.jumpTo(before);
    } else {
      await scroll.animateTo(
        before,
        duration: time,
        curve: Curves.easeOutCubic,
      );
    }
  }
  room.set(0);
}

/// The button at the top right of a verse card: the short name of the
/// translation, which is also the answer to "which one am I reading?".
class ReaderPanelButton extends ConsumerWidget {
  const ReaderPanelButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    AppTheme.dependOn(context);
    final location = ref.watch(readerLocationProvider);
    final name = _versionName(ref);
    return Semantics(
      button: true,
      label: name == null ? tr('leerpad.leerpad_reader_panel.leesinstellingen') : tr('leerpad.leerpad_reader_panel.leesinstellingen-nu', {'name': name}),
      excludeSemantics: true,
      child: Tooltip(
        message: tr('leerpad.leerpad_reader_panel.leesinstellingen'),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: AppHaptics.tap(
            () => showLessonReaderPanel(context, card: _cardOf(context)),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: Container(
                constraints: const BoxConstraints(minHeight: 32),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.paperSunken,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (location.restored) ...[
                      Text(
                        VersionCatalog.shortCodeFor(
                          id: location.versionId,
                          name: name ?? location.versionId,
                        ),
                        maxLines: 1,
                        style: TextStyle(
                          fontFamily: AppTheme.sansFontName,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          height: 1.2,
                          color: AppTheme.inkSoft,
                        ),
                      ),
                      const SizedBox(width: 7),
                    ],
                    LucideIcon(
                      LucideIcons.slidersHorizontal,
                      size: 15,
                      strokeWidth: 2.2,
                      color: AppTheme.inkSoft,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// The card this button sits on, so the whole of it is lifted.
  BuildContext _cardOf(BuildContext context) {
    BuildContext card = context;
    context.visitAncestorElements((element) {
      if (element.widget is! ReaderPanelCard) return true;
      card = element;
      return false;
    });
    return card;
  }
}

/// Marks what [ReaderPanelButton] lifts above the panel.
class ReaderPanelCard extends StatelessWidget {
  const ReaderPanelCard({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}

String? _versionName(WidgetRef ref) {
  final id = ref.watch(readerLocationProvider.select((l) => l.versionId));
  return ref
      .watch(bibleVersionsProvider)
      .value
      ?.where((v) => v.id == id)
      .firstOrNull
      ?.name;
}

class _ReaderPanel extends ConsumerWidget {
  const _ReaderPanel();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    AppTheme.dependOn(context);
    final settings = ref.watch(readingSettingsProvider);
    final controller = ref.read(readingSettingsProvider.notifier);
    final fonts = [
      ReaderFontFamily.serif,
      ReaderFontFamily.sans,
      // Chosen on the Instellingen screen; offered here only to who has it.
      if (settings.fontFamily == ReaderFontFamily.mono) ReaderFontFamily.mono,
    ];
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ReaderSheetHeader(title: tr('leerpad.leerpad_reader_panel.leesinstellingen')),
            _Line(
              label: tr('leerpad.leerpad_reader_panel.vertaling'),
              first: true,
              onTap: () => showVersionPickerSheet(context, ref),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Flexible(
                    child: Text(
                      _versionName(ref) ?? tr('leerpad.leerpad_reader_panel.kiezen'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.meta.copyWith(fontSize: 14.5),
                    ),
                  ),
                  const SizedBox(width: 8),
                  LucideIcon(
                    LucideIcons.chevronRight,
                    size: 18,
                    color: AppTheme.inkMuted,
                  ),
                ],
              ),
            ),
            _Line(
              label: tr('leerpad.leerpad_reader_panel.tekstgrootte'),
              child: SegmentedTrack(
                selectedIndex: settings.fontSize.index,
                onChanged: (i) =>
                    controller.setFontSize(ReaderFontSize.values[i]),
                segments: [
                  for (final size in ReaderFontSize.values)
                    SegmentedTrackSegment(
                      semanticLabel: size.label,
                      builder: (_, _, color) => Text(
                        'A',
                        style: TextStyle(
                          fontFamily: AppTheme.sansFontName,
                          fontSize: 12 + size.index * 3,
                          fontWeight: FontWeight.w600,
                          height: 1.2,
                          color: color,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            _Line(
              label: tr('leerpad.leerpad_reader_panel.lettertype'),
              child: SegmentedTrack(
                selectedIndex: fonts.indexOf(settings.fontFamily),
                onChanged: (i) => controller.setFontFamily(fonts[i]),
                segments: [
                  for (final font in fonts)
                    SegmentedTrackSegment(
                      semanticLabel: font.label,
                      builder: (_, _, color) => Text(
                        switch (font) {
                          ReaderFontFamily.serif => tr('leerpad.leerpad_reader_panel.serif'),
                          ReaderFontFamily.sans => tr('leerpad.leerpad_reader_panel.modern'),
                          ReaderFontFamily.mono => tr('leerpad.leerpad_reader_panel.mono'),
                        },
                        maxLines: 1,
                        style: TextStyle(
                          fontFamily: font.fontName,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          height: 1.2,
                          color: color,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Semantics(
              toggled: settings.showVerseNumbers,
              child: _Line(
                label: tr('leerpad.leerpad_reader_panel.versnummers'),
                onTap: () =>
                    controller.setShowVerseNumbers(!settings.showVerseNumbers),
                child: Align(
                  alignment: Alignment.centerRight,
                  heightFactor: 1,
                  child: SettingsSwitch(value: settings.showVerseNumbers),
                ),
              ),
            ),
            Semantics(
              toggled: settings.showInsights,
              child: _Line(
                label: tr('leerpad.leerpad_reader_panel.inzichten-tonen'),
                note: tr('leerpad.leerpad_reader_panel.grondtekst-en-uitleggers'),
                onTap: () => controller.setShowInsights(!settings.showInsights),
                child: Align(
                  alignment: Alignment.centerRight,
                  heightFactor: 1,
                  child: SettingsSwitch(value: settings.showInsights),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One setting: its name on the left, its control on the right.
class _Line extends StatelessWidget {
  const _Line({
    required this.label,
    required this.child,
    this.note,
    this.onTap,
    this.first = false,
  });

  final String label;
  final String? note;
  final Widget child;
  final VoidCallback? onTap;
  final bool first;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: InkWell(
      onTap: AppHaptics.tap(onTap),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 20),
        constraints: const BoxConstraints(minHeight: 62),
        decoration: BoxDecoration(
          border: first ? null : Border(top: BorderSide(color: AppTheme.rule)),
        ),
        child: Row(
          children: [
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: settingsLabelStyle),
                if (note != null) Text(note!, style: AppTheme.small),
              ],
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Align(
                alignment: Alignment.centerRight,
                heightFactor: 1,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 210),
                  child: child,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
