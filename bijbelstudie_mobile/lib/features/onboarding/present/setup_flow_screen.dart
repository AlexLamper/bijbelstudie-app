import 'dart:async';

import '../../../i18n/content.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/analytics/analytics.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/lucide_icon.dart';
import '../../auth/domain/display_name.dart';
import '../../auth/present/auth_controller.dart';
import '../../bible/domain/bible_models.dart';
import '../../bible/present/bible_providers.dart';
import '../../dashboard/present/dashboard_providers.dart';
import '../../premium/data/paywall_goal.dart';
import '../../premium/present/premium_controller.dart';
import '../../premium/present/pro_access_provider.dart';
import '../../profile/data/profile_repository.dart';
import '../../profile/present/profile_provider.dart';
import '../../settings/data/notification_prefs.dart';
import '../../settings/data/reading_settings.dart';
import '../../widget/present/widget_setup.dart';
import '../data/onboarding_storage.dart';
import '../data/preferences_repository.dart';
import 'onboarding_ui.dart';
import '../../../i18n/i18n.dart';

/// Draft text for the name step, kept above the screen so a remount mid-flow
/// keeps what was typed.
class SetupNameDraftController extends Notifier<String> {
  @override
  String build() => '';

  void set(String value) => state = value;
}

final setupNameDraftProvider =
    NotifierProvider<SetupNameDraftController, String>(
      SetupNameDraftController.new,
    );

/// Which step the questions are on, kept above the screen for the same reason.
class SetupStepController extends Notifier<int> {
  @override
  int build() => 0;

  void moveTo(int index) => state = index;
}

final setupStepProvider = NotifierProvider<SetupStepController, int>(
  SetupStepController.new,
);

/// The answers to the single-choice questions, by step key. Above the screen
/// like the step index, so a remount does not clear the selections.
class SetupAnswersController extends Notifier<Map<String, int>> {
  @override
  Map<String, int> build() => const {};

  void set(String key, int index) => state = {...state, key: index};
}

final setupAnswersProvider =
    NotifierProvider<SetupAnswersController, Map<String, int>>(
      SetupAnswersController.new,
    );

const _kExperienceKey = 'onboarding_bible_experience';

/// The onboarding questions after sign-in (Dec 2026 design, BibleChat-style):
///
/// 1. Wat brengt je hier vandaag?
/// 2. Als je één ding kon veranderen... (becomes the [StudyGoal])
/// 3. Naam
/// 4. Hoe goed ken je de Bijbel?
/// 5. Vertaling
/// 6. Herinnering
/// 7. Widget
/// 8. Proefperiode - then the paywall, then the tour.
///
/// Reading preferences, and theme are not asked: they keep
/// their defaults and stay in Instellingen. The daily goal is asked on the
/// first open of Start instead.
///
/// Every answer is applied the moment it is given, so an app killed mid-flow
/// keeps what was picked. Only completion waits for the end.
class SetupFlowScreen extends ConsumerStatefulWidget {
  const SetupFlowScreen({super.key});

  @override
  ConsumerState<SetupFlowScreen> createState() => _SetupFlowScreenState();
}

class _SetupFlowScreenState extends ConsumerState<SetupFlowScreen> {
  static const _stepCount = 8;

  late final PageController _controller = PageController(initialPage: _index);
  late int _index = ref.read(setupStepProvider);
  bool _finishing = false;

  @override
  void initState() {
    super.initState();
    // Prefill the name with the account's own, unless it is a placeholder
    // (Hide-My-Email relay addresses - see display_name.dart).
    final user = ref.read(authControllerProvider).value;
    final draft = ref.read(setupNameDraftProvider);
    if (draft.isEmpty &&
        user != null &&
        !isPlaceholderName(user.name, user.email)) {
      final first = user.name.trim().split(RegExp(r'\s+')).first;
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => ref.read(setupNameDraftProvider.notifier).set(first),
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _goTo(int i) {
    FocusScope.of(context).unfocus();
    _controller.animateToPage(
      i,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  void _next() {
    if (_index == 2) unawaited(_persistName());
    if (_index == 5) unawaited(_applyReminder());
    if (_index == _stepCount - 1) {
      _finish();
      return;
    }
    _goTo(_index + 1);
  }

  Future<void> _persistName() async {
    final name = ref.read(setupNameDraftProvider).trim();
    if (name.isEmpty) return;
    final user = ref.read(authControllerProvider).value;
    if (user != null && user.name.trim() == name) return;
    try {
      await ref.read(profileRepositoryProvider).updateProfile(name: name);
      ref.invalidate(profileProvider);
      ref.invalidate(dashboardProvider);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            tr('onboarding.setup_flow_screen.naam-opslaan-mislukt-je-kunt-dit'),
          ),
        ),
      );
    }
  }

  /// Applies the "Wanneer wil je lezen?" answer: the exact time as the daily
  /// reminder (`app.dailyReminderMinutes`) and the morning notification slot,
  /// both in minutes past midnight. "Ik kies later" changes nothing: no
  /// reminder is set, and none is switched off either.
  Future<void> _applyReminder() async {
    final minutes = ref.read(setupReminderProvider);
    final hh = minutes == null ? '' : '${minutes ~/ 60}'.padLeft(2, '0');
    final mm = minutes == null ? '' : '${minutes % 60}'.padLeft(2, '0');
    ref.read(analyticsProvider).track(
      AnalyticsEvents.onboardingAnswer,
      {'step': 'reminder', 'answer': minutes == null ? 'later' : '$hh:$mm'},
    );
    if (minutes == null || kIsWeb) return;
    await ref.read(readingSettingsProvider.notifier).setDailyReminder(minutes);
    final prefs = ref.read(notificationPrefsProvider.notifier);
    await prefs.setMorningMinutes(minutes);
    await prefs.setMasterEnabled(true);
    await prefs.setPendingPermissionRequest(true);
  }

  Future<void> _finish() async {
    if (_finishing) return;
    setState(() => _finishing = true);
    ref.read(setupStepProvider.notifier).moveTo(0);

    final accountId = ref.read(authControllerProvider).value?.id;
    await ref.read(onboardingStorageProvider).markSetupCompleted(accountId);

    // Best-effort sync so the website sees these choices too.
    final settings = ref.read(readingSettingsProvider);
    try {
      await ref.read(preferencesRepositoryProvider).syncPreferences({
        'onboardingCompleted': true,
        'translation': settings.lastVersionId,
        'fontSize': settings.fontSize.id,
        'lineHeight': settings.lineHeight.syncId,
        'reminderEnabled': settings.dailyReminderMinutes != null,
        if (settings.dailyReminderMinutes != null)
          'reminderMinutes': settings.dailyReminderMinutes,
      });
    } catch (_) {}

    if (!mounted) return;
    // A real subscriber skips the paywall. Anyone else - including the
    // reverse trial - sees it; closing or buying goes on to the tour.
    final subscribed =
        ref.read(hasProProvider) && !ref.read(isTrialProProvider);
    context.go(
      subscribed ? '/tour' : '/premium?onboarding=1&source=onboarding',
    );
  }

  @override
  Widget build(BuildContext context) {
    final answers = ref.watch(setupAnswersProvider);
    final name = ref.watch(setupNameDraftProvider).trim();

    final steps = <Widget>[
      _ChoiceStep(
        stepKey: 'reason',
        heading: tr('onboarding.setup_flow_screen.wat-brengt-je-hier-vandaag'),
        options: [
          tr('onboarding.setup_flow_screen.ik-wil-de-bijbel-beter-begrijpen'),
          tr('onboarding.setup_flow_screen.ik-weet-niet-waar-ik-moet'),
          tr('onboarding.setup_flow_screen.bijbellezen-voelt-als-een-plicht'),
          tr('onboarding.setup_flow_screen.ik-wil-dichter-bij-god-komen'),
          tr('onboarding.setup_flow_screen.ik-wil-me-verdiepen-in-de'),
          tr('onboarding.setup_flow_screen.ik-wil-vaker-lezen'),
        ],
        onPicked: (_) {},
      ),
      _ChoiceStep(
        stepKey: 'change',
        heading: tr('onboarding.setup_flow_screen.als-je-een-ding-kon-veranderen'),
        sub: tr('onboarding.setup_flow_screen.kies-wat-het-meest-voor-je'),
        options: [
          tr('onboarding.setup_flow_screen.begrijpen-wat-ik-lees'),
          tr('onboarding.setup_flow_screen.weten-waar-ik-moet-beginnen'),
          tr('onboarding.setup_flow_screen.elke-dag-lezen-als-vaste-gewoonte'),
          tr('onboarding.setup_flow_screen.dieper-studeren-met-goede-hulpmiddelen'),
        ],
        onPicked: (i) {
          const goals = [
            StudyGoal.understandBible,
            StudyGoal.understandBible,
            StudyGoal.dailyHabit,
            StudyGoal.theology,
          ];
          final goal = goals[i];
          ref.read(studyGoalProvider.notifier).select(goal);
          ref.read(analyticsProvider).track(
            AnalyticsEvents.onboardingGoalSelected,
            {'goal': goal.id},
          );
        },
      ),
      const _NameStep(),
      _ChoiceStep(
        stepKey: 'experience',
        heading: name.isEmpty
            ? tr('onboarding.setup_flow_screen.hoe-goed-ken-je-de-bijbel')
            : tr('onboarding.setup_flow_screen.fijn-hoe-goed-ken-je-de', {'name': name}),
        sub: tr('onboarding.setup_flow_screen.zo-passen-we-de-uitleg-aan'),
        options: _experience.map((e) => e.$2).toList(),
        onPicked: (i) async {
          try {
            final prefs = await SharedPreferences.getInstance();
            await prefs.setString(_kExperienceKey, _experience[i].$1);
          } catch (_) {}
        },
      ),
      const _TranslationStep(),
      const _ReminderStep(),
      const _WidgetStep(),
      const _TrialStep(),
    ];

    // Which steps need an answer before "Doorgaan" works.
    const answerKeys = [
      'reason',
      'change',
      null,
      'experience',
      'translation',
      null, // The reminder wheel always has a value (or "Ik kies later").
      null,
      null,
    ];
    final key = answerKeys[_index];
    final ready = key == null || answers.containsKey(key);

    final isWidgetStep = _index == 6;
    final isTrialStep = _index == 7;

    return PopScope(
      canPop: _index == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _index > 0) _goTo(_index - 1);
      },
      child: Scaffold(
        backgroundColor: AppTheme.paper,
        resizeToAvoidBottomInset: true,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AnimatedOpacity(
                  duration: const Duration(milliseconds: 200),
                  opacity: isTrialStep ? 0 : 1,
                  // Fixed height, so the bar does not shift when the back
                  // chevron appears after the first question.
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                    child: SizedBox(
                      height: 32,
                      child: Row(
                        children: [
                          AnimatedSize(
                            duration: const Duration(milliseconds: 200),
                            child: _index == 0
                                ? const SizedBox(height: 32)
                                : Transform.translate(
                                    offset: const Offset(-10, 0),
                                    child: SizedBox(
                                      width: 38,
                                      height: 32,
                                      child: IconButton(
                                        padding: EdgeInsets.zero,
                                        tooltip: tr('onboarding.setup_flow_screen.vorige'),
                                        onPressed: _finishing
                                            ? null
                                            : () => _goTo(_index - 1),
                                        icon: LucideIcon(
                                          LucideIcons.chevronLeft,
                                          size: 25,
                                          color: AppTheme.inkMuted,
                                        ),
                                      ),
                                    ),
                                  ),
                          ),
                          Expanded(
                            child: OnboardingProgress(
                              value: (_index + 1) / _stepCount,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: PageView(
                    controller: _controller,
                    physics: const NeverScrollableScrollPhysics(),
                    onPageChanged: (i) {
                      ref.read(setupStepProvider.notifier).moveTo(i);
                      setState(() => _index = i);
                    },
                    children: steps,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (isWidgetStep) ...[
                        OnboardingCta(
                          label: tr('onboarding.setup_flow_screen.misschien-later'),
                          secondary: true,
                          onPressed: _next,
                        ),
                        const SizedBox(height: 8),
                        OnboardingCta(
                          label: tr('onboarding.setup_flow_screen.stel-mijn-widget-in'),
                          onPressed: () async {
                            await showWidgetSetup(context, ref);
                            if (mounted) _next();
                          },
                        ),
                      ] else
                        OnboardingCta(
                          label: tr('onboarding.setup_flow_screen.doorgaan'),
                          loading: _finishing,
                          onPressed: ready && !_finishing ? _next : null,
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

final _experience = [
  ('beginner', tr('onboarding.setup_flow_screen.ik-begin-net')),
  ('stories', tr('onboarding.setup_flow_screen.ik-ken-de-bekende-verhalen')),
  ('regular', tr('onboarding.setup_flow_screen.ik-lees-regelmatig')),
  ('years', tr('onboarding.setup_flow_screen.ik-studeer-al-jaren')),
];

class _StepScroll extends StatelessWidget {
  const _StepScroll({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }
}

class _ChoiceStep extends ConsumerWidget {
  const _ChoiceStep({
    required this.stepKey,
    required this.heading,
    required this.options,
    required this.onPicked,
    this.sub,
  });

  final String stepKey;
  final String heading;
  final String? sub;
  final List<String> options;
  final void Function(int index) onPicked;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(setupAnswersProvider.select((a) => a[stepKey]));
    return _StepScroll(
      children: [
        Text(heading, style: onboardingHeading()),
        if (sub != null) ...[
          const SizedBox(height: 6),
          Text(sub!, style: onboardingSub),
        ],
        const SizedBox(height: 20),
        for (var i = 0; i < options.length; i++) ...[
          OnboardingOption(
            label: options[i],
            selected: selected == i,
            onTap: () {
              ref.read(setupAnswersProvider.notifier).set(stepKey, i);
              ref.read(analyticsProvider).track(
                AnalyticsEvents.onboardingAnswer,
                {'step': stepKey, 'answer': '$i'},
              );
              onPicked(i);
            },
          ),
          const SizedBox(height: 8),
        ],
        // The open book under "Hoe goed ken je de Bijbel?".
        if (stepKey == 'experience') ...[
          const SizedBox(height: 26),
          const Center(child: LivingDrawing('bookOpen', size: 120)),
        ],
      ],
    );
  }
}

class _NameStep extends ConsumerStatefulWidget {
  const _NameStep();

  @override
  ConsumerState<_NameStep> createState() => _NameStepState();
}

class _NameStepState extends ConsumerState<_NameStep> {
  late final TextEditingController _controller = TextEditingController(
    text: ref.read(setupNameDraftProvider),
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // The prefill lands a frame after the first build.
    ref.listen(setupNameDraftProvider, (_, next) {
      if (_controller.text.isEmpty && next.isNotEmpty) _controller.text = next;
    });
    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: color, width: width),
        );
    return _StepScroll(
      children: [
        Text(tr('onboarding.setup_flow_screen.hoe-mogen-we-je-noemen'), style: onboardingHeading()),
        const SizedBox(height: 6),
        Text(tr('onboarding.setup_flow_screen.dan-maken-we-je-plan-persoonlijk'), style: onboardingSub),
        const SizedBox(height: 26),
        const Center(child: LivingDrawing('letter', size: 128)),
        const SizedBox(height: 18),
        Text(
          tr('onboarding.setup_flow_screen.voornaam'),
          style: AppTheme.meta.copyWith(
            fontWeight: FontWeight.w600,
            color: AppTheme.inkSoft,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: _controller,
          textCapitalization: TextCapitalization.words,
          autofillHints: const [AutofillHints.givenName],
          textInputAction: TextInputAction.done,
          style: AppTheme.body.copyWith(color: AppTheme.ink),
          decoration: InputDecoration(
            isDense: true,
            filled: true,
            fillColor: AppTheme.surface,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 12,
            ),
            enabledBorder: border(AppTheme.ruleStrong),
            border: border(AppTheme.ruleStrong),
            focusedBorder: border(AppTheme.lightTeal, 1.5),
          ),
          onChanged: (value) =>
              ref.read(setupNameDraftProvider.notifier).set(value),
        ),
      ],
    );
  }
}

/// The translations.
class _TranslationStep extends ConsumerWidget {
  const _TranslationStep();

  /// Every Dutch translation the reader serves this app, in the reader's own
  /// order (`VersionCatalog`) and with the server's names. Shown as-is while
  /// the version list loads; once it is in, anything the server does not serve
  /// this client drops out and a Dutch translation added to the server later
  /// is appended after these.
  static final _choices = [
    ('statenvertaling', tr('onboarding.setup_flow_screen.statenvertaling')),
    ('hsv', tr('onboarding.setup_flow_screen.herziene-statenvertaling')),
    ('openvertaling', tr('onboarding.setup_flow_screen.openvertaling')),
    ('nbg51', tr('onboarding.setup_flow_screen.nbg-vertaling-1951')),
    ('canisiusbijbel', tr('onboarding.setup_flow_screen.canisiusbijbel-1939')),
    ('heilige_schrift_1917', tr('onboarding.setup_flow_screen.de-heilige-schrift-1917')),
  ];

  /// Answer index for "Weet ik nog niet". Answers are stored as stable keys,
  /// not list positions, so the list filling in after loading never moves a
  /// pick: a known choice is its index in [_choices], a server-only extra is
  /// [_extraBase] plus its position among the extras.
  static const _unsure = -1;
  static const _extraBase = 100;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Only offer translations the server actually serves this client (the
    // licensed ones depend on the copy-guard capability). While loading or on
    // error, show the full list - picking one that turns out to be missing
    // simply leaves the reader on its default.
    final versions = ref.watch(bibleVersionsProvider).value;
    final available = versions?.map((v) => v.id).toSet();
    final known = {for (final c in _choices) c.$1};
    final extras = [
      for (final v in versions ?? const <BibleSource>[])
        if (v.language == appLocale.code && !known.contains(v.id)) (v.id, v.name),
    ];
    // (answer key, translation id or null for unsure, label)
    final choices = <(int, String?, String)>[
      for (var i = 0; i < _choices.length; i++)
        if (content.allowsBible(_choices[i].$1) && (available == null || available.contains(_choices[i].$1)))
          (i, _choices[i].$1, _choices[i].$2),
      for (var i = 0; i < extras.length; i++)
        (_extraBase + i, extras[i].$1, extras[i].$2),
      (_unsure, null, tr('onboarding.setup_flow_screen.weet-ik-nog-niet')),
    ];
    final picked = ref.watch(
      setupAnswersProvider.select((a) => a['translation']),
    );

    return _StepScroll(
      children: [
        Text(tr('onboarding.setup_flow_screen.welke-vertaling-lees-je-het-liefst'), style: onboardingHeading()),
        const SizedBox(height: 6),
        Text(tr('onboarding.setup_flow_screen.je-kunt-later-altijd-wisselen'), style: onboardingSub),
        const SizedBox(height: 20),
        for (final choice in choices) ...[
          OnboardingOption(
            label: choice.$3,
            selected: picked == choice.$1,
            onTap: () {
              ref
                  .read(setupAnswersProvider.notifier)
                  .set('translation', choice.$1);
              final id = choice.$2;
              ref.read(analyticsProvider).track(
                AnalyticsEvents.onboardingAnswer,
                {'step': 'translation', 'answer': id ?? 'unsure'},
              );
              // Applied to the reader as well as the stored preference - the
              // reader has already hydrated by now (see the old wizard's note).
              if (id != null) {
                ref
                    .read(readerLocationProvider.notifier)
                    .applyPreferredVersion(id);
              }
            },
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }
}

/// The reading time picked on the "Wanneer wil je lezen?" step, in minutes
/// past midnight, or null for "Ik kies later". Above the screen like the other
/// answers, so a remount keeps the wheel where it was.
class SetupReminderController extends Notifier<int?> {
  @override
  int? build() => kDefaultMorningMinutes;

  void set(int? minutes) => state = minutes;
}

final setupReminderProvider = NotifierProvider<SetupReminderController, int?>(
  SetupReminderController.new,
);

/// Only collects the time and the intent; the OS permission is asked later,
/// after the first lesson (`RETENTION_PLAN.md` §4.6).
///
/// A 24-hour wheel (hours and minutes) instead of fixed presets. The time is
/// applied when the reader taps "Doorgaan" (see [_SetupFlowScreenState._next]),
/// not on every tick of the wheel.
class _ReminderStep extends ConsumerStatefulWidget {
  const _ReminderStep();

  @override
  ConsumerState<_ReminderStep> createState() => _ReminderStepState();
}

class _ReminderStepState extends ConsumerState<_ReminderStep> {
  /// Where the wheel stands, kept while "Ik kies later" is on so turning it
  /// off again brings back the same time.
  late int _wheelMinutes =
      ref.read(setupReminderProvider) ?? kDefaultMorningMinutes;

  @override
  Widget build(BuildContext context) {
    final later = ref.watch(setupReminderProvider) == null;
    void set(int minutes) {
      _wheelMinutes = minutes;
      // Turning a wheel is a choice for a time, so it also switches "Ik kies
      // later" off again.
      ref.read(setupReminderProvider.notifier).set(minutes);
    }

    return _StepScroll(
      children: [
        Text(tr('onboarding.setup_flow_screen.wanneer-wil-je-lezen'), style: onboardingHeading()),
        const SizedBox(height: 6),
        Text(
          tr('onboarding.setup_flow_screen.we-sturen-je-dan-een-korte'),
          style: onboardingSub,
        ),
        const SizedBox(height: 20),
        AnimatedOpacity(
          duration: const Duration(milliseconds: 160),
          opacity: later ? 0.45 : 1,
          child: Container(
            height: 202,
            decoration: BoxDecoration(
              color: AppTheme.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppTheme.rule),
            ),
            child: Stack(
              children: [
                Positioned(
                  left: 14,
                  right: 14,
                  top: 80,
                  height: 40,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: AppTheme.tealTint,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _Wheel(
                      label: tr('onboarding.setup_flow_screen.uur'),
                      count: 24,
                      value: _wheelMinutes ~/ 60,
                      onChanged: (h) => set(h * 60 + _wheelMinutes % 60),
                    ),
                    const SizedBox(width: 6),
                    Text(':', style: onboardingHeading()),
                    const SizedBox(width: 6),
                    _Wheel(
                      label: tr('onboarding.setup_flow_screen.minuten'),
                      count: 60,
                      value: _wheelMinutes % 60,
                      onChanged: (m) => set(_wheelMinutes ~/ 60 * 60 + m),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        OnboardingOption(
          label: tr('onboarding.setup_flow_screen.ik-kies-later'),
          selected: later,
          onTap: () => ref
              .read(setupReminderProvider.notifier)
              .set(later ? _wheelMinutes : null),
        ),
        const SizedBox(height: 26),
        const Center(child: LivingDrawing('lamp', size: 112)),
      ],
    );
  }
}

/// Five rows of numbers with the chosen one in the middle.
class _Wheel extends StatefulWidget {
  const _Wheel({
    required this.label,
    required this.count,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final int count;
  final int value;
  final ValueChanged<int> onChanged;

  @override
  State<_Wheel> createState() => _WheelState();
}

class _WheelState extends State<_Wheel> {
  late final _controller = FixedExtentScrollController(initialItem: widget.value);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Semantics(
      label: widget.label,
      value: '${widget.value}',
      child: SizedBox(
        width: 84,
        height: 200,
        child: ListWheelScrollView.useDelegate(
          controller: _controller,
          itemExtent: 40,
          diameterRatio: 100,
          physics: const FixedExtentScrollPhysics(),
          onSelectedItemChanged: widget.onChanged,
          childDelegate: ListWheelChildBuilderDelegate(
            childCount: widget.count,
            builder: (context, i) {
              final off = (i - widget.value).abs();
              return Center(
                child: AnimatedScale(
                  scale: off == 0 ? 1 : (off == 1 ? 0.86 : 0.72),
                  duration: const Duration(milliseconds: 220),
                  child: AnimatedOpacity(
                    opacity: off == 0 ? 1 : (off == 1 ? 0.55 : 0.28),
                    duration: const Duration(milliseconds: 220),
                    child: Text(
                      '$i'.padLeft(2, '0'),
                      style: onboardingHeading().copyWith(
                        letterSpacing: 0,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _WidgetStep extends StatelessWidget {
  const _WidgetStep();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => Column(
        children: [
          const SizedBox(height: 24),
          Text(
            tr('onboarding.setup_flow_screen.elke-dag-een-vers-op-je'),
            textAlign: TextAlign.center,
            style: onboardingHeading(),
          ),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Text(
              tr('onboarding.setup_flow_screen.zie-de-tekst-van-de-dag'),
              textAlign: TextAlign.center,
              style: onboardingSub,
            ),
          ),
          const SizedBox(height: 18),
          const Expanded(child: WidgetPhonePreview()),
        ],
      ),
    );
  }
}

/// The last step. Price and trial length come from the store; without them
/// nothing about "gratis" or an amount is claimed.
class _TrialStep extends ConsumerWidget {
  const _TrialStep();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    AppTheme.dependOn(context);
    final premium = ref.watch(premiumControllerProvider);
    final trial = premium.weeklyTrial;
    final price = premium.weeklyProduct?.priceString;
    final heading = onboardingHeading();
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: SizedBox(
              width: 92,
              height: 72,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                    left: 14,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(15),
                      child: Image.asset(
                        'assets/images/app_icon.png',
                        width: 64,
                        height: 64,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                  Positioned(
                    left: 50,
                    top: 50,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppTheme.lightTealStrong,
                        borderRadius: BorderRadius.circular(7),
                        border: Border.all(color: AppTheme.paper, width: 2),
                      ),
                      child: Text(
                        tr('onboarding.setup_flow_screen.pro'),
                        style: AppTheme.meta.copyWith(
                          fontSize: 11.5,
                          height: 1.3,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 26),
          Text.rich(
            trial == null
                ? TextSpan(text: tr('onboarding.setup_flow_screen.je-plan-is-klaar-ontgrendel-alles'))
                : TextSpan(
                    children: [
                      TextSpan(text: tr('onboarding.setup_flow_screen.je-plan-is-klaar-ontgrendel-het')),
                      TextSpan(
                        text: tr('onboarding.setup_flow_screen.gratis', {'label': trial.label}),
                        style: TextStyle(color: AppTheme.logoGreen),
                      ),
                      TextSpan(text: tr('onboarding.setup_flow_screen.omdat-je-eerst-moet-zien-dat')),
                    ],
                  ),
            textAlign: TextAlign.center,
            style: heading,
          ),
          const SizedBox(height: 22),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
            decoration: BoxDecoration(
              color: AppTheme.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppTheme.rule),
            ),
            child: Column(
              children: [
                _TimelineRow(
                  icon: LucideIcons.lockOpen,
                  title: tr('onboarding.setup_flow_screen.vandaag'),
                  text:
                      tr('onboarding.setup_flow_screen.alles-van-pro-open-alle-commentaren'),
                  last: trial == null,
                ),
                if (trial != null) ...[
                  _TimelineRow(
                    icon: LucideIcons.bell,
                    title: tr('onboarding.setup_flow_screen.dag', {'reminderDay': trial.reminderDay}),
                    text:
                        tr('onboarding.setup_flow_screen.we-sturen-je-een-herinnering-dat'),
                  ),
                  _TimelineRow(
                    icon: LucideIcons.calendarCheck,
                    title: tr('onboarding.setup_flow_screen.dag-2', {'days': trial.days}),
                    text: price == null
                        ? tr('onboarding.setup_flow_screen.pro-start-zeg-je-daarvoor-op')
                        : tr('onboarding.setup_flow_screen.pro-start-voor-per-week-zeg', {'price': price}),
                    last: true,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 20),
          const Center(child: LivingDrawing('chestClosed', size: 104)),
        ],
      ),
    );
  }
}

class _TimelineRow extends StatelessWidget {
  const _TimelineRow({
    required this.icon,
    required this.title,
    required this.text,
    this.last = false,
  });

  final String icon;
  final String title;
  final String text;
  final bool last;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Column(
            children: [
              Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppTheme.tealTint,
                  shape: BoxShape.circle,
                ),
                child: LucideIcon(icon, size: 18, color: AppTheme.tealStrong),
              ),
              if (!last)
                Expanded(
                  child: Container(
                    width: 2,
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    decoration: BoxDecoration(
                      color: AppTheme.rule,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(top: 1, bottom: last ? 0 : 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: AppTheme.h3),
                  const SizedBox(height: 1),
                  Text(text, style: AppTheme.meta),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
