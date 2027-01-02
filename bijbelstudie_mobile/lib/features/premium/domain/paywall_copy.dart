import '../data/paywall_goal.dart';
import 'personal_plan.dart';
import '../../../i18n/i18n.dart';
import '../../../i18n/content.dart';

/// The paywall's headline and benefit lines, chosen for the reader in front of
/// it.
///
/// The old paywall showed every reader the same four lines with "Offline
/// lezen" first - arguably the least compelling Pro feature for a study app -
/// and a reader blocked on notes or music landed on a list that mentioned
/// neither. `PaywallGate.benefit` was documented as "lift to the top" but
/// nothing read it. This is what reads it.
///
/// Every line here is a real Pro feature also named in `kProBenefits`; the
/// keys below are those titles, so the two lists cannot drift apart unseen
/// (see the paywall copy test).
class PaywallCopy {
  const PaywallCopy._();

  static final defaultHeadline = tr('premium.paywall_copy.verdiep-je-studie-met-pro');

  /// Short paywall lines keyed by `kProBenefits` title, in the default order:
  /// the two features people actually come for first.
  static final Map<String, String> lines = {
    if (content.hasCommentaries) 'Alle commentaren': tr('premium.paywall_copy.alle-commentaren-matthew-henry-en-dachsel'),
    'Meer AI-vragen': tr('premium.paywall_copy.200-ai-vragen-per-dag-in'),
    'Grondtekst': tr('premium.paywall_copy.grondtekst-in-hebreeuws-en-grieks'),
    'Onbeperkt notities': tr('premium.paywall_copy.onbeperkt-notities-bij-elk-vers'),
    'Offline lezen': tr('premium.paywall_copy.offline-lezen-zonder-verbinding'),
    'Achtergrondmuziek': tr('premium.paywall_copy.rustige-achtergrondmuziek-bij-het-lezen'),
  };

  /// How many lines the design has room for above the plans.
  static const int shown = 4;

  /// Per gate (`PaywallGate.id`): what the blocked reader was after, as the
  /// headline. Gates without one fall back to the goal or the default.
  static final Map<String, String> gateHeadlines = {
    'ai': tr('premium.paywall_copy.blijf-doorvragen-met-pro'),
    'commentary': tr('premium.paywall_copy.lees-elk-commentaar-met-pro'),
    'grondtekst': tr('premium.paywall_copy.lees-de-grondtekst-met-pro'),
    'offline': tr('premium.paywall_copy.lees-overal-ook-zonder-verbinding'),
    'notities': tr('premium.paywall_copy.schrijf-onbeperkt-notities-met-pro'),
    'muziek': tr('premium.paywall_copy.lees-met-rustige-muziek-met-pro'),
    'crossrefs': tr('premium.paywall_copy.zie-alle-verwante-teksten-met-pro'),
    'lessen': tr('premium.paywall_copy.onbeperkte-energie-met-pro'),
  };

  /// The benefit a stated goal makes most relevant, lifted to the top.
  // i18n-off: these are keys of [lines], not words on the screen.
  static String? goalBenefit(StudyGoal goal) => switch (goal) {
    StudyGoal.understandBible => 'Alle commentaren',
    StudyGoal.difficultPassages => 'Alle commentaren',
    StudyGoal.dailyHabit => 'Offline lezen',
    StudyGoal.learnAboutJesus => 'Meer AI-vragen',
    StudyGoal.theology => 'Grondtekst',
  };
  // i18n-on

  /// The benefit line for a reverse-trial feature, lifted to the top when it
  /// was the reader's most used one.
  // i18n-off: keys of [lines] again.
  static String? featureBenefit(ProFeature feature) => switch (feature) {
    // Lessons are free for everyone but one reader, so they are no
    // `kProBenefits` entry (the welcome screen would promise every buyer
    // something they already had); [studiesLine] leads for that reader.
    ProFeature.studies => null,
    ProFeature.ai => 'Meer AI-vragen',
    ProFeature.notes => 'Onbeperkt notities',
    ProFeature.study => 'Alle commentaren',
    ProFeature.audio => 'Achtergrondmuziek',
  };
  // i18n-on

  static String goalHeadline(StudyGoal goal) => switch (goal) {
    StudyGoal.understandBible => tr('premium.paywall_copy.begrijp-de-bijbel-beter-met-pro'),
    StudyGoal.difficultPassages => tr('premium.paywall_copy.begrijp-ook-de-moeilijke-passages'),
    StudyGoal.dailyHabit => tr('premium.paywall_copy.maak-van-bijbelstudie-een-gewoonte'),
    StudyGoal.learnAboutJesus => tr('premium.paywall_copy.leer-jezus-beter-kennen-met-pro'),
    StudyGoal.theology => tr('premium.paywall_copy.ga-dieper-de-theologie-in-met'),
  };

  /// Per entry point (`?source=`), for the moments that have something
  /// specific to say. Only true statements: the referral week did end, the
  /// streak was reached.
  static final Map<String, String> sourceHeadlines = {
    'app_referral_end': tr('premium.paywall_copy.je-pro-week-is-voorbij-ga'),
    'app_streak': tr('premium.paywall_copy.mooi-volgehouden-ga-nog-dieper-met'),
  };

  /// The headline: a gate the reader just hit wins over the moment that
  /// opened the offer, then a goal they stated earlier, then the default.
  static String headline({String? gateId, StudyGoal? goal, String? source}) {
    final forGate = gateId == null ? null : gateHeadlines[gateId];
    if (forGate != null) return forGate;
    final forSource = source == null ? null : sourceHeadlines[source];
    if (forSource != null) return forSource;
    if (goal != null) return goalHeadline(goal);
    return defaultHeadline;
  }

  /// The first line for a reader whose personal limit is studies.
  static final studiesLine = tr('premium.paywall_copy.onbeperkte-energie-voor-lessen-en-oefenen');

  /// The lines for a reader after the reverse trial: their feature first.
  static List<String> benefitsFor(ProFeature feature, {StudyGoal? goal}) {
    if (feature == ProFeature.studies) {
      return [studiesLine, ...benefits(goal: goal).take(shown - 1)];
    }
    return benefits(gateBenefit: featureBenefit(feature), goal: goal);
  }

  /// The [shown] lines, with the gate's benefit first, then the goal's, then
  /// the default order. A lifted benefit that is not in the default top four
  /// (notes, music) pushes the last one out rather than making the list longer.
  static List<String> benefits({String? gateBenefit, StudyGoal? goal}) {
    final order = <String>[];
    void add(String? key) {
      if (key != null && lines.containsKey(key) && !order.contains(key)) order.add(key);
    }

    add(gateBenefit);
    if (goal != null) add(goalBenefit(goal));
    lines.keys.forEach(add);
    return [for (final key in order.take(shown)) lines[key]!];
  }
}
