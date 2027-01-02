// What was rewritten by hand instead of by scripts/i18n/bin/extract.dart, held
// against the code as it was. The rest is proved by scripts/i18n/bin/prove.dart.
//
//   flutter test test_i18n/dutch_test.dart
import 'package:bijbelstudie_mobile/core/data/bible_books.dart';
import 'package:bijbelstudie_mobile/features/ai/data/ai_repository.dart';
import 'package:bijbelstudie_mobile/features/dashboard/domain/bible_milestones.dart';
import 'package:bijbelstudie_mobile/features/dashboard/present/dashboard_providers.dart';
import 'package:bijbelstudie_mobile/features/friends/data/friend_models.dart';
import 'package:bijbelstudie_mobile/features/friends/present/friend_feed_timeline.dart';
import 'package:bijbelstudie_mobile/features/friends/present/friend_profile_screen.dart';
import 'package:bijbelstudie_mobile/features/leerpad/data/insights.dart';
import 'package:bijbelstudie_mobile/features/leerpad/domain/leerpad_models.dart';
import 'package:bijbelstudie_mobile/features/music/domain/music_models.dart';
import 'package:bijbelstudie_mobile/features/premium/data/paywall_goal.dart';
import 'package:bijbelstudie_mobile/features/premium/domain/paywall_copy.dart';
import 'package:bijbelstudie_mobile/features/premium/domain/personal_plan.dart';
import 'package:bijbelstudie_mobile/features/premium/domain/pro_benefits.dart';
import 'package:bijbelstudie_mobile/features/premium/present/paywall_route.dart';
import 'package:bijbelstudie_mobile/features/profile/domain/bible_progress.dart';
import 'package:bijbelstudie_mobile/features/profile/domain/bookcase.dart';
import 'package:bijbelstudie_mobile/features/profile/domain/profile_activity.dart';
import 'package:bijbelstudie_mobile/features/studies/data/enrollment_models.dart';
import 'package:bijbelstudie_mobile/features/studies/present/studies_providers.dart';
import 'package:bijbelstudie_mobile/features/study/domain/lesson_models.dart';
import 'package:bijbelstudie_mobile/i18n/format.dart';
import 'package:bijbelstudie_mobile/i18n/i18n.dart';
import 'package:flutter_test/flutter_test.dart';

const _months = [
  'januari', 'februari', 'maart', 'april', 'mei', 'juni', //
  'juli', 'augustus', 'september', 'oktober', 'november', 'december',
];
const _short = ['jan', 'feb', 'mrt', 'apr', 'mei', 'jun', 'jul', 'aug', 'sep', 'okt', 'nov', 'dec'];
const _weekdays = ['maandag', 'dinsdag', 'woensdag', 'donderdag', 'vrijdag', 'zaterdag', 'zondag'];

void main() {
  test('dates read as before, every day of four years', () {
    for (var i = 0; i < 4 * 366; i++) {
      final d = DateTime(2025, 1, 1 + i, 12);
      final month = _months[d.month - 1];
      final day = _weekdays[d.weekday - 1];
      expect(dutchLongDate(d), '$day ${d.day} $month');
      expect(friendFeedDayDate(d), '$day ${d.day} $month');
      final old = d.add(const Duration(days: 300));
      expect(friendPostWhen(d, now: old), '${d.day} $month');
      expect(formatActivityTimestamp(d, now: old), '${d.day} ${_short[d.month - 1]} ${d.year}');
      expect(dutchRelativeDate(d, now: DateTime(d.year + 1, 6)), '${d.day} $month ${d.year}');
      expect(dutchRelativeDate(d, now: d.add(const Duration(days: 3))), day);
      expect(friendsSinceLabel(d), 'Vrienden sinds $month ${d.year}');
      expect(
        friendFeedDayTitle(d, now: d.add(const Duration(days: 4))),
        '${day[0].toUpperCase()}${day.substring(1)}',
      );
    }
    expect(weekdayInitials, ['Ma', 'Di', 'Wo', 'Do', 'Vr', 'Za', 'Zo']);
    expect([for (var d = 1; d <= 7; d++) weekdayShort(d)], ['ma', 'di', 'wo', 'do', 'vr', 'za', 'zo']);
  });

  test('numbers read as before', () {
    String percent(double pct) {
      if (pct <= 0) return '0%';
      if (pct < 0.1) return '<0,1%';
      if (pct >= 10) return '${pct.floor()}%';
      final tenths = (pct * 10).floor();
      if (tenths % 10 == 0) return '${tenths ~/ 10}%';
      return '${tenths ~/ 10},${tenths % 10}%';
    }

    for (var i = -1; i <= 10000; i++) {
      expect(formatBiblePercent(i / 100), percent(i / 100));
    }
    for (var m = 0; m < 6000; m++) {
      final halves = (m / 30).round() / 2;
      final text = halves == halves.roundToDouble()
          ? halves.round().toString()
          : halves.toStringAsFixed(1).replaceAll('.', ',');
      expect(formatStudyMinutes(m), m < 90 ? '$m min' : '$text uur');
    }
    expect(formatShelfCount(1189), '1.189');
    expect(formatShelfCount(1234567), '1.234.567');
    expect(sizeDecimal('1.5'), '1.5');
  });

  test('books and references come back untouched', () {
    for (final book in [...BibleBooks.all, 'Psalm', 'Marcus', '1 Corinthiërs', 'Tobit', 'Genesis - Exodus']) {
      expect(bookLabel(book), same(book));
      for (final ref in [book, '$book 3', '$book 3:16', '$book 3:16-18', '$book 5:1-7:29']) {
        expect(refLabel(ref), same(ref));
      }
    }
    expect(joinBookNames(['Exodus', 'Ruth', 'Jona']), 'Exodus, Ruth en Jona');
  });

  test('enums say what they said', () {
    expect([for (final g in StudyGoal.values) (g.id, g.label, g.restated)], [
      ('understand_bible', 'De Bijbel beter begrijpen', 'Je wilt de Bijbel beter begrijpen.'),
      ('difficult_passages', 'Moeilijke passages begrijpen', 'Je wilt moeilijke passages begrijpen.'),
      ('daily_habit', 'Een dagelijkse gewoonte opbouwen', 'Je wilt een dagelijkse gewoonte opbouwen.'),
      ('learn_about_jesus', 'Meer leren over Jezus', 'Je wilt meer leren over Jezus.'),
      ('theology', 'Dieper de theologie in', 'Je wilt dieper de theologie in.'),
    ]);
    expect([for (final r in StudyRhythm.values) (r.id, r.label, r.description)], [
      ('dagelijks', 'Elke dag', 'Eén les per dag'),
      ('drie-per-week', '3x per week', 'Maandag, woensdag, vrijdag'),
      ('wekelijks', 'Wekelijks', 'Eén les per week'),
      ('eigen', 'Eigen dagen', 'Kies zelf welke dagen'),
      ('vrij', 'Geen ritme', 'Zonder herinneringen'),
    ]);
    expect([for (final d in StudyDepth.values) (d.id, d.label, d.description)], [
      ('kort', 'Kort & praktisch', 'Toepassing op vandaag'),
      ('diep', 'Diepgaand historisch', 'Achtergrond en uitleg'),
    ]);
    expect([for (final s in StudyStep.values) (s.id, s.label)], [
      ('intro', 'Inleiding'),
      ('context', 'Bijbelse context'),
      ('word', 'Lezen'),
      ('depth', 'Verdieping'),
      ('quiz', 'Quiz'),
      ('reflection', 'Toepassing'),
      ('done', 'Afgerond'),
    ]);
    expect([for (final f in StudiesFilter.values) f.label], [
      'Voor jou', 'Bijbelboeken', 'Personen', "Thema's", 'Mijn studies', 'Voltooid', //
    ]);
    expect([for (final f in BookFilter.values) f.label], ['Alles', 'Begonnen', 'Voltooid', 'Nog niet begonnen']);
    expect([for (final c in MusicCategory.values) c.label], ['Piano', 'Lofi', 'Orgel']);
    expect([for (final f in ProFeature.values) (f.id, f.name)], [
      ('studies', 'de lessen'),
      ('ai', 'AI-vragen'),
      ('notes', 'notities'),
      ('study', 'studiemateriaal'),
      ('audio', 'muziek en voorlezen'),
    ]);
    expect([for (final m in BibleMilestone.values) (m.percent, m.target, m.celebration)], [
      (25, 'een kwart', 'Een kwart van de Bijbel gelezen!'),
      (50, 'de helft', 'De helft van de Bijbel gelezen!'),
      (75, 'driekwart', 'Driekwart van de Bijbel gelezen!'),
      (100, 'de hele Bijbel', 'Je hebt de hele Bijbel gelezen!'),
    ]);
    expect([for (final s in InsightSource.values) (s.mark, s.name, s.who)], [
      ('α', 'Grondtekst', ''),
      ('KT', 'Kanttekeningen', 'Uitleg bij de Statenvertaling, 1637'),
      ('MH', 'Matthew Henry', 'Engelse predikant, 1662-1714'),
      ('JC', 'Johannes Calvijn', 'Reformator in Genève, 1509-1564'),
    ]);
    expect([for (final g in PaywallGate.values) (g.id, g.reason, g.benefit)], [
      ('ai', 'Je gratis AI-vragen voor vandaag zijn op.', 'Meer AI-vragen'),
      ('commentary', 'Dit commentaar hoort bij Pro.', 'Alle commentaren'),
      ('grondtekst', 'De grondtekst hoort bij Pro.', 'Grondtekst'),
      ('offline', 'Offline lezen hoort bij Pro.', 'Offline lezen'),
      ('crossrefs', 'Alle verwante bijbelteksten horen bij Pro.', null),
      ('groepen', 'Je kunt één groep gratis leiden.', null),
      ('notities', 'Je hebt je gratis notities gebruikt.', 'Onbeperkt notities'),
      ('muziek', 'Achtergrondmuziek hoort bij Pro.', 'Achtergrondmuziek'),
      ('lessen', 'Je energie voor vandaag is op.', null),
    ]);
  });

  test('defaults that could not stay constant', () {
    expect(const AiAuthRequired().message, 'Log opnieuw in om de AI-assistent te gebruiken.');
    expect('${const AiAuthRequired()}', 'Log opnieuw in om de AI-assistent te gebruiken.');
    expect(const ReflectStep(q: '').stage, 'Verdieping');
    expect(const ReadStep(wise: '', passages: []).stage, 'Lezen');
    expect(const MapStep(title: '', focus: [], notes: {}, also: []).stage, 'Verhaallijn');
    expect(const MapStep(stageKey: 'Context', title: '', focus: [], notes: {}, also: []).stage, 'Context');
    expect(PaywallCopy.headline(), 'Verdiep je studie met Pro');
    // A benefit is found by its key, in every language.
    for (final gate in PaywallGate.values) {
      if (gate.benefit != null) expect(PaywallCopy.lines, contains(gate.benefit));
    }
    expect([for (final b in kProBenefits) b.$1], [
      'Offline lezen', 'Alle commentaren', 'Grondtekst', 'Meer AI-vragen', 'Onbeperkt notities', 'Achtergrondmuziek', //
    ]);
  });
}
