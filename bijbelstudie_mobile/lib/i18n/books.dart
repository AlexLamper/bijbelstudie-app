/// How a Bible book is shown to the reader. The rules are those of
/// `lib/i18n/books.ts` on the website; edit both.
///
/// The Dutch book name is the key everywhere: in the database, in routes, in the
/// API and in the Bible texts. It stays the key. Only on its way to the screen
/// does it pass through here. In Dutch these functions hand back exactly what
/// they were given.
library;

import '../core/data/bible_books.dart';
import 'i18n.dart';

class _Books {
  const _Books({required this.names, required this.psalm, required this.verse});

  /// The 66 names in canonical order.
  final String names;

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
  ),
  AppLocale.en: _Books(
    verse: ':',
    psalm: 'Psalm',
    names:
        'Genesis|Exodus|Leviticus|Numbers|Deuteronomy|Joshua|Judges|Ruth|1 Samuel|2 Samuel|1 Kings|2 Kings|1 Chronicles|'
        '2 Chronicles|Ezra|Nehemiah|Esther|Job|Psalms|Proverbs|Ecclesiastes|Song of Songs|Isaiah|Jeremiah|Lamentations|'
        'Ezekiel|Daniel|Hosea|Joel|Amos|Obadiah|Jonah|Micah|Nahum|Habakkuk|Zephaniah|Haggai|Zechariah|Malachi|Matthew|'
        'Mark|Luke|John|Acts|Romans|1 Corinthians|2 Corinthians|Galatians|Ephesians|Philippians|Colossians|'
        '1 Thessalonians|2 Thessalonians|1 Timothy|2 Timothy|Titus|Philemon|Hebrews|James|1 Peter|2 Peter|1 John|2 John|'
        '3 John|Jude|Revelation',
  ),
  AppLocale.es: _Books(
    verse: ':',
    psalm: 'Salmo',
    names:
        'Génesis|Éxodo|Levítico|Números|Deuteronomio|Josué|Jueces|Rut|1 Samuel|2 Samuel|1 Reyes|2 Reyes|1 Crónicas|2 Crónicas|Esdras|Nehemías|Ester|Job|Salmos|Proverbios|Eclesiastés|Cantares|Isaías|Jeremías|Lamentaciones|Ezequiel|Daniel|Oseas|Joel|Amós|Abdías|Jonás|Miqueas|Nahúm|Habacuc|Sofonías|Hageo|Zacarías|Malaquías|Mateo|Marcos|Lucas|Juan|Hechos|Romanos|1 Corintios|2 Corintios|Gálatas|Efesios|Filipenses|Colosenses|1 Tesalonicenses|2 Tesalonicenses|1 Timoteo|2 Timoteo|Tito|Filemón|Hebreos|Santiago|1 Pedro|2 Pedro|1 Juan|2 Juan|3 Juan|Judas|Apocalipsis',
  ),
  AppLocale.pt: _Books(
    verse: ':',
    psalm: 'Salmo',
    names:
        'Gênesis|Êxodo|Levítico|Números|Deuteronômio|Josué|Juízes|Rute|1 Samuel|2 Samuel|1 Reis|2 Reis|1 Crônicas|2 Crônicas|Esdras|Neemias|Ester|Jó|Salmos|Provérbios|Eclesiastes|Cânticos|Isaías|Jeremias|Lamentações|Ezequiel|Daniel|Oseias|Joel|Amós|Obadias|Jonas|Miqueias|Naum|Habacuque|Sofonias|Ageu|Zacarias|Malaquias|Mateus|Marcos|Lucas|João|Atos|Romanos|1 Coríntios|2 Coríntios|Gálatas|Efésios|Filipenses|Colossenses|1 Tessalonicenses|2 Tessalonicenses|1 Timóteo|2 Timóteo|Tito|Filemom|Hebreus|Tiago|1 Pedro|2 Pedro|1 João|2 João|3 João|Judas|Apocalipse',
  ),
  AppLocale.fr: _Books(
    verse: '.',
    psalm: 'Psaume',
    names:
        'Genèse|Exode|Lévitique|Nombres|Deutéronome|Josué|Juges|Ruth|1 Samuel|2 Samuel|1 Rois|2 Rois|1 Chroniques|2 Chroniques|Esdras|Néhémie|Esther|Job|Psaumes|Proverbes|Ecclésiaste|Cantique des cantiques|Ésaïe|Jérémie|Lamentations|Ézéchiel|Daniel|Osée|Joël|Amos|Abdias|Jonas|Michée|Nahum|Habacuc|Sophonie|Aggée|Zacharie|Malachie|Matthieu|Marc|Luc|Jean|Actes|Romains|1 Corinthiens|2 Corinthiens|Galates|Éphésiens|Philippiens|Colossiens|1 Thessaloniciens|2 Thessaloniciens|1 Timothée|2 Timothée|Tite|Philémon|Hébreux|Jacques|1 Pierre|2 Pierre|1 Jean|2 Jean|3 Jean|Jude|Apocalypse',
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

String _plain(String name) => name
      .toLowerCase()
      .replaceAllMapped(RegExp('[áäéèëêíïóöúü]'), (m) => _accents[m[0]]!)
      .replaceAll('.', '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

/// The canon's place of [name], in any spelling the app knows.
int? _bookIndex(String name) => _index[_plain(name)] ?? _index[_plain(BibleBooks.toCanonical(name))];

const int _psalms = 18;

/// "1 Korinthe" -> "1. Korinther". Unknown names stay as they are.
String bookLabel(String name) {
  final local = _books[appLocale];
  if (local == null) return name;
  final index = _bookIndex(name);
  return index == null ? name : local.names.split('|')[index];
}

final RegExp _reference = RegExp(r'^(\d?\s*\D+?)(\s+\d[\s\S]*)?$');

/// The Dutch key of a name the server already put in the reader's language
/// ("1. Mose" -> "Genesis"), for a study title that has to be matched with the
/// canon. Any other name, and every name in Dutch, comes back as it is.
String bookKey(String name) {
  final local = _books[appLocale];
  if (local == null) return name;
  final index = local.names.split('|').indexOf(name);
  return index < 0 ? name : BibleBooks.all[index];
}

/// The lesson data joins two passages of one reference with a Dutch "en".
final RegExp _and = RegExp(r'(?<=\d) en (?=\d)');

/// "Johannes 3:16-18" -> "Johannes 3,16-18". A book name alone works too; any
/// other text is left alone.
String refLabel(String reference) {
  final local = _books[appLocale];
  if (local == null) return reference;
  final text = reference.replaceAll(_and, tr('leerpad.verse_numbering.en'));
  final match = _reference.firstMatch(text);
  final index = match == null ? null : _bookIndex(match[1]!);
  if (match == null || index == null) return text;
  final rest = (match[2] ?? '').replaceAllMapped(RegExp(r'(\d):(\d)'), (m) => '${m[1]}${local.verse}${m[2]}');
  final name = index == _psalms && rest.isNotEmpty ? local.psalm : local.names.split('|')[index];
  return '$name$rest';
}
