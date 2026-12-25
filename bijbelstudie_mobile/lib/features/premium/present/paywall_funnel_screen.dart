import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/analytics/analytics.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/lucide_icon.dart';
import '../../onboarding/present/onboarding_ui.dart';
import '../data/paywall_goal.dart';
import 'pro_access_provider.dart';
import '../domain/store_copy.dart';

/// The three screens before the price.
///
/// The order is deliberate - goal, then problem and proof, then what that
/// means for this particular reader - so that by the time the price appears it
/// is answering a need the reader has already stated in their own words rather
/// than introducing one.
///
/// Three rather than the five it could be. Every extra screen between someone
/// deciding they are interested and being able to pay is somewhere to lose
/// them, so the problem and the demonstration share a screen, and the closing
/// value list and the objection-handling live on the paywall itself, next to
/// the price they are objections to.
///
/// The X is always there. A paywall with no way out converts worse and is a
/// review rejection besides.
class PaywallFunnelScreen extends ConsumerStatefulWidget {
  const PaywallFunnelScreen({super.key, this.source, this.skipGoal = false});

  /// Where the reader came from, passed through to the paywall for analytics.
  final String? source;

  /// Open on the demo: the reader answered the goal question moments ago (the
  /// setup wizard), and asking it twice reads as not having listened.
  final bool skipGoal;

  @override
  ConsumerState<PaywallFunnelScreen> createState() => _PaywallFunnelScreenState();
}

class _PaywallFunnelScreenState extends ConsumerState<PaywallFunnelScreen> {
  static const _steps = 3;
  static const _stepIds = ['goal', 'demo', 'benefits'];
  late int _step = widget.skipGoal ? 1 : 0;
  bool _leaving = false;

  /// `presell_step_viewed`, once per step per visit: which screen of the
  /// pitch readers leave on was unmeasured, so it could not be improved.
  final Set<int> _tracked = {};

  void _trackStep() {
    if (!_tracked.add(_step)) return;
    const allowed = {'app_funnel', 'app_profile', 'app_promo', 'app_onboarding', 'app_streak', 'app_referral_end'};
    final source = widget.source ?? 'app_funnel';
    ref.read(analyticsProvider).track(AnalyticsEvents.presellStepViewed, {
      'step': _stepIds[_step],
      'source': allowed.contains(source) ? source : 'app_funnel',
    });
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _trackStep();
    });
    // Second half of the paywall guard; the `/pro-intro` redirect is the
    // first. The redirect can only see Pro that is already known, so if it
    // becomes known while the pitch is open - the profile finishing loading -
    // skip straight on to /premium, which shows a subscriber their status.
    ref.listenManual<bool>(hasProProvider, (previous, next) {
      if (!next) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _toPaywall();
      });
    }, fireImmediately: true);
  }

  void _next() {
    if (_step < _steps - 1) {
      setState(() => _step += 1);
      _trackStep();
      return;
    }
    _toPaywall();
  }

  /// `replace`, not `push`: backing out of the price should leave the app, not
  /// walk the reader back through the pitch.
  void _toPaywall() {
    if (_leaving) return;
    _leaving = true;
    final source = widget.source ?? 'app_funnel';
    context.replace('/premium?source=$source');
  }

  void _close() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/dashboard');
    }
  }

  @override
  Widget build(BuildContext context) {
    final goal = ref.watch(studyGoalProvider);

    return Scaffold(
      backgroundColor: AppTheme.paper,
      body: SafeArea(
        child: Column(
          children: [
            _TopBar(step: _step, steps: _steps, onClose: _close),
            Expanded(
              child: switch (_step) {
                0 => _GoalStep(
                  selected: goal,
                  onSelect: (value) {
                    ref.read(studyGoalProvider.notifier).select(value);
                    ref.read(analyticsProvider).track(
                      AnalyticsEvents.onboardingGoalSelected,
                      {'goal': value.id},
                    );
                    // Advance on tap. Choosing is the answer; making the reader
                    // then press "verder" is a second tap for nothing.
                    Future.delayed(const Duration(milliseconds: 180), () {
                      if (mounted) _next();
                    });
                  },
                ),
                1 => const _DemoStep(),
                // After a skipped goal step, the answer from setup.
                _ => _BenefitsStep(goal: goal ?? ref.watch(storedStudyGoalProvider).value),
              },
            ),
            // The goal step advances on selection, so it needs no button of
            // its own - one would just sit there disabled.
            if (_step > 0)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                child: OnboardingCta(
                  label: _step == _steps - 1 ? 'Bekijk BijbelStudie Pro' : 'Doorgaan',
                  onPressed: _next,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The questions' progress bar, with the way out beside it.
class _TopBar extends StatelessWidget {
  const _TopBar({required this.step, required this.steps, required this.onClose});

  final int step;
  final int steps;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 8, 0),
      child: Row(
        children: [
          Expanded(child: OnboardingProgress(value: (step + 1) / steps)),
          const SizedBox(width: 4),
          IconButton(
            onPressed: onClose,
            icon: LucideIcon(LucideIcons.x, size: 24, color: AppTheme.inkMuted),
            tooltip: 'Sluiten',
          ),
        ],
      ),
    );
  }
}

/// A step in the layout of the setup questions: heading, line, content.
class _Step extends StatelessWidget {
  const _Step({required this.heading, required this.sub, required this.children});

  final String heading;
  final String sub;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
      children: [
        Text(heading, style: onboardingHeading()),
        const SizedBox(height: 6),
        Text(sub, style: onboardingSub),
        const SizedBox(height: 20),
        ...children,
      ],
    );
  }
}

/// The white card of the setup's last step.
class _Card extends StatelessWidget {
  const _Card({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        border: Border.all(color: AppTheme.rule),
      ),
      child: child,
    );
  }
}

/// Step 1 - what the reader is here for.
class _GoalStep extends StatelessWidget {
  const _GoalStep({required this.selected, required this.onSelect});

  final StudyGoal? selected;
  final ValueChanged<StudyGoal> onSelect;

  @override
  Widget build(BuildContext context) {
    return _Step(
      heading: 'Wat wil je uit bijbelstudie halen?',
      sub: 'Zo stemmen we de rest hierop af.',
      children: [
        for (final goal in StudyGoal.values) ...[
          OnboardingOption(
            label: goal.label,
            selected: goal == selected,
            onTap: () => onSelect(goal),
          ),
          const SizedBox(height: 8),
        ],
        const SizedBox(height: 12),
        const Center(child: LivingDrawing('welkomPad', size: 200)),
      ],
    );
  }
}

/// Step 2 - the problem, answered by showing the thing rather than listing
/// features. The mock is a real passage with the real panel names, so what is
/// promised here is what opens on the next screen.
class _DemoStep extends StatelessWidget {
  const _DemoStep();

  static const _questions = [
    'Wat betekent dit gedeelte?',
    'Wat is de context?',
    'Wat zeggen vertrouwde uitleggers?',
  ];

  static const _layers = [
    ('Commentaar', LucideIcons.messageSquareText),
    ('Context', LucideIcons.history),
    ('Verwante teksten', LucideIcons.link),
    ('Studievragen', LucideIcons.messageCircle),
    ('Uitleg', LucideIcons.bookOpen),
  ];

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return _Step(
      heading: 'Bijbelstudie kan lastig zijn',
      sub: 'De Schrift begrijpen betekent meestal vragen stellen. Je hoeft het niet alleen uit te zoeken.',
      children: [
        for (final question in _questions)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                Container(
                  width: 6,
                  height: 6,
                  margin: const EdgeInsets.symmetric(horizontal: 6),
                  decoration: BoxDecoration(color: AppTheme.teal, shape: BoxShape.circle),
                ),
                const SizedBox(width: 8),
                Expanded(child: Text(question, style: AppTheme.body.copyWith(color: AppTheme.ink))),
              ],
            ),
          ),
        const SizedBox(height: 12),

        // The demonstration: one verse, and everything that opens around it.
        _Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Romeinen 8:28', style: AppTheme.h3.copyWith(color: AppTheme.tealStrong)),
              const SizedBox(height: 4),
              Text(
                'En wij weten, dat dengenen, die God liefhebben, alle '
                'dingen medewerken ten goede.',
                style: TextStyle(
                  fontFamily: AppTheme.serifFontName,
                  fontSize: 16,
                  height: 1.55,
                  color: AppTheme.ink,
                ),
              ),
              const SizedBox(height: 14),
              Divider(height: 1, thickness: 1, color: AppTheme.rule),
              const SizedBox(height: 14),
              for (var i = 0; i < _layers.length; i++) ...[
                if (i > 0) const SizedBox(height: 10),
                Row(
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: AppTheme.paper, shape: BoxShape.circle),
                      child: LucideIcon(_layers[i].$2, size: 16, color: AppTheme.inkMuted),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        _layers[i].$1,
                        style: AppTheme.body.copyWith(fontWeight: FontWeight.w600, color: AppTheme.ink),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Step 3 - the reader's own goal, said back to them, with what the app does
/// about it.
class _BenefitsStep extends StatelessWidget {
  const _BenefitsStep({required this.goal});

  final StudyGoal? goal;

  static String _drawing(StudyGoal goal) => switch (goal) {
    StudyGoal.understandBible => 'readingSill',
    StudyGoal.difficultPassages => 'lamp',
    StudyGoal.dailyHabit => 'hourglass',
    StudyGoal.learnAboutJesus => 'manger',
    StudyGoal.theology => 'boek',
  };

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    // A reader who skipped the question still gets a coherent screen.
    final resolved = goal ?? StudyGoal.understandBible;

    return _Step(
      heading: resolved.restated,
      sub: 'BijbelStudie helpt je daarbij:',
      children: [
        _Card(
          child: Column(
            children: [
              for (var i = 0; i < resolved.benefits.length; i++) ...[
                if (i > 0) const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: LucideIcon(LucideIcons.check, size: 17, strokeWidth: 2.8, color: AppTheme.tealStrong),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        resolved.benefits[i],
                        style: AppTheme.body.copyWith(fontWeight: FontWeight.w600, color: AppTheme.ink),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 18),

        // Reassurance rather than social proof. This app has no review count
        // or rating it can honestly quote yet, and an invented one is both a
        // lie to the customer and a store-listing problem - so this says what
        // is verifiably true instead.
        const _Assurance(icon: LucideIcons.lockOpen, text: 'De gratis versie blijft gewoon beschikbaar'),
        const SizedBox(height: 8),
        _Assurance(
          icon: LucideIcons.shieldCheck,
          text: 'Opzeggen wanneer je wilt, in je ${StoreCopy.storeName}-account',
        ),
        const SizedBox(height: 8),
        const _Assurance(icon: LucideIcons.bookmark, text: 'Je notities en voortgang blijven van jou'),
        const SizedBox(height: 26),
        Center(child: LivingDrawing(_drawing(resolved), size: 120)),
      ],
    );
  }
}

class _Assurance extends StatelessWidget {
  const _Assurance({required this.icon, required this.text});

  final String icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Row(
      children: [
        const SizedBox(width: 4),
        LucideIcon(icon, size: 16, color: AppTheme.inkMuted),
        const SizedBox(width: 10),
        Expanded(child: Text(text, style: AppTheme.meta)),
      ],
    );
  }
}
