import '../../../i18n/i18n.dart';
import '../../../i18n/content.dart';

/// What Pro unlocks, as (title, body, icon name).
///
/// One list for every surface that names the benefits - the paywall sells
/// them and the post-purchase celebration confirms them - so the welcome
/// screen can never promise something the paywall did not.
final List<(String, String, ProBenefitIcon)> kProBenefits = [
  (tr('premium.pro_benefits.offline-lezen'), tr('premium.pro_benefits.bewaar-hele-bijbelboeken-op-je-toestel'), ProBenefitIcon.download),
  if (content.hasCommentaries)
    (tr('premium.pro_benefits.alle-commentaren'), tr('premium.pro_benefits.matthew-henry-calvijn-dachsel-en-de'), ProBenefitIcon.comments),
  (tr('premium.pro_benefits.grondtekst'), tr('premium.pro_benefits.de-originele-tekst-in-het-hebreeuws'), ProBenefitIcon.languages),
  (tr('premium.pro_benefits.meer-ai-vragen'), tr('premium.pro_benefits.tot-200-vragen-per-dag-in'), ProBenefitIcon.bot),
  // The free limit is real and server-side: `FREE_NOTE_LIMIT = 5` in the
  // website repo's `lib/entitlements.ts`, refused with `NOTE_LIMIT_REACHED`
  // on `/api/v1` as well as the web routes. This benefit was once left out on
  // the premise that /api/v1 notes were unlimited, which made the app promise
  // "onbeperkt notities" at the limit and then never mention notes on the
  // paywall the reader landed on.
  //
  // Only *writing a note* is limited - highlights and study answers do not
  // count, and existing notes above the limit stay readable and editable - so
  // the body says notes and nothing wider.
  (tr('premium.pro_benefits.onbeperkt-notities'), tr('premium.pro_benefits.schrijf-er-zoveel-als-je-wilt'), ProBenefitIcon.notebook),
  // App-only: the website has no music. Six sounds, bundled with the app.
  (tr('premium.pro_benefits.achtergrondmuziek'), tr('premium.pro_benefits.rustige-muziek-en-natuurgeluiden-terwijl-je'), ProBenefitIcon.music),
];

/// Which icon the welcome screen draws beside a benefit.
enum ProBenefitIcon { download, comments, languages, bot, notebook, music }
