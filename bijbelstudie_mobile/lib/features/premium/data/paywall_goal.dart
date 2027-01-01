import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../i18n/i18n.dart';

/// What the reader said they want out of Bible study.
///
/// Asked once, at the top of the paywall funnel, and then used to phrase the
/// rest of it. The point is not analytics: a reader who has just said "ik wil
/// moeilijke passages begrijpen" and is then shown that exact sentence back,
/// with the features that serve it, is being answered rather than pitched.
///
/// It outlives the funnel because it is also the honest default for what to
/// recommend elsewhere later.
enum StudyGoal {
  understandBible(
    'understand_bible',
    'premium.paywall_goal.de-bijbel-beter-begrijpen',
    Icons.menu_book_outlined,
    'premium.paywall_goal.je-wilt-de-bijbel-beter-begrijpen',
  ),
  difficultPassages(
    'difficult_passages',
    'premium.paywall_goal.moeilijke-passages-begrijpen',
    Icons.help_outline,
    'premium.paywall_goal.je-wilt-moeilijke-passages-begrijpen',
  ),
  dailyHabit(
    'daily_habit',
    'premium.paywall_goal.een-dagelijkse-gewoonte-opbouwen',
    Icons.local_fire_department_outlined,
    'premium.paywall_goal.je-wilt-een-dagelijkse-gewoonte-opbouwen',
  ),
  learnAboutJesus(
    'learn_about_jesus',
    'premium.paywall_goal.meer-leren-over-jezus',
    Icons.favorite_outline,
    'premium.paywall_goal.je-wilt-meer-leren-over-jezus',
  ),
  theology(
    'theology',
    'premium.paywall_goal.dieper-de-theologie-in',
    Icons.school_outlined,
    'premium.paywall_goal.je-wilt-dieper-de-theologie-in',
  );

  const StudyGoal(this.id, this.labelKey, this.icon, this.restatedKey);

  final String id;
  final String labelKey;
  String get label => tr(labelKey);
  final IconData icon;

  /// The goal said back to the reader as a sentence, for the benefits screen.
  final String restatedKey;
  String get restated => tr(restatedKey);

  /// What this app does about that goal. Four lines, all of them things the
  /// app genuinely has - an unmet promise here is a refund and a bad review.
  List<String> get benefits => switch (this) {
    StudyGoal.understandBible => [
      tr('premium.paywall_goal.lees-met-uitleg-naast-de-tekst'),
      tr('premium.paywall_goal.zie-de-context-van-elk-hoofdstuk'),
      tr('premium.paywall_goal.volg-begeleide-studies-per-bijbelboek'),
      tr('premium.paywall_goal.houd-bij-wat-je-al-gelezen'),
    ],
    StudyGoal.difficultPassages => [
      tr('premium.paywall_goal.raadpleeg-betrouwbare-commentaren'),
      tr('premium.paywall_goal.begrijp-de-context-van-het-gedeelte'),
      tr('premium.paywall_goal.ontdek-verwante-bijbelteksten'),
      tr('premium.paywall_goal.vraag-door-over-dit-gedeelte'),
    ],
    StudyGoal.dailyHabit => [
      tr('premium.paywall_goal.een-vers-en-een-leesmoment-per'),
      tr('premium.paywall_goal.herinneringen-op-jouw-ritme'),
      tr('premium.paywall_goal.zie-je-reeks-en-voortgang-groeien'),
      tr('premium.paywall_goal.ga-verder-waar-je-gebleven-was'),
    ],
    StudyGoal.learnAboutJesus => [
      tr('premium.paywall_goal.studies-over-het-leven-van-jezus'),
      tr('premium.paywall_goal.uitleg-bij-de-evangelien'),
      tr('premium.paywall_goal.ontdek-verwante-bijbelteksten'),
      tr('premium.paywall_goal.schrijf-je-eigen-reflecties-op'),
    ],
    StudyGoal.theology => [
      tr('premium.paywall_goal.commentaren-van-vertrouwde-uitleggers'),
      tr('premium.paywall_goal.grondtekst-in-hebreeuws-en-grieks'),
      tr('premium.paywall_goal.historische-en-culturele-achtergrond'),
      tr('premium.paywall_goal.diepgaande-studies-met-toetsing'),
    ],
  };

  static StudyGoal? fromId(String? id) {
    for (final goal in StudyGoal.values) {
      if (goal.id == id) return goal;
    }
    return null;
  }
}

const _kGoalKey = 'paywall.studyGoal';

final studyGoalProvider = NotifierProvider<StudyGoalController, StudyGoal?>(
  StudyGoalController.new,
);

class StudyGoalController extends Notifier<StudyGoal?> {
  @override
  StudyGoal? build() {
    // Always start unselected: the funnel is meant to ask fresh each time,
    // not preselect whatever was tapped on a previous visit.
    return null;
  }

  Future<void> select(StudyGoal goal) async {
    state = goal;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kGoalKey, goal.id);
  }
}

/// The goal saved by the last answer (setup wizard or pitch), for surfaces
/// that personalise without asking again - the paywall's headline and benefit
/// order. [studyGoalProvider] deliberately starts empty each time; this is the
/// remembered answer behind it.
final storedStudyGoalProvider = FutureProvider<StudyGoal?>((ref) async {
  // Re-read whenever a fresh answer is given in this run.
  final fresh = ref.watch(studyGoalProvider);
  if (fresh != null) return fresh;
  try {
    final prefs = await SharedPreferences.getInstance();
    return StudyGoal.fromId(prefs.getString(_kGoalKey));
  } catch (_) {
    return null;
  }
});
