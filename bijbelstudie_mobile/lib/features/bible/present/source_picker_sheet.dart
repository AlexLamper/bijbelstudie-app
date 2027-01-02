import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/bible_books.dart';
import '../../../core/db/content_cache.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_button.dart';
import '../../../core/ui/app_widgets.dart';
import '../../../core/ui/lucide_icon.dart';
import '../../../core/ui/press_down.dart';
import '../../../core/ui/skeleton.dart';
import '../domain/bible_models.dart';
import '../domain/copy_policy.dart';
import '../domain/version_catalog.dart';
import 'bible_providers.dart';
import 'book_download_button.dart';
import 'reader_kit.dart';
import '../../../i18n/i18n.dart';

/// Translation picker. Only allowlisted versions ever reach the client, so
/// there is nothing to filter here - the server already did it.
Future<void> showVersionPickerSheet(BuildContext context, WidgetRef ref) {
  return showReaderSheet<void>(context: context, builder: (_) => const _VersionPicker());
}

Future<void> showBookPickerSheet(BuildContext context, WidgetRef ref) {
  return showReaderSheet<void>(context: context, builder: (_) => const _BookPicker());
}

class _VersionPicker extends ConsumerStatefulWidget {
  const _VersionPicker();

  @override
  ConsumerState<_VersionPicker> createState() => _VersionPickerState();
}

class _VersionPickerState extends ConsumerState<_VersionPicker> {
  final TextEditingController _query = TextEditingController();
  bool _searching = false;

  /// The other languages, after "Meer vertalingen".
  bool _all = false;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  /// Name, description, short code and language all match: a reader after the
  /// Statenvertaling may well type "SV", and one after the English block may
  /// well type "engels".
  bool _matches(BibleSource version, String needle) {
    if (needle.isEmpty) return true;
    final haystack = [
      version.name,
      version.attribution,
      VersionCatalog.shortCode(version),
      version.languageLabel,
      version.language,
    ].join(' ').toLowerCase();
    return haystack.contains(needle);
  }

  void _toggleSearch() => setState(() {
    _searching = !_searching;
    if (!_searching) _query.clear();
  });

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.86,
      maxChildSize: 0.94,
      builder: (context, controller) => Column(
        children: [
          ReaderSheetHeader(
            title: tr('bible.source_picker_sheet.vertalingen'),
            titleWidget: _searching
                ? _VersionSearchField(
                    controller: _query,
                    onChanged: (_) => setState(() {}),
                  )
                : null,
            trailing: ReaderIconButton(
              icon: _searching ? LucideIcons.undo2 : LucideIcons.search,
              tooltip: _searching ? tr('bible.source_picker_sheet.zoeken-sluiten') : tr('bible.source_picker_sheet.zoek-een-vertaling'),
              onTap: _toggleSearch,
            ),
          ),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: keyboard),
              child: _list(controller),
            ),
          ),
        ],
      ),
    );
  }

  Widget _list(ScrollController controller) {
    final current = ref.watch(readerLocationProvider).versionId;
    final needle = _query.text.trim().toLowerCase();
    // What is already on the device, per translation, so a row can say so.
    // Read off the loaded value only: the picker never waits on the cache, and
    // no counts yet simply means no offline mark yet.
    final offline = _offlineBookCounts(
      ref.watch(offlineBooksProvider).value ?? const <OfflineBook>[],
    );
    return ref
        .watch(bibleVersionsProvider)
        .when(
          loading: () => const SkeletonList(rows: 8),
          error: (_, _) => ReaderEmptyState(
            title: tr('bible.source_picker_sheet.vertalingen-niet-geladen'),
            description: tr('bible.source_picker_sheet.controleer-je-verbinding-en-probeer-het'),
          ),
          data: (versions) {
            final found = [
              for (final group in VersionCatalog.grouped(
                versions.where((v) => _matches(v, needle)),
              ))
                ...group.versions,
            ];
            if (found.isEmpty) {
              return ReaderEmptyState(
                title: tr('bible.source_picker_sheet.geen-vertalingen-gevonden'),
                description: tr('bible.source_picker_sheet.probeer-een-andere-naam-of-afkorting'),
              );
            }
            // The first language, plus the one being read. The rest waits
            // behind "Meer vertalingen"; a search always looks through all.
            final first = found.first.language;
            final shown = needle.isNotEmpty || _all
                ? found
                : [
                    for (final v in found)
                      if (v.language == first || v.id == current) v,
                  ];
            return ListView(
              controller: controller,
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.fromLTRB(
                10,
                0,
                10,
                24 + MediaQuery.paddingOf(context).bottom,
              ),
              children: [
                for (final version in shown)
                  _VersionRow(
                    version: version,
                    selected: version.id == current,
                    offlineBooks: offline[version.id] ?? 0,
                    onTap: () {
                      ref
                          .read(readerLocationProvider.notifier)
                          .openChapter(versionId: version.id);
                      Navigator.of(context).pop();
                    },
                    onMore: () => _showVersionInfo(
                      context,
                      version,
                      offlineBooks: offline[version.id] ?? 0,
                      selected: version.id == current,
                    ),
                  ),
                if (shown.length < found.length)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(10, 14, 10, 0),
                    child: AppButton(
                      label: tr('bible.source_picker_sheet.meer-vertalingen'),
                      kind: AppButtonKind.secondary,
                      onPressed: () => setState(() => _all = true),
                    ),
                  ),
              ],
            );
          },
        );
  }
}

/// The search box, in the place of the title while it is open.
class _VersionSearchField extends StatelessWidget {
  const _VersionSearchField({
    required this.controller,
    required this.onChanged,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return TextField(
      controller: controller,
      autofocus: true,
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
      autocorrect: false,
      cursorColor: AppTheme.ink,
      cursorWidth: 1.4,
      style: TextStyle(
        fontFamily: AppTheme.sansFontName,
        fontSize: 15,
        color: AppTheme.ink,
      ),
      decoration: InputDecoration(
        isDense: true,
        filled: true,
        fillColor: AppTheme.sunken,
        hintText: tr('bible.source_picker_sheet.zoek-een-vertaling'),
      ),
    );
  }
}

/// How many books of each translation are stored on this device, keyed by
/// version id. One entry per translation the reader has downloaded anything
/// of; a translation with nothing cached is simply absent.
Map<String, int> _offlineBookCounts(List<OfflineBook> books) {
  final counts = <String, int>{};
  for (final book in books) {
    counts[book.sourceId] = (counts[book.sourceId] ?? 0) + 1;
  }
  return counts;
}

/// The one short line over a translation's name. Only what is certain; a
/// translation this build does not know gets its language.
String _versionLine(BibleSource version) => switch (version.id) {
  'statenvertaling' => tr('bible.source_picker_sheet.uit-1637'),
  'hsv' => tr('bible.source_picker_sheet.uit-2010'),
  'openvertaling' => tr('bible.source_picker_sheet.vrij-beschikbaar'),
  'nbg51' => tr('bible.source_picker_sheet.bijbelgenootschap'),
  'canisiusbijbel' => tr('bible.source_picker_sheet.katholieke-vertaling'),
  'heilige_schrift_1917' => tr('bible.source_picker_sheet.uit-1917'),
  'nbv' => tr('bible.source_picker_sheet.uit-2004'),
  'bgt' => tr('bible.source_picker_sheet.uit-2014'),
  'kjv' => tr('bible.source_picker_sheet.engels-uit-1611'),
  'asv' => tr('bible.source_picker_sheet.engels-uit-1901'),
  'coverdale' => tr('bible.source_picker_sheet.engels-uit-1535'),
  _ => version.languageLabel,
};

String _offlineLine(int books) =>
    books == 1 ? tr('bible.source_picker_sheet.1-boek-offline') : tr('bible.source_picker_sheet.boeken-offline', {'books': books});

/// The square with the short code, in the reader's serif.
class _VersionTile extends StatelessWidget {
  const _VersionTile({required this.version, required this.selected});

  final BibleSource version;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final code = VersionCatalog.shortCode(version);
    return Container(
      width: 54,
      height: 54,
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 5),
      decoration: BoxDecoration(
        color: selected ? AppTheme.tealTint : AppTheme.paperSunken,
        borderRadius: BorderRadius.circular(13),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          code,
          maxLines: 1,
          textScaler: TextScaler.noScaling,
          style: TextStyle(
            fontFamily: AppTheme.serifFontName,
            fontSize: code.length > 4 ? 14 : 18,
            fontWeight: FontWeight.w600,
            color: selected ? AppTheme.tealStrong : AppTheme.inkSoft,
          ),
        ),
      ),
    );
  }
}

/// One translation: its tile, a short line, its name, whether it can be or is
/// on this device, and what else there is to know behind the dots. The one
/// being read has a soft teal ground and a check.
class _VersionRow extends StatelessWidget {
  const _VersionRow({
    required this.version,
    required this.selected,
    required this.offlineBooks,
    required this.onTap,
    required this.onMore,
  });

  final BibleSource version;

  /// The translation the reader currently has open.
  final bool selected;

  /// Books of this translation stored on the device, 0 for none.
  final int offlineBooks;

  final VoidCallback onTap;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final line = [
      _versionLine(version),
      if (offlineBooks > 0) _offlineLine(offlineBooks),
    ].join(' · ');

    return Container(
      margin: const EdgeInsets.only(bottom: 2),
      decoration: BoxDecoration(
        color: selected ? AppTheme.tealFaint : null,
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
      ),
      child: Row(
      children: [
        Expanded(
          child: Semantics(
            button: true,
            selected: selected,
            label: [
              version.name,
              'afkorting ${VersionCatalog.shortCode(version)}',
              line,
              if (selected) tr('bible.source_picker_sheet.nu-geopend'),
            ].join(', '),
            excludeSemantics: true,
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: AppHaptics.select(onTap),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 9, 4, 9),
                child: Row(
                  children: [
                    _VersionTile(version: version, selected: selected),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            line,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTheme.small,
                          ),
                          const SizedBox(height: 1),
                          Text(
                            version.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppTheme.h3,
                          ),
                        ],
                      ),
                    ),
                    if (selected)
                      Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: LucideIcon(
                          LucideIcons.check,
                          size: 22,
                          color: AppTheme.teal,
                          strokeWidth: 2.6,
                        ),
                      )
                    else if (offlineBooks > 0)
                      Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: LucideIcon(
                          LucideIcons.cloud,
                          size: 20,
                          color: AppTheme.inkMuted,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
        ReaderIconButton(
          icon: LucideIcons.ellipsis,
          tooltip: tr('bible.source_picker_sheet.meer-over', {'name': version.name}),
          onTap: onMore,
        ),
        const SizedBox(width: 4),
      ],
      ),
    );
  }
}

/// Behind the dots: who holds the text, what may be copied and what is on the
/// device.
void _showVersionInfo(
  BuildContext context,
  BibleSource version, {
  required int offlineBooks,
  required bool selected,
}) {
  final restricted = isCopyRestricted(version.id);
  showReaderSheet<void>(
    context: context,
    builder: (sheet) {
      AppTheme.dependOn(sheet);
      Widget fact(String icon, String text) => Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LucideIcon(icon, size: 20, color: AppTheme.inkMuted),
            const SizedBox(width: 12),
            Expanded(child: Text(text, style: AppTheme.body)),
          ],
        ),
      );
      return SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const ReaderSheetGrab(),
              Row(
                children: [
                  _VersionTile(version: version, selected: selected),
                  const SizedBox(width: 14),
                  Expanded(child: Text(version.name, style: AppTheme.h2)),
                ],
              ),
              const SizedBox(height: 4),
              if (version.attribution.isNotEmpty)
                fact(LucideIcons.info, version.attribution),
              // The same policy the download button and the verse sheet follow.
              fact(
                LucideIcons.copy,
                restricted
                    ? tr('bible.source_picker_sheet.je-kunt-losse-verzen-kopieren-geen')
                    : tr('bible.source_picker_sheet.verzen-en-hoofdstukken-mag-je-kopieren'),
              ),
              fact(
                LucideIcons.cloud,
                restricted
                    ? tr('bible.source_picker_sheet.alleen-online-te-lezen')
                    : offlineBooks > 0
                    ? _offlineLine(offlineBooks)
                    : tr('bible.source_picker_sheet.boeken-downloaden-kan-via-het-menu'),
              ),
              const SizedBox(height: 20),
              AppButton(
                label: tr('bible.source_picker_sheet.terug-naar-vertalingen'),
                kind: AppButtonKind.secondary,
                onPressed: () => Navigator.of(sheet).pop(),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _BookPicker extends ConsumerStatefulWidget {
  const _BookPicker();

  @override
  ConsumerState<_BookPicker> createState() => _BookPickerState();
}

class _BookPickerState extends ConsumerState<_BookPicker> {
  String? _expandedBook;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final location = ref.watch(readerLocationProvider);
    final booksAsync = ref.watch(bibleBooksProvider(location.versionId));

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      maxChildSize: 0.92,
      builder: (context, controller) => Column(
        children: [
          ReaderSheetHeader(title: tr('bible.source_picker_sheet.boek-en-hoofdstuk')),
          Expanded(
            child: booksAsync.when(
              loading: () => const SkeletonList(rows: 10),
              error: (error, __) => ReaderEmptyState(
                title: error is ContentNotLicensedException
                    ? tr('bible.source_picker_sheet.niet-beschikbaar-in-de-app')
                    : tr('bible.source_picker_sheet.boeken-niet-geladen'),
                description: error is ContentNotLicensedException
                    ? tr('bible.source_picker_sheet.deze-vertaling-mag-alleen-op-de')
                    : tr('bible.source_picker_sheet.controleer-je-verbinding-en-probeer-het'),
              ),
              data: (books) {
                final ntStart = _newTestamentStart(books);
                return ListView.builder(
                  controller: controller,
                  padding: EdgeInsets.only(
                    bottom: 24 + MediaQuery.paddingOf(context).bottom,
                  ),
                  itemCount: books.length,
                  itemBuilder: (context, index) {
                    final book = books[index];
                    final expanded = _expandedBook == book;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (index == ntStart)
                          _TestamentDivider(label: tr('bible.source_picker_sheet.nieuwe-testament')),
                        _BookRow(
                          bookRef: BookRef(location.versionId, book),
                          expanded: expanded,
                          current: book == location.book,
                          ruled: index != ntStart,
                          onTap: () =>
                              setState(() => _expandedBook = expanded ? null : book),
                        ),
                        if (expanded)
                          _ChapterGrid(
                            book: book,
                            versionId: location.versionId,
                            currentChapter: book == location.book ? location.chapter : null,
                          ),
                      ],
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  /// Index of the first New Testament book in [books], or null when the divider
  /// should not be drawn: the list has no NT book, or no OT book before it
  /// (a translation that only ships the NT gets no divider).
  static int? _newTestamentStart(List<String> books) {
    final nt = BibleBooks.newTestament.map(_fold).toSet();
    final first = books.indexWhere((b) => nt.contains(_fold(b)));
    if (first <= 0) return null;
    final ot = BibleBooks.oldTestament.map(_fold).toSet();
    if (!books.take(first).any((b) => ot.contains(_fold(b)))) return null;
    return first;
  }

  /// Tolerant key so translation spellings (Matteüs/Mattheüs, Efeziërs) match.
  static String _fold(String name) => name
      .toLowerCase()
      .replaceAll(RegExp('[éèëê]'), 'e')
      .replaceAll(RegExp('[üúù]'), 'u')
      .replaceAll(RegExp('[ïíì]'), 'i')
      .replaceAll(RegExp('[äá]'), 'a')
      .replaceAll(RegExp('[^a-z0-9]'), '')
      .replaceAll('h', '');
}

/// One book: its name, "Nu" on the one being read, how many chapters it has
/// once that is known, and a chevron that turns when it opens.
class _BookRow extends ConsumerWidget {
  const _BookRow({
    required this.bookRef,
    required this.expanded,
    required this.current,
    required this.ruled,
    required this.onTap,
  });

  final BookRef bookRef;
  final bool expanded;
  final bool current;
  final bool ruled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    AppTheme.dependOn(context);
    // Only a list that is already loaded: 66 rows must not start 66 requests.
    final provider = bibleChaptersProvider(bookRef);
    final count = ref.exists(provider) ? ref.watch(provider).value?.length : null;
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    return Semantics(
      button: true,
      expanded: expanded,
      child: InkWell(
        onTap: AppHaptics.select(onTap),
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          margin: const EdgeInsets.symmetric(horizontal: 20),
          decoration: BoxDecoration(
            border: ruled ? Border(top: BorderSide(color: AppTheme.rule)) : null,
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  bookLabel(bookRef.book),
                  style: TextStyle(
                    fontFamily: AppTheme.sansFontName,
                    fontSize: 16,
                    height: 1.3,
                    fontWeight: expanded ? FontWeight.w700 : FontWeight.w600,
                    color: current ? AppTheme.tealStrong : AppTheme.ink,
                  ),
                ),
              ),
              if (current) ...[ReaderTag(tr('bible.source_picker_sheet.nu')), const SizedBox(width: 10)],
              if (count != null) ...[
                Text('$count', style: AppTheme.small),
                const SizedBox(width: 10),
              ],
              AnimatedRotation(
                turns: expanded ? .5 : 0,
                duration: still ? Duration.zero : const Duration(milliseconds: 200),
                child: LucideIcon(
                  LucideIcons.chevronDown,
                  size: 18,
                  color: AppTheme.inkMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Centred small-caps label between two hairlines, with equal space above and
/// below (18px). Sits in the flat list, between the last OT and first NT row.
class _TestamentDivider extends StatelessWidget {
  const _TestamentDivider({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final line = Expanded(child: Container(height: 1, color: AppTheme.rule));
    return Semantics(
      header: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
        child: Row(
          children: [
            line,
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                label.toUpperCase(),
                style: AppTheme.eyebrow.copyWith(color: AppTheme.inkMuted),
              ),
            ),
            line,
          ],
        ),
      ),
    );
  }
}

class _ChapterGrid extends ConsumerWidget {
  const _ChapterGrid({
    required this.book,
    required this.versionId,
    required this.currentChapter,
  });

  final String book;
  final String versionId;
  final int? currentChapter;

  static const _gap = 8.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    AppTheme.dependOn(context);
    final chaptersAsync = ref.watch(
      bibleChaptersProvider(BookRef(versionId, book)),
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
      child: chaptersAsync.when(
        loading: () => const Padding(
          padding: EdgeInsets.symmetric(vertical: 16),
          child: SkeletonText(lines: 2, lineHeight: 12, gap: 12),
        ),
        error: (_, __) =>
            Text(tr('bible.source_picker_sheet.hoofdstukken-niet-geladen'), style: AppTheme.body),
        data: (chapters) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LayoutBuilder(
              builder: (context, box) {
                // Seven in a row, as wide as the sheet allows.
                final width = (box.maxWidth - 6 * _gap) / 7 - 0.01;
                return Wrap(
                  spacing: _gap,
                  runSpacing: _gap,
                  children: [
                    for (final chapter in chapters)
                      _ChapterCell(
                        width: width,
                        chapter: chapter,
                        label: tr('bible.source_picker_sheet.hoofdstuk', {'book': book, 'chapter': chapter}),
                        current: chapter == currentChapter,
                        onTap: () {
                          ref
                              .read(readerLocationProvider.notifier)
                              .openChapter(book: book, chapter: chapter);
                          Navigator.of(context).pop();
                        },
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: 16),
            BookDownloadButton(
              versionId: versionId,
              book: book,
              chapters: chapters,
            ),
          ],
        ),
      ),
    );
  }
}

class _ChapterCell extends StatelessWidget {
  const _ChapterCell({
    required this.width,
    required this.chapter,
    required this.label,
    required this.current,
    required this.onTap,
  });

  final double width;
  final int chapter;
  final String label;
  final bool current;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final radius = BorderRadius.circular(11);
    return Semantics(
      button: true,
      selected: current,
      label: label,
      excludeSemantics: true,
      child: PressDown(
        depth: 2,
        radius: radius,
        edge: current ? AppTheme.tealEdge : AppTheme.rule,
        onTap: AppHaptics.tap(onTap),
        child: Container(
          width: width,
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: current ? AppTheme.tealFill : AppTheme.surface,
            borderRadius: radius,
            border: current ? null : Border.all(color: AppTheme.rule),
          ),
          child: Text(
            '$chapter',
            textScaler: TextScaler.noScaling,
            style: TextStyle(
              fontFamily: AppTheme.sansFontName,
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: current ? Colors.white : AppTheme.ink,
            ),
          ),
        ),
      ),
    );
  }
}
