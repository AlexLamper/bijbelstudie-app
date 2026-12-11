import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_theme.dart';
import '../domain/paywall_copy.dart';
import '../domain/price_framing.dart';
import '../domain/trial_offer.dart';

/// The Pro paywall, design 35c.
///
/// Laid out to the millimetre of that design: a 210pt verse image that runs up
/// behind the status bar, the heading, four benefit lines, two plan cards, and
/// a block pinned to the bottom with the buy button, the renewal disclosure and
/// three links. Every number in here is a pt figure from the design at a 390pt
/// width; Flutter's logical pixels scale the rest.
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
    this.headline = PaywallCopy.defaultHeadline,
    this.benefits = defaultBenefits,
    this.trial,
    this.skipLabel,
    this.ctaLabelNoTrial = 'Word Pro',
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
  final String ctaLabelNoTrial;

  /// How long the way out (the X, or [skipLabel]) waits before it fades in.
  /// The price gets a moment to be read first (Alex, 29 Oct: "TOO easy for the
  /// user to just click away"); it is never hidden, only not first.
  final Duration closeDelay;

  /// The heading, personalised by the gate or the reader's goal (see
  /// [PaywallCopy.headline]).
  final String headline;

  /// The benefit lines, with the one this reader came for first.
  final List<String> benefits;

  /// The free trial the weekly plan starts with for this reader, or null. Only
  /// set from what the store returned (`PremiumState.weeklyTrial`), so the
  /// word "gratis" never appears on a paywall that will charge today.
  final TrialOffer? trial;

  /// A trial is on offer *and* the weekly plan (the one that has it) is selected.
  bool get _trialSelected => trial != null && !yearlySelected;

  /// The billed amounts, localized by the store ("€ 99,99").
  final String yearlyPrice;
  final String weeklyPrice;

  /// The subordinate per-week figures ("€ 1,92 per week"), or null while the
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
  static const List<String> defaultBenefits = [
    'Alle commentaren: Matthew Henry en Dachsel',
    '200 AI-vragen per dag in plaats van 3',
    'Grondtekst in Hebreeuws en Grieks',
    'Onbeperkt notities bij elk vers',
  ];

  /// The spacing the design uses between the blocks of the content area.
  static const double _block = 22;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: AppTheme.paperRaised,
        body: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Always an X, fading in after [closeDelay] (3 s). The
                    // onboarding's "Ga verder met de gratis versie" link is
                    // gone (Alex, Dec 2026).
                    _VerseHeader(onClose: onClose, closeDelay: closeDelay),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(22, 20, 22, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _Headline(headline),
                          if (gateReason case final reason?) ...[
                            const SizedBox(height: _block),
                            reason,
                          ],
                          // 18 between the blocks plus the 6 the design adds
                          // above the list.
                          const SizedBox(height: _block),
                          for (var i = 0; i < benefits.length; i++) ...[
                            if (i > 0) const SizedBox(height: 11),
                            _BenefitRow(benefits[i]),
                          ],
                          if (priceNotice case final notice?) ...[
                            const SizedBox(height: _block),
                            notice,
                          ],
                          const SizedBox(height: _block + 8),
                          // Weekly first: it carries the 7-day trial and is
                          // the default (BibleChat-style pricing, Dec 2026).
                          ProPlanCard(
                            title: 'Wekelijks',
                            // The trial is named on the card it belongs to,
                            // as a subordinate line: the billed amount stays
                            // the most prominent figure (3.1.2(c)).
                            perWeek: trial != null
                                ? '${trial!.label} gratis, daarna $weeklyPrice per week'
                                : null,
                            price: weeklyPrice,
                            period: 'per week',
                            selected: !yearlySelected,
                            onTap: onSelectWeekly,
                          ),
                          const SizedBox(height: 12),
                          ProPlanCard(
                            title: 'Jaarlijks',
                            perWeek: yearlyPerWeek,
                            price: yearlyPrice,
                            period: 'per jaar',
                            selected: yearlySelected,
                            badge: discountPercent != null ? 'BESPAAR $discountPercent%' : null,
                            highlightPerWeek: true,
                            onTap: onSelectYearly,
                          ),
                          const SizedBox(height: 4),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            _BottomBlock(
              busy: busy,
              ctaLabel: _trialSelected ? 'Probeer ${trial!.label} gratis' : ctaLabelNoTrial,
              // No bold "Daarna ... per jaar" line under the button (Alex, 29 Oct:
              // keep it simple). The price after the trial is still on the yearly
              // card and in the renewal notice right under the button.
              // One short line (Alex, Dec 2026: the long notice took too much
              // room). Still says price, period and auto-renewal (3.1.2).
              renewalNotice: _trialSelected
                  ? 'Na ${trial!.days} dagen $weeklyPrice per week, automatisch verlengd. Altijd opzegbaar.'
                  : 'Verlengt automatisch. Altijd opzegbaar.',
              onContinue: onContinue,
              onTerms: onTerms,
              onPrivacy: onPrivacy,
              onRestore: onRestore,
              skipLabel: null,
              onSkip: onClose,
              skipDelay: closeDelay,
            ),
          ],
        ),
      ),
    );
  }
}

/// The heading with "Studie" in the logo green wherever "BijbelStudie" appears.
class _Headline extends StatelessWidget {
  const _Headline(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final style = AppTheme.displaySmall.copyWith(fontSize: 26, height: 1.2, letterSpacing: -0.4);
    final at = text.indexOf('BijbelStudie');
    if (at < 0) return Text(text, style: style);
    final split = at + 'Bijbel'.length;
    return Text.rich(
      TextSpan(
        style: style,
        children: [
          TextSpan(text: text.substring(0, split)),
          TextSpan(text: 'Studie', style: TextStyle(color: AppTheme.logoGreen)),
          TextSpan(text: text.substring(split + 'Studie'.length)),
        ],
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

/// The 210pt image: a calm nature photograph with the verse over it.
///
/// One of the daily-verse photographs (`assets/images/daytext/005.jpg`, misty
/// mountain ridges - Pexels, see `CREDITS.md`), so it is already in the bundle
/// and licensed. Alex, Dec 2026: the drawn ridges it replaces read as generated;
/// a real photo is quieter and looks more finished. The scrim is the daily
/// verse card's, so white text holds over it.
class _VerseHeader extends StatelessWidget {
  const _VerseHeader({required this.onClose, required this.closeDelay});

  /// Null: no X (the onboarding paywall has its own quiet way on).
  final VoidCallback? onClose;
  final Duration closeDelay;

  static const String _photo = 'assets/images/daytext/005.jpg';

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 210,
      child: ClipRect(
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(
              _photo,
              fit: BoxFit.cover,
              alignment: const Alignment(0, 0.2),
              errorBuilder: (_, _, _) => const ColoredBox(color: Color(0xFF3A5560)),
            ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x80000000), Color(0x33000000), Color(0x66000000)],
                  stops: [0, 0.5, 1],
                ),
              ),
            ),
            // The status bar sits over the top of the hero, so the verse box is
            // shifted down to read as centred in the part of it that shows.
            const Positioned(left: 24, right: 64, top: 60, bottom: 40, child: _VerseText()),
            if (onClose case final close?)
              Positioned(
                top: 52,
                right: 16,
                child: _DelayedReveal(delay: closeDelay, child: _CloseButton(onTap: close)),
              ),
          ],
        ),
      ),
    );
  }
}

/// The verse and its reference, centred in their own box, left aligned.
class _VerseText extends StatelessWidget {
  const _VerseText();

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Zij onderzochten dagelijks de Schriften, of deze dingen zo waren.',
          style: TextStyle(
            fontFamily: AppTheme.serifFontName,
            fontSize: 18,
            height: 1.4,
            color: Colors.white,
            shadows: const [
              Shadow(color: Color(0x4D000000), blurRadius: 8, offset: Offset(0, 1)),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'HANDELINGEN 17:11',
          style: TextStyle(
            fontFamily: AppTheme.sansFontName,
            fontSize: 11,
            fontWeight: FontWeight.w600,
            letterSpacing: 1.4,
            color: const Color(0xFFD3EBE1),
            shadows: const [
              Shadow(color: Color(0x40000000), blurRadius: 6, offset: Offset(0, 1)),
            ],
          ),
        ),
      ],
    );
  }
}

class _CloseButton extends StatelessWidget {
  const _CloseButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Semantics(
        button: true,
        label: 'Sluiten',
        // Quiet on purpose: small and half transparent over the hero, so the
        // price is what the eye lands on. The tap target stays 32pt.
        child: const SizedBox(
          width: 32,
          height: 32,
          child: Center(
            child: Icon(Icons.close, size: 16, color: Color(0x99FFFFFF)),
          ),
        ),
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
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Icon(Icons.check, size: 16, color: AppTheme.teal),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            label,
            style: AppTheme.bodyStrong.copyWith(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              height: 1.35,
              color: AppTheme.inkSoft,
            ),
          ),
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
    // Selected takes a 2pt border and 15pt of padding, unselected 1pt and 16,
    // so the card is the same size either way and the layout cannot jump.
    final card = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: AppTheme.paperRaised,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? AppTheme.teal : AppTheme.rule,
            width: selected ? 2 : 1,
          ),
        ),
        padding: EdgeInsets.all(selected ? 15 : 16),
        child: Row(
          children: [
            _PlanRadio(selected: selected),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppTheme.displayTitle.copyWith(fontSize: 15.5, height: 1.2),
                  ),
                  if (perWeek case final week?) ...[
                    const SizedBox(height: 3),
                    Text(
                      week,
                      style: highlightPerWeek
                          ? AppTheme.caption.copyWith(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              height: 1.25,
                              color: AppTheme.tealStrong,
                            )
                          : AppTheme.caption.copyWith(fontSize: 12.5, color: AppTheme.inkSoft),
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
                Text(price, style: AppTheme.displayTitle.copyWith(fontSize: 18, height: 1.2)),
                const SizedBox(height: 2),
                Text(
                  period,
                  style: AppTheme.caption.copyWith(fontSize: 12, color: AppTheme.inkMuted),
                ),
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
        Positioned(
          top: -10,
          right: 14,
          child: _SaveBadge(badge!),
        ),
      ],
    );
  }
}

class _PlanRadio extends StatelessWidget {
  const _PlanRadio({required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: 22,
      child: selected
          ? DecoratedBox(
              decoration: BoxDecoration(color: AppTheme.teal, shape: BoxShape.circle),
              child: const Center(child: Icon(Icons.check, size: 13, color: Colors.white)),
            )
          : DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: AppTheme.ruleStrong, width: 1.5),
              ),
            ),
    );
  }
}

class _SaveBadge extends StatelessWidget {
  const _SaveBadge(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: AppTheme.teal,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: AppTheme.caption.copyWith(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.6,
          height: 1.1,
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
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;
    return ColoredBox(
      color: AppTheme.paperRaised,
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 12, 20, 20 + bottomInset),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 54,
              child: FilledButton(
                onPressed: busy ? null : onContinue,
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.tealStrong,
                  disabledBackgroundColor: AppTheme.tealStrong.withValues(alpha: 0.45),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  padding: EdgeInsets.zero,
                ),
                child: busy
                    ? const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : Stack(
                        fit: StackFit.expand,
                        alignment: Alignment.center,
                        children: [
                          Center(
                            child: Text(
                              ctaLabel,
                              style: AppTheme.displayTitle.copyWith(
                                fontSize: 16,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          // The same simple chevron as every onboarding button.
                          const Positioned(
                            right: 16,
                            child: Icon(Icons.chevron_right_rounded, size: 24, color: Colors.white),
                          ),
                        ],
                      ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              renewalNotice,
              textAlign: TextAlign.center,
              style: AppTheme.caption.copyWith(
                fontSize: 11,
                height: 1.45,
                color: AppTheme.inkMuted,
              ),
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _FooterLink(label: 'Voorwaarden', onTap: onTerms),
                const SizedBox(width: 16),
                _FooterLink(label: 'Privacy', onTap: onPrivacy),
                const SizedBox(width: 16),
                // App Store review requires a visible restore action.
                _FooterLink(label: 'Herstellen', onTap: onRestore),
              ],
            ),
            if (skipLabel case final label?)
              _DelayedReveal(
                delay: skipDelay,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: busy ? null : onSkip,
                  child: Semantics(
                    button: true,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 10, bottom: 2),
                      child: Text(
                        label,
                        textAlign: TextAlign.center,
                        // Lighter than the footer links (Alex, 29 Oct): there, but quiet.
                        style: AppTheme.caption.copyWith(
                          fontSize: 12,
                          color: AppTheme.inkMuted.withValues(alpha: 0.55),
                        ),
                      ),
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

class _FooterLink extends StatelessWidget {
  const _FooterLink({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Semantics(
        button: true,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Text(
            label,
            style: AppTheme.caption.copyWith(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: AppTheme.teal,
            ),
          ),
        ),
      ),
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
      (Icons.lock_open_rounded, 'Vandaag', 'Alles van Pro staat open. Je betaalt nu niets.'),
      (Icons.notifications_none_rounded, 'Dag ${trial.reminderDay}', 'We sturen je een herinnering dat je proefperiode bijna afloopt.'),
      (Icons.event_available_outlined, 'Dag ${trial.days}', 'Je jaarabonnement van $yearlyPrice gaat in. Eerder opzeggen kan altijd.'),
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
            'Zo werkt je gratis proefperiode',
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
          TextSpan(text: ' bij 12 x maandprijs - bespaar ${deal.savePercent}%'),
        ],
      ),
      semanticsLabel:
          '${deal.annual} per jaar, tegenover ${deal.monthlyTimesTwelve} bij twaalf keer de maandprijs: '
          'bespaar ${deal.savePercent} procent, ${deal.perMonth} per maand',
    );
  }
}
