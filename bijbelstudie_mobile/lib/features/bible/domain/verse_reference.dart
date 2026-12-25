import '../../../core/data/bible_books.dart';

/// A place in the Bible as a study or quiz writes it: "Markus 1:4-8",
/// "Psalm 23", "1 Korintiërs 13:4 - Liefde".
class VerseReference {
  const VerseReference(this.book, this.chapter, this.verse);

  final String book;
  final int chapter;

  /// The first verse named, or null for a whole chapter.
  final int? verse;

  /// Null when [text] does not start with a known book and a chapter: a link
  /// to a book the reader cannot open is worse than no link.
  static VerseReference? parse(String? text) {
    final match = RegExp(
      r'^\s*(\d?\s*[^\d:]+?)\s*(\d{1,3})(?:\s*:\s*(\d{1,3}))?(?!\d)',
    ).firstMatch(text ?? '');
    if (match == null) return null;
    final written = match.group(1)!.replaceAll(RegExp(r'\s+'), ' ');
    final book = BibleBooks.resolveInList(written, BibleBooks.all);
    if (book == null) return null;
    var chapter = int.parse(match.group(2)!);
    var verse = int.tryParse(match.group(3) ?? '');
    // "Judas 4" counts verses: a one-chapter book has no other chapter to name.
    if (verse == null && BibleBooks.chapterCounts[book] == 1 && chapter > 1) {
      verse = chapter;
      chapter = 1;
    }
    return VerseReference(book, chapter, verse);
  }
}
