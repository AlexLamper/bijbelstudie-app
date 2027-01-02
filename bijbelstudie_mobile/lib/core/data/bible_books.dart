import '../../i18n/i18n.dart';
import '../../i18n/content.dart';

/// The 66 Dutch book names and their chapter counts, copied from
/// `lib/data/bible-chapter-counts.ts` and `app/dashboard/page.tsx` on
/// www.bijbelstudie.io.
///
/// The dashboard heat map needs a denominator per book before any chapter has
/// been fetched, so this table is bundled rather than requested. It is fixed
/// data - the canon does not gain a book between releases.
class BibleBooks {
  const BibleBooks._();

  /// Oude Testament, in canonical order.
  static const List<String> oldTestament = [
    'Genesis', 'Exodus', 'Leviticus', 'Numeri', 'Deuteronomium',
    'Jozua', 'Richteren', 'Ruth', '1 Samuël', '2 Samuël',
    '1 Koningen', '2 Koningen', '1 Kronieken', '2 Kronieken', 'Ezra',
    'Nehemia', 'Esther', 'Job', 'Psalmen', 'Spreuken',
    'Prediker', 'Hooglied', 'Jesaja', 'Jeremia', 'Klaagliederen',
    'Ezechiël', 'Daniël', 'Hosea', 'Joël', 'Amos',
    'Obadja', 'Jona', 'Micha', 'Nahum', 'Habakuk',
    'Zefanja', 'Haggaï', 'Zacharia', 'Maleachi',
  ];

  /// Nieuwe Testament, in canonical order.
  static const List<String> newTestament = [
    'Mattheüs', 'Markus', 'Lukas', 'Johannes', 'Handelingen',
    'Romeinen', '1 Korinthe', '2 Korinthe', 'Galaten', 'Efeziërs',
    'Filippenzen', 'Kolossenzen', '1 Thessalonicenzen', '2 Thessalonicenzen',
    '1 Timotheüs', '2 Timotheüs', 'Titus', 'Filémon', 'Hebreeën', 'Jakobus',
    '1 Petrus', '2 Petrus', '1 Johannes', '2 Johannes', '3 Johannes',
    'Judas', 'Openbaring',
  ];

  static List<String> get all => [...oldTestament, ...newTestament];

  /// Where a reader who has never opened a chapter starts: Johannes 1, not
  /// Genesis 1. Reading guides steer beginners to a gospel first, and Johannes
  /// opens with "In den beginne". Mirrors `START_BOOK` in `lib/book-mapping.ts`
  /// on www.bijbelstudie.io.
  static const String startBook = 'Johannes';

  /// [_chapterCounts], except where this language's Bible divides a book
  /// differently.
  static Map<String, int> get chapterCounts => content.chapters.isEmpty ? _chapterCounts : {..._chapterCounts, ...content.chapters};

  static const Map<String, int> _chapterCounts = {
    'Genesis': 50, 'Exodus': 40, 'Leviticus': 27, 'Numeri': 36,
    'Deuteronomium': 34, 'Jozua': 24, 'Richteren': 21, 'Ruth': 4,
    '1 Samuël': 31, '2 Samuël': 24, '1 Koningen': 22, '2 Koningen': 25,
    '1 Kronieken': 29, '2 Kronieken': 36, 'Ezra': 10, 'Nehemia': 13,
    'Esther': 10, 'Job': 42, 'Psalmen': 150, 'Spreuken': 31,
    'Prediker': 12, 'Hooglied': 8, 'Jesaja': 66, 'Jeremia': 52,
    'Klaagliederen': 5, 'Ezechiël': 48, 'Daniël': 12, 'Hosea': 14,
    'Joël': 3, 'Amos': 9, 'Obadja': 1, 'Jona': 4, 'Micha': 7,
    'Nahum': 3, 'Habakuk': 3, 'Zefanja': 3, 'Haggaï': 2,
    'Zacharia': 14, 'Maleachi': 4, 'Mattheüs': 28, 'Markus': 16,
    'Lukas': 24, 'Johannes': 21, 'Handelingen': 28, 'Romeinen': 16,
    '1 Korinthe': 16, '2 Korinthe': 13, 'Galaten': 6, 'Efeziërs': 6,
    'Filippenzen': 4, 'Kolossenzen': 4, '1 Thessalonicenzen': 5,
    '2 Thessalonicenzen': 3, '1 Timotheüs': 6, '2 Timotheüs': 4,
    'Titus': 3, 'Filémon': 1, 'Hebreeën': 13, 'Jakobus': 5,
    '1 Petrus': 5, '2 Petrus': 3, '1 Johannes': 5, '2 Johannes': 1,
    '3 Johannes': 1, 'Judas': 1, 'Openbaring': 22,
  };

  static int chaptersIn(String book) => chapterCounts[book] ?? 1;

  /// English book names the third-party BijbelAPI.com "daytext" feed (and any
  /// other English-keyed source) can hand back, mapped to the exact Dutch
  /// strings in [oldTestament] / [newTestament]. Mirrors `CANONICAL_NL` in
  /// `lib/book-mapping.ts` on www.bijbelstudie.io, but keyed to *this*
  /// app's canonical Dutch spellings rather than the website's.
  static const Map<String, String> _englishToDutch = {
    'Genesis': 'Genesis',
    'Exodus': 'Exodus',
    'Leviticus': 'Leviticus',
    'Numbers': 'Numeri',
    'Deuteronomy': 'Deuteronomium',
    'Joshua': 'Jozua',
    'Judges': 'Richteren',
    'Ruth': 'Ruth',
    '1 Samuel': '1 Samuël',
    '2 Samuel': '2 Samuël',
    '1 Kings': '1 Koningen',
    '2 Kings': '2 Koningen',
    '1 Chronicles': '1 Kronieken',
    '2 Chronicles': '2 Kronieken',
    'Ezra': 'Ezra',
    'Nehemiah': 'Nehemia',
    'Esther': 'Esther',
    'Job': 'Job',
    'Psalms': 'Psalmen',
    'Psalm': 'Psalmen',
    'Proverbs': 'Spreuken',
    'Ecclesiastes': 'Prediker',
    'Song of Solomon': 'Hooglied',
    'Song of Songs': 'Hooglied',
    'Isaiah': 'Jesaja',
    'Jeremiah': 'Jeremia',
    'Lamentations': 'Klaagliederen',
    'Ezekiel': 'Ezechiël',
    'Daniel': 'Daniël',
    'Hosea': 'Hosea',
    'Joel': 'Joël',
    'Amos': 'Amos',
    'Obadiah': 'Obadja',
    'Jonah': 'Jona',
    'Micah': 'Micha',
    'Nahum': 'Nahum',
    'Habakkuk': 'Habakuk',
    'Zephaniah': 'Zefanja',
    'Haggai': 'Haggaï',
    'Zechariah': 'Zacharia',
    'Malachi': 'Maleachi',
    'Matthew': 'Mattheüs',
    'Mark': 'Markus',
    'Luke': 'Lukas',
    'John': 'Johannes',
    'Acts': 'Handelingen',
    'Romans': 'Romeinen',
    '1 Corinthians': '1 Korinthe',
    '2 Corinthians': '2 Korinthe',
    'Galatians': 'Galaten',
    'Ephesians': 'Efeziërs',
    'Philippians': 'Filippenzen',
    'Colossians': 'Kolossenzen',
    '1 Thessalonians': '1 Thessalonicenzen',
    '2 Thessalonians': '2 Thessalonicenzen',
    '1 Timothy': '1 Timotheüs',
    '2 Timothy': '2 Timotheüs',
    'Titus': 'Titus',
    'Philemon': 'Filémon',
    'Hebrews': 'Hebreeën',
    'James': 'Jakobus',
    '1 Peter': '1 Petrus',
    '2 Peter': '2 Petrus',
    '1 John': '1 Johannes',
    '2 John': '2 Johannes',
    '3 John': '3 Johannes',
    'Jude': 'Judas',
    'Revelation': 'Openbaring',
    'Revelations': 'Openbaring',
  };

  /// Normalises an English book name (as BijbelAPI.com's daytext feed returns
  /// it) to this app's canonical Dutch spelling. A no-op passthrough when
  /// [name] is already Dutch or unrecognised - never empty, never throws.
  static String toDutch(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return name;
    return _englishToDutch[trimmed] ?? name;
  }

  /// Statenvertaling / older-data spellings that differ from the canonical set
  /// in [oldTestament] / [newTestament]. `readChapters` keys arrive spelled the
  /// way the translation that was read spells them, so the dashboard folds them
  /// through here (and [toDutch]) before matching against the 66-book grid.
  static const Map<String, String> _spellingAliases = {
    'Numberi': 'Numeri', // source-data typo
    '1 Corinthiërs': '1 Korinthe',
    '1 Corinthiers': '1 Korinthe',
    '1 Korintiërs': '1 Korinthe',
    '2 Corinthiër': '2 Korinthe',
    '2 Corinthiërs': '2 Korinthe',
    '2 Korintiërs': '2 Korinthe',
    'Colossenzen': 'Kolossenzen',
    'Efeze': 'Efeziërs',
    'Filemon': 'Filémon',
    'Matteüs': 'Mattheüs',
    'Marcus': 'Markus',
    'Lucas': 'Lukas',
    '1 Tessalonicenzen': '1 Thessalonicenzen',
    '2 Tessalonicenzen': '2 Thessalonicenzen',
  };

  /// How a quiz or study shortens each book ("Matt. 1:21", "1 Kor. 13"),
  /// lowercase and without dots or spaces. Mirrors `ABBREVIATIONS` in
  /// `lib/book-mapping.ts` on the website.
  // i18n-off: what readers and servers write, to recognise a book by.
  static const Map<String, String> _abbreviations = {
    'Genesis': 'gen gn',
    'Exodus': 'ex exod',
    'Leviticus': 'lev lv',
    'Numeri': 'num nu',
    'Deuteronomium': 'deut dt',
    'Jozua': 'joz',
    'Richteren': 'richt recht ri re rechters',
    'Ruth': 'rut',
    '1 Samuël': '1sam 1sa 1s',
    '2 Samuël': '2sam 2sa 2s',
    '1 Koningen': '1kon 1ko',
    '2 Koningen': '2kon 2ko',
    '1 Kronieken': '1kron 1kr',
    '2 Kronieken': '2kron 2kr',
    'Ezra': 'ezr',
    'Nehemia': 'neh',
    'Esther': 'est esth ester',
    'Psalmen': 'ps psa',
    'Spreuken': 'spr',
    'Prediker': 'pred pr',
    'Hooglied': 'hoogl hgl hl',
    'Jesaja': 'jes js',
    'Jeremia': 'jer jr',
    'Klaagliederen': 'klaagl klaag klgl kl',
    'Ezechiël': 'ez ezech eze',
    'Daniël': 'dan dn',
    'Hosea': 'hos',
    'Joël': 'joe jl',
    'Amos': 'am',
    'Obadja': 'ob obad',
    'Jona': 'jon',
    'Micha': 'mi mich',
    'Nahum': 'nah na',
    'Habakuk': 'hab',
    'Zefanja': 'zef sef sefanja',
    'Haggaï': 'hag',
    'Zacharia': 'zach zac',
    'Maleachi': 'mal',
    'Mattheüs': 'mat matt matth mt',
    'Markus': 'mar mark marc mk mc',
    'Lukas': 'luk luc lk lc',
    'Johannes': 'joh jh',
    'Handelingen': 'hand hnd',
    'Romeinen': 'rom',
    '1 Korinthe': '1kor 1cor',
    '2 Korinthe': '2kor 2cor',
    'Galaten': 'gal',
    'Efeziërs': 'ef efe efez',
    'Filippenzen': 'fil filip filipp flp',
    'Kolossenzen': 'kol col',
    '1 Thessalonicenzen': '1thess 1tess 1thes 1tes',
    '2 Thessalonicenzen': '2thess 2tess 2thes 2tes',
    '1 Timotheüs': '1tim 1timoteus',
    '2 Timotheüs': '2tim 2timoteus',
    'Titus': 'tit',
    'Filémon': 'filem flm',
    'Hebreeën': 'hebr heb hb',
    'Jakobus': 'jak jac',
    '1 Petrus': '1petr 1pet 1pt',
    '2 Petrus': '2petr 2pet 2pt',
    '1 Johannes': '1joh 1jh',
    '2 Johannes': '2joh 2jh',
    '3 Johannes': '3joh 3jh',
    'Judas': 'jud',
    'Openbaring': 'openb opb op apok openbaringen',
  // i18n-on
  };

  static final Map<String, String> _bookByAbbreviation = {
    for (final entry in _abbreviations.entries)
      for (final short in entry.value.split(' ')) short: entry.key,
  };

  static final Set<String> _canonical = {...oldTestament, ...newTestament};

  /// The canonical Dutch book name for [name], whatever a translation called it
  /// (English, or a Statenvertaling spelling). Falls back to [name] unchanged
  /// when it is already canonical or is not recognised.
  static String toCanonical(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty || _canonical.contains(trimmed)) return trimmed;
    return _spellingAliases[trimmed] ?? _englishToDutch[trimmed] ?? trimmed;
  }

  /// The entry of [books] (one translation's own book names) that [name] means,
  /// whatever spelling either side uses: "1 Korinthe" is "1 Corinthiërs" in the
  /// Statenvertaling, a quiz reference may say "Marcus" or "Psalm". Null when
  /// nothing matches. Mirrors `resolveBookInList` on the website.
  static String? resolveInList(String name, List<String> books) {
    if (books.contains(name)) return name;
    final target = _matchKey(name);
    for (final book in books) {
      if (_matchKey(book) == target) return book;
    }
    return null;
  }

  /// Canonical spelling without case, accents, dots or spaces.
  static String _matchKey(String name) {
    String fold(String value) => value
        .toLowerCase()
        .replaceAll(RegExp(r'\(.*\)'), '')
        .replaceAll(RegExp('[ëéè]'), 'e')
        .replaceAll(RegExp('[ïí]'), 'i')
        .replaceAll(RegExp(r'[\s.]'), '');
    final folded = fold(toCanonical(name));
    for (final entry in [..._spellingAliases.entries, ..._englishToDutch.entries]) {
      if (fold(entry.key) == folded) return fold(entry.value);
    }
    final short = _bookByAbbreviation[folded];
    if (short != null) return fold(short);
    return folded;
  }
}

/// One band of the canon in the "alle studies per bijbelboek" overview.
///
/// The six groups are a presentation choice - [BibleBooks] itself knows only
/// the OT/NT split and the canonical order, which is all the rest of the app
/// needs. The slices below are taken from that same order, so the grid stays
/// canonical inside every band and the flattened list is still
/// [BibleBooks.all].
class CanonGroup {
  const CanonGroup(this.label, this.books);

  final String label;
  final List<String> books;

  static final List<CanonGroup> all = [
    CanonGroup(tr('core.bible_books.wet'), BibleBooks.oldTestament.sublist(0, 5)),
    CanonGroup(tr('core.bible_books.geschiedenis'), BibleBooks.oldTestament.sublist(5, 17)),
    CanonGroup(tr('core.bible_books.poezie-en-wijsheid'), BibleBooks.oldTestament.sublist(17, 22)),
    CanonGroup(tr('core.bible_books.profeten'), BibleBooks.oldTestament.sublist(22, 39)),
    CanonGroup(tr('core.bible_books.evangelien-en-handelingen'), BibleBooks.newTestament.sublist(0, 5)),
    CanonGroup(tr('core.bible_books.brieven-en-openbaring'), BibleBooks.newTestament.sublist(5, 27)),
  ];
}
