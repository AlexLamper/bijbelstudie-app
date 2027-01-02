import 'dart:convert';

import '../../../i18n/content.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/verse_numbering.dart';
import '../../../i18n/i18n.dart';

/// Where an insight comes from.
enum InsightSource {
  original('α', 'leerpad.insights.grondtekst', '', null),
  marginalNotes(
    'KT',
    'leerpad.insights.kanttekeningen',
    'leerpad.insights.uitleg-bij-de-statenvertaling-1637',
    'kanttekeningen',
  ),
  henry(
    'MH',
    'leerpad.insights.matthew-henry',
    'leerpad.insights.engelse-predikant-1662-1714',
    'matthew_henry_nl',
  ),
  calvin(
    'JC',
    'leerpad.insights.johannes-calvijn',
    'leerpad.insights.reformator-in-geneve-1509-1564',
    'calvijn_nl',
  );

  const InsightSource(this.mark, this.nameKey, this.whoKey, this.commentaryId);

  /// The letters on the badge.
  final String mark;
  final String nameKey;
  final String whoKey;
  String get name => tr(nameKey);
  String get who => whoKey.isEmpty ? '' : tr(whoKey);

  /// The commentary the app itself carries; null for the original text.
  final String? commentaryId;

  static InsightSource? _of(Object? id) => switch (id) {
    'gr' => original,
    'kt' => marginalNotes,
    'mh' => henry,
    'cal' => calvin,
    _ => null,
  };
}

/// A small extra at one verse of a lesson: the Greek or Hebrew word behind the
/// translation, or what a commentator says about it.
class Insight {
  const Insight({
    required this.source,
    required this.chapter,
    required this.verse,
    required this.reference,
    required this.text,
    this.quote = '',
    this.words = const [],
    this.original = '',
    this.transliteration = '',
    this.literal = '',
    int? originalVerse,
  }) : originalVerse = originalVerse ?? verse;

  final InsightSource source;
  final int chapter;

  /// Counted as the lesson counts, the way of the Statenvertaling.
  final int verse;
  final String reference;

  /// In plain words: what the commentator says, or what the word shows here.
  final String text;

  /// The commentator's own words.
  final String quote;

  /// How the translations write the word: the Statenvertaling first.
  final List<String> words;
  final String original;
  final String transliteration;
  final String literal;

  /// The number of the verse in the original text, which counts no psalm title.
  final int originalVerse;

  bool get isWord => source == InsightSource.original;
  bool get isHebrew => RegExp('[\u0590-\u05FF]').hasMatch(original);

  /// The badge, with the first letter of the right alphabet.
  String get mark => isWord && isHebrew ? 'א' : source.mark;

  static Insight? fromJson(Map<String, dynamic> j) {
    final source = InsightSource._of(j['s']);
    if (source == null) return null;
    return Insight(
      source: source,
      chapter: (j['c'] as num).toInt(),
      verse: (j['v'] as num).toInt(),
      reference: j['ref'] as String? ?? '',
      text: j['t'] as String? ?? '',
      quote: j['q'] as String? ?? '',
      words: (j['w'] as List?)?.cast<String>() ?? const [],
      original: j['g'] as String? ?? '',
      transliteration: j['tr'] as String? ?? '',
      literal: j['l'] as String? ?? '',
      originalVerse: (j['o'] as num?)?.toInt(),
    );
  }

  /// The verses that hold this in the numbering of the reader's translation.
  List<VersePiece> piecesIn(String versionId, String book) =>
      versePieces(versionId, book, chapter, verse, verse);

  /// Where the word stands in [text], as this translation writes it. Whole
  /// words only; null when this translation chose another word.
  ({int start, int end})? findIn(String text) {
    for (final word in words) {
      final at = RegExp(
        '(?<![\\p{L}\\p{N}])${RegExp.escape(word)}(?![\\p{L}\\p{N}])',
        unicode: true,
        caseSensitive: false,
      ).firstMatch(text);
      if (at != null) return (start: at.start, end: at.end);
    }
    return null;
  }
}

/// The insights of one study by lesson: `assets/leerpad/inzichten/<id>.json`,
/// written by `lessen/bouw_inzicht.py`. Empty for a study without them: a
/// lesson never waits for this or fails on it.
final studyInsightsProvider =
    FutureProvider.family<Map<int, List<Insight>>, String>((ref, id) async {
      // Written and reviewed in Dutch only.
      if (!content.dutchExtras) return const {};
      try {
        final raw = await rootBundle.loadString(
          'assets/leerpad/inzichten/$id.json',
          cache: false,
        );
        final lessons =
            (jsonDecode(raw) as Map<String, dynamic>)['lessons'] as Map;
        return {
          for (final e in lessons.entries)
            int.parse(e.key as String): [
              for (final x in e.value as List)
                ?Insight.fromJson(Map<String, dynamic>.from(x as Map)),
            ],
        };
      } catch (_) {
        return const {};
      }
    });
