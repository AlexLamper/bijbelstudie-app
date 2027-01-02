import '../../../core/data/text_format.dart';
import 'copy_policy.dart';
import '../../../i18n/i18n.dart';

// Shapes confirmed against the running backend (GET /api/v1/...), not
// inferred from route names.

class BibleSource {
  const BibleSource({
    required this.id,
    required this.name,
    required this.language,
    required this.attribution,
  });

  final String id;
  final String name;
  final String language;
  final String attribution;

  factory BibleSource.fromJson(Map<String, dynamic> json) {
    return BibleSource(
      id: json['id'] as String,
      name: json['name'] as String? ?? json['id'] as String,
      language: json['language'] as String? ?? 'nl',
      attribution: normaliseDashes(json['attribution'] as String? ?? ''),
    );
  }

  String get languageLabel {
    switch (language) {
      case 'nl':
        return tr('bible.bible_models.nederlands');
      case 'en':
        return tr('bible.bible_models.engels');
      case 'de':
        return tr('bible.bible_models.duits');
      default:
        return language.toUpperCase();
    }
  }
}

class Verse {
  const Verse({required this.number, required this.text});

  final int number;
  final String text;

  factory Verse.fromJson(Map<String, dynamic> json) {
    return Verse(number: (json['n'] as num).toInt(), text: json['t'] as String? ?? '');
  }
}

class ChapterContent {
  const ChapterContent({
    required this.sourceId,
    required this.book,
    required this.chapter,
    required this.verses,
    required this.attribution,
    this.locked = false,
    this.fromCache = false,
    bool? copyRestricted,
  }) : _copyRestricted = copyRestricted;

  final String sourceId;
  final String book;
  final int chapter;
  final List<Verse> verses;
  final String attribution;

  /// True when the server withheld part of this chapter behind Pro.
  ///
  /// Decided server-side and simply reported here: the withheld text is not in
  /// the payload, so the client has nothing to measure and no way to reach it.
  final bool locked;

  /// True when the reader is showing text that came off disk with no network.
  final bool fromCache;

  /// What the server said about copying this translation, when it said
  /// anything. Null for a chapter cached before the field existed, and for the
  /// commentary and grondtekst envelopes that share this shape.
  final bool? _copyRestricted;

  /// True when this translation's text may not be copied or shared in bulk.
  ///
  /// The server's answer wins; the id list in `copy_policy.dart` is the
  /// fallback, so a chapter that came off disk from an older build is still
  /// treated correctly. See that file for the whole policy.
  bool get copyRestricted => _copyRestricted ?? isCopyRestricted(sourceId);

  factory ChapterContent.fromJson(Map<String, dynamic> json, {bool fromCache = false}) {
    return ChapterContent(
      sourceId: json['id'] as String? ?? '',
      book: json['book'] as String? ?? '',
      chapter: (json['chapter'] as num?)?.toInt() ?? 0,
      verses: (json['verses'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(Verse.fromJson)
          .toList(),
      attribution: normaliseDashes(json['attribution'] as String? ?? ''),
      locked: json['locked'] as bool? ?? false,
      fromCache: fromCache,
      copyRestricted: json['copyRestricted'] as bool?,
    );
  }

  String get reference => '$book $chapter';

  /// Plain text for the share sheet, with verse numbers inline.
  ///
  /// Null when this would hand out more of a copy-restricted translation than
  /// [maxCopyVerses] verses - a whole chapter, usually. Nullable rather than
  /// clamped or thrown: the caller has something honest to do with it (share
  /// the reference and a link instead of the words), and a null cannot be
  /// ignored by accident the way a silently shortened string could.
  String? shareText({Iterable<int>? onlyVerses}) {
    final wanted = onlyVerses?.toSet();
    final selected = wanted == null
        ? verses
        : verses.where((v) => wanted.contains(v.number)).toList();
    if (copyRestricted && selected.length > maxCopyVerses) return null;
    final body = selected.map((v) => '${v.number} ${v.text}').join('\n');
    return '$body\n\n${refLabel(reference)} - $attribution';
  }
}

class OriginalWord {
  const OriginalWord({
    required this.original,
    required this.transliteration,
    required this.gloss,
    required this.strongs,
  });

  final String original;
  final String transliteration;
  final String gloss;
  final String strongs;

  factory OriginalWord.fromJson(Map<String, dynamic> json) {
    return OriginalWord(
      original: json['h'] as String? ?? '',
      transliteration: json['t'] as String? ?? '',
      gloss: json['e'] as String? ?? '',
      strongs: json['s'] as String? ?? '',
    );
  }
}

class OriginalVerse {
  const OriginalVerse({required this.number, required this.words});

  final int number;
  final List<OriginalWord> words;

  factory OriginalVerse.fromJson(Map<String, dynamic> json) {
    return OriginalVerse(
      number: (json['n'] as num).toInt(),
      words: (json['words'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(OriginalWord.fromJson)
          .toList(),
    );
  }
}

class OriginalChapter {
  OriginalChapter({
    required this.book,
    required this.chapter,
    required this.verses,
    required this.attribution,
    this.locked = false,
    int? totalVerses,
  }) : totalVerses = totalVerses ?? verses.length;

  final String book;
  final int chapter;
  final List<OriginalVerse> verses;

  /// CC BY 4.0 requires this to be visible wherever the words are shown,
  /// including in the free preview.
  final String attribution;

  /// True when the server withheld part of this chapter behind Pro.
  ///
  /// Decided server-side and simply reported here, matching
  /// [ChapterContent.locked].
  final bool locked;

  /// Verses in the full chapter. Equal to `verses.length` unless [locked] is
  /// true, in which case the server withheld the rest of the chapter and this
  /// is what tells the client how much more there is.
  final int totalVerses;

  factory OriginalChapter.fromJson(Map<String, dynamic> json) {
    final verses = (json['verses'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(OriginalVerse.fromJson)
        .toList();
    return OriginalChapter(
      book: json['book'] as String? ?? '',
      chapter: (json['chapter'] as num?)?.toInt() ?? 0,
      verses: verses,
      attribution: normaliseDashes(json['attribution'] as String? ?? ''),
      locked: json['locked'] as bool? ?? false,
      totalVerses: (json['totalVerses'] as num?)?.toInt() ?? verses.length,
    );
  }
}

class SearchHit {
  const SearchHit({
    required this.book,
    required this.chapter,
    required this.verse,
    required this.text,
  });

  final String book;
  final int chapter;
  final int verse;
  final String text;

  factory SearchHit.fromJson(Map<String, dynamic> json) {
    return SearchHit(
      book: json['book'] as String? ?? '',
      chapter: (json['chapter'] as num?)?.toInt() ?? 0,
      verse: (json['verse'] as num?)?.toInt() ?? 0,
      text: json['text'] as String? ?? '',
    );
  }

  String get reference => '$book $chapter:$verse';
}

class SearchResults {
  const SearchResults({required this.hits, required this.truncated});

  final List<SearchHit> hits;

  /// The server stopped early - either the hit cap or its wall-clock budget.
  final bool truncated;

  factory SearchResults.fromJson(Map<String, dynamic> json) {
    return SearchResults(
      hits: (json['hits'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(SearchHit.fromJson)
          .toList(),
      truncated: json['truncated'] as bool? ?? false,
    );
  }
}

/// Raised when the server refuses a source for licensing reasons (HTTP 451).
class ContentNotLicensedException implements Exception {
  const ContentNotLicensedException(this.sourceId);

  final String sourceId;

  @override
  String toString() =>
      tr('bible.bible_models.deze-bron-is-niet-beschikbaar-in');
}
