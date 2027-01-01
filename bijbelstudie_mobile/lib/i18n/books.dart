/// How a Bible book is shown to the reader. The rules are those of
/// `lib/i18n/books.ts` on the website; edit both.
///
/// The Dutch book name is the key everywhere: in the database, in routes, in the
/// API and in the Bible texts. It stays the key. Only on its way to the screen
/// does it pass through here. In Dutch these functions hand back exactly what
/// they were given.
library;

import 'i18n.dart';

class _Books {
  const _Books({required this.names, required this.short, required this.psalm, required this.verse});

  /// The 66 names in canonical order.
  final String names;

  /// As short as a tile needs them.
  final String short;

  /// One psalm, as in "Psalm 23".
  final String psalm;

  /// What stands between chapter and verse.
  final String verse;
}

const Map<AppLocale, _Books> _books = {
  AppLocale.de: _Books(
    verse: ',',
    psalm: 'Psalm',
    names:
        '1. Mose|2. Mose|3. Mose|4. Mose|5. Mose|Josua|Richter|Rut|1. Samuel|2. Samuel|1. Könige|2. Könige|1. Chronik|'
        '2. Chronik|Esra|Nehemia|Ester|Hiob|Psalmen|Sprüche|Prediger|Hoheslied|Jesaja|Jeremia|Klagelieder|Hesekiel|Daniel|'
        'Hosea|Joel|Amos|Obadja|Jona|Micha|Nahum|Habakuk|Zefanja|Haggai|Sacharja|Maleachi|Matthäus|Markus|Lukas|Johannes|'
        'Apostelgeschichte|Römer|1. Korinther|2. Korinther|Galater|Epheser|Philipper|Kolosser|1. Thessalonicher|'
        '2. Thessalonicher|1. Timotheus|2. Timotheus|Titus|Philemon|Hebräer|Jakobus|1. Petrus|2. Petrus|1. Johannes|'
        '2. Johannes|3. Johannes|Judas|Offenbarung',
    short:
        '1. Mo|2. Mo|3. Mo|4. Mo|5. Mo|Jos|Ri|Rut|1. Sam|2. Sam|1. Kön|2. Kön|1. Chr|2. Chr|Esra|Neh|Est|Hiob|Ps|Spr|Pred|'
        'Hld|Jes|Jer|Klgl|Hes|Dan|Hos|Joel|Am|Obd|Jona|Mi|Nah|Hab|Zef|Hag|Sach|Mal|Mt|Mk|Lk|Joh|Apg|Röm|1. Kor|2. Kor|Gal|'
        'Eph|Phil|Kol|1. Thess|2. Thess|1. Tim|2. Tim|Tit|Phlm|Hebr|Jak|1. Petr|2. Petr|1. Joh|2. Joh|3. Joh|Jud|Offb',
  ),
};

/// Every Dutch spelling the app or the server uses, per book in canonical
/// order, without accents, dots and capitals. Mirrors `lib/bookCanon.ts`.
const List<String> _spellings = [
  'genesis',
  'exodus',
  'leviticus',
  'numeri',
  'deuteronomium',
  'jozua',
  'richteren|rechters',
  'ruth',
  '1 samuel',
  '2 samuel',
  '1 koningen',
  '2 koningen',
  '1 kronieken',
  '2 kronieken',
  'ezra',
  'nehemia',
  'esther',
  'job',
  'psalmen|psalm',
  'spreuken',
  'prediker',
  'hooglied',
  'jesaja',
  'jeremia',
  'klaagliederen',
  'ezechiel',
  'daniel',
  'hosea',
  'joel',
  'amos',
  'obadja',
  'jona',
  'micha',
  'nahum',
  'habakuk',
  'zefanja',
  'haggai',
  'zacharia',
  'maleachi',
  'mattheus|matteus',
  'markus|marcus',
  'lukas|lucas',
  'johannes',
  'handelingen',
  'romeinen',
  '1 korinthe|1 korintiers|1 korinthiers|1 corinthiers',
  '2 korinthe|2 korintiers|2 korinthiers|2 corinthiers',
  'galaten',
  'efeziers',
  'filippenzen',
  'kolossenzen|colossenzen',
  '1 thessalonicenzen|1 tessalonicenzen',
  '2 thessalonicenzen|2 tessalonicenzen',
  '1 timotheus',
  '2 timotheus',
  'titus',
  'filemon',
  'hebreeen',
  'jakobus',
  '1 petrus',
  '2 petrus',
  '1 johannes',
  '2 johannes',
  '3 johannes',
  'judas',
  'openbaring',
];

final Map<String, int> _index = {
  for (var i = 0; i < _spellings.length; i++)
    for (final name in _spellings[i].split('|')) name: i,
};

const Map<String, String> _accents = {
  'á': 'a', 'ä': 'a', 'é': 'e', 'è': 'e', 'ë': 'e', 'ê': 'e', 'í': 'i', 'ï': 'i', 'ó': 'o', 'ö': 'o', 'ú': 'u', 'ü': 'u', //
};

int? _bookIndex(String name) {
  final plain = name
      .toLowerCase()
      .replaceAllMapped(RegExp('[áäéèëêíïóöúü]'), (m) => _accents[m[0]]!)
      .replaceAll('.', '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  return _index[plain];
}

const int _psalms = 18;

/// "1 Korinthe" -> "1. Korinther". Unknown names stay as they are.
String bookLabel(String name) {
  final local = _books[appLocale];
  if (local == null) return name;
  final index = _bookIndex(name);
  return index == null ? name : local.names.split('|')[index];
}

/// "Genesis" -> "1. Mo"; [dutch] is the short name the Dutch app shows.
String bookShortLabel(String name, String dutch) {
  final local = _books[appLocale];
  if (local == null) return dutch;
  final index = _bookIndex(name);
  return index == null ? dutch : local.short.split('|')[index];
}

final RegExp _reference = RegExp(r'^(\d?\s*\D+?)(\s+\d[\s\S]*)?$');

/// "Johannes 3:16-18" -> "Johannes 3,16-18". A book name alone works too; any
/// other text is left alone.
String refLabel(String reference) {
  final local = _books[appLocale];
  if (local == null) return reference;
  final match = _reference.firstMatch(reference);
  final index = match == null ? null : _bookIndex(match[1]!);
  if (match == null || index == null) return reference;
  final rest = (match[2] ?? '').replaceAllMapped(RegExp(r'(\d):(\d)'), (m) => '${m[1]}${local.verse}${m[2]}');
  final name = index == _psalms && rest.isNotEmpty ? local.psalm : local.names.split('|')[index];
  return '$name$rest';
}
