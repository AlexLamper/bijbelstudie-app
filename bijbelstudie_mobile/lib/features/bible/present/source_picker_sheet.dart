import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/bible_books.dart';
import '../../../core/db/content_cache.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_widgets.dart';
import '../../../core/ui/skeleton.dart';
import '../domain/bible_models.dart';
import '../domain/copy_policy.dart';
import '../domain/version_catalog.dart';
import 'bible_providers.dart';
import 'book_download_button.dart';

/// Translation picker. Only allowlisted versions ever reach the client, so
/// there is nothing to filter here - the server already did it.
///
/// Opens on the canvas colour rather than on card white: each language is one
/// raised list, and that needs something to sit on. The book picker below
/// keeps the raised fill, because its rows are rows.
Future<void> showVersionPickerSheet(BuildContext context, WidgetRef ref) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Theme.of(context).cardColor,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(AppTheme.radiusLg),
      ),
    ),
    builder: (_) => const _VersionPicker(),
  );
}

Future<void> showBookPickerSheet(BuildContext context, WidgetRef ref) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Theme.of(context).cardColor,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(AppTheme.radiusLg),
      ),
    ),
    builder: (_) => const _BookPicker(),
  );
}

/// Chrome shared by both pickers: grab handle, heading, hairline, scrollable
/// body.
///
/// The heading used to be an [Eyebrow] - 12px uppercase in the faintest ink
/// the palette has - which is the treatment for a label *inside* a screen, not
/// for the name of the thing you just opened. It is a sheet title now, in the
/// display face. Its left edge is 16, the same inset the rows below use
/// (book rows, translation lists and the search field), so title and content
/// share one edge.
class _SheetFrame extends StatelessWidget {
  const _SheetFrame({required this.title, required this.child});

  final String title;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    // The version picker has a text field in it, so the sheet has to give the
    // keyboard its space back instead of letting it sit over the list.
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      maxChildSize: 0.92,
      builder: (context, controller) => Column(
        children: [
          const _SheetGrabHandle(),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 14),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(title, style: AppTheme.displaySmall),
            ),
          ),
          const RuleLine(),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: keyboard),
              child: PrimaryScrollController(
                controller: controller,
                child: child,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The pill at the top of a sheet. The sheet drags between two heights, and
/// nothing else on it says so.
class _SheetGrabHandle extends StatelessWidget {
  const _SheetGrabHandle();

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 10),
      child: Container(
        width: 36,
        height: 4,
        decoration: BoxDecoration(
          color: AppTheme.ruleStrong,
          borderRadius: BorderRadius.circular(AppTheme.radiusPill),
        ),
      ),
    );
  }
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
          const _SheetGrabHandle(),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 4, 12, 6),
            child: SizedBox(
              height: 48,
              child: Row(
                children: [
                  Expanded(
                    child: _searching
                        ? _VersionSearchField(
                            controller: _query,
                            onChanged: (_) => setState(() {}),
                          )
                        : Semantics(
                            header: true,
                            child: Text(
                              'Vertalingen',
                              style: AppTheme.displaySmall,
                            ),
                          ),
                  ),
                  IconButton(
                    tooltip: _searching
                        ? 'Zoeken sluiten'
                        : 'Zoek een vertaling',
                    icon: Icon(
                      _searching ? Icons.close_rounded : Icons.search_rounded,
                      color: AppTheme.inkSoft,
                    ),
                    onPressed: AppHaptics.tap(_toggleSearch),
                  ),
                ],
              ),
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
          error: (_, _) => const AppEmptyState(
            icon: Icons.wifi_off_outlined,
            title: 'Vertalingen niet geladen',
            description: 'Controleer je verbinding en probeer het opnieuw.',
          ),
          data: (versions) {
            final found = [
              for (final group in VersionCatalog.grouped(
                versions.where((v) => _matches(v, needle)),
              ))
                ...group.versions,
            ];
            if (found.isEmpty) {
              return const AppEmptyState(
                icon: Icons.search_off_outlined,
                title: 'Geen vertalingen gevonden',
                description: 'Probeer een andere naam of afkorting.',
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
                12,
                4,
                12,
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
                    padding: const EdgeInsets.only(top: 18),
                    child: Center(
                      child: _QuietButton(
                        label: 'Meer vertalingen',
                        onTap: () => setState(() => _all = true),
                      ),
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
        fillColor: AppTheme.paperSunken,
        hintText: 'Zoek een vertaling',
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
  'statenvertaling' => 'Uit 1637',
  'hsv' => 'Uit 2010',
  'openvertaling' => 'Vrij beschikbaar',
  'nbg51' => 'Bijbelgenootschap',
  'canisiusbijbel' => 'Katholieke vertaling',
  'heilige_schrift_1917' => 'Uit 1917',
  'nbv' => 'Uit 2004',
  'bgt' => 'Uit 2014',
  'kjv' => 'Engels, uit 1611',
  'asv' => 'Engels, uit 1901',
  'coverdale' => 'Engels, uit 1535',
  _ => version.languageLabel,
};

String _offlineLine(int books) =>
    books == 1 ? '1 boek offline' : '$books boeken offline';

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
      width: 60,
      height: 60,
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 5),
      decoration: BoxDecoration(
        color: selected ? AppTheme.tealWash : AppTheme.paperSunken,
        borderRadius: BorderRadius.circular(12),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          code,
          maxLines: 1,
          textScaler: TextScaler.noScaling,
          style: TextStyle(
            fontFamily: AppTheme.serifFontName,
            fontSize: code.length > 4 ? 15 : 18,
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
/// being read has a teal tile and a check, nothing more.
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

    return Row(
      children: [
        Expanded(
          child: Semantics(
            button: true,
            selected: selected,
            label: [
              version.name,
              'afkorting ${VersionCatalog.shortCode(version)}',
              line,
              if (selected) 'nu geopend',
            ].join(', '),
            excludeSemantics: true,
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: AppHaptics.select(onTap),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 9, 4, 9),
                child: Row(
                  children: [
                    _VersionTile(version: version, selected: selected),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            line,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTheme.caption.copyWith(
                              fontSize: 13,
                              color: AppTheme.inkMuted,
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            version.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppTheme.bodyStrong.copyWith(
                              fontSize: 17,
                              height: 1.3,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (selected)
                      Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: Icon(
                          Icons.check_rounded,
                          size: 22,
                          color: AppTheme.teal,
                        ),
                      )
                    else if (offlineBooks > 0)
                      Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: Icon(
                          Icons.cloud_done_outlined,
                          size: 21,
                          color: AppTheme.inkMuted,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
        IconButton(
          tooltip: 'Meer over ${version.name}',
          icon: Icon(Icons.more_horiz_rounded, color: AppTheme.inkMuted),
          onPressed: AppHaptics.tap(onMore),
        ),
      ],
    );
  }
}

class _QuietButton extends StatelessWidget {
  const _QuietButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Pressable(
      child: Material(
        color: AppTheme.paperSunken,
        shape: const StadiumBorder(),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: AppHaptics.tap(onTap),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 14),
            child: Text(label, style: AppTheme.bodyStrong.copyWith(fontSize: 15)),
          ),
        ),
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
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Theme.of(context).cardColor,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(AppTheme.radiusLg),
      ),
    ),
    builder: (sheet) {
      AppTheme.dependOn(sheet);
      Widget fact(IconData icon, String text) => Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 20, color: AppTheme.inkMuted),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                text,
                style: AppTheme.bodyMuted.copyWith(
                  height: 1.45,
                  color: AppTheme.inkSoft,
                ),
              ),
            ),
          ],
        ),
      );
      return SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Center(child: _SheetGrabHandle()),
              const SizedBox(height: 8),
              Row(
                children: [
                  _VersionTile(version: version, selected: selected),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Text(
                      version.name,
                      style: AppTheme.displaySmall.copyWith(fontSize: 20),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              if (version.attribution.isNotEmpty)
                fact(Icons.info_outline_rounded, version.attribution),
              // The same policy the download button and the verse sheet follow.
              fact(
                Icons.content_copy_rounded,
                restricted
                    ? 'Je kunt losse verzen kopiëren, geen hele hoofdstukken.'
                    : 'Verzen en hoofdstukken mag je kopiëren en delen.',
              ),
              fact(
                offlineBooks > 0
                    ? Icons.cloud_done_outlined
                    : Icons.cloud_outlined,
                restricted
                    ? 'Alleen online te lezen.'
                    : offlineBooks > 0
                    ? _offlineLine(offlineBooks)
                    : 'Boeken downloaden kan via het menu in de Bijbel.',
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
    final location = ref.watch(readerLocationProvider);
    final booksAsync = ref.watch(bibleBooksProvider(location.versionId));

    return _SheetFrame(
      title: 'Boek en hoofdstuk',
      child: booksAsync.when(
        loading: () => const SkeletonList(rows: 10),
        error: (error, __) => AppEmptyState(
          icon: error is ContentNotLicensedException
              ? Icons.gavel_outlined
              : Icons.wifi_off_outlined,
          title: error is ContentNotLicensedException
              ? 'Niet beschikbaar in de app'
              : 'Boeken niet geladen',
          description: error is ContentNotLicensedException
              ? 'Deze vertaling mag alleen op de website worden aangeboden.'
              : 'Controleer je verbinding en probeer het opnieuw.',
        ),
        data: (books) {
          final ntStart = _newTestamentStart(books);
          return ListView.builder(
            itemCount: books.length,
            itemBuilder: (context, index) {
              final book = books[index];
              final expanded = _expandedBook == book;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (index == ntStart)
                    const _TestamentDivider(label: 'Nieuwe Testament'),
                  RuleListTile(
                    showRule: !expanded,
                    onTap: () =>
                        setState(() => _expandedBook = expanded ? null : book),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            book,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        if (book == location.book)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: SiteBadge.lapis('Nu'),
                          ),
                        Icon(
                          expanded ? Icons.expand_less : Icons.expand_more,
                          size: 18,
                          color: AppTheme.inkMuted,
                        ),
                      ],
                    ),
                  ),
                  if (expanded)
                    _ChapterGrid(book: book, versionId: location.versionId),
                ],
              );
            },
          );
        },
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
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
        child: Row(
          children: [
            line,
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(label.toUpperCase(), style: AppTheme.eyebrow),
            ),
            line,
          ],
        ),
      ),
    );
  }
}

class _ChapterGrid extends ConsumerWidget {
  const _ChapterGrid({required this.book, required this.versionId});

  final String book;
  final String versionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chaptersAsync = ref.watch(
      bibleChaptersProvider(BookRef(versionId, book)),
    );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      decoration: BoxDecoration(
        color: AppTheme.paperSunken,
        border: Border(bottom: BorderSide(color: AppTheme.rule)),
      ),
      child: chaptersAsync.when(
        loading: () => const Padding(
          padding: EdgeInsets.symmetric(vertical: 16),
          child: SkeletonText(lines: 2, lineHeight: 12, gap: 12),
        ),
        error: (_, __) =>
            Text('Hoofdstukken niet geladen', style: AppTheme.bodyMuted),
        data: (chapters) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final chapter in chapters)
                  Semantics(
                    button: true,
                    label: '$book hoofdstuk $chapter',
                    child: InkWell(
                      onTap: () {
                        ref
                            .read(readerLocationProvider.notifier)
                            .openChapter(book: book, chapter: chapter);
                        Navigator.of(context).pop();
                      },
                      child: Container(
                        width: 40,
                        height: 36,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: AppTheme.paperRaised,
                          border: Border.all(color: AppTheme.rule),
                          borderRadius: BorderRadius.circular(
                            AppTheme.radiusSm,
                          ),
                        ),
                        child: Text('$chapter', style: AppTheme.caption),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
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
