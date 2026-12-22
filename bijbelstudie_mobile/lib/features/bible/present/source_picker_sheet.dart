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
    backgroundColor: Theme.of(context).scaffoldBackgroundColor,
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

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final versionsAsync = ref.watch(bibleVersionsProvider);
    final current = ref.watch(readerLocationProvider).versionId;
    final needle = _query.text.trim().toLowerCase();

    // What is already on the device, per translation, so a row can say so.
    // Read off the loaded value only: the picker never waits on the cache, and
    // no counts yet simply means no offline line yet.
    final offline = _offlineBookCounts(
      ref.watch(offlineBooksProvider).value ?? const <OfflineBook>[],
    );

    return _SheetFrame(
      title: 'Vertaling',
      child: Column(
        children: [
          _VersionSearchField(
            controller: _query,
            onChanged: (_) => setState(() {}),
          ),
          Expanded(
            child: versionsAsync.when(
              loading: () => const SkeletonList(rows: 8),
              error: (_, __) => const AppEmptyState(
                icon: Icons.wifi_off_outlined,
                title: 'Vertalingen niet geladen',
                description: 'Controleer je verbinding en probeer het opnieuw.',
              ),
              // Grouped by language under a real section header. The catalog
              // already orders Dutch before English; what was missing was a
              // heading, so the English translations read as more Dutch ones
              // that happened to have English names.
              //
              // The groups are built from the *filtered* list, so the counts
              // follow the search and a language with no match drops out.
              data: (versions) {
                final groups = VersionCatalog.grouped(
                  versions.where((v) => _matches(v, needle)),
                );
                if (groups.isEmpty) {
                  return const AppEmptyState(
                    icon: Icons.search_off_outlined,
                    title: 'Geen vertalingen gevonden',
                    description: 'Probeer een andere naam of afkorting.',
                  );
                }
                return ListView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.fromLTRB(16, 2, 16, 28),
                  children: [
                    for (final group in groups) ...[
                      _LanguageHeading(label: group.label),
                      _VersionGroup(
                        children: [
                          for (final version in group.versions)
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
                            ),
                        ],
                      ),
                    ],
                    _SourceNotes(
                      versions: [
                        for (final group in groups) ...group.versions,
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// The picker's search box. Pinned above the list rather than scrolling with
/// it, so it stays reachable once a reader has scrolled into the English
/// block.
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
    // A single raised fill - the app's own `inputDecorationTheme` fill - now
    // that the sheet stands on the canvas colour. It used to be sunken, which
    // was right against a raised sheet and invisible against this one: in
    // light mode the canvas and the sunken fill are the same grey. The border,
    // radius and focus ring still come from the shared theme. No wrapper
    // Container: that used to stack a second themed fill and a themed outline
    // border inside this box.
    final hasText = controller.text.isNotEmpty;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: TextField(
        controller: controller,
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
          fillColor: AppTheme.paperRaised,
          hintText: 'Zoek een vertaling',
          prefixIcon: const Icon(Icons.search, size: 18),
          suffixIcon: hasText
              ? IconButton(
                  icon: const Icon(Icons.close, size: 18),
                  tooltip: 'Wissen',
                  onPressed: () {
                    controller.clear();
                    onChanged('');
                  },
                )
              : null,
        ),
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

/// The language name above its list. Sentence case and muted: it orders the
/// list, it is not one of the choices.
class _LanguageHeading extends StatelessWidget {
  const _LanguageHeading({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Semantics(
      header: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 14, 4, 8),
        child: Text(
          label,
          style: AppTheme.bodyStrong.copyWith(
            fontSize: 13,
            color: AppTheme.inkMuted,
          ),
        ),
      ),
    );
  }
}

/// The translations of one language as a single list, so nine choices read as
/// two lists instead of nine separate boxes.
class _VersionGroup extends StatelessWidget {
  const _VersionGroup({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        border: Border.all(color: AppTheme.rule),
      ),
      clipBehavior: Clip.antiAlias,
      // Material, so the rows' ink shows above the fill.
      child: Material(
        color: AppTheme.paperRaised,
        child: Column(
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0)
                Divider(
                  height: 1,
                  thickness: 1,
                  indent: 16,
                  color: AppTheme.rule,
                ),
              children[i],
            ],
          ],
        ),
      ),
    );
  }
}

/// One translation: its name, its short code in the same quiet line as what is
/// downloaded, and a check when it is the one being read. Who holds the text
/// and what may be copied is in [_SourceNotes], under the list.
class _VersionRow extends StatelessWidget {
  const _VersionRow({
    required this.version,
    required this.selected,
    required this.offlineBooks,
    required this.onTap,
  });

  final BibleSource version;

  /// The translation the reader currently has open.
  final bool selected;

  /// Books of this translation stored on the device, 0 for none.
  final int offlineBooks;

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final code = VersionCatalog.shortCode(version);
    final offline = switch (offlineBooks) {
      0 => null,
      1 => '1 boek offline',
      _ => '$offlineBooks boeken offline',
    };

    return Semantics(
      button: true,
      selected: selected,
      label: [
        version.name,
        'afkorting $code',
        ?offline,
        if (selected) 'nu geopend',
      ].join(', '),
      excludeSemantics: true,
      child: InkWell(
        onTap: AppHaptics.select(onTap),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 60),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        version.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.bodyStrong.copyWith(
                          fontSize: 15,
                          fontWeight: selected
                              ? FontWeight.w600
                              : FontWeight.w500,
                          color: AppTheme.ink,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        offline == null ? code : '$code · $offline',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.caption.copyWith(
                          fontSize: 12,
                          color: AppTheme.inkMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                if (selected) ...[
                  const SizedBox(width: 12),
                  Icon(Icons.check_rounded, size: 22, color: AppTheme.teal),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Who holds each text and which ones only allow single verses to be copied.
/// Folded away under the list: it matters, but not while choosing.
class _SourceNotes extends StatefulWidget {
  const _SourceNotes({required this.versions});

  final List<BibleSource> versions;

  @override
  State<_SourceNotes> createState() => _SourceNotesState();
}

class _SourceNotesState extends State<_SourceNotes> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final muted = AppTheme.caption.copyWith(
      fontSize: 12,
      height: 1.4,
      color: AppTheme.inkMuted,
    );
    final notes = [
      for (final version in widget.versions)
        (
          version.name,
          [
            if (version.attribution.isNotEmpty) version.attribution,
            // The same policy the download button and the verse sheet follow.
            if (isCopyRestricted(version.id)) 'Alleen losse verzen kopiëren.',
          ].join('\n'),
        ),
    ].where((note) => note.$2.isNotEmpty).toList();
    if (notes.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            expanded: _open,
            child: InkWell(
              borderRadius: BorderRadius.circular(AppTheme.radiusSm),
              onTap: AppHaptics.select(() => setState(() => _open = !_open)),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 4,
                  vertical: 14,
                ),
                child: Row(
                  children: [
                    Expanded(child: Text('Bronnen en rechten', style: muted)),
                    Icon(
                      _open ? Icons.expand_less : Icons.expand_more,
                      size: 18,
                      color: AppTheme.inkFaint,
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (_open)
            for (final (name, note) in notes)
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: muted.copyWith(
                        fontWeight: FontWeight.w600,
                        color: AppTheme.ink,
                      ),
                    ),
                    Text(note, style: muted),
                  ],
                ),
              ),
        ],
      ),
    );
  }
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
