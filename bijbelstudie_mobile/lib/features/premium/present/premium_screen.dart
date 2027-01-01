import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/config/app_config.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_button.dart';
import '../../../core/ui/lucide_icon.dart';
import '../../../core/ui/page_header.dart';
import '../../onboarding/present/onboarding_ui.dart';
import '../../../core/analytics/analytics.dart';
import '../../profile/present/profile_provider.dart';
import '../data/paywall_goal.dart';
import '../domain/paywall_copy.dart';
import '../domain/personal_plan.dart';
import '../domain/price_framing.dart';
import '../domain/pro_benefits.dart';
import 'paywall_route.dart';
import 'premium_controller.dart';
import 'pro_paywall_view.dart';
import 'pro_access_provider.dart';
import '../domain/store_copy.dart';
import '../../../i18n/i18n.dart';

enum _ProPlan { weekly, yearly }

/// The paywall.
///
/// Guideline 3.1.1: StoreKit products only. There is deliberately no Stripe
/// link, no "abonneer op onze website", and no external purchase URL anywhere
/// in this file - on the EU storefront that is an automatic rejection. Users
/// who already pay on the web keep Pro through `/api/v1/me` and are shown a
/// status card instead of a purchase button.
class PremiumScreen extends ConsumerStatefulWidget {
  const PremiumScreen({super.key, this.source, this.gate, this.onboarding = false});

  /// Which surface sent the user here, so the contextual paywalls can be ranked
  /// against each other. Validated against the server allowlist before it is
  /// reported; anything unrecognised is dropped server-side.
  final String? source;

  /// Set when the reader was sent here by a specific thing they could not do,
  /// rather than by browsing. They skipped the three pitch screens on the way
  /// in (see [openPaywall]), so this is what pays that back: the gate names
  /// the reason above the price, and lifts its own benefit to the top of the
  /// list. Null for a reader who arrived through the pitch or from Profiel,
  /// and the screen is exactly as it was.
  final PaywallGate? gate;

  /// The paywall step at the end of the setup wizard (`?onboarding=1`). It
  /// opens with "Begin direct met Bijbelstudie", has no X - the way on is a
  /// quiet "Ga verder met de gratis versie" link that appears after a few
  /// seconds - and leaving or buying goes on to the tour rather than back.
  final bool onboarding;

  /// The onboarding headline (Alex, 29 Oct; reworded Dec 2026).
  static final onboardingHeadline = tr('premium.premium_screen.begin-direct-met-bijbelstudie');

  @override
  ConsumerState<PremiumScreen> createState() => _PremiumScreenState();
}

class _PremiumScreenState extends ConsumerState<PremiumScreen> {
  // Weekly is the default: it is the plan with the 7-day trial.
  _ProPlan _selectedPlan = _ProPlan.weekly;

  /// Set once the purchase is confirmed and the celebration is on its way in,
  /// so the paywall underneath does not swap to the "Je hebt Pro" state
  /// during the transition.
  bool _celebrating = false;

  @override
  void initState() {
    super.initState();
    // Funnel entry, recorded once per visit rather than per rebuild. A
    // subscriber reaching this route sees their status, not prices, so that
    // is not a pricing view.
    if (!ref.read(hasProProvider) || ref.read(isTrialProProvider)) {
      // A gate refused because of the reader's PERSONAL limit (after the
      // reverse trial), not the normal free one: counted per feature, and the
      // paywall view is attributed to it.
      final limited = ref.read(limitedFeatureProvider);
      final personalHit = limited != null && widget.gate?.feature == limited;
      if (personalHit) {
        ref.read(analyticsProvider).track(AnalyticsEvents.personalLimitHit, {'feature': limited.id});
      }
      ref.read(analyticsProvider).track(AnalyticsEvents.pricingViewed, {
        'source': personalHit ? 'app_personal_limit' : (widget.source ?? 'direct'),
        'logged_in': 'yes',
      });
    }

    // The controller loads prices once for the whole app run, so a load that
    // failed at launch would otherwise leave this screen showing "-" forever.
    // Re-entering the paywall is exactly the moment to try again.
    //
    // Anything that is not `ready` gets a fresh attempt, not just `unavailable`.
    // A load that never settled leaves the status on `loading`, which is the
    // one state the old condition refused to retry - so the screen sat on its
    // spinner permanently. The controller de-duplicates against the attempt
    // already in flight, so this costs nothing when a load really is running.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (ref.read(premiumControllerProvider).priceStatus != PriceStatus.ready) {
        ref.read(premiumControllerProvider.notifier).loadPrices();
      }
    });
  }

  void _selectPlan(_ProPlan plan) {
    setState(() => _selectedPlan = plan);
    ref.read(analyticsProvider).track(AnalyticsEvents.planSelected, {
      'interval': plan == _ProPlan.yearly ? 'annual' : 'weekly',
      'logged_in': 'yes',
    });
  }

  /// Reached only once the server confirms Pro (a purchase, or a restore that
  /// activated it), so the promise holds: the gated features are unlocked by
  /// the time the celebration is on screen.
  ///
  /// `pushReplacement`, not `push`: the paywall leaves the stack, so leaving
  /// the celebration - its button or the system back - lands wherever the
  /// paywall was opened from and can never return to the paywall.
  void _celebrate() {
    if (_celebrating) return;
    setState(() => _celebrating = true);
    context.pushReplacement(widget.onboarding ? '/pro-welkom?then=tour' : '/pro-welkom');
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<PremiumState>(premiumControllerProvider, (previous, next) {
      if (next.status == PurchaseStatus.success) {
        _celebrate();
        ref.read(premiumControllerProvider.notifier).clearStatus();
      }
      if (next.status == PurchaseStatus.error && next.errorMessage != null) {
        ref.read(premiumControllerProvider.notifier).clearStatus();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(next.errorMessage!)),
        );
      }
    });

    final premiumState = ref.watch(premiumControllerProvider);
    final profile = ref.watch(profileProvider).value;
    final isLoading = premiumState.status == PurchaseStatus.loading;
    // The guard: a subscriber who reaches this route - a stale link, a surface
    // that has not caught up yet - is shown their status, never prices. Held
    // back while a purchase is still settling with the server, or the store's
    // answer would swap the screen out from under the spinner.
    //
    // Pro that is only the reverse trial is not a subscription: nothing was
    // bought, so that reader is shown the prices (with a line about their Pro
    // days) - never a store subscriber or a web subscriber.
    final trialPro = ref.watch(isTrialProProvider);
    final showActive = ref.watch(hasProProvider) && !trialPro && !isLoading && !_celebrating;
    // After the reverse trial: the reader's top feature and own numbers lead.
    final pitch = ref.watch(personalPitchProvider);
    final trial = ref.watch(reverseTrialProvider);

    // Resolved by the controller from the current offering, or by a direct
    // product lookup when the offering could not supply them.
    final weeklyProduct = premiumState.weeklyProduct;
    final yearlyProduct = premiumState.yearlyProduct;
    final pricesLoading = premiumState.priceStatus == PriceStatus.loading;
    // A dash is honest while the store is still answering; it is not an
    // acceptable resting state, which is what `_PriceNotice` below is for.
    final placeholder = pricesLoading ? '...' : '-';
    final weeklyPrice = weeklyProduct?.priceString ?? placeholder;
    final yearlyPrice = yearlyProduct?.priceString ?? placeholder;

    // Derived from the live App Store prices, so the storefront's own currency
    // and tier are always what the customer is shown. Null when either product
    // is missing or the currencies differ - in that case no claim is made, and
    // the badge stays off the card.
    final discountPercent = (weeklyProduct != null && yearlyProduct != null)
        ? PriceFraming.annualDiscountVsWeekly(weeklyProduct, yearlyProduct)
        : null;
    final selectedMissing = _selectedPlan == _ProPlan.weekly
        ? weeklyProduct == null
        : yearlyProduct == null;

    if (!showActive) {
      final goal = ref.watch(storedStudyGoalProvider).value;
      return ProPaywallView(
        headline: widget.onboarding
            ? PremiumScreen.onboardingHeadline
            : pitch?.headline != null
                ? '${pitch!.headline}.'
                : PaywallCopy.headline(gateId: widget.gate?.id, goal: goal, source: widget.source),
        // No skip link any more: everyone gets the X after 3 seconds.
        skipLabel: null,
        ctaLabelNoTrial: widget.onboarding ? tr('premium.premium_screen.begin-direct') : tr('premium.premium_screen.word-pro'),
        // Onboarding: three lines, so both plans - and the weekly prices side by
        // side - fit above the button with the two-line headline.
        benefits: (pitch != null
                ? PaywallCopy.benefitsFor(pitch.feature, goal: goal)
                : PaywallCopy.benefits(gateBenefit: widget.gate?.benefit, goal: goal))
            .take(widget.onboarding ? 3 : PaywallCopy.shown)
            .toList(),
        trial: premiumState.weeklyTrial,
        yearlyPrice: yearlyPrice,
        weeklyPrice: weeklyPrice,
        // The yearly plan framed per week, next to the weekly plan.
        yearlyPerWeek: yearlyProduct != null
            ? tr('premium.premium_screen.per-week', {'yearlyProduct': PriceFraming.yearlyPerWeek(yearlyProduct)})
            : null,
        annualDeal: null,
        weeklyPerWeek: weeklyProduct != null
            ? tr('premium.premium_screen.per-week-2', {'isAnnual': PriceFraming.perWeek(weeklyProduct, isAnnual: false)})
            : null,
        discountPercent: discountPercent,
        yearlySelected: _selectedPlan == _ProPlan.yearly,
        onSelectYearly: () => _selectPlan(_ProPlan.yearly),
        onSelectWeekly: () => _selectPlan(_ProPlan.weekly),
        busy: isLoading || pricesLoading,
        // Without a price for the selected plan there is no product to buy, so
        // the tap could only end in an error dialog.
        onContinue: isLoading || pricesLoading || selectedMissing
            ? null
            : () {
                final notifier = ref.read(premiumControllerProvider.notifier);
                if (_selectedPlan == _ProPlan.weekly) {
                  notifier.purchaseWeekly();
                } else {
                  notifier.purchaseYearly();
                }
              },
        onClose: _close,
        onTerms: () => _open(AppConfig.termsOfUseUrl),
        onPrivacy: () => _open(AppConfig.privacyPolicyUrl),
        onRestore: isLoading
            ? () {}
            : () => ref.read(premiumControllerProvider.notifier).restorePurchases(),
        gateReason: _reasonFor(pitch: pitch, trial: trialPro ? trial : null),
        priceNotice: premiumState.priceStatus == PriceStatus.unavailable
            ? _PriceNotice(
                message: premiumState.priceError ?? tr('premium.premium_screen.prijzen-konden-niet-worden-geladen'),
                diagnostics: premiumState.priceDiagnostics,
                onRetry: () => ref.read(premiumControllerProvider.notifier).loadPrices(),
              )
            : null,
      );
    }

    AppTheme.dependOn(context);
    return Scaffold(
      backgroundColor: AppTheme.surface,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PageHeader(title: tr('premium.premium_screen.bijbelstudie-pro'), hairline: true, onBack: _close),
            Expanded(
              child: Material(
                color: AppTheme.paper,
                child: ListView(
                  // An explicit padding replaces ListView's own safe-area
                  // padding, so the system navigation bar is added back by hand.
                  padding: EdgeInsets.fromLTRB(
                    20,
                    8,
                    20,
                    24 + MediaQuery.viewPaddingOf(context).bottom,
                  ),
                  children: [
                    const Center(child: LivingDrawing('chestOpen', size: 128)),
                    const SizedBox(height: 8),
                    _ActiveCard(
                      // A store subscription always stays manageable here, also for an
                      // account that has Pro through the website as well.
                      fromWeb: (profile?.isProFromWeb ?? false) && !premiumState.isPro,
                      proSource: profile?.proSource,
                      serverConfirmed: profile?.isPro ?? false,
                      managementUrl: premiumState.customerInfo?.managementURL,
                      onRestore: () => ref.read(premiumControllerProvider.notifier).restorePurchases(),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        TextButton(
                          onPressed: () => _open(AppConfig.termsOfUseUrl),
                          child: Text(tr('premium.premium_screen.voorwaarden'), style: AppTheme.link),
                        ),
                        TextButton(
                          onPressed: () => _open(AppConfig.privacyPolicyUrl),
                          child: Text(tr('premium.premium_screen.privacy'), style: AppTheme.link),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The line under the heading. After the reverse trial it says what the
  /// reader keeps for free of their top feature; during the trial, how their
  /// Pro days run; otherwise the gate that sent them here, if any.
  Widget? _reasonFor({PersonalPitch? pitch, ReverseTrial? trial}) {
    final gate = widget.gate;
    if (pitch != null) {
      final atPersonalLimit = gate?.feature == pitch.feature;
      return PaywallReasonCard(
        text: atPersonalLimit
            ? PersonalPlanCopy.reason(pitch.feature)
            : (gate?.reason ?? tr('premium.premium_screen.je-gebruikte-het-meest', {'name': pitch.feature.name})),
        detail: atPersonalLimit
            ? PersonalPlanCopy.proLine(pitch.feature)
            : tr('premium.premium_screen.gratis-houd-je-daarvan', {'limitLine': pitch.limitLine, 'feature': PersonalPlanCopy.proLine(pitch.feature)}),
      );
    }
    if (trial != null && trial.active) {
      final left = trial.daysLeft;
      return PaywallReasonCard(
        icon: Icons.workspace_premium_outlined,
        text: left > 0
            ? tr('premium.premium_screen.je-gebruikt-nu-je-gratis-pro', {'n1Dag': left == 1 ? tr('premium.premium_screen.1-dag') : tr('premium.premium_screen.dagen', {'left': left})})
            : tr('premium.premium_screen.vandaag-is-je-laatste-gratis-pro'),
        detail: tr('premium.premium_screen.kies-je-nu-een-plan-dan'),
      );
    }
    return gate == null ? null : PaywallReasonCard(text: gate.reason);
  }

  /// The paywall is a modal: its close button pops back to whatever opened it,
  /// and falls back to Start when it was opened as the first route.
  void _close() {
    // The other half of `pricing_viewed`: without it the dismiss rate per
    // entry point - the number an onboarding paywall is judged on - was
    // unknowable.
    ref.read(analyticsProvider).track(AnalyticsEvents.paywallDismissed, {
      'source': widget.source ?? 'direct',
      'trial': ref.read(premiumControllerProvider).weeklyTrial != null ? 'yes' : 'no',
    });
    if (widget.onboarding) {
      context.go('/tour');
      return;
    }
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/dashboard');
    }
  }

  Future<void> _open(String url) async {
    final uri = Uri.tryParse(url);
    if (uri != null) await launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}

/// Shown in place of a price when the store had none to give.
///
/// The paywall used to render a bare `-` for every one of these cases, which
/// reads as a bug and leaves the reader with nothing to do about it. This says
/// what happened and offers the one action that can fix a transient cause.
class _PriceNotice extends StatelessWidget {
  const _PriceNotice({
    required this.message,
    required this.onRetry,
    this.diagnostics,
  });

  final String message;

  /// The technical reason, folded away behind "Details". Everything that can
  /// break here is configuration rather than anything the reader did, so the
  /// person who can act on it needs to be able to read it off the screen -
  /// but not at the cost of putting jargon in front of a customer.
  final String? diagnostics;

  final VoidCallback onRetry;

  Future<void> _copy(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    await Clipboard.setData(
      // i18n-off: diagnostics, for the developer.
      ClipboardData(text: 'BijbelStudie - prijsdiagnose\n$message\n\n$diagnostics'),
      // i18n-on
    );
    messenger.showSnackBar(
      SnackBar(content: Text(tr('premium.premium_screen.diagnose-gekopieerd'))),
    );
  }

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: AppTheme.flameTint,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppTheme.flame),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                LucideIcon(LucideIcons.circleAlert, size: 18, color: AppTheme.flame),
                const SizedBox(width: 8),
                Expanded(child: Text(tr('premium.premium_screen.prijzen-niet-beschikbaar'), style: AppTheme.h3)),
              ],
            ),
            const SizedBox(height: 6),
            Text(message, style: AppTheme.meta),
            const SizedBox(height: 12),
            AppButton(
              label: tr('premium.premium_screen.opnieuw-proberen'),
              kind: AppButtonKind.secondary,
              size: AppButtonSize.small,
              expand: false,
              onPressed: onRetry,
            ),
            if (diagnostics != null)
              Theme(
                data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                child: ExpansionTile(
                  title: Text(tr('premium.premium_screen.details'), style: AppTheme.link),
                  tilePadding: EdgeInsets.zero,
                  childrenPadding: EdgeInsets.zero,
                  expandedCrossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SelectableText(diagnostics!, style: AppTheme.small),
                    const SizedBox(height: 10),
                    // Everything left that can cause this lives in App Store
                    // Connect or the RevenueCat dashboard; copying the block is
                    // how what the device saw gets back to whoever can act.
                    AppButton(
                      label: tr('premium.premium_screen.kopieer-diagnose'),
                      kind: AppButtonKind.secondary,
                      size: AppButtonSize.small,
                      expand: false,
                      leading: Icons.copy_all_outlined,
                      onPressed: () => _copy(context),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The "Je hebt Pro" state: what a subscriber sees on this route instead of
/// plans and prices.
class _ActiveCard extends StatelessWidget {
  const _ActiveCard({
    required this.fromWeb,
    required this.serverConfirmed,
    required this.proSource,
    required this.managementUrl,
    required this.onRestore,
  });

  /// Pro paid for on the website (Stripe) or granted by an admin.
  final bool fromWeb;

  /// Whether the server profile already reports Pro. False only in the window
  /// where the store confirmed a purchase the server has not reconciled yet,
  /// which is exactly when "Aankopen herstellen" is still worth offering.
  final bool serverConfirmed;

  /// Which store the server says sold it (`apple` / `google`): a reader who
  /// subscribed on an iPhone manages that in Apple's settings, on Android too.
  final String? proSource;

  /// RevenueCat's subscription management URL, when the store supplied one.
  final String? managementUrl;

  final VoidCallback onRestore;

  static const _appleSubscriptions = 'https://apps.apple.com/account/subscriptions';
  static const _playSubscriptions =
      'https://play.google.com/store/account/subscriptions?package=com.bijbelstudie.app';

  /// The store's own subscription settings - managing or cancelling, never
  /// buying, so this is not an external purchase link.
  Future<void> _manage() async {
    final fallback = switch (proSource) {
      'google' => _playSubscriptions,
      'apple' => _appleSubscriptions,
      _ => defaultTargetPlatform == TargetPlatform.android
          ? _playSubscriptions
          : _appleSubscriptions,
    };
    final uri = Uri.tryParse(managementUrl ?? fallback);
    if (uri != null) await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.rule),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: AppTheme.positiveTint,
              borderRadius: BorderRadius.circular(7),
            ),
            child: Text(
              fromWeb ? tr('premium.premium_screen.actief-via-web') : tr('premium.premium_screen.actief'),
              style: AppTheme.small.copyWith(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: AppTheme.positiveInk,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(tr('premium.premium_screen.bijbelstudie-pro-actief'), style: AppTheme.h2),
          const SizedBox(height: 6),
          Text(
            fromWeb
                // No link, no instructions to go somewhere and pay: stating
                // that access already applies here is what the multiplatform
                // exception allows.
                ? tr('premium.premium_screen.je-abonnement-loopt-buiten-om-en', {'storeInSentence': StoreCopy.storeInSentence})
                : serverConfirmed
                    ? tr('premium.premium_screen.alle-pro-functies-zijn-ontgrendeld-beheer')
                    : tr('premium.premium_screen.je-aankoop-is-gelukt-en-wordt'),
            style: AppTheme.body,
          ),
          const SizedBox(height: 14),
          for (final benefit in kProBenefits)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  LucideIcon(LucideIcons.check, size: 17, strokeWidth: 2.8, color: AppTheme.positiveInk),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      benefit.$1,
                      style: AppTheme.body.copyWith(fontWeight: FontWeight.w600, color: AppTheme.ink),
                    ),
                  ),
                ],
              ),
            ),
          if (!fromWeb) ...[
            const SizedBox(height: 8),
            AppButton(
              label: tr('premium.premium_screen.abonnement-beheren'),
              kind: AppButtonKind.secondary,
              leading: Icons.open_in_new,
              onPressed: _manage,
            ),
            if (!serverConfirmed) ...[
              const SizedBox(height: 10),
              AppButton(
                label: tr('premium.premium_screen.aankopen-herstellen'),
                kind: AppButtonKind.secondary,
                onPressed: onRestore,
              ),
            ],
          ],
        ],
      ),
    );
  }
}

/// Why the reader is looking at this price, in one line, above it.
///
/// They were blocked on something and came straight here instead of through
/// the three pitch screens, so this is the only place the app gets to say "we
/// know what you were after". It restates the thing they just hit and nothing
/// more - no second pitch, no price claim, and never a promise that is not
/// also in [kProBenefits].
/// The line under the paywall's heading: why the reader is here, or - after
/// the reverse trial - what they keep for free of their top feature.
class PaywallReasonCard extends StatelessWidget {
  const PaywallReasonCard({super.key, required this.text, this.detail, this.icon = Icons.lock_open_outlined});

  final String text;

  /// A quieter second line under [text].
  final String? detail;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: AppTheme.tealTint,
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(icon, size: 18, color: AppTheme.tealStrong),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(text, style: AppTheme.meta.copyWith(fontWeight: FontWeight.w600, color: AppTheme.ink)),
                if (detail case final more?) ...[
                  const SizedBox(height: 4),
                  Text(more, style: AppTheme.small.copyWith(color: AppTheme.inkSoft)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
