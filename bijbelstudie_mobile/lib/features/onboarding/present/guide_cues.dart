import 'tour_controller.dart';
import '../../../i18n/i18n.dart';

/// What the guide says and shows at any moment: the words on the card, the
/// gesture the hand acts out and the widget it acts it out on.
///
/// A pure function of the guide's state and what is on screen ([GuideView]),
/// so every phase of every step can be checked in a unit test without
/// pumping a reader.

enum GuideGesture { none, tap, longPress, swipeLeft }

class GuideCue {
  const GuideCue({
    required this.text,
    this.gesture = GuideGesture.none,
    this.anchors = const [],
    this.needsReturn = false,
  });

  final String text;
  final GuideGesture gesture;

  /// Where to act it out, best first: the first one that is on screen wins.
  final List<String> anchors;

  /// The reader has wandered off the step's screen: the card offers a way
  /// back instead of pointing at something that is not there.
  final bool needsReturn;
}

/// What the app is showing, as far as the guide cares.
class GuideView {
  const GuideView({
    required this.onStudy,
    required this.showMaterials,
    required this.materialsTab,
    this.onLearn = false,
    this.learnPath = false,
    this.learnChoice = false,
    this.following,
  });

  /// `/study` - the Bijbel tab - is the current route.
  final bool onStudy;
  final bool showMaterials;
  final int materialsTab;

  /// `/studies` - the Studie tab - is the current route.
  final bool onLearn;

  /// What that tab shows: the path with its banner, or the choice screen.
  /// Neither while it is still loading.
  final bool learnPath;
  final bool learnChoice;

  /// The book on the reader's path.
  final String? following;
}

class GuideCopy {
  const GuideCopy._();

  static final overline = tr('onboarding.guide_cues.probeer-het-zelf');

  static String title(GuideStepId step) => switch (step) {
    GuideStepId.mark => tr('onboarding.guide_cues.markeer-een-vers'),
    GuideStepId.swipe => tr('onboarding.guide_cues.veeg-naar-de-studie'),
    GuideStepId.ask => tr('onboarding.guide_cues.vraag-het-de-assistent'),
    GuideStepId.study => tr('onboarding.guide_cues.open-de-uitleg-bij-een-vers'),
    GuideStepId.choose => tr('onboarding.guide_cues.dit-is-je-pad'),
    GuideStepId.single => tr('onboarding.guide_cues.kies-wat-je-wilt-studeren'),
    GuideStepId.chapter => tr('onboarding.guide_cues.kies-een-hoofdstuk'),
    GuideStepId.lesson => tr('onboarding.guide_cues.start-je-les'),
  };

  static String task(GuideTask task) => switch (task) {
    GuideTask.longPress => tr('onboarding.guide_cues.houd-een-vers-ingedrukt'),
    GuideTask.pickColour => tr('onboarding.guide_cues.kies-een-kleur'),
    GuideTask.writeNote => tr('onboarding.guide_cues.schrijf-een-korte-notitie'),
    GuideTask.swipeToStudy => tr('onboarding.guide_cues.veeg-over-de-tekst-naar-links'),
    GuideTask.openAssistant => tr('onboarding.guide_cues.tik-op-assistent'),
    GuideTask.askQuestion => tr('onboarding.guide_cues.stel-een-vraag'),
    GuideTask.openStudy => tr('onboarding.guide_cues.kies-commentaar-grondtekst-of-kruisverwijzingen'),
  };

  static String success(GuideStepId step, {required bool fallback, String? following}) {
    if (fallback) {
      return switch (step) {
        GuideStepId.ask =>
          tr('onboarding.guide_cues.de-assistent-kan-nu-even-geen'),
        _ =>
          tr('onboarding.guide_cues.opslaan-lukte-nu-niet-maar-zo'),
      };
    }
    return switch (step) {
      GuideStepId.mark =>
        tr('onboarding.guide_cues.gelukt-je-markeringen-en-notities-vind'),
      GuideStepId.swipe =>
        tr('onboarding.guide_cues.hier-staan-commentaar-grondtekst-achtergrond-en'),
      GuideStepId.ask =>
        tr('onboarding.guide_cues.gelukt-de-assistent-kent-het-hoofdstuk'),
      GuideStepId.study =>
        tr('onboarding.guide_cues.gelukt-zo-open-je-bij-elk'),
      GuideStepId.chapter =>
        tr('onboarding.guide_cues.gelukt-zo-begin-je-aan-een', {'following': following == null ? '' : tr('onboarding.guide_cues.je-pad-in-blijft-staan-waar', {'following': following})}),
      // These go on by themselves and never say so.
      GuideStepId.choose || GuideStepId.single || GuideStepId.lesson => '',
    };
  }

  /// The question offered first in the assistant, about the verse the reader
  /// just marked.
  static String verseQuestion(int verse) => tr('onboarding.guide_cues.wat-betekent-vers', {'verse': verse});

  static final returnLabel = tr('onboarding.guide_cues.terug-naar-de-oefening');
  static final nextLabel = tr('onboarding.guide_cues.volgende');
  static final lastLabel = tr('onboarding.guide_cues.afronden');
  static final skipLabel = tr('onboarding.guide_cues.overslaan');
  static final closeLabel = tr('onboarding.guide_cues.rondleiding-stoppen');
}

GuideCue cueFor(GuideState state, GuideView view) {
  final step = state.step;
  if (step == null) return const GuideCue(text: '');
  if (state.stepDone) {
    return GuideCue(
      text: GuideCopy.success(
        step.id,
        fallback: state.fallback,
        following: view.following,
      ),
    );
  }

  final surface = state.surface;
  if (surface == GuideSurface.noteEditor) {
    return GuideCue(text: tr('onboarding.guide_cues.typ-een-paar-woorden-en-tik'));
  }
  if (step.onLearn) return _learnCue(step.id, surface, view);
  final away = !view.onStudy || view.showMaterials != step.onStudyPane;
  // A sheet can be up over any screen; what is in it decides the cue below.
  if (away && surface == GuideSurface.none) {
    // The swipe step is the one place where being on the other pane is the
    // goal rather than a detour, and it is already done by then.
    return GuideCue(
      text: !view.onStudy
          ? tr('onboarding.guide_cues.ga-terug-naar-de-bijbel-om')
          : step.onStudyPane
              ? tr('onboarding.guide_cues.ga-terug-naar-studie-om-verder')
              : tr('onboarding.guide_cues.ga-terug-naar-de-tekst-om'),
      needsReturn: true,
    );
  }

  final done = state.done;
  switch (step.id) {
    case GuideStepId.mark:
      if (surface == GuideSurface.sheet) {
        if (!done.contains(GuideTask.pickColour)) {
          return GuideCue(
            text: tr('onboarding.guide_cues.kies-een-kleur-het-vers-krijgt'),
            gesture: GuideGesture.tap,
            anchors: const [TourAnchorIds.sheetColours],
          );
        }
        return GuideCue(
          text: tr('onboarding.guide_cues.tik-nu-op-notitie-toevoegen'),
          gesture: GuideGesture.tap,
          anchors: const [TourAnchorIds.sheetNote],
        );
      }
      final String text;
      if (!done.contains(GuideTask.longPress)) {
        text = tr('onboarding.guide_cues.houd-een-vers-een-moment-ingedrukt');
      } else if (!done.contains(GuideTask.pickColour)) {
        text = tr('onboarding.guide_cues.houd-het-vers-nog-eens-ingedrukt');
      } else {
        text = tr('onboarding.guide_cues.houd-het-vers-nog-eens-ingedrukt-2');
      }
      return GuideCue(
        text: text,
        gesture: GuideGesture.longPress,
        anchors: const [TourAnchorIds.firstVerse, TourAnchorIds.readerText],
      );

    case GuideStepId.swipe:
      if (surface != GuideSurface.none) {
        return GuideCue(text: tr('onboarding.guide_cues.sluit-dit-venster-en-veeg-dan'));
      }
      return GuideCue(
        text: tr('onboarding.guide_cues.veeg-met-je-vinger-over-de'),
        gesture: GuideGesture.swipeLeft,
        anchors: const [TourAnchorIds.readerText],
      );

    case GuideStepId.ask:
      if (surface != GuideSurface.none) {
        return GuideCue(text: tr('onboarding.guide_cues.sluit-dit-venster-en-tik-dan'));
      }
      if (view.materialsTab != StudyPaneTabs.assistant) {
        return GuideCue(
          text: tr('onboarding.guide_cues.tik-bovenaan-op-assistent'),
          gesture: GuideGesture.tap,
          anchors: const [TourAnchorIds.aiTab, TourAnchorIds.studyMaterialsTabs],
        );
      }
      if (state.asking) {
        return GuideCue(text: tr('onboarding.guide_cues.even-geduld-het-antwoord-komt-eraan'));
      }
      final verse = state.verse;
      return GuideCue(
        text: verse == null
            ? tr('onboarding.guide_cues.tik-op-een-voorbeeldvraag-of-typ')
            : tr('onboarding.guide_cues.tik-op-of-typ-je-eigen', {'verse': GuideCopy.verseQuestion(verse)}),
        gesture: GuideGesture.tap,
        anchors: const [TourAnchorIds.aiSuggestion, TourAnchorIds.aiComposer],
      );

    case GuideStepId.study:
      if (surface == GuideSurface.sheet) {
        return GuideCue(
          text: tr('onboarding.guide_cues.kies-commentaar-grondtekst-of-kruisverwijzingen-2'),
          gesture: GuideGesture.tap,
          anchors: const [TourAnchorIds.sheetCommentary],
        );
      }
      return GuideCue(
        text: tr('onboarding.guide_cues.houd-een-vers-ingedrukt-en-open'),
        gesture: GuideGesture.longPress,
        anchors: const [TourAnchorIds.firstVerse, TourAnchorIds.readerText],
      );

    case GuideStepId.choose:
    case GuideStepId.single:
    case GuideStepId.chapter:
    case GuideStepId.lesson:
      return _learnCue(step.id, surface, view);
  }
}

/// The steps on the Studie tab. What is open decides more than the step does,
/// so a step that was skipped leaves the next one something to do.
GuideCue _learnCue(GuideStepId step, GuideSurface surface, GuideView view) {
  switch (surface) {
    case GuideSurface.chapterCard:
      return GuideCue(
        text: tr('onboarding.guide_cues.tik-op-start-in-de-les'),
        gesture: GuideGesture.tap,
        anchors: const [TourAnchorIds.learnStart],
      );
    case GuideSurface.chapters:
      return GuideCue(text: tr('onboarding.guide_cues.tik-op-het-nummer-van-het'));
    case GuideSurface.book:
      return GuideCue(
        text: tr('onboarding.guide_cues.tik-op-kies-een-hoofdstuk'),
        gesture: GuideGesture.tap,
        anchors: const [TourAnchorIds.learnBookChapters],
      );
    case GuideSurface.none:
    case GuideSurface.sheet:
    case GuideSurface.noteEditor:
      break;
  }
  if (!view.onLearn) {
    return GuideCue(
      text: tr('onboarding.guide_cues.ga-terug-naar-studie-om-verder'),
      needsReturn: true,
    );
  }
  if (step == GuideStepId.choose) {
    return GuideCue(
      text: tr('onboarding.guide_cues.elke-knop-is-een-les-over'),
      gesture: GuideGesture.tap,
      anchors: const [TourAnchorIds.learnBanner],
    );
  }
  if (view.learnPath && !view.learnChoice) {
    // Went back to the path, or put a whole book on it.
    return GuideCue(
      text: tr('onboarding.guide_cues.tik-op-de-groene-balk-om'),
      gesture: GuideGesture.tap,
      anchors: const [TourAnchorIds.learnBanner],
    );
  }
  if (step == GuideStepId.single) {
    return GuideCue(
      text: tr('onboarding.guide_cues.een-heel-boek-les-voor-les'),
      gesture: GuideGesture.tap,
      anchors: const [TourAnchorIds.learnSingle],
    );
  }
  return GuideCue(
    text: tr('onboarding.guide_cues.tik-op-een-boek-bijvoorbeeld-genesis'),
    gesture: GuideGesture.tap,
    anchors: const [TourAnchorIds.learnGenesis],
  );
}

/// The one-time tip for a step the reader skipped, shown the next time they
/// are on its screen.
GuideCue tipFor(GuideStepId step) => switch (step) {
  GuideStepId.mark => GuideCue(
    text: tr('onboarding.guide_cues.tip-houd-een-vers-ingedrukt-om'),
    gesture: GuideGesture.longPress,
    anchors: const [TourAnchorIds.firstVerse, TourAnchorIds.readerText],
  ),
  GuideStepId.swipe => GuideCue(
    text: tr('onboarding.guide_cues.tip-veeg-over-de-tekst-naar'),
    gesture: GuideGesture.swipeLeft,
    anchors: const [TourAnchorIds.readerText],
  ),
  GuideStepId.ask => GuideCue(
    text: tr('onboarding.guide_cues.tip-onder-assistent-stel-je-een'),
    gesture: GuideGesture.tap,
    anchors: const [TourAnchorIds.aiTab, TourAnchorIds.studyMaterialsTabs],
  ),
  GuideStepId.study => GuideCue(
    text: tr('onboarding.guide_cues.tip-houd-een-vers-ingedrukt-en'),
    gesture: GuideGesture.longPress,
    anchors: const [TourAnchorIds.firstVerse, TourAnchorIds.readerText],
  ),
  // One tip for the whole part on the Studie tab: see [GuideStep.tip].
  GuideStepId.choose ||
  GuideStepId.single ||
  GuideStepId.chapter ||
  GuideStepId.lesson => GuideCue(
    text: tr('onboarding.guide_cues.tip-hier-kun-je-ook-een'),
    gesture: GuideGesture.tap,
    anchors: const [TourAnchorIds.learnBanner],
  ),
};

/// Whether [step]'s tip belongs on what is showing now.
bool tipFits(GuideStepId step, GuideView view) {
  if (kGuideSteps.any((s) => s.id == step && s.onLearn)) return view.onLearn;
  if (!view.onStudy) return false;
  return switch (step) {
    GuideStepId.ask => view.showMaterials,
    _ => !view.showMaterials,
  };
}
