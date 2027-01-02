// ignore_for_file: invalid_use_of_visible_for_testing_member
// The choice of language, and German as the first one after Dutch.
//
//   flutter test test_i18n/languages_test.dart
import 'dart:convert';
import 'dart:io';

import 'package:bijbelstudie_mobile/core/config/app_config.dart';
import 'package:bijbelstudie_mobile/core/data/bible_books.dart';
import 'package:bijbelstudie_mobile/features/leerpad/data/leerpad_titles.g.dart';
import 'package:bijbelstudie_mobile/features/leerpad/data/lesson_titles.dart';
import 'package:bijbelstudie_mobile/i18n/content.dart';
import 'package:bijbelstudie_mobile/features/leerpad/domain/verse_numbering.dart';
import 'package:bijbelstudie_mobile/features/learn/data/chapter_query.dart';
import 'package:bijbelstudie_mobile/features/premium/data/paywall_goal.dart';
import 'package:bijbelstudie_mobile/i18n/app_locale.dart';
import 'package:bijbelstudie_mobile/i18n/format.dart';
import 'package:bijbelstudie_mobile/i18n/i18n.dart';
import 'package:bijbelstudie_mobile/i18n/nl.g.dart';
import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, String> _dict(String code) =>
    (jsonDecode(File('assets/i18n/$code.json').readAsStringSync()) as Map).cast<String, String>();

void main() {
  tearDown(() => setLocale(AppLocale.nl));

  group('the language is chosen once', () {
    test('build define, then stored choice, then phone', () {
      expect(chooseLocale(defined: 'de', stored: 'nl', device: 'nl'), AppLocale.de);
      expect(chooseLocale(stored: 'nl', device: 'de'), AppLocale.nl);
      expect(chooseLocale(stored: 'de', device: 'nl'), AppLocale.de);
      expect(chooseLocale(device: 'de_AT'), AppLocale.de);
      expect(chooseLocale(device: 'en_GB'), AppLocale.en);
      expect(chooseLocale(device: 'nl_BE'), AppLocale.nl);
      expect(chooseLocale(device: 'it'), AppLocale.en);
      expect(chooseLocale(), AppLocale.nl);
      expect(chooseLocale(device: 'und'), AppLocale.nl);
    });

    Future<AppLocale> on(String phone, Map<String, Object> stored) async {
      final binding = TestWidgetsFlutterBinding.ensureInitialized();
      binding.platformDispatcher.localeTestValue = Locale(phone);
      addTearDown(binding.platformDispatcher.clearLocaleTestValue);
      SharedPreferences.setMockInitialValues(stored);
      return resolveLocale();
    }

    test('a new installation follows the phone, also the next time', () async {
      expect(await on('de', {}), AppLocale.de);
      (await SharedPreferences.getInstance()).setBool('reader.showInsights', true);
      expect(await resolveLocale(), AppLocale.de);
    });
    test('an installation from before stays Dutch until the reader chooses', () async {
      expect(await on('en', {'reader.fontSize': 'base'}), AppLocale.nl);
      await storeLocale(null);
      expect(await resolveLocale(), AppLocale.en);
      await storeLocale(AppLocale.de);
      expect(await resolveLocale(), AppLocale.de);
    });
  });

  test('Dutch has the values the app always had', () {
    expect(content.brand, 'BijbelStudie');
    expect(content.origin, 'https://www.bijbelstudie.io');
    expect(content.host, 'bijbelstudie.io');
    expect(content.defaultBible, 'statenvertaling');
    expect(content.defaultCommentary, 'kingcomments_nl');
    expect(content.bibles, isNull);
    expect(content.hasCommentaries && content.dutchExtras, isTrue);
    expect(AppConfig.privacyPolicyUrl, 'https://www.bijbelstudie.io/privacybeleid');
    expect(AppConfig.termsOfServiceUrl, 'https://www.bijbelstudie.io/algemene-voorwaarden');
    expect(AppConfig.siteUrl, 'https://www.bijbelstudie.io');
    expect(BibleBooks.chaptersIn('Joël'), 3);
  });

  test('another language has its own server, Bible and chapters', () {
    setLocale(AppLocale.de);
    expect(AppConfig.siteUrl, 'https://de.bibleleap.app');
    expect(content.bible('statenvertaling'), 'luther1912');
    expect(content.bible('kjv'), 'kjv');
    expect(content.commentary('kingcomments_nl'), '');
    expect(BibleBooks.chaptersIn('Joël'), 4);
    expect(BibleBooks.chaptersIn('Maleachi'), 3);
    setLocale(AppLocale.en);
    expect(content.bible(null), 'bsb');
    expect(BibleBooks.chaptersIn('Joël'), 3);
  });

  test('the compiled Dutch is the dictionary', () => expect(nlTexts, _dict('nl')));

  test('a value is never read as a place', () {
    setLocale(AppLocale.de, {'x': '{b} und {a}, {c}'});
    expect(tr('x', {'a': '{b}', 'b': r'$1'}), r'$1 und {b}, {c}');
  });

  test('a translated text has exactly the places of the Dutch one', () {
    final place = RegExp(r'\{\w+\}');
    for (final code in ['de', 'en', 'es', 'pt', 'fr']) {
      expect(_dict(code).keys, unorderedEquals(nlTexts.keys), reason: code);
      _dict(code).forEach((key, text) {
        expect(place.allMatches(text).map((m) => m[0]).toSet(), place.allMatches(nlTexts[key]!).map((m) => m[0]).toSet(),
            reason: '$code $key');
      });
    }
  });

  test('English books, dates and lessons', () {
    setLocale(AppLocale.en, _dict('en'));
    expect(BibleBooks.all.map(bookLabel).toSet(), hasLength(66));
    expect(refLabel('Psalmen 23:1'), 'Psalm 23:1');
    expect(refLabel('1 Korinthe 13:4'), '1 Corinthians 13:4');
    expect(weekdayDayMonth(DateTime(2026, 3, 5)), 'Thursday, March 5');
    for (final code in ['de', 'en']) {
      setLocale(code == 'de' ? AppLocale.de : AppLocale.en);
      expect(lessonTitles.keys, leerpadTitles.keys);
      expect(lessonTitles['boek-ruth']![1], isNot(leerpadTitles['boek-ruth']![1]));
    }
  });

  test('es: own server, Bible, books and lessons', () {
    setLocale(AppLocale.es, _dict('es'));
    expect(chooseLocale(device: 'es_ES'), AppLocale.es);
    expect(AppConfig.siteUrl, 'https://es.bibleleap.app');
    expect(content.bible('statenvertaling'), 'rv1909');
    expect(BibleBooks.chaptersIn('Joël'), 3);
    expect(BibleBooks.all.map(bookLabel).toSet(), hasLength(66));
    for (final book in BibleBooks.all) {
      final once = refLabel('$book 3:16');
      expect(refLabel(once), once);
      expect(chaptersFor('${bookLabel(book)} 1', limit: 66).map((c) => c.book), contains(book));
    }
    expect(refLabel('Johannes 3:16'), 'Juan 3:16');
    expect(refLabel('Psalmen 23:1'), 'Salmo 23:1');
    expect(lessonTitles.keys, leerpadTitles.keys);
    expect(versePieces('rv1909', 'Psalmen', 51, 3, 3).single.from, 1);
  });

  test('pt: own server, Bible, books and lessons', () {
    setLocale(AppLocale.pt, _dict('pt'));
    expect(chooseLocale(device: 'pt_BR'), AppLocale.pt);
    expect(AppConfig.siteUrl, 'https://pt.bibleleap.app');
    expect(content.bible('statenvertaling'), 'blivre');
    expect(BibleBooks.chaptersIn('Joël'), 3);
    expect(BibleBooks.all.map(bookLabel).toSet(), hasLength(66));
    for (final book in BibleBooks.all) {
      final once = refLabel('$book 3:16');
      expect(refLabel(once), once);
      expect(chaptersFor('${bookLabel(book)} 1', limit: 66).map((c) => c.book), contains(book));
    }
    expect(refLabel('Johannes 3:16'), 'João 3:16');
    expect(refLabel('Psalmen 23:1'), 'Salmo 23:1');
    expect(lessonTitles.keys, leerpadTitles.keys);
    expect(versePieces('blivre', 'Psalmen', 51, 3, 3).single.from, 1);
  });

  test('fr: own server, Bible, books and lessons', () {
    setLocale(AppLocale.fr, _dict('fr'));
    expect(chooseLocale(device: 'fr_FR'), AppLocale.fr);
    expect(AppConfig.siteUrl, 'https://fr.bibleleap.app');
    expect(content.bible('statenvertaling'), 'lsg1910');
    expect(BibleBooks.chaptersIn('Joël'), 3);
    expect(BibleBooks.all.map(bookLabel).toSet(), hasLength(66));
    for (final book in BibleBooks.all) {
      final once = refLabel('$book 3:16');
      expect(refLabel(once), once);
      expect(chaptersFor('${bookLabel(book)} 1', limit: 66).map((c) => c.book), contains(book));
    }
    expect(refLabel('Johannes 3:16'), 'Jean 3.16');
    expect(refLabel('Psalmen 23:1'), 'Psaume 23.1');
    expect(lessonTitles.keys, leerpadTitles.keys);
    expect(versePieces('lsg1910', 'Psalmen', 51, 3, 3).single.from, 1);
  });

  group('German', () {
    setUp(() => setLocale(AppLocale.de, _dict('de')));

    test('all 66 books have a name of their own', () {
      final names = BibleBooks.all.map(bookLabel).toList();
      expect(names.toSet(), hasLength(66));
      expect(names.first, '1. Mose');
      expect(names.last, 'Offenbarung');
      expect(bookLabel('Handelingen'), 'Apostelgeschichte');
      expect(bookLabel('Filémon'), 'Philemon');
      expect(bookLabel('Tobit'), 'Tobit');
    });

    test('references follow the website', () {
      expect(refLabel('Johannes 3:16-18'), 'Johannes 3,16-18');
      expect(refLabel('1 Korinthe 13:4'), '1. Korinther 13,4');
      expect(refLabel('Psalmen 23:1'), 'Psalm 23,1');
      expect(refLabel('Psalmen'), 'Psalmen');
      expect(refLabel('2 Corinthiërs 5'), '2. Korinther 5');
      expect(refLabel('Mattheüs 5:1-7:29'), 'Matthäus 5,1-7,29');
      expect(refLabel('Geen boek 3:4'), 'Geen boek 3:4');
      for (final book in BibleBooks.all) {
        final once = refLabel('$book 3:16');
        expect(refLabel(once), once);
      }
    });

    test('dates and numbers', () {
      final d = DateTime(2026, 3, 5);
      expect(dayMonth(d), '5. März');
      expect(weekdayDayMonth(d), 'Donnerstag, 5. März');
      expect(localDecimal('1.5'), '1,5');
    });

    test('a book is found by its German and its Dutch name', () {
      expect(chaptersFor('offenb 7').first.chapter, 7);
      expect(chaptersFor('offenb 7').first.position, chaptersFor('openb 7').first.position);
    });

    test('enums follow the language, and what is missing is Dutch', () {
      expect(tr('learn.learn_sheets.verder'), 'Weiter');
      setLocale(AppLocale.de);
      expect(StudyGoal.theology.label, 'Dieper de theologie in');
    });
  });
}
