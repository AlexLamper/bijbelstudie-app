import 'package:flutter/foundation.dart';
import '../../../i18n/content.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/data/account_scope.dart';
import '../../../core/db/content_cache.dart';
import '../../../core/notifications/notification_scheduler.dart';
import '../../../core/notifications/notification_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_button.dart';
import '../../../core/ui/lucide_icon.dart';
import '../../../core/ui/page_header.dart';
import '../../../core/ui/pressable.dart';
import '../../auth/present/auth_controller.dart'
    show apiClientProvider, sessionAccountProvider;
import '../../bible/present/bible_providers.dart';
import '../../bible/present/offline_library_sheet.dart';
import '../../daily_goal/present/daily_goal_providers.dart';
import '../../daily_goal/present/daily_goal_settings_section.dart'
    show winbackMailPrefProvider;
import '../../daily_goal/domain/daily_goal.dart';
import '../../ranking/domain/ranking.dart';
import '../../ranking/present/ranking_providers.dart';
import '../../ranking/present/ranking_switch_row.dart';
import '../../friends/present/contacts/contact_discovery_providers.dart'
    show contactDiscoveryOfferedProvider;
import '../../friends/present/contacts/findable_switch.dart';
import '../../music/data/music_tracks.dart';
import '../../friends/domain/public_profile_url.dart';
import '../../progress_tree/present/progress_tree_providers.dart';
import '../../notes/data/notes_repository.dart';
import '../data/notification_prefs.dart';
import '../data/reading_settings.dart';
import 'settings_controls.dart';
import 'theme_mode_provider.dart';
import 'vriendenkring_copy.dart' as kring;
import 'vriendenkring_settings_provider.dart';
import '../../../i18n/format.dart';
import '../../../i18n/app_locale.dart';
import '../../../i18n/i18n.dart';

/// Settings, as one ruled list: titled groups divided by full-bleed rules, each
/// a run of [SettingsRow]s - label left, control / switch / chevron right.
/// Choices are made in place: Thema is a segmented control on its row, and the
/// reading preferences are the same chip rows the reader's Weergave sheet uses.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  int? _cacheBytes;
  int _pendingChanges = 0;

  @override
  void initState() {
    super.initState();
    _refreshCacheSize();
  }

  Future<void> _refreshCacheSize() async {
    final cache = ref.read(contentCacheProvider);
    final bytes = await cache?.totalBytes();
    // This account's queue only; another reader's waits for their sign-in.
    final account = await AccountScope.resolve(ref.read(sessionAccountProvider));
    final pending = await cache?.pendingChangeCount(account: account);
    if (mounted) {
      setState(() {
        _cacheBytes = bytes ?? 0;
        _pendingChanges = pending ?? 0;
      });
    }
  }

  Future<void> _clearCache() async {
    // Downloads are spared, which is what the paragraph under the row
    // promises. Wiping them here would delete megabytes the reader
    // deliberately fetched, without ever saying so.
    await ref.read(contentCacheProvider)?.clear();
    ref.invalidate(offlineBooksProvider);
    await _refreshCacheSize();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(tr('settings.settings_screen.cache-geleegd-gedownloade-boeken-zijn-bewaard')),
      ),
    );
  }

  Future<void> _syncPending() async {
    await ref.read(notesRepositoryProvider).flushPendingChanges();
    await _refreshCacheSize();
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(readingSettingsProvider);
    final controller = ref.read(readingSettingsProvider.notifier);

    AppTheme.dependOn(context);
    return Scaffold(
      backgroundColor: AppTheme.surface,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PageHeader(
              title: tr('settings.settings_screen.instellingen'),
              hairline: true,
              onBack: () => Navigator.of(context).maybePop(),
            ),
            Expanded(
              child: Material(
                color: AppTheme.paper,
                child: _list(settings, controller),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _list(ReadingSettings settings, ReadingSettingsController controller) {
    return ListView(
        padding: EdgeInsets.only(
          bottom: 40 + MediaQuery.viewPaddingOf(context).bottom,
        ),
        children: [
          _SettingsGroup(
            title: tr('settings.settings_screen.weergave'),
            first: true,
            children: [
              // Applies on the spot: main.dart watches the same stored value
              // and resolves AppTheme's brightness from it.
              _ThemePicker(
                selected: settings.themeMode,
                onChanged: (picked) {
                  if (picked != settings.themeMode) controller.setThemeMode(picked);
                },
              ),
            ],
          ),
          // The same settings the reader's Weergave sheet writes, through the
          // same controller, so the two places cannot drift apart.
          _SettingsGroup(
            title: tr('settings.settings_screen.leesweergave'),
            children: [
              _ReadingPreview(settings: settings),
              ...readingDisplayRows(settings: settings, controller: controller),
            ],
          ),

          const _LanguageSection(),

          // Dagdoel and the win-back mail switch (lib/features/daily_goal).
          const _DailyGoalSection(),

          const _NotificationsSection(),

          const _ProgressSection(),

          const _VriendenkringSection(),

          _SettingsGroup(
            title: tr('settings.settings_screen.opgeslagen-tekst'),
            // Below the card rather than in it: the books list is a card of
            // its own.
            footer: [
              Padding(
                padding: const EdgeInsets.fromLTRB(26, 10, 26, 0),
                child: Text(
                  tr('settings.settings_screen.hoofdstukken-die-je-leest-worden-opgeslagen', {'defaultMaxBytes': _formatBytes(ContentCache.defaultMaxBytes)}),
                  style: AppTheme.small,
                ),
              ),
              // The same list as the reader's offline sheet, so the answer to
              // "what is actually on my phone, and how do I get that space back"
              // is in both places a reader would look for it.
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 14, 20, 0),
                child: OfflineBooksList(),
              ),
            ],
            children: [
              SettingsRow(
                label: tr('settings.settings_screen.cache'),
                subtitle: _cacheBytes == null
                    ? tr('settings.settings_screen.berekenen')
                    : tr('settings.settings_screen.opgeslagen', {'cacheBytes': _formatBytes(_cacheBytes!)}),
                trailing: _RowButton(label: tr('settings.settings_screen.cache-legen'), onPressed: _clearCache),
              ),
              if (_pendingChanges > 0)
                SettingsRow(
                  label: tr('settings.settings_screen.synchronisatie'),
                  subtitle:
                      tr('settings.settings_screen.wijziging-wacht-op-synchronisatie', {'pendingChanges': _pendingChanges, 'en': _pendingChanges == 1 ? '' : tr('settings.settings_screen.en'), 'en2': _pendingChanges == 1 ? '' : tr('settings.settings_screen.en')}),
                  trailing: _RowButton(
                    label: tr('settings.settings_screen.nu-synchroniseren'),
                    onPressed: _syncPending,
                  ),
                ),
            ],
          ),

          const _MusicCreditsSection(),

          if (content.dutchExtras) const _SocialsSection(),
        ],
    );
  }
}

/// One account the app can be followed on: the row's label, the handle under
/// it, the icon in its trailing slot and the profile it opens.
class _SocialLink {
  const _SocialLink({
    required this.name,
    required this.handle,
    required this.url,
    required this.icon,
  });

  final String name;
  final String handle;
  final String url;
  final String icon;
}

/// The accounts that exist. Facebook and YouTube are coming and are one entry
/// each when they do - [_SocialsSection] draws whatever is in this list, so no
/// widget has to be touched for a third or fourth network.
final List<_SocialLink> _socialLinks = [
  _SocialLink(
    name: tr('settings.settings_screen.instagram'),
    handle: '@bijbelstudie.io',
    url: 'https://www.instagram.com/bijbelstudie.io',
    icon: LucideIcons.camera,
  ),
  _SocialLink(
    name: tr('settings.settings_screen.tiktok'),
    handle: '@bijbelstudie.io',
    url: 'https://www.tiktok.com/@bijbelstudie.io',
    icon: LucideIcons.music2,
  ),
];

/// "Volg ons" as the last group of the list: there for anyone who scrolls to
/// the end, never in front of a setting. Material has no brand glyphs, so each
/// row carries a plain icon next to the network's name, and the open_in_new
/// next to it says what the tap does - the profile opens in the browser or in
/// the network's own app, like every other external link in the app.
class _SocialsSection extends StatelessWidget {
  const _SocialsSection();

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return _SettingsGroup(
      title: tr('settings.settings_screen.volg-ons'),
      children: [
        for (final link in _socialLinks)
          SettingsRow(
            label: link.name,
            subtitle: link.handle,
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                LucideIcon(link.icon, size: 18, color: AppTheme.inkMuted),
                const SizedBox(width: 8),
                const _ExternalIcon(),
              ],
            ),
            onTap: () {
              final uri = Uri.tryParse(link.url);
              if (uri != null) {
                launchUrl(uri, mode: LaunchMode.externalApplication);
              }
            },
          ),
      ],
    );
  }
}

/// Who made the background music. Every recording is public domain or CC0, so
/// naming them is a courtesy rather than a licence term - and the source page
/// is one tap away for anyone who wants to check.
class _MusicCreditsSection extends StatelessWidget {
  const _MusicCreditsSection();

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return _SettingsGroup(
      title: tr('settings.settings_screen.muziek'),
      footer: [
        Padding(
          padding: const EdgeInsets.fromLTRB(26, 10, 26, 0),
          child: Text(
            tr('settings.settings_screen.de-achtergrondmuziek-komt-van-wikimedia-commons'),
            style: AppTheme.small,
          ),
        ),
      ],
      children: [
        for (final track in kMusicTracks)
          SettingsRow(
            label: '${track.artist} - ${track.title}',
            subtitle: '${track.category.label} · ${track.credit.performer} · '
                '${track.credit.licence}',
            trailing: const _ExternalIcon(),
            onTap: () {
              final uri = Uri.tryParse(track.credit.sourceUrl);
              if (uri != null) launchUrl(uri, mode: LaunchMode.externalApplication);
            },
          ),
      ],
    );
  }
}

/// OS-truth notification state for the master row - never taken from the stored
/// pref alone, so the switch cannot claim "on" after the OS revoked permission.
/// Extended from the old 1001..1014 check to any managed pending id.
final _notifStatusProvider = FutureProvider<ReminderStatus>((ref) async {
  return ref.watch(notificationServiceProvider).currentStatus();
});

String _fmtMinutes(int minutes) =>
    '${(minutes ~/ 60).toString().padLeft(2, '0')}:'
    '${(minutes % 60).toString().padLeft(2, '0')}';

/// The notifications block: a master switch, the day's text and the evening
/// reminder, each with its own time, the milestones, quiet hours, and a one-tap
/// "sla vandaag over". Full
/// opt-out is a single tap on the master row - no confirmation nag.
class _NotificationsSection extends ConsumerWidget {
  const _NotificationsSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (kIsWeb) return const SizedBox.shrink();

    final statusAsync = ref.watch(_notifStatusProvider);
    final prefs = ref.watch(notificationPrefsProvider);
    final prefsCtl = ref.read(notificationPrefsProvider.notifier);

    return statusAsync.when(
      loading: () => const SizedBox.shrink(),
      error: (_, _) => const SizedBox.shrink(),
      data: (status) {
        if (!status.available) return const SizedBox.shrink();
        final master = prefs.masterEnabled && status.permitted;

        // A settings change never changes the words, only when and which:
        // the cached schedule is reused.
        void bump() => ref
            .read(notificationReschedulerProvider)
            .requestReschedule(contentChanged: false);

        return _SettingsGroup(
          title: tr('settings.settings_screen.meldingen'),
          children: [
            SettingsRow(
              label: tr('settings.settings_screen.herinneringen'),
              subtitle: status.permitted
                  ? tr('settings.settings_screen.de-tekst-van-de-dag-en')
                  : tr('settings.settings_screen.zet-meldingen-aan-in-de-systeeminstellingen'),
              switchValue: master,
              onSwitchChanged: (on) async {
                if (on) {
                  final granted = await ref
                      .read(notificationServiceProvider)
                      .requestPermission();
                  // A denial is not stored as "off": the switch reads the OS
                  // state too, and granting later in the system settings
                  // should just start the reminders.
                  if (granted) await prefsCtl.setMasterEnabled(true);
                  if (!granted && context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                      content: Text(
                          tr('settings.settings_screen.meldingen-staan-uit-zet-ze-aan')),
                    ));
                  }
                } else {
                  await prefsCtl.setMasterEnabled(false);
                  await ref
                      .read(notificationServiceProvider)
                      .cancelAllManaged();
                }
                ref.invalidate(_notifStatusProvider);
                bump();
              },
            ),
            if (master) ...[
              _NotifTimeRow(
                title: tr('settings.settings_screen.tekst-van-de-dag'),
                subtitle: tr('settings.settings_screen.een-keer-per-dag-op-de'),
                enabled: prefs.verseEnabled,
                minutes: prefs.morningMinutes,
                onToggle: (v) async {
                  await prefsCtl.setDayText(enabled: v);
                  bump();
                },
                onPickTime: (m) async {
                  await prefsCtl.setDayText(minutes: m, enabled: true);
                  bump();
                },
              ),
              _NotifTimeRow(
                title: tr('settings.settings_screen.dagdoel-en-reeks'),
                subtitle:
                    tr('settings.settings_screen.alleen-als-je-doel-nog-niet'),
                enabled: prefs.eveningEnabled,
                minutes: prefs.eveningMinutes,
                onToggle: (v) async {
                  await prefsCtl.setEvening(enabled: v);
                  bump();
                },
                onPickTime: (m) async {
                  await prefsCtl.setEvening(minutes: m, enabled: true);
                  bump();
                },
              ),
              SettingsRow(
                label: tr('settings.settings_screen.mijlpalen'),
                subtitle: tr('settings.settings_screen.als-je-bijvoorbeeld-30-dagen-op'),
                switchValue: prefs.milestonesEnabled,
                onSwitchChanged: (v) async {
                  await prefsCtl.setMilestones(v);
                  bump();
                },
              ),
              _SubHeading(tr('settings.settings_screen.rust')),
              _QuietHoursRow(
                startMinutes: prefs.quietStartMinutes,
                endMinutes: prefs.quietEndMinutes,
                onChanged: (s, e) async {
                  await prefsCtl.setQuietHours(startMinutes: s, endMinutes: e);
                  bump();
                },
              ),
              SettingsRow(
                label: prefs.snoozedNow
                    ? tr('settings.settings_screen.meldingen-weer-aanzetten-voor-vandaag')
                    : tr('settings.settings_screen.sla-vandaag-over'),
                subtitle: prefs.snoozedNow
                    ? tr('settings.settings_screen.vandaag-blijft-het-stil')
                    : tr('settings.settings_screen.een-dag-geen-meldingen-morgen-gaat'),
                trailing: LucideIcon(
                  prefs.snoozedNow ? LucideIcons.bellRing : LucideIcons.alarmClock,
                  size: 20,
                  color: AppTheme.tealStrong,
                ),
                onTap: () async {
                  if (prefs.snoozedNow) {
                    await prefsCtl.clearSnooze();
                  } else {
                    await prefsCtl.snoozeToday();
                  }
                  bump();
                },
              ),
            ],
          ],
        );
      },
    );
  }
}

/// A small heading inside a group, splitting one block into parts.
class _SubHeading extends StatelessWidget {
  const _SubHeading(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: AppTheme.h3),
        ],
      ),
    );
  }
}

/// Voortgang: calmer motion and the public profile page, mirroring the
/// website's Instellingen section.
class _ProgressSection extends ConsumerWidget {
  const _ProgressSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progress = ref.watch(treeStateProvider).value;
    final notifier = ref.read(treeStateProvider.notifier);
    // `disabled` is the retired "Boom tonen" switch. The server hides the
    // public page while it is set, so switching the page on clears it.
    final isPublic = progress != null && progress.publicProfile && !progress.disabled;

    return _SettingsGroup(
      title: tr('settings.settings_screen.voortgang'),
      children: [
        SettingsRow(
          label: tr('settings.settings_screen.minder-beweging'),
          subtitle: tr('settings.settings_screen.geen-animaties-bij-je-reeks-en'),
          switchValue: progress?.reducedMotion ?? false,
          onSwitchChanged: progress == null
              ? null
              : (value) => notifier.setPrefs(reducedMotion: value),
        ),
        // Left out when it has nothing to show, so no double hairline.
        if (ref.watch(rankingProvider(RankingPeriod.all)).value != null)
          const RankingSwitchRow(),
        SettingsRow(
          label: tr('settings.settings_screen.openbaar-profiel'),
          subtitle:
              tr('settings.settings_screen.een-pagina-op-de-website-met'),
          switchValue: isPublic,
          onSwitchChanged: progress == null
              ? null
              : (value) async {
                  if (value && progress.disabled) {
                    await notifier.setPrefs(disabled: false);
                  }
                  await notifier.setPublicProfile(value);
                },
        ),
        if (isPublic) ...[
          SettingsRow(
            label: tr('settings.settings_screen.kopieer-link'),
            trailing: LucideIcon(LucideIcons.link, size: 19, color: AppTheme.tealStrong),
            onTap: () async {
              await Clipboard.setData(
                ClipboardData(text: publicProfileUrl(progress.seed)),
              );
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(tr('settings.settings_screen.link-gekopieerd')),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              }
            },
          ),
          SettingsRow(
            label: tr('settings.settings_screen.bekijken-op-de-website'),
            trailing: const _ExternalIcon(),
            // The page lives on the website; it opens in the browser, like
            // every other external link in the app.
            onTap: () {
              final uri = Uri.tryParse(publicProfileUrl(progress.seed));
              if (uri != null) {
                launchUrl(uri, mode: LaunchMode.externalApplication);
              }
            },
          ),
        ],
      ],
    );
  }
}

/// The Vriendenkring controls, mirroring the website's panel of the same name
/// (`components/settings/vriendenkringCopy.ts`, reused word for word in
/// `vriendenkring_copy.dart`).
///
/// Four switches: who may find you, and permission for each of the three
/// things that could land in your kring. Only Mijlpalen is read by the server
/// today, so the paragraph under the card says so out loud instead of letting
/// two switches imply an automatic sharing that no code does - a tekst van de
/// dag and a notitie reach the kring only through their own "Deel met je
/// vrienden".
///
/// Every switch writes one named path and then adopts whatever the server says
/// the settings now are; see [vriendenkringSettingsProvider].
class _VriendenkringSection extends ConsumerWidget {
  const _VriendenkringSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    AppTheme.dependOn(context);
    final settings = ref.watch(vriendenkringSettingsProvider).value;
    final notifier = ref.read(vriendenkringSettingsProvider.notifier);
    final share = settings?.autoShare;

    // Whether contact matching exists at all in this build and on this server.
    // It decides which of the two findability controls is drawn, and the
    // important word is "which": `POST /friends/discovery/hashes` sets
    // `discoverable` itself (service.ts), so the contacts tile and the plain
    // switch below write the same field, and exactly one of them may be on
    // screen. See the slot comment further down.
    final contactsOffered = ref.watch(contactDiscoveryOfferedProvider).value == true;

    // Null while the settings are still coming in, or after a failed read:
    // the rows then render dimmed and unflippable rather than inviting a tap
    // that would write a value nobody has read yet.
    ValueChanged<bool>? flip(VriendenkringSwitch which) {
      if (settings == null) return null;
      return (value) async {
        final messenger = ScaffoldMessenger.of(context);
        final result = await notifier.setSwitch(which, value);
        // Only a failure is worth a SnackBar: the switch itself is the
        // confirmation when it lands. The line is the server's own.
        if (!result.ok) {
          messenger.showSnackBar(
            SnackBar(
              content: Text(result.message),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      };
    }

    return _SettingsGroup(
      title: kring.vriendenkringSectionTitle,
      footer: [
        Padding(
          padding: const EdgeInsets.fromLTRB(26, 10, 26, 0),
          child: Text(kring.autoShareFootnote, style: AppTheme.small),
        ),
      ],
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 2),
          child: Text(
            kring.vriendenkringSectionSubtitle,
            style: AppTheme.meta,
          ),
        ),
        // ---------------------------------------------------------------
        // THE CONTACTS FLOW - the slot that was left here, now filled.
        //
        // There is exactly one findability control, as the slot asked, but it
        // is the contacts tile rather than the plain switch when contact
        // matching is live. Both write `discoverable`: the plain row writes
        // only the flag, while the tile also uploads (or deletes) the hashed
        // number and e-mail that make the flag mean anything. A flag on
        // without hashes is a promise nobody can keep - no address book can
        // match you - and turning the plain row off leaves the hashes behind,
        // so the tile is the honest one wherever it can take.
        //
        // When contact matching is off (no `CONTACT_MATCHING` dart-define or
        // no server pepper) the tile renders nothing by itself, so the plain
        // row stands in and the section is never left with a lone header.
        // ---------------------------------------------------------------
        if (!contactsOffered)
          SettingsRow(
            label: kring.discoverableLabel,
            subtitle: kring.discoverableHint,
            switchValue: settings?.discoverable ?? false,
            onSwitchChanged: flip(VriendenkringSwitch.discoverable),
          ),
        if (contactsOffered) const _FindableRow(),
        // Only where contacts can be connected at all: the codes it is about
        // are sent by the contacts flow and nothing else.
        if (contactsOffered)
          SettingsRow(
            label: kring.contactAlertsLabel,
            subtitle: kring.contactAlertsHint,
            switchValue: settings?.contactJoinAlerts ?? true,
            onSwitchChanged: flip(VriendenkringSwitch.contactJoinAlerts),
          ),
        // Only when there is something to forget: offering it to a reader who
        // never made themselves findable is a row that does nothing and a
        // sentence that worries them for no reason.
        if (contactsOffered &&
            ((settings?.hasContactHashes ?? false) || (settings?.contactBookSize ?? 0) > 0))
          const _ForgetContactsRow(),

        SettingsRow(
          label: kring.autoShareMilestonesLabel,
          subtitle: kring.autoShareMilestonesHint,
          switchValue: share?.milestones ?? true,
          onSwitchChanged: flip(VriendenkringSwitch.milestones),
        ),
        SettingsRow(
          label: kring.autoShareVersesLabel,
          subtitle: kring.autoShareVersesHint,
          switchValue: share?.verses ?? false,
          onSwitchChanged: flip(VriendenkringSwitch.verses),
        ),
        SettingsRow(
          label: kring.autoShareNotesLabel,
          subtitle: kring.autoShareNotesHint,
          switchValue: share?.notes ?? false,
          onSwitchChanged: flip(VriendenkringSwitch.notes),
        ),
        // Only when there is something to forget. Offering it to a reader who
        // never let the app read their contacts is a row that does nothing
        // and a sentence that worries them for no reason.
        //
        // Skipped when contact matching is live: [ForgetContactsTile] above
        // is then the one way out, and it clears the app's own local traces
        // (the matched ids, the recorded disclosure, the findability mirror)
        // as well as the hashes on the server, which this row cannot.
        if (!contactsOffered &&
            settings != null &&
            (settings.hasContactHashes || settings.contactBookSize > 0))
          SettingsRow(
            label: kring.forgetContactsLabel,
            subtitle: kring.forgetContactsHint,
            trailing: _RowButton(
              label: kring.forgetContactsAction,
              onPressed: () => _forgetContacts(context, notifier),
            ),
          ),
      ],
    );
  }

  /// Confirms, then really deletes - the hashes are gone server-side, which is
  /// the whole point of the row, so it may not happen on a mis-tap.
  Future<void> _forgetContacts(
    BuildContext context,
    VriendenkringSettingsNotifier notifier,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => _SettingsDialog(
        title: kring.forgetContactsConfirmTitle,
        cancel: () => Navigator.of(dialogContext).pop(false),
        confirm: AppButton(
          label: kring.forgetContactsConfirmAction,
          kind: AppButtonKind.danger,
          onPressed: () => Navigator.of(dialogContext).pop(true),
        ),
        child: Text(kring.forgetContactsConfirmBody, style: AppTheme.body),
      ),
    );
    if (confirmed != true) return;

    final ok = await notifier.forgetContacts();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          ok ? kring.forgetContactsDone : tr('settings.settings_screen.dat-is-niet-gelukt-probeer-het'),
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}

/// [FindableSwitchTile] as a settings row, so it gets the card's hairlines.
///
/// The tile draws its own [AppCard] by default, which would be a card inside a
/// card here; `showCard: false` hands over the bare row and this adds the
/// padding the rest of the group uses. It self-gates on
/// `contactDiscoveryOfferedProvider` too, so this is belt and braces.
class _FindableRow extends StatelessWidget implements SettingsRowLike {
  const _FindableRow();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.fromLTRB(16, 12, 12, 12),
      child: FindableSwitchTile(showCard: false),
    );
  }
}

/// "Mijn contactgegevens vergeten" as a settings row. See [_FindableRow].
class _ForgetContactsRow extends StatelessWidget implements SettingsRowLike {
  const _ForgetContactsRow();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.fromLTRB(8, 2, 8, 2),
      child: Align(alignment: Alignment.centerLeft, child: ForgetContactsTile()),
    );
  }
}

/// A reminder with a time: the switch arms it, the time button (only shown
/// while armed) opens the picker. Tapping the row itself flips the switch.
class _NotifTimeRow extends StatelessWidget implements SettingsRowLike {
  const _NotifTimeRow({
    required this.title,
    required this.enabled,
    required this.minutes,
    required this.onToggle,
    required this.onPickTime,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final bool enabled;
  final int minutes;
  final ValueChanged<bool> onToggle;
  final ValueChanged<int> onPickTime;

  @override
  Widget build(BuildContext context) {
    return SettingsRow(
      label: title,
      subtitle: subtitle ?? (enabled ? tr('settings.settings_screen.elke-keer-om', {'minutes': _fmtMinutes(minutes)}) : tr('settings.settings_screen.uit')),
      trailing: enabled ? _TimeButton(minutes: minutes, onPicked: onPickTime) : null,
      switchValue: enabled,
      onSwitchChanged: onToggle,
    );
  }
}

class _QuietHoursRow extends StatelessWidget implements SettingsRowLike {
  const _QuietHoursRow({
    required this.startMinutes,
    required this.endMinutes,
    required this.onChanged,
  });

  final int startMinutes;
  final int endMinutes;
  final void Function(int? start, int? end) onChanged;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return SettingsRow(
      label: tr('settings.settings_screen.stille-uren'),
      subtitle: tr('settings.settings_screen.geen-meldingen-tussen-deze-tijden'),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _TimeButton(minutes: startMinutes, onPicked: (m) => onChanged(m, null)),
          Text('-', style: AppTheme.bodyMuted),
          _TimeButton(minutes: endMinutes, onPicked: (m) => onChanged(null, m)),
        ],
      ),
    );
  }
}

/// A compact text button for the trailing slot of a row, sized to the row
/// rather than to the 48px tap target a bare TextButton would claim.
class _RowButton extends StatelessWidget {
  const _RowButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: AppButton(
        label: label,
        kind: AppButtonKind.secondary,
        size: AppButtonSize.small,
        expand: false,
        onPressed: onPressed,
      ),
    );
  }
}

/// `08:00` as a button that opens the time picker.
class _TimeButton extends StatelessWidget {
  const _TimeButton({required this.minutes, required this.onPicked});

  final int minutes;
  final ValueChanged<int> onPicked;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Material(
        color: AppTheme.surface,
        shape: StadiumBorder(side: BorderSide(color: AppTheme.rule)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: () async {
            final picked = await showDialog<int>(
              context: context,
              builder: (_) => _TimeDialog(minutes: minutes),
            );
            if (picked != null) onPicked(picked);
          },
          child: Container(
            height: 34,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 13),
            child: Text(
              _fmtMinutes(minutes),
              style: AppTheme.body.copyWith(
                fontSize: 13.5,
                height: 1.2,
                fontWeight: FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A white 342 wide dialog with "Annuleren" beside the action.
class _SettingsDialog extends StatelessWidget {
  const _SettingsDialog({
    required this.title,
    required this.child,
    required this.cancel,
    required this.confirm,
  });

  final String title;
  final Widget child;
  final VoidCallback cancel;
  final Widget confirm;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      backgroundColor: AppTheme.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: AppTheme.h2),
            const SizedBox(height: 8),
            child,
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: AppButton(
                    label: tr('settings.settings_screen.annuleren'),
                    kind: AppButtonKind.secondary,
                    onPressed: cancel,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(child: confirm),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// "Kies een tijd": hours and minutes with arrows, or typed. Pops minutes past
/// midnight.
class _TimeDialog extends StatefulWidget {
  const _TimeDialog({required this.minutes});

  final int minutes;

  @override
  State<_TimeDialog> createState() => _TimeDialogState();
}

class _TimeDialogState extends State<_TimeDialog> {
  late final _hour = TextEditingController(text: _two(widget.minutes ~/ 60));
  late final _minute = TextEditingController(text: _two(widget.minutes % 60));

  static String _two(int n) => '$n'.padLeft(2, '0');

  @override
  void dispose() {
    _hour.dispose();
    _minute.dispose();
    super.dispose();
  }

  Widget _column(TextEditingController c, String name, int step, int count) {
    void turn(int by) =>
        c.text = _two(((int.tryParse(c.text) ?? 0) + by) % count);
    OutlineInputBorder border(Color color) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: color),
    );
    return Column(
      children: [
        IconButton(
          tooltip: tr('settings.settings_screen.later', {'name': name}),
          onPressed: () => turn(step),
          icon: LucideIcon(LucideIcons.chevronUp, size: 22, color: AppTheme.inkMuted),
        ),
        SizedBox(
          width: 76,
          child: TextField(
            controller: c,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            maxLength: 2,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            style: AppTheme.h1,
            decoration: InputDecoration(
              counterText: '',
              filled: true,
              fillColor: AppTheme.sunken,
              contentPadding: const EdgeInsets.symmetric(vertical: 14),
              enabledBorder: border(AppTheme.ruleStrong),
              border: border(AppTheme.ruleStrong),
              focusedBorder: border(AppTheme.lightTeal),
            ),
          ),
        ),
        IconButton(
          tooltip: tr('settings.settings_screen.eerder', {'name': name}),
          onPressed: () => turn(-step),
          icon: LucideIcon(LucideIcons.chevronDown, size: 22, color: AppTheme.inkMuted),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return _SettingsDialog(
      title: tr('settings.settings_screen.kies-een-tijd'),
      cancel: () => Navigator.of(context).pop(),
      confirm: AppButton(
        label: tr('settings.settings_screen.ok'),
        onPressed: () {
          final h = (int.tryParse(_hour.text) ?? 0).clamp(0, 23);
          final m = (int.tryParse(_minute.text) ?? 0).clamp(0, 59);
          Navigator.of(context).pop(h * 60 + m);
        },
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _column(_hour, tr('settings.settings_screen.uur'), 1, 24),
          const SizedBox(width: 10),
          Text(':', style: AppTheme.h1),
          const SizedBox(width: 10),
          _column(_minute, tr('settings.settings_screen.minuten'), 5, 60),
        ],
      ),
    );
  }
}

class _ExternalIcon extends StatelessWidget {
  const _ExternalIcon();

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return LucideIcon(LucideIcons.externalLink, size: 17, color: AppTheme.tealStrong);
  }
}

/// Dagdoel and the win-back mail switch; both are stored on the account.
class _DailyGoalSection extends ConsumerStatefulWidget {
  const _DailyGoalSection();

  @override
  ConsumerState<_DailyGoalSection> createState() => _DailyGoalSectionState();
}

class _DailyGoalSectionState extends ConsumerState<_DailyGoalSection> {
  bool? _mail;

  void _failed() {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(tr('settings.settings_screen.opslaan-is-niet-gelukt-probeer-het')),
    ));
  }

  Future<void> _setMail(bool next) async {
    final before = _mail;
    setState(() => _mail = next);
    try {
      await ref
          .read(apiClientProvider)
          .dio
          .patch<dynamic>('/email-prefs', data: {'winback': next});
    } catch (_) {
      if (!mounted) return;
      setState(() => _mail = before);
      _failed();
    }
  }

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final state = ref.watch(dailyGoalProvider);
    final p = state.progress;
    final mail = kIsWeb ? null : _mail ?? ref.watch(winbackMailPrefProvider).value;
    return _SettingsGroup(
      title: tr('settings.settings_screen.dagdoel'),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 13),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                p.reached
                    ? tr('settings.settings_screen.vandaag-gehaald-minuten', {'minutes': p.minutes})
                    : tr('settings.settings_screen.vandaag-van-minuten-gelezen', {'minutesRead': p.minutesRead, 'minutes': p.minutes}),
                style: AppTheme.meta,
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  for (final (i, minutes) in kDailyGoalOptions.indexed) ...[
                    if (i > 0) const SizedBox(width: 8),
                    Expanded(
                      child: _goal(
                        minutes,
                        state.goal.chosen && state.goal.minutes == minutes,
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
        if (!kIsWeb)
          SettingsRow(
            label: tr('settings.settings_screen.mail-als-ik-een-tijdje-weg'),
            subtitle: tr('settings.settings_screen.na-3-7-en-14-dagen'),
            switchValue: mail ?? true,
            onSwitchChanged: mail == null ? null : _setMail,
          ),
      ],
    );
  }

  Widget _goal(int minutes, bool selected) {
    final color = selected ? AppTheme.tealStrong : AppTheme.inkSoft;
    return Semantics(
      label: tr('settings.settings_screen.minuten-per-dag', {'minutes': minutes}),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 3),
        child: AppTile(
          selected: selected,
          padding: const EdgeInsets.symmetric(vertical: 8),
          onTap: () async {
            final ok = await ref
                .read(dailyGoalProvider.notifier)
                .choose(minutes, source: 'settings');
            if (!ok && mounted) _failed();
          },
          child: Column(
            children: [
              Text('$minutes', style: AppTheme.h2.copyWith(height: 1.2, color: color)),
              Text(tr('settings.settings_screen.min'), style: AppTheme.small.copyWith(color: color)),
            ],
          ),
        ),
      ),
    );
  }
}

/// A few verses as the reader settings would show them.
class _ReadingPreview extends StatelessWidget {
  const _ReadingPreview({required this.settings});

  final ReadingSettings settings;

  static final _verses = [
    tr('settings.settings_screen.in-den-beginne-schiep-god-den'),
    tr('settings.settings_screen.de-aarde-nu-was-woest-en'),
    tr('settings.settings_screen.en-god-zeide-daar-zij-licht'),
  ];

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final style = TextStyle(
      fontFamily: settings.fontFamily.fontName,
      fontSize: const [15.0, 17.0, 20.0, 23.0][settings.fontSize.index],
      height: const [1.4, 1.6, 1.8, 2.05][settings.lineHeight.index],
      letterSpacing: const [-0.3, 0.0, 0.6, 1.2][settings.letterSpacing.index],
      color: AppTheme.readerInk,
    );
    return SizedBox(
      height: 196,
      child: ColoredBox(
        color: AppTheme.sunken,
        child: Stack(
          children: [
            Positioned.fill(
              child: SingleChildScrollView(
                physics: const NeverScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 13, 16, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tr('settings.settings_screen.voorbeeld-genesis-1'),
                      style: AppTheme.small.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 5),
                    Text.rich(
                      TextSpan(
                        children: [
                          for (var i = 0; i < _verses.length; i++) ...[
                            if (settings.showVerseNumbers)
                              WidgetSpan(
                                child: Padding(
                                  padding: const EdgeInsets.only(right: 4),
                                  child: Text(
                                    '${i + 1}',
                                    style: AppTheme.small.copyWith(
                                      fontSize: 11,
                                      height: 1,
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.tealStrong,
                                    ),
                                  ),
                                ),
                              ),
                            TextSpan(text: '${_verses[i]} '),
                          ],
                        ],
                      ),
                      style: style,
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 34,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [AppTheme.sunken.withValues(alpha: 0), AppTheme.sunken],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One block of the settings list: a small uppercase title over a card that
/// holds its [children], with hairlines between consecutive rows. [footer]
/// sits under the card, on the page, for notes and anything that is a card of
/// its own.
class _SettingsGroup extends StatelessWidget {
  const _SettingsGroup({
    required this.title,
    required this.children,
    this.footer = const [],
    this.first = false,
  });

  final String title;
  final List<Widget> children;
  final List<Widget> footer;
  final bool first;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(height: first ? 8 : 24),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
          child: Text(title.toUpperCase(), style: AppTheme.eyebrow),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: SettingsCard(children: children),
        ),
        ...footer,
      ],
    );
  }
}

/// The Thema choice as three small screens - light, dark, and half of each for
/// "follow the device" - each over a radio with its label. The chosen screen
/// gets an accent border.
class _ThemePicker extends StatelessWidget {
  const _ThemePicker({required this.selected, required this.onChanged});

  final ThemeMode selected;
  final ValueChanged<ThemeMode> onChanged;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(tr('settings.settings_screen.thema'), style: settingsLabelStyle),
          const SizedBox(height: 11),
          Row(
            children: [
              for (final mode in ThemeModeLabelX.pickerOrder) ...[
                if (mode != ThemeModeLabelX.pickerOrder.first) const SizedBox(width: 10),
                Expanded(
                  child: _ThemeTile(
                    mode: mode,
                    selected: mode == selected,
                    onTap: () => onChanged(mode),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _ThemeTile extends StatelessWidget {
  const _ThemeTile({required this.mode, required this.selected, required this.onTap});

  final ThemeMode mode;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const light = _MiniScreen(
      background: AppTheme.lightPaperRaised,
      line: AppTheme.lightRuleStrong,
    );
    const dark = _MiniScreen(
      background: AppTheme.darkPaper,
      line: AppTheme.darkRuleStrong,
    );
    final screen = switch (mode) {
      ThemeMode.light => light,
      ThemeMode.dark => dark,
      ThemeMode.system => Stack(
        fit: StackFit.expand,
        children: [
          light,
          ClipRect(clipper: _RightHalfClipper(), child: dark),
        ],
      ),
    };

    // The container insets its child by the border width, so the mini screen has
    // to clip to the border's inner curve - the container's own clip follows the
    // outer radius, which lets the child's corners cover the border there.
    final borderWidth = selected ? 2.0 : 1.0;

    return Semantics(
      button: true,
      selected: selected,
      label: mode.label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          if (!selected) AppHaptics.selection();
          onTap();
        },
        child: Column(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              height: 76,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                border: Border.all(
                  color: selected ? AppTheme.lightTeal : AppTheme.ruleStrong,
                  width: borderWidth,
                ),
                boxShadow: [
                  BoxShadow(
                    color: selected ? AppTheme.lightTeal : AppTheme.ruleStrong,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppTheme.radiusMd - borderWidth),
                clipBehavior: Clip.antiAlias,
                child: screen,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: selected ? AppTheme.lightTeal : AppTheme.ruleStrong,
                      width: selected ? 5 : 2,
                    ),
                  ),
                ),
                const SizedBox(width: 7),
                Flexible(
                  child: Text(
                    mode.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: settingsLabelStyle.copyWith(
                      color: selected ? AppTheme.ink : AppTheme.inkMuted,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// A phone screen in miniature: three lines of "text" on a fixed background.
class _MiniScreen extends StatelessWidget {
  const _MiniScreen({required this.background, required this.line});

  final Color background;
  final Color line;

  @override
  Widget build(BuildContext context) {
    Widget bar(double widthFactor) => FractionallySizedBox(
      widthFactor: widthFactor,
      alignment: Alignment.centerLeft,
      child: Container(
        height: 5,
        decoration: BoxDecoration(
          color: line,
          borderRadius: BorderRadius.circular(AppTheme.radiusPill),
        ),
      ),
    );
    return ColoredBox(
      color: background,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [bar(0.8), const SizedBox(height: 7), bar(0.95), const SizedBox(height: 7), bar(0.6)],
        ),
      ),
    );
  }
}

class _RightHalfClipper extends CustomClipper<Rect> {
  @override
  Rect getClip(Size size) => Rect.fromLTRB(size.width / 2, 0, size.width, size.height);

  @override
  bool shouldReclip(_RightHalfClipper oldClipper) => false;
}

String _formatBytes(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} kB';
  return '${sizeDecimal((bytes / (1024 * 1024)).toStringAsFixed(1))} MB';
}

/// The app's language: the phone's, or one picked here. The language is fixed
/// while the app runs, so a choice takes effect at the next start.
class _LanguageSection extends StatefulWidget {
  const _LanguageSection();

  @override
  State<_LanguageSection> createState() => _LanguageSectionState();
}

class _LanguageSectionState extends State<_LanguageSection> {
  String? _chosen;

  @override
  void initState() {
    super.initState();
    storedLocale().then((code) {
      if (mounted) setState(() => _chosen = code);
    }).catchError((_) {});
  }

  Future<void> _choose(AppLocale? locale) async {
    if (locale?.code == _chosen) return;
    await storeLocale(locale);
    if (!mounted) return;
    setState(() => _chosen = locale?.code);
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(tr('settings.settings_screen.taal-gewijzigd')),
        content: Text(tr('settings.settings_screen.sluit-de-app-helemaal-af-en')),
        actions: [TextButton(onPressed: () => Navigator.of(dialogContext).pop(), child: Text(tr('settings.settings_screen.oke')))],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    // A language is listed under its own name, whatever the app speaks now.
    final options = <(AppLocale?, String)>[
      (null, tr('settings.settings_screen.taal-van-je-telefoon')),
      (AppLocale.nl, 'Nederlands'), // i18n-ignore
      (AppLocale.de, 'Deutsch'), // i18n-ignore
      (AppLocale.en, 'English'), // i18n-ignore
      (AppLocale.es, 'Español'), // i18n-ignore
      (AppLocale.pt, 'Português'), // i18n-ignore
      (AppLocale.fr, 'Français'), // i18n-ignore
    ];
    return _SettingsGroup(
      title: tr('settings.settings_screen.taal'),
      children: [
        for (final (locale, name) in options)
          SettingsRow(
            label: name,
            trailing: locale?.code == _chosen ? Icon(Icons.check, size: 20, color: AppTheme.tealStrong) : const SizedBox(width: 20),
            onTap: () => _choose(locale),
          ),
      ],
    );
  }
}
