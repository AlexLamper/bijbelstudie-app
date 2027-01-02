/// The lessons count verses the way the Statenvertaling does. The Dutch
/// translations of that line (SV, HSV, OpenVertaling, NBG 1951) agree; the ones in
/// [_english] do not: a psalm title is no verse there and some chapters are cut
/// elsewhere. This turns a passage of a lesson into the verses that say the same
/// in the reader's translation.
///
/// Checked verse by verse against the Leidse Vertaling 1917 and the
/// Canisiusbijbel (Dec 2026). Keep in step with `lib/leerpad/verseNumbering.ts` in the
/// website repo.
/// An unknown translation keeps the numbers of the lesson.
///
/// The own Bible of another language (bsb, rv1909, ...) follows its table
/// instead of the rules here: [tellingen], generated from the website's.
library;

import '../../../i18n/i18n.dart';
import 'telling.g.dart';

/// Verses of one chapter, [from] up to and including [to].
typedef VersePiece = ({int chapter, int from, int to});

const _english = {
  'asv',
  'canisiusbijbel',
  'coverdale',
  'elberfelder_1905',
  'geneva',
  'heilige_schrift_1917',
  'kjv',
  'luther_1912',
  'net',
  'schlachter',
  'web',
};

/// Psalms whose title is verse 1, and those where it fills verses 1 and 2.
const _titleOne = {
  3,
  4,
  5,
  6,
  7,
  8,
  9,
  12,
  13,
  18,
  19,
  20,
  21,
  22,
  30,
  31,
  34,
  36,
  38,
  39,
  40,
  41,
  42,
  44,
  45,
  46,
  47,
  48,
  49,
  53,
  55,
  56,
  57,
  58,
  59,
  61,
  62,
  63,
  64,
  65,
  67,
  68,
  69,
  70,
  75,
  76,
  77,
  80,
  81,
  83,
  84,
  85,
  88,
  89,
  92,
  102,
  108,
  140,
  142,
};
const _titleTwo = {51, 52, 54, 60};

/// Book and chapter to rows of: last verse the row holds for, chapter and
/// difference in the English numbering, and how many verses extra it ends on.
const _moved = <String, Map<int, List<List<int>>>>{
  'Exodus': {
    5: [
      [23, 5, 0],
      [999, 6, -23],
    ],
    6: [
      [999, 6, 1],
    ],
  },
  '1 Samuël': {
    20: [
      [42, 20, 0],
      [999, 20, -1],
    ],
    24: [
      [1, 23, 28],
      [999, 24, -1],
    ],
  },
  '1 Koningen': {
    22: [
      [43, 22, 0],
      [999, 22, -1],
    ],
  },
  'Nehemia': {
    8: [
      [1, 7, 72],
      [999, 8, -1],
    ],
  },
  'Job': {
    39: [
      [3, 38, 38],
      [33, 39, -3],
      [999, 40, -33],
    ],
    40: [
      [19, 40, 5],
      [999, 41, -19],
    ],
    41: [
      [999, 41, 9],
    ],
  },
  'Prediker': {
    4: [
      [16, 4, 0],
      [999, 5, -16],
    ],
    5: [
      [999, 5, 1],
    ],
  },
  'Jesaja': {
    8: [
      [22, 8, 0],
      [999, 9, -22],
    ],
    9: [
      [999, 9, 1],
    ],
  },
  'Daniël': {
    6: [
      [1, 5, 30],
      [999, 6, -1],
    ],
  },
  'Hosea': {
    1: [
      [11, 1, 0],
      [999, 2, -11],
    ],
    2: [
      [999, 2, 1],
    ],
    12: [
      [1, 11, 11],
      [999, 12, -1],
    ],
    14: [
      [1, 13, 15],
      [999, 14, -1],
    ],
  },
  'Micha': {
    4: [
      [13, 4, 0],
      [999, 5, -13],
    ],
    5: [
      [999, 5, 1],
    ],
  },
  'Johannes': {
    1: [
      [38, 1, 0],
      [999, 1, -1],
    ],
  },
  'Handelingen': {
    19: [
      [39, 19, 0],
      [999, 19, 0, 1],
    ],
  },
  'Romeinen': {
    7: [
      [25, 7, 0],
      [999, 7, -1],
    ],
  },
  '2 Korinthe': {
    13: [
      [11, 13, 0],
      [12, 13, 0, 1],
      [999, 13, 1],
    ],
  },
  '3 Johannes': {
    1: [
      [14, 1, 0],
      [999, 1, -1],
    ],
  },
  'Openbaring': {
    12: [
      [17, 12, 0],
      [999, 13, -17],
    ],
  },
};

/// NBG 1951 starts Haggaï 2 one verse earlier.
const _nbgHaggai = <int, List<List<int>>>{
  1: [
    [14, 1, 0],
    [999, 2, -14],
  ],
  2: [
    [999, 2, 1],
  ],
};

/// One verse of a lesson in the numbering of [versionId].
VersePiece _verse(String versionId, String book, int chapter, int verse) {
  final english = _english.contains(versionId);
  if (english && book == 'Psalmen') {
    // Two short verses of the Dutch text in one: the last of Psalm 13.
    if (chapter == 13 && verse == 6) return (chapter: 13, from: 5, to: 6);
    final title = _titleOne.contains(chapter)
        ? 1
        : _titleTwo.contains(chapter)
        ? 2
        : 0;
    // The title itself has no number there: the first verse carries it.
    final v = verse > title ? verse - title : 1;
    return (chapter: chapter, from: v, to: v);
  }
  var rows = const <List<int>>[];
  if (english) {
    rows = _moved[book]?[chapter] ?? rows;
  } else if (versionId == 'nbg51' && book == 'Haggaï') {
    rows = _nbgHaggai[chapter] ?? rows;
  }
  for (final row in rows) {
    if (verse > row[0]) continue;
    final v = verse + row[2];
    return (chapter: row[1], from: v, to: row.length > 3 ? v + row[3] : v);
  }
  return (chapter: chapter, from: verse, to: verse);
}

/// One verse in the numbering of an own Bible with the table [moved].
VersePiece _ownVerse(Map<String, String> moved, int chapter, int verse) {
  (int, int)? at(int v) {
    final to = moved['$chapter:$v']?.split(':');
    return to == null ? null : (int.parse(to[0]), int.parse(to[1]));
  }

  final (c, from) = at(verse) ?? (chapter, verse);
  // A verse that is two there: it runs up to where the next one starts.
  final next = at(verse + 1);
  final two = next != null && next.$1 == c && next.$2 - 1 > from;
  return (chapter: c, from: from, to: two ? next.$2 - 1 : from);
}

/// The passage in the numbering of [versionId]: one piece, or two when it runs
/// over the end of a chapter there.
List<VersePiece> versePieces(
  String versionId,
  String book,
  int chapter,
  int from,
  int to,
) {
  final table = tellingen[versionId];
  final pieces = <VersePiece>[];
  for (var verse = from; verse <= to; verse++) {
    final next = table == null
        ? _verse(versionId, book, chapter, verse)
        : _ownVerse(table[book] ?? const {}, chapter, verse);
    final last = pieces.lastOrNull;
    if (last != null && last.chapter == next.chapter) {
      pieces.last = (
        chapter: last.chapter,
        from: last.from,
        to: next.to > last.to ? next.to : last.to,
      );
    } else {
      pieces.add(next);
    }
  }
  return pieces;
}

/// The reference above a scene ("Psalm 51:5-8, 12"), written in the numbering
/// of the lesson, as the own Bible of a language has it. The German lessons
/// carry the German book name in [ref], so [book] comes along. Unchanged for a
/// Bible without a table, so always in Dutch.
String ownRef(String versionId, String ref, String book) {
  final match = RegExp(r'^(.+?) (\d+)([:,])(\d.*)$').firstMatch(ref);
  if (match == null || !tellingen.containsKey(versionId)) return ref;
  final chapter = int.parse(match[2]!);
  final colon = match[3]!;
  int? shown;
  final rest = match[4]!.replaceAllMapped(RegExp(r'(\d+)(?:-(\d+))?'), (m) {
    final from = int.parse(m[1]!);
    final to = int.parse(m[2] ?? m[1]!);
    final pieces = versePieces(versionId, book, chapter, from, to);
    final first = pieces.first, last = pieces.last;
    final start = shown == null || shown == first.chapter
        ? '${first.from}'
        : '${first.chapter}$colon${first.from}';
    shown ??= first.chapter;
    final end = last.chapter == first.chapter
        ? '${last.to}'
        : '${last.chapter}$colon${last.to}';
    return end == '${first.from}' ? start : '$start-$end';
  });
  return '${match[1]} $shown$colon$rest';
}

/// "Psalmen 51:1-2", or "Job 38:39-41 en 39:1-2".
String piecesLabel(String book, List<VersePiece> pieces) =>
    '$book ${[for (final p in pieces) p.from == p.to ? '${p.chapter}:${p.from}' : '${p.chapter}:${p.from}-${p.to}'].join(tr('leerpad.verse_numbering.en'))}';
