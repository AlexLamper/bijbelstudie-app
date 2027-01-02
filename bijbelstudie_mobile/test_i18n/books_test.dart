// ignore_for_file: invalid_use_of_visible_for_testing_member
// Book names and references that reach the app in Dutch (API, lesson data)
// must be shown in the reader's language.
//
//   flutter test test_i18n/books_test.dart
import 'dart:convert';
import 'dart:io';

import 'package:bijbelstudie_mobile/core/data/bible_books.dart';
import 'package:bijbelstudie_mobile/features/bible/domain/copy_policy.dart';
import 'package:bijbelstudie_mobile/i18n/i18n.dart';
import 'package:flutter_test/flutter_test.dart';

const _others = [AppLocale.de, AppLocale.en, AppLocale.es, AppLocale.pt, AppLocale.fr];

/// The spellings the daily verse feed uses besides [BibleBooks.all].
const _feed = {'1 Corinthiërs': '1 Korinthe', '2 Corinthiër': '2 Korinthe', 'Colossenzen': 'Kolossenzen'};

void _use(AppLocale locale) => setLocale(
  locale,
  locale == AppLocale.nl
      ? const {}
      : (jsonDecode(File('assets/i18n/${locale.code}.json').readAsStringSync()) as Map).cast<String, String>(),
);

/// Every `ref` and `book` in the lessons of one language.
Iterable<String> _lessonRefs(String code) sync* {
  final found = <String>{};
  void walk(Object? node) {
    if (node is Map) {
      for (final entry in node.entries) {
        if ((entry.key == 'ref' || entry.key == 'book') && entry.value is String) found.add(entry.value as String);
        walk(entry.value);
      }
    } else if (node is List) {
      node.forEach(walk);
    }
  }

  for (final file in Directory('assets/leerpad/$code').listSync().whereType<File>()) {
    if (file.uri.pathSegments.last.startsWith('boek-')) walk(jsonDecode(file.readAsStringSync()));
  }
  yield* found;
}

void main() {
  tearDown(() => setLocale(AppLocale.nl));

  test('Dutch gets every reference back as it was', () {
    for (final text in ['Jeremia 2:14-19 en 36-37', 'Psalmen 23:1', '2 Corinthiër 5:17']) {
      expect(refLabel(text), text);
      expect(formatVerseForCopy(text: 'x', reference: text), 'x\n\n$text');
    }
    expect(bookKey('Johannes'), 'Johannes');
  });

  test('two passages in one reference lose the Dutch "en"', () {
    _use(AppLocale.en);
    expect(refLabel('Jeremia 2:14-19 en 36-37'), 'Jeremiah 2:14-19 and 36-37');
    _use(AppLocale.de);
    expect(refLabel('Jeremia 2,14-19 en 36-37'), 'Jeremia 2,14-19 und 36-37');
  });

  test('a copied verse and the daily verse spellings are in the language', () {
    _use(AppLocale.en);
    expect(formatVerseForCopy(text: 'x', reference: 'Johannes 3:16'), 'x\n\nJohn 3:16');
    for (final locale in _others) {
      _use(locale);
      for (final entry in _feed.entries) {
        expect(refLabel('${entry.key} 5:17'), refLabel('${entry.value} 5:17'), reason: '${locale.code} ${entry.key}');
      }
    }
  });

  test('a study title in the language leads back to the Dutch key', () {
    for (final locale in _others) {
      _use(locale);
      for (final book in BibleBooks.all) {
        expect(BibleBooks.toCanonical(bookKey(bookLabel(book))), book, reason: '${locale.code} $book');
      }
    }
  });

  test('no lesson reference keeps a Dutch book name or "en"', () {
    for (final locale in _others) {
      _use(locale);
      final names = {for (final book in BibleBooks.all) bookLabel(book), refLabel('Psalmen 1').split(' ').first};
      for (final ref in _lessonRefs(locale.code)) {
        final shown = refLabel(ref);
        expect(names.any((n) => shown == n || shown.startsWith('$n ')), isTrue, reason: '${locale.code}: $ref -> $shown');
        expect(shown, isNot(matches(RegExp(r'\d en \d'))), reason: '${locale.code}: $ref');
      }
    }
  });

  // The native widgets cannot be built here, so their copies of the names are
  // compared with the app's.
  test('the home screen widgets know the same book names', () {
    final kotlin = File('android/app/src/main/kotlin/com/bijbelstudie/app/VerseWidgetProvider.kt').readAsStringSync();
    final swift = File('ios/VerseWidget/VerseWidget.swift').readAsStringSync();
    for (final source in [kotlin, swift]) {
      expect(source, contains('"${BibleBooks.all.join('|')}"'));
      for (final locale in _others) {
        _use(locale);
        final psalm = refLabel('Psalmen 1').split(' ').first;
        final separator = refLabel('Genesis 1:1')[refLabel('Genesis 1:1').length - 2];
        expect(source, contains('"$psalm", "$separator",'), reason: locale.code);
        // The whole entry, so that nothing else can have slipped into it.
        expect(source, contains('"${BibleBooks.all.map(bookLabel).join('|')}"),'), reason: locale.code);
      }
    }
  });
}
