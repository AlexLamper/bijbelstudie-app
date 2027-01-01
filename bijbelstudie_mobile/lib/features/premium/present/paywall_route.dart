import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../domain/personal_plan.dart';
import 'pro_access_provider.dart';
import '../../../i18n/i18n.dart';

/// The one place that decides *which* road to the paywall a reader takes.
///
/// There are two, and the difference is whether the reader has already said
/// what they want:
///
///  * **Discovery** - the 24h promo on Start, or "Bekijk Pro" on Profiel. They
///    asked for nothing in particular, so the pitch (`/pro-intro`, three
///    screens: goal, demo, benefits) is doing real work. Pass no [PaywallGate].
///  * **A stated want** - they tried to open a commentary, ran out of AI
///    questions, hit the note limit. They said it by being blocked. Asking
///    "Wat wil je uit bijbelstudie halen?" asks a question they just answered,
///    and every screen between wanting to pay and being able to is somewhere
///    to lose them. Pass the [PaywallGate] and they land on the price.
///
/// Every surface goes through [openPaywall] rather than writing a path, so the
/// two roads cannot drift apart again - the last time each caller spelled out
/// its own `/pro-intro?source=...`, one of them had been reporting the wrong
/// source for every gated surface it served.
enum PaywallGate {
  aiLimit(
    id: 'ai',
    source: 'app_ai',
    reasonKey: 'premium.paywall_route.je-gratis-ai-vragen-voor-vandaag',
    benefit: 'Meer AI-vragen', // i18n-ignore
  ),
  commentary(
    id: 'commentary',
    source: 'app_commentary',
    reasonKey: 'premium.paywall_route.dit-commentaar-hoort-bij-pro',
    benefit: 'Alle commentaren', // i18n-ignore
  ),
  originalText(
    id: 'grondtekst',
    source: 'app_grondtekst',
    reasonKey: 'premium.paywall_route.de-grondtekst-hoort-bij-pro',
    benefit: 'Grondtekst', // i18n-ignore
  ),
  offline(
    id: 'offline',
    source: 'app_offline',
    reasonKey: 'premium.paywall_route.offline-lezen-hoort-bij-pro',
    benefit: 'Offline lezen', // i18n-ignore
  ),
  crossrefs(
    id: 'crossrefs',
    source: 'app_crossrefs',
    reasonKey: 'premium.paywall_route.alle-verwante-bijbelteksten-horen-bij-pro',
  ),
  groups(
    id: 'groepen',
    source: 'app_groups',
    reasonKey: 'premium.paywall_route.je-kunt-een-groep-gratis-leiden',
  ),
  // The reason line says no more than the server's own `NOTE_LIMIT_REACHED`
  // message the reader has just been shown, which names the number itself.
  notes(
    id: 'notities',
    source: 'app_notes',
    reasonKey: 'premium.paywall_route.je-hebt-je-gratis-notities-gebruikt',
    benefit: 'Onbeperkt notities', // i18n-ignore
  ),
  // Pressing play in "Kies muziek" without Pro. Its own source since the
  // allowlist grew per-gate values; it used to share the reader's
  // `app_study` with commentary, grondtekst and offline.
  music(
    id: 'muziek',
    source: 'app_music',
    reasonKey: 'premium.paywall_route.achtergrondmuziek-hoort-bij-pro',
    benefit: 'Achtergrondmuziek', // i18n-ignore
  ),
  // Out of energy: a free account cannot start anything new until tomorrow.
  // A lesson already begun always opens.
  lessons(
    id: 'lessen',
    source: 'app_lessons',
    reasonKey: 'premium.paywall_route.je-energie-voor-vandaag-is-op',
  );

  const PaywallGate({
    required this.id,
    required this.source,
    required this.reasonKey,
    this.benefit,
  });

  /// Carried in `?gate=` and read back by `PremiumScreen`. Kept separate from
  /// [source] on purpose: [source] is an analytics value checked against the
  /// server's allowlist, this is only ever used to pick copy on screen, so a
  /// new gate here can never cause a dropped event.
  final String id;

  /// `?source=` for the paywall's own `pricing_viewed`. These strings are on
  /// the server allowlist (`lib/analyticsSchema.ts`, website repo) - reuse one,
  /// never invent one, or the event is dropped silently.
  final String source;

  /// One line, shown above the price, naming what the reader was just trying
  /// to do. This is the whole job the three pitch screens were doing for a
  /// reader who already knew what they wanted.
  final String reasonKey;
  String get reason => tr(reasonKey);

  /// The `kProBenefits` title to lift to the top of the paywall's list, when
  /// this gate matches one. A reader who came for commentaries should not find
  /// "Alle commentaren" third in a generic list.
  final String? benefit;

  /// The reverse-trial feature behind this gate: when it is the reader's
  /// personal limit, the paywall leads with their own numbers for it.
  ProFeature? get feature => switch (this) {
    PaywallGate.aiLimit => ProFeature.ai,
    PaywallGate.notes => ProFeature.notes,
    PaywallGate.commentary || PaywallGate.originalText || PaywallGate.crossrefs => ProFeature.study,
    PaywallGate.music || PaywallGate.offline => ProFeature.audio,
    PaywallGate.lessons => ProFeature.studies,
    PaywallGate.groups => null,
  };

  static PaywallGate? fromId(String? id) {
    if (id == null) return null;
    for (final gate in PaywallGate.values) {
      if (gate.id == id) return gate;
    }
    return null;
  }
}

/// Opens the paywall by the right road. See [PaywallGate].
///
/// [gate] null means discovery: the three-screen pitch first. A [gate] means
/// the reader is blocked on something specific and goes straight to the price
/// with that reason named above it.
///
/// Deliberately does not report anything. The gated surfaces already track
/// their own `paywall_cta_clicked` with their own surface - this would either
/// double-count them or quietly replace surfaces that are on the server
/// allowlist with ones that are not.
void openPaywall(BuildContext context, {PaywallGate? gate, String? source}) {
  final router = GoRouter.of(context);
  if (gate == null) {
    // After the reverse trial the reader's own numbers say more than the
    // three-screen pitch: they already know the app, and the paywall leads
    // with the feature they used most.
    final personal = _hasPersonalPitch(context);
    router.push(personal
        ? '/premium?source=${source ?? 'app_funnel'}'
        : '/pro-intro?source=${source ?? 'app_funnel'}');
    return;
  }
  router.push('/premium?source=${source ?? gate.source}&gate=${gate.id}');
}

/// [openPaywall] for a caller that is about to lose its own `BuildContext` -
/// a sheet it pops first, a snackbar action whose host is already gone. The
/// router outlives both; capture it before the pop and hand it over.
void openPaywallWith(GoRouter? router, {PaywallGate? gate, String? source}) {
  if (router == null) return;
  if (gate == null) {
    router.push('/pro-intro?source=${source ?? 'app_funnel'}');
    return;
  }
  router.push('/premium?source=${source ?? gate.source}&gate=${gate.id}');
}

bool _hasPersonalPitch(BuildContext context) {
  try {
    return ProviderScope.containerOf(context, listen: false).read(personalPitchProvider) != null;
  } catch (_) {
    return false;
  }
}
