/// What differs per language besides the text: brand, server, Bibles and the
/// parts a language does not have. The rules are those of `lib/i18n/content.ts`
/// and `brand.ts` on the website; edit both. Dutch is not limited anywhere here.
///
/// Never add a Bible or commentary without checking its rights first.
library;

import 'i18n.dart';

class AppContent {
  const AppContent({
    required this.brand,
    required this.origin,
    required this.defaultBible,
    required this.defaultCommentary,
    this.bibles,
    this.hasCommentaries = false,
    this.dutchExtras = false,
    this.chapters = const {},
  });

  final String brand;

  /// The site of this language: API, legal pages and shared links.
  final String origin;

  final String defaultBible;

  /// Empty where there are no commentaries.
  final String defaultCommentary;

  /// Null: everything the server offers.
  final Set<String>? bibles;

  final bool hasCommentaries;

  /// What only exists in Dutch: the library, the social accounts and the
  /// insights at the verses of a lesson.
  final bool dutchExtras;

  /// Books this language's Bible divides into another number of chapters.
  final Map<String, int> chapters;

  bool allowsBible(String id) => bibles?.contains(id.toLowerCase()) ?? true;

  /// [id] when this language has it, else the default.
  String bible(String? id) => id != null && allowsBible(id) ? id : defaultBible;

  /// [id] when this language has commentaries, else the (empty) default.
  String commentary(String? id) => id != null && hasCommentaries ? id : defaultCommentary;

  /// "bijbelstudie.io", "de.bibleleap.app".
  String get host => origin.replaceFirst(RegExp(r'^https://(www\.)?'), '');
}

const Map<AppLocale, AppContent> _content = {
  AppLocale.nl: AppContent(
    brand: 'BijbelStudie',
    origin: 'https://www.bijbelstudie.io',
    defaultBible: 'statenvertaling',
    defaultCommentary: 'kingcomments_nl',
    hasCommentaries: true,
    dutchExtras: true,
  ),
  AppLocale.de: AppContent(
    brand: 'BibleLeap',
    origin: 'https://de.bibleleap.app',
    defaultBible: 'luther1912',
    defaultCommentary: '',
    bibles: {'luther1912', 'kjv', 'web'},
    chapters: {'Joël': 4, 'Maleachi': 3},
  ),
  AppLocale.en: AppContent(
    brand: 'BibleLeap',
    origin: 'https://en.bibleleap.app',
    defaultBible: 'bsb',
    defaultCommentary: '',
    bibles: {'bsb', 'kjv', 'web'},
  ),
  AppLocale.es: AppContent(
    brand: 'BibleLeap',
    origin: 'https://es.bibleleap.app',
    defaultBible: 'rv1909',
    defaultCommentary: '',
    bibles: {'rv1909', 'kjv', 'web'},
  ),
  AppLocale.pt: AppContent(
    brand: 'BibleLeap',
    origin: 'https://pt.bibleleap.app',
    defaultBible: 'blivre',
    defaultCommentary: '',
    bibles: {'blivre', 'kjv', 'web'},
  ),
  AppLocale.fr: AppContent(
    brand: 'BibleLeap',
    origin: 'https://fr.bibleleap.app',
    defaultBible: 'lsg1910',
    defaultCommentary: '',
    bibles: {'lsg1910', 'kjv', 'web'},
  ),
};

/// The content of this run's language.
AppContent get content => _content[appLocale]!;
