/// The Dutch copy of the Vriendenkring section in Instellingen, in one place.
///
/// Word for word the website's `components/settings/vriendenkringCopy.ts`, and
/// it has to stay that way: these sentences are the product's privacy promise -
/// what is findable, what gets published, what stays private - and two clients
/// that word that promise differently are two different promises. The website
/// keeps the same file for the same reason, with a test on it.
///
/// On the three auto-share switches. Only `milestones` is read by the server
/// today (`postMilestone` in `lib/friends/service.ts`); `createPost` - the
/// share actions on the tekst van de dag and on a note - checks nothing,
/// because those are always an explicit choice. So `verses` and `notes` are
/// permission given in advance for automatic sharing that does not exist yet,
/// and [autoShareFootnote] says exactly that rather than letting two switches
/// imply a behaviour that is not there. Notes in particular: nothing but a
/// note the reader shared by hand ever reaches the kring, with either switch
/// in either position.
library;

import '../../../i18n/i18n.dart';

final vriendenkringSectionTitle = tr('settings.vriendenkring_copy.vriendenkring');
final vriendenkringSectionSubtitle =
    tr('settings.vriendenkring_copy.wie-je-kan-vinden-en-wat');

final discoverableLabel = tr('settings.vriendenkring_copy.vindbaar-voor-je-contacten');
final discoverableHint =
    tr('settings.vriendenkring_copy.hiermee-kan-iemand-die-je-telefoonnummer');

/// "Melding als een contact lid wordt" - `CONTACT_ALERTS_COPY` on the website.
final contactAlertsLabel = tr('settings.vriendenkring_copy.melding-als-een-contact-lid-wordt');
final contactAlertsHint =
    tr('settings.vriendenkring_copy.de-app-bewaart-dan-versleutelde-codes');

final autoShareMilestonesLabel = tr('settings.vriendenkring_copy.mijlpalen');
final autoShareMilestonesHint =
    tr('settings.vriendenkring_copy.maak-je-een-studie-af-haal');

final autoShareVersesLabel = tr('settings.vriendenkring_copy.tekst-van-de-dag');
final autoShareVersesHint =
    tr('settings.vriendenkring_copy.je-toestemming-om-de-tekst-van');

final autoShareNotesLabel = tr('settings.vriendenkring_copy.notities');
final autoShareNotesHint =
    tr('settings.vriendenkring_copy.je-toestemming-om-een-notitie-namens');

final autoShareFootnote =
    tr('settings.vriendenkring_copy.vandaag-plaatst-alleen-mijlpalen-vanzelf-iets');

final forgetContactsLabel = tr('settings.vriendenkring_copy.vergeet-mijn-contactgegevens');
final forgetContactsHint =
    tr('settings.vriendenkring_copy.de-app-bewaart-een-versleutelde-afdruk');
final forgetContactsAction = tr('settings.vriendenkring_copy.vergeten');
final forgetContactsConfirmTitle = tr('settings.vriendenkring_copy.je-contactgegevens-vergeten');
final forgetContactsConfirmBody =
    tr('settings.vriendenkring_copy.we-verwijderen-de-versleutelde-afdruk-van');
final forgetContactsConfirmAction = tr('settings.vriendenkring_copy.ja-vergeet-ze');
final forgetContactsDone = tr('settings.vriendenkring_copy.je-contactgegevens-zijn-verwijderd');
