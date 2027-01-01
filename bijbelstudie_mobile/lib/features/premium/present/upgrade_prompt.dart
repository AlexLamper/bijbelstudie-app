import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:purchases_flutter/purchases_flutter.dart';

import '../../../core/analytics/analytics.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_widgets.dart';
import '../domain/price_framing.dart';
import 'paywall_route.dart';
import 'premium_controller.dart';
import 'pro_access_provider.dart';
import '../../../i18n/i18n.dart';

/// Mirrors components/pricing/UpgradePrompt.tsx.
///
/// The single upgrade prompt meant to be used at every gated surface (the
/// web component's `PaywallSurface` union is `"commentary" | "ai_limit" |
/// "original_text" | "plan_limit"`). It carries the price - the billed yearly
/// amount first, with the same per-week reference and savings badge
/// `PremiumScreen` shows for the yearly plan - so the ask is answered in place
/// rather than one navigation away, and it records which surface produced the
/// impression and the click.
///
/// Renders nothing for a subscriber ([hasProProvider]): a gated payload that
/// is still marked locked right after a purchase is refetched by
/// `PremiumController`, and must not ask a paying reader to pay again while
/// it does.
///
/// Only the commentary paywall (`_CommentaryPaywall` in
/// `commentary_pane.dart`) has been switched over to this widget so far. The
/// AI-limit prompt in `study_screen.dart` (`_ProWall`) and the profile CTA
/// still use their own hand-rolled blocks and can adopt this widget later.
///
/// Tapping it goes straight to the price, not through the pre-sell: this
/// prompt only ever appears because the reader was already blocked on
/// something, which is the one case the pitch has nothing left to ask.
///
/// The price is never hardcoded - see the doc comment on `PriceFraming`. This
/// widget reads the real annual `StoreProduct` from `premiumControllerProvider`,
/// the same provider `PremiumScreen` reads, and hides the price block
/// entirely (title/body/CTA still render) when that product has not loaded.
class UpgradePrompt extends ConsumerStatefulWidget {
  const UpgradePrompt({
    super.key,
    required this.surface,
    required this.title,
    required this.body,
    this.cta,
  });

  /// Which gated surface this prompt is standing in for. Reported verbatim on
  /// both analytics events, and must be a member of the server's
  /// `paywall_hit.surface` allowlist (`lib/analyticsSchema.ts` in the web
  /// repo) or the event is dropped silently.
  final String surface;
  final String title;
  final String body;
  final String? cta;

  @override
  ConsumerState<UpgradePrompt> createState() => _UpgradePromptState();
}

class _UpgradePromptState extends ConsumerState<UpgradePrompt> {
  @override
  void initState() {
    super.initState();
    // One impression per mount, not per rebuild - mirrors the web
    // component's `reported` ref guard. A subscriber is shown nothing, so
    // there is no impression to count.
    if (ref.read(hasProProvider)) return;
    ref.read(analyticsProvider).track(AnalyticsEvents.paywallHit, {
      'surface': widget.surface,
    });
    // Same as `PremiumScreen`: anything not `ready` gets a fresh attempt, so
    // the price shown here is the store's current one rather than nothing or
    // whatever an earlier load left behind. The controller de-duplicates.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (ref.read(premiumControllerProvider).priceStatus != PriceStatus.ready) {
        ref.read(premiumControllerProvider.notifier).loadPrices();
      }
    });
  }

  /// The gate this prompt's [UpgradePrompt.surface] stands for, so a reader
  /// who taps it lands on the price with their own reason named rather than on
  /// the three pitch screens - they stated what they wanted by hitting this
  /// prompt. An unmapped surface falls back to the pitch, which is wordy but
  /// never wrong.
  PaywallGate? get _gate => switch (widget.surface) {
    'commentary' => PaywallGate.commentary,
    'ai_limit' => PaywallGate.aiLimit,
    'original_text' => PaywallGate.originalText,
    'offline' => PaywallGate.offline,
    _ => null,
  };

  void _handleTap() {
    ref.read(analyticsProvider).track(AnalyticsEvents.paywallCtaClicked, {
      'surface': widget.surface,
    });
    // Was `?source=app_study` for every surface this widget serves, so a
    // commentary paywall reported itself as a study one and the contextual
    // paywalls could not be ranked against each other at all. The gate owns
    // its own source now.
    openPaywall(context, gate: _gate);
  }

  @override
  Widget build(BuildContext context) {
    if (ref.watch(hasProProvider)) return const SizedBox.shrink();
    final premiumState = ref.watch(premiumControllerProvider);
    final yearlyProduct = premiumState.yearlyProduct;
    final weeklyProduct = premiumState.weeklyProduct;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 340),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppTheme.radiusMd),
            border: Border.all(color: AppTheme.rule),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [AppTheme.paper, AppTheme.paperRaised],
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 3,
                offset: const Offset(0, 1),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(7),
                child: Image.asset('assets/images/app_icon.png', width: 28, height: 28),
              ),
              const SizedBox(height: 10),
              Text(
                widget.title,
                textAlign: TextAlign.center,
                style: AppTheme.bodyStrong.copyWith(fontSize: 13),
              ),
              const SizedBox(height: 6),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 260),
                child: Text(
                  widget.body,
                  textAlign: TextAlign.center,
                  style: AppTheme.caption.copyWith(fontSize: 11, height: 1.5),
                ),
              ),
              const SizedBox(height: 12),
              if (yearlyProduct != null) ...[
                _PriceBlock(yearlyProduct: yearlyProduct, weeklyProduct: weeklyProduct),
                const SizedBox(height: 14),
              ] else if (weeklyProduct != null) ...[
                // No yearly product from the store: the weekly offer, also
                // the store's own price, rather than no price or a guess.
                _WeeklyPriceLine(
                  weeklyProduct: weeklyProduct,
                  trialLabel: premiumState.weeklyTrial?.label,
                ),
                const SizedBox(height: 14),
              ],
              SiteButton(
                label: widget.cta ?? tr('premium.upgrade_prompt.bekijk-pro'),
                expand: false,
                height: 36,
                onPressed: _handleTap,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Mirrors the yearly plan tile on `PremiumScreen`: the real billed amount
/// ("€ 79,99 per jaar") as the headline, the `PriceFraming.yearlyPerWeek`
/// figure (yearly store price / 52) smaller underneath, and the same
/// `SiteBadge.lapis` savings badge (`PriceFraming.annualDiscountVsWeekly`, the
/// same figure as the paywall's badge - the weekly plan is not a monthly one).
///
/// Guideline 3.1.2(c): the amount actually billed is the most clear and
/// conspicuous price wherever a derived figure appears beside it. This block
/// used to lead with a per-month figure and shrink the billed amount to a
/// caption; it no longer does.
///
/// Never rendered with placeholder digits - the parent only builds this when
/// a real annual `StoreProduct` was found. The weekly product is optional:
/// without it there is nothing to compare against, so the badge is omitted
/// rather than guessed at.
class _PriceBlock extends StatelessWidget {
  const _PriceBlock({required this.yearlyProduct, this.weeklyProduct});

  final StoreProduct yearlyProduct;
  final StoreProduct? weeklyProduct;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final billedLabel = tr('premium.upgrade_prompt.per-jaar', {'priceString': yearlyProduct.priceString});
    final perWeekLabel =
        tr('premium.upgrade_prompt.per-week-in-een-keer-per', {'yearlyProduct': PriceFraming.yearlyPerWeek(yearlyProduct)});
    final weekly = weeklyProduct;
    final discountPercent =
        weekly != null ? PriceFraming.annualDiscountVsWeekly(weekly, yearlyProduct) : null;

    return Column(
      children: [
        if (discountPercent != null) ...[
          SiteBadge.lapis(tr('premium.upgrade_prompt.goedkoper', {'discountPercent': discountPercent})),
          const SizedBox(height: 6),
        ],
        Text(
          billedLabel,
          textAlign: TextAlign.center,
          style: AppTheme.bodyStrong.copyWith(fontSize: 15, color: AppTheme.ink),
        ),
        const SizedBox(height: 2),
        Text(
          perWeekLabel,
          textAlign: TextAlign.center,
          style: AppTheme.caption.copyWith(fontSize: 10, color: AppTheme.inkFaint),
        ),
      ],
    );
  }
}

/// The weekly plan as the store prices it, for when the yearly product did not
/// load: "7 dagen gratis, daarna € 4,99 per week", or just the weekly price
/// when this reader has no trial.
class _WeeklyPriceLine extends StatelessWidget {
  const _WeeklyPriceLine({required this.weeklyProduct, this.trialLabel});

  final StoreProduct weeklyProduct;
  final String? trialLabel;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final price = tr('premium.upgrade_prompt.per-week', {'priceString': weeklyProduct.priceString});
    return Text(
      trialLabel != null ? tr('premium.upgrade_prompt.gratis-daarna', {'trialLabel': trialLabel, 'price': price}) : price,
      textAlign: TextAlign.center,
      style: AppTheme.bodyStrong.copyWith(fontSize: 15, color: AppTheme.ink),
    );
  }
}
