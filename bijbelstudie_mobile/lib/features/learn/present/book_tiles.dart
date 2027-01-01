import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_button.dart';
import '../../../core/ui/app_widgets.dart';
import '../../../core/ui/lucide_icon.dart';
import 'path_art/path_art_view.dart';
import '../../../i18n/i18n.dart';

/// The tiles, headings, search field and switch that every list of the
/// sixty-six books shares: "Wat wil je studeren?" on Studie and "Je Bijbel".

/// The books by kind, with the place of the first and the last of them in
/// [BibleBooks.all].
final bookGroups = <(String, int, int)>[
  (tr('learn.book_tiles.de-wet'), 0, 4),
  (tr('learn.book_tiles.geschiedenis'), 5, 16),
  (tr('learn.book_tiles.poezie-en-wijsheid'), 17, 21),
  (tr('learn.book_tiles.grote-profeten'), 22, 26),
  (tr('learn.book_tiles.kleine-profeten'), 27, 38),
  (tr('learn.book_tiles.evangelien-en-handelingen'), 39, 43),
  (tr('learn.book_tiles.brieven-van-paulus'), 44, 56),
  (tr('learn.book_tiles.andere-brieven-en-openbaring'), 57, 65),
];

/// The drawing that stands for each book, in the order of [BibleBooks.all].
/// The website has the same list (`components/learn/BookGrid.tsx`).
const bookArt = <String>[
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

/// One book as a tile shows it.
class BookTileData {
  const BookTileData({
    required this.title,
    required this.art,
    required this.line,
    required this.spoken,
    this.share = 0,
    this.complete = false,
  });

  final String title;

  /// A key of the drawings, see [bookArt].
  final String art;
  final String line;

  /// The whole tile for a screen reader.
  final String spoken;

  /// How far along, 0 to 1. A bar shows only between the two.
  final double share;
  final bool complete;

  bool get busy => share > 0 && !complete;
}

/// Two columns of tiles; those next to each other are equally high.
class BookPairs extends StatelessWidget {
  const BookPairs({super.key, required this.children, required this.gap});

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

class BookLeadTile extends StatelessWidget {
  const BookLeadTile({super.key, required this.book, required this.onTap});

  final BookTileData book;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Semantics(
      button: true,
      label: book.spoken,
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

class BookTile extends StatelessWidget {
  const BookTile({super.key, required this.book, required this.onTap});

  final BookTileData book;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    // A long name leaves less room for the drawing.
    final size = book.title.length > 14 ? 28.0 : 40.0;
    return Semantics(
      button: true,
      label: book.spoken,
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

/// "Oude Testament  39 boeken", above its groups.
class TestamentHeading extends StatelessWidget {
  const TestamentHeading({super.key, required this.name, required this.count});

  final String name;
  final int count;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    // A large text size puts the count under the name.
    return Wrap(
      spacing: 8,
      crossAxisAlignment: WrapCrossAlignment.end,
      children: [
        Semantics(header: true, child: Text(name, style: AppTheme.h2)),
        Text(count == 1 ? tr('learn.book_tiles.1-boek') : tr('learn.book_tiles.boeken', {'count': count}), style: AppTheme.meta),
      ],
    );
  }
}

/// "De Wet", with a rule behind it.
class BookGroupLine extends StatelessWidget {
  const BookGroupLine(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return LayoutBuilder(
      builder: (context, box) => Row(
        children: [
          // As wide as it is, so the rule takes all the rest.
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: box.maxWidth - 36),
            child: Text(
              label,
              style: AppTheme.meta.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(child: Container(height: 2, color: AppTheme.rule)),
        ],
      ),
    );
  }
}

class BookSearchField extends StatelessWidget {
  const BookSearchField({
    super.key,
    required this.controller,
    required this.onChanged,
    required this.onSubmit,
    this.hint,
  });

  final TextEditingController controller;
  final VoidCallback onChanged;
  final VoidCallback onSubmit;
  final String? hint;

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
        hintText: hint ?? tr('learn.book_tiles.zoek-een-bijbelboek'),
        hintStyle: AppTheme.body.copyWith(
          fontSize: 15,
          color: AppTheme.inkFaint,
        ),
        contentPadding: const EdgeInsets.symmetric(vertical: 12),
        prefixIconConstraints: const BoxConstraints(
          minHeight: 44,
          minWidth: 40,
        ),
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
                tooltip: tr('learn.book_tiles.zoekveld-leegmaken'),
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

/// `.seg.smal`: the width of the screen, shared by the length of the labels.
class BookSegments extends StatelessWidget {
  const BookSegments({
    super.key,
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
