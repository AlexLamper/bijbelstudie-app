import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/bible_books.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_button.dart';
import '../../../core/ui/app_widgets.dart';
import '../../../core/ui/lucide_icon.dart';
import '../../../core/ui/page_header.dart';
import '../../leerpad/data/leerpad_data.dart';
import '../../studies/present/studies_providers.dart';
import '../data/learn_models.dart';
import '../data/learn_repository.dart';
import 'chapter_sheet.dart';
import 'learn_ui.dart';
import 'path_art/path_art_view.dart';
import 'study_banner_surface.dart';

/// The books by kind, with the place of the first and the last of them in
/// [BibleBooks.all].
const _groups = <(String, int, int)>[
  ('De Wet', 0, 4),
  ('Geschiedenis', 5, 16),
  ('Poëzie en wijsheid', 17, 21),
  ('Grote profeten', 22, 26),
  ('Kleine profeten', 27, 38),
  ('Evangeliën en Handelingen', 39, 43),
  ('Brieven van Paulus', 44, 56),
  ('Andere brieven en Openbaring', 57, 65),
];

/// The drawing that stands for each book, in the order of [BibleBooks.all].
/// The website has the same list (`components/learn/BookGrid.tsx`).
const _bookArt = <String>[
  'creation', 'sea', 'temple', 'tent', 'tablets', //
  'trumpet', 'jug', 'bread', 'lamp', 'harp', 'king', 'prophet', 'harp', //
  'temple', 'wisdom', 'city', 'king', //
  'camel', 'harp', 'wisdom', 'hourglass', 'vine', //
  'prophet', 'letter', 'prayer', 'temple', 'lion', //
  'house', 'flames', 'shepherd', 'city', 'whale', 'manger', 'lion', //
  'prayer', 'trumpet', 'temple', 'lamp', 'prophet', //
  'manger', 'baptist', 'sower', 'lamp', 'ship', //
  'letter', 'runner', 'jug', 'vine', 'armour', 'prayer', 'creation', //
  'trumpet', 'letter', 'house', 'runner', 'wisdom', 'letter', //
  'tablets', 'sower', 'shepherd', 'lamp', 'house', 'letter', 'letter', //
  'flames', 'city',
];

String _plain(String s) => s
    .toLowerCase()
    .replaceAll(RegExp('[ëéèê]'), 'e')
    .replaceAll(RegExp('[ïí]'), 'i')
    .replaceAll(RegExp('[üú]'), 'u')
    .replaceAll(RegExp('[öó]'), 'o');

String _lessons(int n) => n == 1 ? '1 les' : '$n lessen';
String _books(int n) => n == 1 ? '1 boek' : '$n boeken';

/// A bible book as a study, with how far the reader is in it.
class _Book {
  _Book(this.study, this.position, int done)
    : done = done.clamp(0, study.lessonCount);

  final LearnStudyCard study;

  /// Its place in the Bible, from 0.
  final int position;
  final int done;

  String get title => study.shortName;
  String get art => _bookArt[position];
  bool get old => position < 39;
  String get group =>
      _groups.firstWhere((g) => position >= g.$2 && position <= g.$3).$1;
  bool get complete => study.lessonCount > 0 && done == study.lessonCount;
  bool get busy => done > 0 && !complete;
  double get share => study.lessonCount == 0 ? 0 : done / study.lessonCount;
  String get lessons => _lessons(study.lessonCount);
  String get ready => '$done van ${study.lessonCount} klaar';
  String get line => complete ? '$lessons klaar' : (busy ? ready : lessons);
}

/// "Kies een bijbelboek": the book being followed, four to begin with, and all
/// sixty-six. A tap on one tells about it first.
class ChooseStudyView extends ConsumerStatefulWidget {
  const ChooseStudyView({
    super.key,
    required this.suggestions,
    required this.following,
    required this.followingDone,
    required this.onBegin,
    this.onBack,
  });

  /// What the server would start with; stands in for the list while that loads.
  final List<LearnStudyCard> suggestions;

  /// The book on the path now, and the lessons done in it.
  final LearnStudyCard? following;
  final int followingDone;

  /// False when choosing it did not work out.
  final Future<bool> Function(String studyId) onBegin;

  /// Back to the path, when one is already being followed.
  final VoidCallback? onBack;

  @override
  ConsumerState<ChooseStudyView> createState() => _ChooseStudyViewState();
}

class _ChooseStudyViewState extends ConsumerState<ChooseStudyView> {
  final _search = TextEditingController();

  /// 0 all, 1 the Old Testament, 2 the New.
  int _testament = 0;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _clear() => setState(() {
    _search.clear();
    _testament = 0;
  });

  List<_Book> _all(List<LearnStudyCard> studies) {
    final lessons = ref.watch(serverStudyLessonsProvider).value ?? const {};
    final books = <_Book>[];
    for (final study in studies) {
      final position = BibleBooks.all.indexOf(
        BibleBooks.toCanonical(study.shortName),
      );
      if (position < 0) continue;
      books.add(
        _Book(
          study,
          position,
          // The path itself knows best how far its own book is.
          study.id == widget.following?.id
              ? widget.followingDone
              : lessons[study.id]?.length ?? 0,
        ),
      );
    }
    return books..sort((a, b) => a.position.compareTo(b.position));
  }

  Future<void> _open(_Book book) => showLearnSheet<void>(
    context,
    label: book.title,
    builder: (_) => _BookSheet(
      book: book,
      following: widget.following,
      onBegin: () async {
        if (book.study.id == widget.following?.id && widget.onBack != null) {
          widget.onBack!();
          return true;
        }
        return widget.onBegin(book.study.id);
      },
    ),
  );

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final loaded = ref.watch(learnStudiesProvider);
    final books = _all(loaded.value ?? widget.suggestions);
    final now = widget.following == null
        ? null
        : books.where((b) => b.study.id == widget.following!.id).firstOrNull;

    final q = _plain(_search.text.trim());
    // A book by its name first; without one, what it is about counts.
    var hits = books.where((b) => _plain(b.study.title).contains(q)).toList();
    if (q.isNotEmpty && hits.isEmpty) {
      hits = books.where((b) => _plain(b.study.search).contains(q)).toList();
    }
    hits = [
      for (final b in hits)
        if (_testament == 0 || b.old == (_testament == 1)) b,
    ];
    final lead = [
      for (final id in leerpadLeading)
        ?books.where((b) => b.study.id == id).firstOrNull,
    ];
    final waiting = !loaded.hasValue;

    return Column(
      children: [
        PageHeader(
          title: widget.onBack == null ? 'Studie' : 'Kies een bijbelboek',
          onBack: widget.onBack,
          surface: true,
          hairline: true,
          topInset: MediaQuery.paddingOf(context).top,
        ),
        Expanded(
          child: CustomScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
                sliver: SliverList.list(
                  children: [
                    if (widget.onBack == null) ...[
                      Text(
                        'Met welk bijbelboek wil je beginnen?',
                        style: AppTheme.h1,
                      ),
                      const SizedBox(height: 4),
                    ],
                    Text(
                      'Wisselen kan altijd. Je voortgang blijft bewaard.',
                      style: AppTheme.body,
                    ),
                    if (now != null && widget.onBack != null) ...[
                      const SizedBox(height: 12),
                      _Following(book: now, onTap: widget.onBack!),
                      const SizedBox(height: StudyBannerSurface.edge),
                    ],
                    const SizedBox(height: 6),
                  ],
                ),
              ),
              PinnedHeaderSliver(child: _filters(hits)),
              if (lead.isNotEmpty && q.isEmpty && _testament == 0)
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                  sliver: SliverList.list(
                    children: [
                      Text('Goed om mee te beginnen', style: AppTheme.h2),
                      const SizedBox(height: 10),
                      _Pairs(
                        gap: 10,
                        children: [
                          for (final b in lead)
                            _LeadTile(
                              book: b,
                              now: b == now,
                              onTap: () => _open(b),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              if (waiting)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 32, 20, 32),
                    child: loaded.hasError
                        ? Column(
                            children: [
                              Text(
                                'De bijbelboeken laden niet. Controleer je verbinding.',
                                textAlign: TextAlign.center,
                                style: AppTheme.body,
                              ),
                              const SizedBox(height: 12),
                              LearnButton(
                                label: 'Opnieuw proberen',
                                kind: LearnBtnKind.secondary,
                                size: AppButtonSize.small,
                                expand: false,
                                onPressed: () =>
                                    ref.invalidate(learnStudiesProvider),
                              ),
                            ],
                          )
                        : const AppLoader(),
                  ),
                )
              else if (hits.isEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 32, 20, 32),
                    child: Column(
                      children: [
                        const ArtPicture('lamp', size: 112),
                        const SizedBox(height: 12),
                        Text(
                          'Niets gevonden. Probeer de naam van een bijbelboek.',
                          textAlign: TextAlign.center,
                          style: AppTheme.body,
                        ),
                        const SizedBox(height: 12),
                        LearnButton(
                          label: 'Laat alle bijbelboeken zien',
                          kind: LearnBtnKind.secondary,
                          size: AppButtonSize.small,
                          expand: false,
                          onPressed: _clear,
                        ),
                      ],
                    ),
                  ),
                )
              else
                for (final (name, old) in const [
                  ('Oude Testament', true),
                  ('Nieuwe Testament', false),
                ])
                  if (hits.any((b) => b.old == old))
                    _testamentSliver(
                      name,
                      hits.where((b) => b.old == old).toList(),
                      now,
                    ),
              const SliverToBoxAdapter(child: SizedBox(height: 16)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _filters(List<_Book> hits) => Container(
    color: AppTheme.paper,
    padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
    child: Column(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _SearchField(
                controller: _search,
                onChanged: () => setState(() {}),
                onSubmit: () {
                  if (_search.text.trim().isNotEmpty && hits.isNotEmpty) {
                    _open(hits.first);
                  }
                },
              ),
            ),
            const SizedBox(width: 8),
            _ChapterButton(onTap: () => showChapterSheet(context)),
          ],
        ),
        const SizedBox(height: 6),
        _Segments(
          labels: const ['Alle', 'Oude Testament', 'Nieuwe Testament'],
          selected: _testament,
          onChanged: (i) => setState(() => _testament = i),
        ),
      ],
    ),
  );

  Widget _testamentSliver(String name, List<_Book> books, _Book? now) =>
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 0),
        sliver: SliverList.list(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(name, style: AppTheme.h2),
                const SizedBox(width: 8),
                Text(_books(books.length), style: AppTheme.meta),
              ],
            ),
            for (final (group, from, to) in _groups)
              if (books.any((b) => b.position >= from && b.position <= to)) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        group,
                        style: AppTheme.meta.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(child: Container(height: 2, color: AppTheme.rule)),
                  ],
                ),
                const SizedBox(height: 8),
                _Pairs(
                  gap: 7,
                  children: [
                    for (final b in books)
                      if (b.position >= from && b.position <= to)
                        _BookTile(
                          book: b,
                          now: b == now,
                          onTap: () => _open(b),
                        ),
                  ],
                ),
              ],
          ],
        ),
      );
}

/// Two columns of tiles; those next to each other are equally high.
class _Pairs extends StatelessWidget {
  const _Pairs({required this.children, required this.gap});

  final List<Widget> children;
  final double gap;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (var i = 0; i < children.length; i += 2) ...[
        if (i > 0) SizedBox(height: gap),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: children[i]),
              const SizedBox(width: 10),
              Expanded(
                child: i + 1 < children.length
                    ? children[i + 1]
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      ],
    ],
  );
}

String _spoken(_Book b, bool now) =>
    '${b.title}, ${b.done > 0 ? b.ready : b.lessons}'
    '${now ? ', dit boek volg je nu' : ''}';

class _LeadTile extends StatelessWidget {
  const _LeadTile({required this.book, required this.now, required this.onTap});

  final _Book book;
  final bool now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Semantics(
      button: true,
      label: _spoken(book, now),
      excludeSemantics: true,
      child: AppTile(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(child: ArtPicture(book.art, size: 92)),
            const SizedBox(height: 6),
            Text(book.title, style: AppTheme.h3),
            Text(book.line, style: AppTheme.small),
            if (book.busy) ...[
              const SizedBox(height: 6),
              SiteProgressBar(value: book.share, height: 6),
            ],
          ],
        ),
      ),
    );
  }
}

class _BookTile extends StatelessWidget {
  const _BookTile({required this.book, required this.now, required this.onTap});

  final _Book book;
  final bool now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    // A long name leaves less room for the drawing.
    final size = book.title.length > 14 ? 28.0 : 40.0;
    return Semantics(
      button: true,
      label: _spoken(book, now),
      excludeSemantics: true,
      child: AppTile(
        padding: EdgeInsets.zero,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 66),
          child: Stack(
            children: [
              Positioned(
                right: 6,
                bottom: 3,
                child: ArtPicture(
                  book.art,
                  size: size,
                  ground: false,
                  still: true,
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        book.title,
                        maxLines: 1,
                        style: AppTheme.body.copyWith(
                          fontWeight: FontWeight.w700,
                          letterSpacing: -.1,
                          height: 1.35,
                          color: AppTheme.ink,
                        ),
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(book.line, style: AppTheme.small),
                    if (book.busy) ...[
                      const SizedBox(height: 4),
                      SizedBox(
                        width: 92,
                        child: SiteProgressBar(value: book.share, height: 5),
                      ),
                    ],
                  ],
                ),
              ),
              if (book.complete)
                Positioned(
                  right: 7,
                  top: 7,
                  child: Container(
                    width: 18,
                    height: 18,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      color: AppTheme.lightTeal,
                      shape: BoxShape.circle,
                    ),
                    child: const LucideIcon(
                      LucideIcons.check,
                      size: 12,
                      color: Colors.white,
                      strokeWidth: 3.4,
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

/// "Dit boek volg je nu", over its photo: the way back to the path.
class _Following extends StatelessWidget {
  const _Following({required this.book, required this.onTap});

  final _Book book;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '${book.title} volg je nu, ${book.ready}. Terug naar je pad',
      excludeSemantics: true,
      child: StudyBannerSurface(
        image: book.study.image,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: AppHaptics.tap(onTap),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 104),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 14, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'DIT BOEK VOLG JE NU',
                            style: AppTheme.eyebrow.copyWith(
                              height: 1.4,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            book.title,
                            style: AppTheme.h2.copyWith(
                              height: 1.3,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(99),
                                  child: LinearProgressIndicator(
                                    value: book.share,
                                    minHeight: 8,
                                    color: Colors.white,
                                    backgroundColor: const Color(0x4DFFFFFF),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Text(
                                book.ready,
                                style: AppTheme.meta.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 14),
                    Container(
                      width: 32,
                      height: 32,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(
                        color: Color(0x33FFFFFF),
                        shape: BoxShape.circle,
                      ),
                      child: const LucideIcon(
                        LucideIcons.chevronRight,
                        size: 18,
                        color: Colors.white,
                        strokeWidth: 2.6,
                      ),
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
}

class _SearchField extends StatelessWidget {
  const _SearchField({
    required this.controller,
    required this.onChanged,
    required this.onSubmit,
  });

  final TextEditingController controller;
  final VoidCallback onChanged;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder edge(Color color, double width) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: color, width: width),
    );
    return TextField(
      controller: controller,
      onChanged: (_) => onChanged(),
      onSubmitted: (_) => onSubmit(),
      textInputAction: TextInputAction.search,
      style: AppTheme.body.copyWith(fontSize: 15, color: AppTheme.ink),
      decoration: InputDecoration(
        isDense: true,
        filled: true,
        fillColor: AppTheme.surface,
        hintText: 'Zoek een bijbelboek',
        hintStyle: AppTheme.body.copyWith(
          fontSize: 15,
          color: AppTheme.inkFaint,
        ),
        contentPadding: const EdgeInsets.symmetric(vertical: 12),
        prefixIconConstraints: const BoxConstraints(minHeight: 44, minWidth: 40),
        prefixIcon: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: Padding(
            padding: const EdgeInsets.only(left: 12, right: 10),
            child: LucideIcon(
              LucideIcons.search,
              size: 18,
              color: AppTheme.inkMuted,
            ),
          ),
        ),
        suffixIconConstraints: const BoxConstraints(minHeight: 44, minWidth: 0),
        suffixIcon: controller.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Zoekveld leegmaken',
                visualDensity: VisualDensity.compact,
                onPressed: () {
                  controller.clear();
                  onChanged();
                },
                icon: LucideIcon(
                  LucideIcons.x,
                  size: 18,
                  color: AppTheme.inkMuted,
                ),
              ),
        border: edge(AppTheme.ruleStrong, 1),
        enabledBorder: edge(AppTheme.ruleStrong, 1),
        focusedBorder: edge(AppTheme.lightTeal, 2),
      ),
    );
  }
}

class _ChapterButton extends StatelessWidget {
  const _ChapterButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'Kies een hoofdstuk',
    excludeSemantics: true,
    child: PressDown(
      edge: AppTheme.ruleStrong,
      radius: BorderRadius.circular(12),
      depth: 3,
      onTap: AppHaptics.tap(onTap),
      child: Container(
        constraints: const BoxConstraints(minHeight: 44),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppTheme.ruleStrong),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            LucideIcon(LucideIcons.bookOpen, size: 18, color: AppTheme.ink),
            const SizedBox(width: 8),
            Text('Hoofdstuk', style: AppTheme.buttonLabel.copyWith(color: AppTheme.ink)),
          ],
        ),
      ),
    ),
  );
}

/// `.seg.smal`: the width of the screen, shared by the length of the labels.
class _Segments extends StatelessWidget {
  const _Segments({
    required this.labels,
    required this.selected,
    required this.onChanged,
  });

  final List<String> labels;
  final int selected;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(3),
    decoration: BoxDecoration(
      color: AppTheme.paperSunken,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: AppTheme.rule),
    ),
    child: Row(
      children: [
        for (final (i, label) in labels.indexed) ...[
          if (i > 0) const SizedBox(width: 2),
          Expanded(
            flex: label.length + 6,
            child: Semantics(
              button: true,
              selected: i == selected,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: AppHaptics.select(() => onChanged(i)),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 32),
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  decoration: i == selected
                      ? BoxDecoration(
                          color: AppTheme.surface,
                          borderRadius: BorderRadius.circular(9),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x1F111827),
                              blurRadius: 3,
                              offset: Offset(0, 1),
                            ),
                          ],
                        )
                      : null,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      style: AppTheme.meta.copyWith(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: i == selected ? AppTheme.ink : AppTheme.inkMuted,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    ),
  );
}

/// What a book is about, before it goes on the path.
class _BookSheet extends StatefulWidget {
  const _BookSheet({
    required this.book,
    required this.following,
    required this.onBegin,
  });

  final _Book book;
  final LearnStudyCard? following;
  final Future<bool> Function() onBegin;

  @override
  State<_BookSheet> createState() => _BookSheetState();
}

class _BookSheetState extends State<_BookSheet> {
  bool _busy = false;
  bool _failed = false;

  Future<void> _begin() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _failed = false;
    });
    final navigator = Navigator.of(context);
    final done = await widget.onBegin();
    if (!mounted) return;
    if (done) {
      navigator.pop();
    } else {
      setState(() {
        _busy = false;
        _failed = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final book = widget.book;
    final study = book.study;
    final now = study.id == widget.following?.id;
    final count = study.lessonCount;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(child: ArtPicture(book.art, size: 124)),
        const SizedBox(height: 8),
        LearnEyebrow(
          '${book.old ? 'Oude' : 'Nieuwe'} Testament - ${book.group}',
          center: true,
        ),
        const SizedBox(height: 2),
        Text(book.title, textAlign: TextAlign.center, style: AppTheme.h1),
        const SizedBox(height: 2),
        Text(
          '${book.lessons} · ±${study.avgMinutes} min per les',
          textAlign: TextAlign.center,
          style: AppTheme.meta,
        ),
        if (study.description.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(
            study.description,
            textAlign: TextAlign.center,
            style: AppTheme.body,
          ),
        ],
        const SizedBox(height: 16),
        if (book.done > 0) ...[
          Row(
            children: [
              Expanded(child: SiteProgressBar(value: book.share, height: 12)),
              const SizedBox(width: 12),
              Text(
                book.ready,
                style: AppTheme.meta.copyWith(fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 16),
        ],
        if (study.firstLessons.isNotEmpty) ...[
          Text(
            count > 3
                ? 'De eerste lessen'
                : count == 1
                ? 'De les'
                : 'De lessen',
            style: AppTheme.h3,
          ),
          const SizedBox(height: 2),
          for (final (i, title) in study.firstLessons.indexed) ...[
            if (i > 0) Divider(height: 1, thickness: 1, color: AppTheme.rule),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 9),
              child: Row(
                children: [
                  Container(
                    width: 24,
                    height: 24,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppTheme.tealTint,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      '${i + 1}',
                      style: AppTheme.small.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppTheme.tealStrong,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.body.copyWith(color: AppTheme.ink),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text('${book.title} ${i + 1}', style: AppTheme.small),
                ],
              ),
            ),
          ],
        ],
        if (_failed) ...[
          const SizedBox(height: 10),
          Semantics(
            liveRegion: true,
            child: Text(
              'Kiezen is niet gelukt. Probeer het opnieuw.',
              textAlign: TextAlign.center,
              style: AppTheme.meta.copyWith(color: AppTheme.danger),
            ),
          ),
        ],
        const SizedBox(height: 14),
        LearnButton(
          label: '${book.busy ? 'Verder' : 'Begin'} met ${book.title}',
          trailing: Icons.arrow_forward_rounded,
          onPressed: _busy ? null : _begin,
        ),
        const SizedBox(height: 4),
        LearnButton(
          label: 'Kies een hoofdstuk',
          kind: LearnBtnKind.text,
          size: AppButtonSize.medium,
          onPressed: () {
            final navigator = Navigator.of(context);
            final outside = navigator.context;
            navigator.pop();
            showChapterSheet(
              outside,
              book: BibleBooks.all[book.position],
            );
          },
        ),
        const SizedBox(height: 2),
        Text(
          now
              ? 'Dit boek volg je nu.'
              : '${widget.following == null ? '' : 'Je volgt nu ${widget.following!.shortName}. '}'
                    'Wisselen kan altijd. Je voortgang blijft bewaard.',
          textAlign: TextAlign.center,
          style: AppTheme.small,
        ),
      ],
    );
  }
}
