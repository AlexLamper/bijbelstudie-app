/// The interface text, in the one language this run of the app speaks.
///
/// `tr` is a plain function, so it works in widgets, in repositories and in
/// fields at the top of a file. That holds because [initI18n] runs once, before
/// anything else in `main`, and the language does not change after it. Dutch is
/// compiled in (`nl.g.dart`, written from `assets/i18n/nl.json`): a Dutch reader
/// waits for no file and cannot end up with a key on the screen.
///
/// Never write `tr` into a `const`, a default value or an enum argument. For an
/// enum: keep the key in a field that ends in `Key` and translate in a getter.
///
/// docs/i18n/STAND.md says how to add text and languages.
library;

import 'dart:convert';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/services.dart' show rootBundle;

import 'app_locale.dart';
import 'books.dart';
import 'nl.g.dart';
import 'places.dart';

export 'app_locale.dart' show AppLocale;
export 'books.dart' show bookKey, bookLabel, refLabel;
export 'places.dart' show placeLabel;

AppLocale _locale = AppLocale.nl;
Map<String, String> _texts = const {};

/// The language of this run.
AppLocale get appLocale => _locale;

Future<void> initI18n() async {
  final locale = await resolveLocale();
  if (locale == AppLocale.nl) return;
  try {
    final json = jsonDecode(await rootBundle.loadString('assets/i18n/${locale.code}.json')) as Map;
    setLocale(locale, json.cast<String, String>());
    await loadPlaceNames(locale.code);
  } catch (_) {
    // Without its dictionary a language is no use: stay Dutch altogether.
  }
}

@visibleForTesting
void setLocale(AppLocale locale, [Map<String, String> texts = const {}]) {
  _locale = locale;
  _texts = texts;
}

/// Places in a sentence that hold a Bible book or reference; these get the name
/// the reader knows.
final RegExp _bookPlace = RegExp(r'^(book|bookName|ref|reference|passage)\d*$');
final RegExp _place = RegExp(r'\{(\w+)\}');

/// The text for [key], with `{name}` replaced by `params['name']`.
String tr(String key, [Map<String, Object?>? params]) {
  final text = _texts[key] ?? nlTexts[key] ?? key;
  if (params == null) return text;
  return text.replaceAllMapped(_place, (match) {
    final name = match[1]!;
    if (!params.containsKey(name)) return match[0]!;
    final value = '${params[name]}';
    return _bookPlace.hasMatch(name) ? refLabel(value) : value;
  });
}

/// For a field that holds a key in the app's own constants and plain text from
/// elsewhere (a lesson file): translates the one and hands back the other.
String trOrText(String keyOrText) => nlTexts.containsKey(keyOrText) ? tr(keyOrText) : keyOrText;
