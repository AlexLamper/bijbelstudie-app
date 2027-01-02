import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_button.dart';
import '../../../core/ui/lucide_icon.dart';
import '../../onboarding/present/onboarding_ui.dart';
import '../domain/paywall_copy.dart';
import '../domain/price_framing.dart';
import '../domain/trial_offer.dart';
import '../../../i18n/i18n.dart';
import '../../../i18n/content.dart';

/// The Pro paywall, design 35c.
///
/// The lamp drawing, the heading, four benefit lines, two plan cards, and a
/// block pinned to the bottom with the buy button, the renewal disclosure and
/// three links.
///
/// It owns no state and makes no store calls: [PremiumScreen] keeps the
/// selection, the analytics and the purchase, so the review-sensitive wiring
/// (StoreKit products only, a visible restore action, the billed amount as the
/// most prominent price) stays in one place.
class ProPaywallView extends StatelessWidget {
  const ProPaywallView({
    super.key,
    required this.yearlyPrice,
    required this.weeklyPrice,
    required this.yearlyPerWeek,
    required this.weeklyPerWeek,
    required this.discountPercent,
    required this.yearlySelected,
    required this.onSelectYearly,
    required this.onSelectWeekly,
    required this.onContinue,
    required this.onClose,
    required this.onTerms,
    required this.onPrivacy,
    required this.onRestore,
    this.busy = false,
    this.gateReason,
    this.priceNotice,
    this.headline,
    this.benefits,
    this.trial,
    this.skipLabel,
    this.ctaLabelNoTrial,
    this.closeDelay = kPaywallCloseDelay,
    this.annualDeal,
  });

  /// The yearly plan against twelve weekly payments, from the live store
  /// prices ([PriceFraming.annualDeal]); null shows no comparison at all.
  final AnnualDealText? annualDeal;

  /// Set on the onboarding paywall: there is no X then, and this quiet link
  /// under the button is the way on to the free version ([onClose]).
  final String? skipLabel;

  /// The button when no trial is selected ("Word Pro", "Begin direct").
  final String? ctaLabelNoTrial;

  /// How long the way out (the X, or [skipLabel]) waits before it fades in.
  /// The price gets a moment to be read first (Alex, 29 Oct: "TOO easy for the
  /// user to just click away"); it is never hidden, only not first.
  final Duration closeDelay;

  /// The heading, personalised by the gate or the reader's goal (see
  /// [PaywallCopy.headline]).
  final String? headline;

  /// The benefit lines, with the one this reader came for first.
  final List<String>? benefits;

  /// The free trial the weekly plan starts with for this reader, or null. Only
  /// set from what the store returned (`PremiumState.weeklyTrial`), so the
  /// word "gratis" never appears on a paywall that will charge today.
  final TrialOffer? trial;

  /// A trial is on offer *and* the weekly plan (the one that has it) is selected.
  bool get _trialSelected => trial != null && !yearlySelected;

  /// The billed amounts, localized by the store ("€ 79,99").
  final String yearlyPrice;
  final String weeklyPrice;

  /// The subordinate per-week figures ("€ 1,54 per week"), or null while the
  /// store has not answered - no claim is made then.
  final String? yearlyPerWeek;
  final String? weeklyPerWeek;

  /// What the annual plan saves over twelve weekly payments, computed from the
  /// live prices. Null hides the badge rather than quoting a made-up number.
  final int? discountPercent;

  final bool yearlySelected;
  final VoidCallback onSelectYearly;
  final VoidCallback onSelectWeekly;

  /// Null disables the button (prices still loading, or no product to buy).
  final VoidCallback? onContinue;
  final VoidCallback onClose;
  final VoidCallback onTerms;
  final VoidCallback onPrivacy;
  final VoidCallback onRestore;

  /// A purchase or restore is in flight.
  final bool busy;

  /// Why a blocked reader was sent straight here, when they were. Sits under
  /// the heading; absent for everyone who arrived through the pitch, so the
  /// design's own spacing is what shows by default.
  final Widget? gateReason;

  /// Shown above the plans when the store had no prices to give.
  final Widget? priceNotice;

  /// The lines for a reader nothing is known about.
  static final List<String> defaultBenefits = [
    content.hasCommentaries
        ? tr('premium.pro_paywall_view.alle-commentaren-matthew-henry-en-dachsel')
        : tr('premium.paywall_copy.offline-lezen-zonder-verbinding'),
    tr('premium.pro_paywall_view.200-ai-vragen-per-dag-in'),
    tr('premium.pro_paywall_view.grondtekst-in-hebreeuws-en-grieks'),
    tr('premium.pro_paywall_view.onbeperkt-notities-bij-elk-vers'),
  ];

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppTheme.isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: AppTheme.surface,
        body: SafeArea(
          bottom: false,
          child: LayoutBuilder(
            builder: (context, constraints) {
              // A short phone gets a smaller drawing, not a hidden price.
              final lines = benefits ?? defaultBenefits;
              final header = (constraints.maxHeight - 590).clamp(120.0, 206.0);
              return Column(
                children: [
                  _ArtHeader(height: header, onClose: onClose, closeDelay: closeDelay),
                  Expanded(
                    child: SingleChildScrollView(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(headline ?? PaywallCopy.defaultHeadline, style: AppTheme.h1),
                            if (gateReason case final reason?) ...[
                              const SizedBox(height: 14),
                              reason,
                            ],
                            const SizedBox(height: 16),
                            for (var i = 0; i < lines.length; i++) ...[
                              if (i > 0) const SizedBox(height: 10),
                              _BenefitRow(lines[i]),
                            ],
                            if (priceNotice case final notice?) ...[
                              const SizedBox(height: 18),
                              notice,
                            ],
                            const SizedBox(height: 24),
                            // Weekly first: it carries the trial and is the
                            // default.
                            ProPlanCard(
                              title: tr('premium.pro_paywall_view.wekelijks'),
                              // The billed amount stays the most prominent
                              // figure (3.1.2(c)).
                              perWeek: trial != null
                                  ? tr('premium.pro_paywall_view.gratis-daarna-per-week', {'label': trial!.label, 'weeklyPrice': weeklyPrice})
                                  : null,
                              price: weeklyPrice,
                              period: tr('premium.pro_paywall_view.per-week'),
                              selected: !yearlySelected,
                              onTap: onSelectWeekly,
                            ),
                            const SizedBox(height: 13),
                            ProPlanCard(
                              title: tr('premium.pro_paywall_view.jaarlijks'),
                              perWeek: yearlyPerWeek,
                              price: yearlyPrice,
                              period: tr('premium.pro_paywall_view.per-jaar'),
                              selected: yearlySelected,
                              badge: discountPercent != null
                                  ? tr('premium.pro_paywall_view.bespaar', {'discountPercent': discountPercent})
                                  : null,
                              highlightPerWeek: true,
                              onTap: onSelectYearly,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  _BottomBlock(
                    busy: busy,
                    ctaLabel: _trialSelected
                        ? tr('premium.pro_paywall_view.probeer-gratis', {'label': trial!.label})
                        : ctaLabelNoTrial ?? tr('premium.pro_paywall_view.word-pro'),
                    // Price, period and auto-renewal in one line (3.1.2).
                    renewalNotice: _trialSelected
                        ? tr('premium.pro_paywall_view.na-dagen-per-week-automatisch-verlengd', {'days': trial!.days, 'weeklyPrice': weeklyPrice})
                        : tr('premium.pro_paywall_view.verlengt-automatisch-altijd-opzegbaar'),
                    onContinue: onContinue,
                    onTerms: onTerms,
                    onPrivacy: onPrivacy,
                    onRestore: onRestore,
                    skipLabel: null,
                    onSkip: onClose,
                    skipDelay: closeDelay,
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// How long the paywall's way out waits before it appears.
const Duration kPaywallCloseDelay = Duration(seconds: 3);

/// Shows [child] only after [delay], fading it in; until then it takes its
/// space but cannot be tapped or reached by a screen reader. With reduced
/// motion it simply appears.
class _DelayedReveal extends StatefulWidget {
  const _DelayedReveal({required this.delay, required this.child});

  final Duration delay;
  final Widget child;

  @override
  State<_DelayedReveal> createState() => _DelayedRevealState();
}

class _DelayedRevealState extends State<_DelayedReveal> {
  Timer? _timer;
  late bool _shown = widget.delay <= Duration.zero;

  @override
  void initState() {
    super.initState();
    if (!_shown) _timer = Timer(widget.delay, () => mounted ? setState(() => _shown = true) : null);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return IgnorePointer(
      ignoring: !_shown,
      child: ExcludeSemantics(
        excluding: !_shown,
        child: AnimatedOpacity(
          opacity: _shown ? 1 : 0,
          duration: still ? Duration.zero : const Duration(milliseconds: 450),
          curve: Curves.easeOut,
          child: widget.child,
        ),
      ),
    );
  }
}

/// The lamp drawing with the way out in the corner, which fades in after
/// [closeDelay].
class _ArtHeader extends StatelessWidget {
  const _ArtHeader({
    required this.height,
    required this.onClose,
    required this.closeDelay,
  });

  final double height;
  final VoidCallback onClose;
  final Duration closeDelay;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return SizedBox(
      height: height,
      child: Stack(
        children: [
          Align(
            alignment: Alignment.bottomCenter,
            child: LivingDrawing('proLamp', size: height.clamp(120.0, 190.0)),
          ),
          Positioned(
            right: 12,
            top: 14,
            child: _DelayedReveal(
              delay: closeDelay,
              child: IconButton(
                tooltip: tr('premium.pro_paywall_view.sluiten'),
                onPressed: onClose,
                icon: LucideIcon(LucideIcons.x, size: 24, color: AppTheme.inkMuted),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// One benefit: a green tick, then the line.
class _BenefitRow extends StatelessWidget {
  const _BenefitRow(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Row(
      children: [
        LucideIcon(LucideIcons.check, size: 17, strokeWidth: 2.8, color: AppTheme.tealStrong),
        const SizedBox(width: 10),
        Expanded(
          child: Text(label, style: AppTheme.body.copyWith(height: 1.4)),
        ),
      ],
    );
  }
}

/// One plan: radio, name and per-week figure, billed amount on the right.
///
/// Guideline 3.1.2(c): [price] is the billed amount and stays the most
/// prominent figure on the card; [perWeek] is a subordinate reference under
/// the plan's name, never on its own.
class ProPlanCard extends StatelessWidget {
  const ProPlanCard({
    super.key,
    required this.title,
    required this.price,
    required this.period,
    required this.selected,
    required this.onTap,
    this.perWeek,
    this.badge,
    this.highlightPerWeek = false,
    this.footnote,
  });

  /// A line under the card's own text: the yearly-vs-weekly comparison.
  final Widget? footnote;

  final String title;
  final String price;
  final String period;
  final bool selected;
  final VoidCallback onTap;
  final String? perWeek;

  /// "BESPAAR 24%", straddling the top edge. Annual only.
  final String? badge;

  /// The per-week figure in the accent colour and bold (the annual card), so
  /// it is the thing a reader compares; otherwise plain but readable.
  final bool highlightPerWeek;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final card = Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: AppTile(
        selected: selected,
        onTap: onTap,
        child: Row(
          children: [
            RoundCheck(selected: selected),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: AppTheme.h3),
                  if (perWeek case final week?) ...[
                    const SizedBox(height: 2),
                    Text(
                      week,
                      style: highlightPerWeek
                          ? AppTheme.meta.copyWith(
                              fontWeight: FontWeight.w700,
                              color: AppTheme.tealStrong,
                            )
                          : AppTheme.small.copyWith(color: AppTheme.inkSoft),
                    ),
                  ],
                  if (footnote case final note?) ...[
                    const SizedBox(height: 4),
                    note,
                  ],
                ],
              ),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                // The billed amount: the largest price on the card (3.1.2(c)).
                Text(price, style: AppTheme.h2),
                Text(period, style: AppTheme.small),
              ],
            ),
          ],
        ),
      ),
    );

    if (badge == null) return card;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        card,
        Positioned(top: -12, right: 14, child: _SaveBadge(badge!)),
      ],
    );
  }
}

class _SaveBadge extends StatelessWidget {
  const _SaveBadge(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 22,
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: AppTheme.lightTealStrong,
        borderRadius: BorderRadius.circular(7),
      ),
      child: Text(
        label,
        style: AppTheme.small.copyWith(
          fontSize: 11.5,
          height: 1.2,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
      ),
    );
  }
}

/// Pinned under the plans: the button, the renewal disclosure and the links.
class _BottomBlock extends StatelessWidget {
  const _BottomBlock({
    required this.busy,
    required this.ctaLabel,
    required this.renewalNotice,
    required this.onContinue,
    required this.onTerms,
    required this.onPrivacy,
    required this.onRestore,
    this.skipLabel,
    this.onSkip,
    this.skipDelay = kPaywallCloseDelay,
  });

  final String? skipLabel;
  final VoidCallback? onSkip;
  final Duration skipDelay;
  final bool busy;
  final String ctaLabel;
  final String renewalNotice;
  final VoidCallback? onContinue;
  final VoidCallback onTerms;
  final VoidCallback onPrivacy;
  final VoidCallback onRestore;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final inset = MediaQuery.viewPaddingOf(context).bottom;
    return ColoredBox(
      color: AppTheme.surface,
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 12, 20, inset > 0 ? inset + 8 : 30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: AppButton(
                label: ctaLabel,
                size: AppButtonSize.large,
                loading: busy,
                kind: onContinue == null && !busy
                    ? AppButtonKind.off
                    : AppButtonKind.primary,
                onPressed: busy ? null : onContinue,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              renewalNotice,
              textAlign: TextAlign.center,
              style: AppTheme.small,
            ),
            const SizedBox(height: 4),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 4,
              children: [
                _FooterLink(label: tr('premium.pro_paywall_view.voorwaarden'), onTap: onTerms),
                _FooterLink(label: tr('premium.pro_paywall_view.privacy'), onTap: onPrivacy),
                // App Store review requires a visible restore action.
                _FooterLink(label: tr('premium.pro_paywall_view.herstellen'), onTap: onRestore),
              ],
            ),
            if (skipLabel case final label?)
              _DelayedReveal(
                delay: skipDelay,
                child: _FooterLink(label: label, onTap: busy ? () {} : onSkip ?? () {}),
              ),
          ],
        ),
      ),
    );
  }
}

class _FooterLink extends StatelessWidget {
  const _FooterLink({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onTap,
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        minimumSize: const Size(0, 36),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      child: Text(label, style: AppTheme.link),
    );
  }
}

/// What happens when, for the free trial: today, the reminder, the first
/// charge. Shown instead of a trial toggle (rejected under 3.1.2 since January
/// 2026) and because a visible charge date is both the most persuasive and the
/// most honest thing a trial paywall can say.
class TrialTimeline extends StatelessWidget {
  const TrialTimeline({super.key, required this.trial, required this.yearlyPrice});

  final TrialOffer trial;
  final String yearlyPrice;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final steps = <(IconData, String, String)>[
      (Icons.lock_open_rounded, tr('premium.pro_paywall_view.vandaag'), tr('premium.pro_paywall_view.alles-van-pro-staat-open-je')),
      (Icons.notifications_none_rounded, tr('premium.pro_paywall_view.dag', {'reminderDay': trial.reminderDay}), tr('premium.pro_paywall_view.we-sturen-je-een-herinnering-dat')),
      (Icons.event_available_outlined, tr('premium.pro_paywall_view.dag-2', {'days': trial.days}), tr('premium.pro_paywall_view.je-jaarabonnement-van-gaat-in-eerder', {'yearlyPrice': yearlyPrice})),
    ];
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 4),
      decoration: BoxDecoration(
        color: AppTheme.teal.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.teal.withValues(alpha: 0.18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            tr('premium.pro_paywall_view.zo-werkt-je-gratis-proefperiode'),
            style: AppTheme.displayTitle.copyWith(fontSize: 14.5, height: 1.2),
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < steps.length; i++)
            _TimelineRow(
              icon: steps[i].$1,
              title: steps[i].$2,
              body: steps[i].$3,
              last: i == steps.length - 1,
            ),
        ],
      ),
    );
  }
}

class _TimelineRow extends StatelessWidget {
  const _TimelineRow({
    required this.icon,
    required this.title,
    required this.body,
    required this.last,
  });

  final IconData icon;
  final String title;
  final String body;
  final bool last;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Column(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(color: AppTheme.teal, shape: BoxShape.circle),
                child: Icon(icon, size: 15, color: Colors.white),
              ),
              if (!last)
                Expanded(
                  child: Container(width: 2, color: AppTheme.teal.withValues(alpha: 0.25)),
                ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12, top: 3),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: AppTheme.bodyStrong.copyWith(fontSize: 13.5, color: AppTheme.ink)),
                  const SizedBox(height: 2),
                  Text(
                    body,
                    style: AppTheme.caption.copyWith(fontSize: 12.5, height: 1.4, color: AppTheme.inkMuted),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// "€ 155,88 bij 12 x maandprijs - bespaar 35%", under the yearly plan whose
/// card already shows the yearly price and, in its accent line, the price per
/// month. The struck-through amount is twelve weekly payments at today's
/// price, labelled as such - never a former price ([PriceFraming.annualDeal]).
class AnnualDealLine extends StatelessWidget {
  const AnnualDealLine({super.key, required this.deal});

  final AnnualDealText deal;

  @override
  Widget build(BuildContext context) {
    final base = AppTheme.caption.copyWith(fontSize: 12, height: 1.35, color: AppTheme.inkSoft);
    return Text.rich(
      TextSpan(
        style: base,
        children: [
          TextSpan(
            text: deal.monthlyTimesTwelve,
            style: base.copyWith(decoration: TextDecoration.lineThrough, decorationColor: AppTheme.inkSoft),
          ),
          TextSpan(text: tr('premium.pro_paywall_view.bij-12-x-maandprijs-bespaar', {'savePercent': deal.savePercent})),
        ],
      ),
      semanticsLabel:
          tr('premium.pro_paywall_view.per-jaar-tegenover-bij-twaalf-keer', {'annual': deal.annual, 'monthlyTimesTwelve': deal.monthlyTimesTwelve, 'savePercent': deal.savePercent, 'perMonth': deal.perMonth}),
    );
  }
}
