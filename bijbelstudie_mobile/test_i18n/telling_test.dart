// ignore_for_file: invalid_use_of_visible_for_testing_member
// The verse numbers of the own Bible of each language. The expected numbers are
// what lib/leerpad/verseNumbering.ts on the website gives.
//
//   flutter test test_i18n/telling_test.dart
import 'package:bijbelstudie_mobile/features/leerpad/domain/leerpad_models.dart';
import 'package:bijbelstudie_mobile/features/leerpad/domain/verse_numbering.dart';
import 'package:bijbelstudie_mobile/i18n/content.dart';
import 'package:bijbelstudie_mobile/i18n/i18n.dart';
import 'package:flutter_test/flutter_test.dart';

const _own = ['luther1912', 'bsb', 'rv1909', 'blivre', 'lsg1910'];

String _at(String bible, String book, int chapter, int from, [int? to]) => [
  for (final p in versePieces(bible, book, chapter, from, to ?? from))
    '${p.chapter}:${p.from}${p.from == p.to ? '' : '-${p.to}'}',
].join(' ');

void main() {
  tearDown(() => setLocale(AppLocale.nl));

  test('every other language has a table for its own Bible', () {
    for (final locale in AppLocale.values) {
      setLocale(locale);
      expect(_own.contains(content.defaultBible), locale != AppLocale.nl);
    }
  });

  test('Joël', () {
    expect(_at('luther1912', 'Joël', 2, 28, 32), '3:1-5');
    expect(_at('luther1912', 'Joël', 3, 1), '4:1');
    for (final bible in ['bsb', 'rv1909', 'blivre', 'lsg1910', 'kjv']) {
      expect(_at(bible, 'Joël', 2, 28, 32), '2:28-32', reason: bible);
      expect(_at(bible, 'Joël', 3, 1), '3:1', reason: bible);
    }
  });

  test('Maleachi', () {
    expect(_at('luther1912', 'Maleachi', 4, 1, 6), '3:19-24');
    for (final bible in ['bsb', 'rv1909', 'blivre', 'lsg1910']) {
      expect(_at(bible, 'Maleachi', 4, 1, 6), '4:1-6', reason: bible);
    }
  });

  test('Job 39-41', () {
    for (final bible in ['luther1912', 'bsb', 'blivre', 'lsg1910', 'kjv']) {
      expect(_at(bible, 'Job', 39, 1, 5), '38:39-41 39:1-2', reason: bible);
      expect(_at(bible, 'Job', 39, 34), '40:1', reason: bible);
    }
    for (final bible in ['bsb', 'blivre', 'lsg1910', 'kjv']) {
      expect(_at(bible, 'Job', 40, 20), '41:1', reason: bible);
      expect(_at(bible, 'Job', 41, 1), '41:10', reason: bible);
    }
    // Luther 1912 and Reina-Valera 1909 cut these chapters their own way.
    expect(_at('luther1912', 'Job', 40, 20), '40:25');
    expect(_at('luther1912', 'Job', 41, 1), '41:2');
    expect(_at('rv1909', 'Job', 39, 1, 5), '39:1-5');
    expect(_at('rv1909', 'Job', 40, 20), '41:1');
  });

  test('Psalms: Luther counts the title, the others do not', () {
    expect(_at('luther1912', 'Psalmen', 51, 3, 4), '51:3-4');
    for (final bible in ['bsb', 'rv1909', 'blivre', 'lsg1910']) {
      expect(_at(bible, 'Psalmen', 3, 2), '3:1', reason: bible);
      expect(_at(bible, 'Psalmen', 23, 1, 6), '23:1-6', reason: bible);
      expect(_at(bible, 'Psalmen', 51, 3, 4), '51:1-2', reason: bible);
      expect(_at(bible, 'Psalmen', 13, 5, 6), '13:4-6', reason: bible);
    }
  });

  test('scene references', () {
    expect(ownRef('bsb', 'Psalm 51:5-8, 12', 'Psalmen'), 'Psalm 51:3-6, 10');
    expect(ownRef('luther1912', 'Joel 2,28-32', 'Joël'), 'Joel 3,1-5');
    expect(ownRef('bsb', 'Job 39:1-5', 'Job'), 'Job 38:39-39:2');
    expect(
      ownRef('statenvertaling', 'Psalmen 51:5-8', 'Psalmen'),
      'Psalmen 51:5-8',
    );
  });

  test('a lesson shows its scenes as the own Bible of the language counts', () {
    String ref() {
      final course = LeerpadCourse.fromJson({
        'book': 'Psalmen',
        'studyId': 'boek-psalmen',
        'lessons': {
          '51': {
            'title': '',
            'chapter': 51,
            'steps': [
              {
                't': 'journey',
                'title': '',
                'scenes': [
                  {'title': '', 'ref': 'Psalmen 51:3-4', 'beats': <Object>[]},
                ],
              },
            ],
          },
        },
      });
      return (course.lessons[51]!.steps.single as JourneyStep)
          .scenes
          .single
          .ref;
    }

    expect(ref(), 'Psalmen 51:3-4');
    setLocale(AppLocale.en);
    expect(ref(), 'Psalmen 51:1-2');
  });
}
