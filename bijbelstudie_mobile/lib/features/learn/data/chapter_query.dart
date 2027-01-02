import '../../../core/data/bible_books.dart';
import '../../leerpad/data/lesson_titles.dart';
import '../../../i18n/i18n.dart';

/// One chapter of the Bible as something to study, by its place in the canon.
class StudyChapter {
  const StudyChapter(this.position, this.chapter);

  /// Of the book in [BibleBooks.all], from 0.
  final int position;
  final int chapter;

  String get book => BibleBooks.all[position];

  /// "Psalm 23" rather than "Psalmen 23".
  String get reference => '${book == 'Psalmen' ? 'Psalm' : book} $chapter';

  /// What the lesson of this chapter is called; empty when it has none.
  String get title => lessonTitles[studyIdAt(position)]?[chapter] ?? '';

  @override
  bool operator ==(Object other) =>
      other is StudyChapter &&
      other.position == position &&
      other.chapter == chapter;

  @override
  int get hashCode => Object.hash(position, chapter);
}

final List<String> _studyIds = lessonTitles.keys.toList(growable: false);

/// The study of the book at [position]: the lessons are written in the order
/// of the canon, one study a book.
String studyIdAt(int position) => _studyIds[position];

/// Lower case and without accents, so "mattheus" finds Mattheüs.
String plainText(String s) => s
    .toLowerCase()
    .replaceAll(RegExp('[ëéèê]'), 'e')
    .replaceAll(RegExp('[ïí]'), 'i')
    .replaceAll(RegExp('[üú]'), 'u')
    .replaceAll(RegExp('[öó]'), 'o')
    // Spanish, Portuguese and French book names.
    .replaceAll(RegExp('[áàâã]'), 'a')
    .replaceAll('ç', 'c')
    .replaceAll('î', 'i')
    .replaceAll(RegExp('[ôõ]'), 'o');

/// A book and a chapter in a search: "openbaring 7", "openb 7", "1 kor 13".
/// Every book that fits the name and has the chapter, in canonical order but
/// with an exact name first; at most [limit]. Empty for anything else.
List<StudyChapter> chaptersFor(String query, {int limit = 3}) {
  final match = RegExp(
    r'^(.*?[a-z])\.?\s*(\d{1,3})$',
  ).firstMatch(plainText(query.trim()));
  if (match == null) return const [];
  final name = match.group(1)!.replaceAll(RegExp(r'\s+'), ' ');
  final chapter = int.parse(match.group(2)!);
  final known = BibleBooks.all.indexOf(
    BibleBooks.resolveInList(name, BibleBooks.all) ?? '',
  );
  final fits = <int>[
    if (known >= 0) known,
    for (final (i, book) in BibleBooks.all.indexed)
      if (i != known && (plainText(book).startsWith(name) || plainText(bookLabel(book)).startsWith(name))) i,
  ];
  return [
    for (final i in fits)
      if (chapter >= 1 && chapter <= BibleBooks.chaptersIn(BibleBooks.all[i]))
        StudyChapter(i, chapter),
  ].take(limit).toList(growable: false);
}
