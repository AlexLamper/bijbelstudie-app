// ignore_for_file: invalid_use_of_visible_for_testing_member
// The choice of language, and German as the first one after Dutch.
//
//   flutter test test_i18n/languages_test.dart
import 'dart:convert';
import 'dart:io';

import 'package:bijbelstudie_mobile/core/data/bible_books.dart';
import 'package:bijbelstudie_mobile/features/learn/data/chapter_query.dart';
import 'package:bijbelstudie_mobile/features/premium/data/paywall_goal.dart';
import 'package:bijbelstudie_mobile/i18n/app_locale.dart';
import 'package:bijbelstudie_mobile/i18n/format.dart';
import 'package:bijbelstudie_mobile/i18n/i18n.dart';
import 'package:bijbelstudie_mobile/i18n/nl.g.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, String> _dict(String code) =>
    (jsonDecode(File('assets/i18n/$code.json').readAsStringSync()) as Map).cast<String, String>();

void main() {
  tearDown(() => setLocale(AppLocale.nl));

  group('the language is chosen once', () {
    const all = {AppLocale.nl, AppLocale.de};
    test('a German phone with a German stored choice still gets Dutch today', () {
      expect(enabledLocales, {AppLocale.nl});
      expect(chooseLocale(stored: 'de', device: 'de'), AppLocale.nl);
    });
    test('build define, then stored choice, then phone, then Dutch', () {
      expect(chooseLocale(defined: 'de', stored: 'nl', device: 'nl'), AppLocale.de);
      expect(chooseLocale(stored: 'nl', device: 'de', enabled: all), AppLocale.nl);
      expect(chooseLocale(stored: 'de', device: 'nl', enabled: all), AppLocale.de);
      expect(chooseLocale(device: 'de_AT', enabled: all), AppLocale.de);
      expect(chooseLocale(device: 'fr', enabled: all), AppLocale.nl);
      expect(chooseLocale(defined: 'xx', enabled: all), AppLocale.nl);
    });
    test('initI18n leaves an ordinary build Dutch', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({localePrefsKey: 'de'});
      await initI18n();
      expect(appLocale, AppLocale.nl);
      expect(tr('format.month.1'), 'januari');
    });
  });

  test('the compiled Dutch is the dictionary', () => expect(nlTexts, _dict('nl')));

  test('a value is never read as a place', () {
    setLocale(AppLocale.de, {'x': '{b} und {a}, {c}'});
    expect(tr('x', {'a': '{b}', 'b': r'$1'}), r'$1 und {b}, {c}');
  });

  test('a German text has exactly the places of the Dutch one', () {
    final place = RegExp(r'\{\w+\}');
    _dict('de').forEach((key, text) {
      expect(nlTexts, contains(key));
      expect(place.allMatches(text).map((m) => m[0]).toSet(), place.allMatches(nlTexts[key]!).map((m) => m[0]).toSet(),
          reason: key);
    });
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
