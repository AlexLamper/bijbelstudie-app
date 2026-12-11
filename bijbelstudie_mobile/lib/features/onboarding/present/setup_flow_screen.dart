import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/analytics/analytics.dart';
import '../../../core/theme/app_theme.dart';
import '../../auth/domain/display_name.dart';
import '../../auth/present/auth_controller.dart';
import '../../bible/domain/bible_models.dart';
import '../../bible/present/bible_providers.dart';
import '../../dashboard/present/dashboard_providers.dart';
import '../../premium/data/paywall_goal.dart';
import '../../premium/present/pro_access_provider.dart';
import '../../profile/data/profile_repository.dart';
import '../../profile/present/profile_provider.dart';
import '../../progress_tree/present/progress_tree_providers.dart';
import '../../settings/data/notification_prefs.dart';
import '../../settings/data/reading_settings.dart';
import '../../widget/present/widget_setup.dart';
import '../data/onboarding_storage.dart';
import '../data/preferences_repository.dart';
import 'onboarding_ui.dart';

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
/// Reading preferences, theme and the tree are no longer asked: they keep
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
        const SnackBar(
          content: Text(
            'Naam opslaan mislukt. Je kunt dit later bij je profiel doen.',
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

    // The tree step is gone; plant the default species so the tree exists
    // from the first chapter on. Changeable later in the studio.
    try {
      await ref
          .read(treeStateProvider.notifier)
          .plant(ref.read(plantChoiceProvider));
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
        heading: 'Wat brengt je hier vandaag?',
        options: const [
          'Ik wil de Bijbel beter begrijpen',
          'Ik weet niet waar ik moet beginnen',
          'Bijbellezen voelt als een plicht',
          'Ik wil dichter bij God komen',
          'Ik wil me verdiepen in de grondtekst',
          'Ik wil vaker lezen',
        ],
        onPicked: (_) {},
      ),
      _ChoiceStep(
        stepKey: 'change',
        heading: 'Als je één ding kon veranderen...',
        sub: 'Kies wat het meest voor je telt.',
        options: const [
          'Begrijpen wat ik lees',
          'Weten waar ik moet beginnen',
          'Elke dag lezen, als vaste gewoonte',
          'Dieper studeren met goede hulpmiddelen',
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
            ? 'Hoe goed ken je de Bijbel?'
            : 'Fijn, $name. Hoe goed ken je de Bijbel?',
        sub: 'Zo passen we de uitleg aan op waar je staat.',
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
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AnimatedOpacity(
                  duration: const Duration(milliseconds: 200),
                  opacity: isTrialStep ? 0 : 1,
                  // Fixed height, so the bar does not shift when the back
                  // chevron appears after the first question.
                  child: SizedBox(
                    height: 32,
                    child: Row(
                      children: [
                        AnimatedSize(
                          duration: const Duration(milliseconds: 200),
                          child: _index == 0
                              ? const SizedBox.shrink()
                              : Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: SizedBox(
                                    width: 32,
                                    height: 32,
                                    child: IconButton(
                                      padding: EdgeInsets.zero,
                                      tooltip: 'Vorige',
                                      onPressed: _finishing
                                          ? null
                                          : () => _goTo(_index - 1),
                                      icon: Icon(
                                        Icons.chevron_left_rounded,
                                        color: AppTheme.inkMuted,
                                        size: 26,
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
                const SizedBox(height: 12),
                if (isWidgetStep) ...[
                  OnboardingCta(
                    label: 'Misschien later',
                    secondary: true,
                    onPressed: _next,
                  ),
                  const SizedBox(height: 12),
                  OnboardingCta(
                    label: 'Stel mijn widget in',
                    onPressed: () async {
                      await showWidgetSetup(context, ref);
                      if (mounted) _next();
                    },
                  ),
                ] else
                  OnboardingCta(
                    label: 'Doorgaan',
                    loading: _finishing,
                    onPressed: ready && !_finishing ? _next : null,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

const _experience = [
  ('beginner', 'Ik begin net'),
  ('stories', 'Ik ken de bekende verhalen'),
  ('regular', 'Ik lees regelmatig'),
  ('years', 'Ik studeer al jaren'),
];

class _StepScroll extends StatelessWidget {
  const _StepScroll({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.only(top: 32, bottom: 12),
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
          const SizedBox(height: 10),
          Text(sub!, style: onboardingSub),
        ],
        const SizedBox(height: 24),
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
          const SizedBox(height: 10),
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
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide(color: AppTheme.rule),
    );
    return _StepScroll(
      children: [
        Text('Hoe mogen we je noemen?', style: onboardingHeading()),
        const SizedBox(height: 10),
        Text('Dan maken we je plan persoonlijk.', style: onboardingSub),
        const SizedBox(height: 28),
        Text(
          'Voornaam',
          style: TextStyle(
            fontFamily: AppTheme.sansFontName,
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: AppTheme.inkSoft,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _controller,
          textCapitalization: TextCapitalization.words,
          autofillHints: const [AutofillHints.givenName],
          textInputAction: TextInputAction.done,
          style: TextStyle(
            fontFamily: AppTheme.sansFontName,
            fontSize: 17,
            color: AppTheme.ink,
          ),
          decoration: InputDecoration(
            filled: true,
            fillColor: AppTheme.paperRaised,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 17,
            ),
            enabledBorder: border,
            border: border,
            focusedBorder: border.copyWith(
              borderSide: BorderSide(color: AppTheme.teal, width: 1.5),
            ),
          ),
          onChanged: (value) =>
              ref.read(setupNameDraftProvider.notifier).set(value),
        ),
      ],
    );
  }
}

class _TranslationStep extends ConsumerWidget {
  const _TranslationStep();

  /// Every Dutch translation the reader serves this app, in the reader's own
  /// order (`VersionCatalog`) and with the server's names. Shown as-is while
  /// the version list loads; once it is in, anything the server does not serve
  /// this client drops out and a Dutch translation added to the server later
  /// is appended after these.
  static const _choices = [
    ('statenvertaling', 'Statenvertaling'),
    ('hsv', 'Herziene Statenvertaling'),
    ('openvertaling', 'OpenVertaling'),
    ('nbg51', 'NBG-vertaling 1951'),
    ('canisiusbijbel', 'Canisiusbijbel 1939'),
    ('heilige_schrift_1917', 'De Heilige Schrift 1917'),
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
        if (v.language == 'nl' && !known.contains(v.id)) (v.id, v.name),
    ];
    // (answer key, translation id or null for unsure, label)
    final choices = <(int, String?, String)>[
      for (var i = 0; i < _choices.length; i++)
        if (available == null || available.contains(_choices[i].$1))
          (i, _choices[i].$1, _choices[i].$2),
      for (var i = 0; i < extras.length; i++)
        (_extraBase + i, extras[i].$1, extras[i].$2),
      (_unsure, null, 'Weet ik nog niet'),
    ];
    final picked = ref.watch(
      setupAnswersProvider.select((a) => a['translation']),
    );

    return _StepScroll(
      children: [
        Text('Welke vertaling lees je het liefst?', style: onboardingHeading()),
        const SizedBox(height: 10),
        Text('Je kunt later altijd wisselen.', style: onboardingSub),
        const SizedBox(height: 24),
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
          const SizedBox(height: 10),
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
    final initial = DateTime(2000, 1, 1, _wheelMinutes ~/ 60, _wheelMinutes % 60);
    return _StepScroll(
      children: [
        Text('Wanneer wil je lezen?', style: onboardingHeading()),
        const SizedBox(height: 10),
        Text(
          'We sturen je dan een korte herinnering. Je kunt dit altijd wijzigen bij Instellingen.',
          style: onboardingSub,
        ),
        const SizedBox(height: 24),
        AnimatedOpacity(
          duration: const Duration(milliseconds: 160),
          opacity: later ? 0.45 : 1,
          child: Container(
            height: 200,
            decoration: BoxDecoration(
              color: AppTheme.paperRaised,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppTheme.rule),
            ),
            clipBehavior: Clip.antiAlias,
            child: CupertinoTheme(
              data: CupertinoThemeData(
                brightness: Theme.of(context).brightness,
                textTheme: CupertinoTextThemeData(
                  dateTimePickerTextStyle: TextStyle(
                    fontFamily: AppTheme.sansFontName,
                    fontSize: 24,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.ink,
                  ),
                ),
              ),
              child: CupertinoDatePicker(
                mode: CupertinoDatePickerMode.time,
                use24hFormat: true,
                initialDateTime: initial,
                onDateTimeChanged: (t) {
                  _wheelMinutes = t.hour * 60 + t.minute;
                  // Scrolling the wheel is a choice for a time, so it also
                  // switches "Ik kies later" off again.
                  ref.read(setupReminderProvider.notifier).set(_wheelMinutes);
                },
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        OnboardingOption(
          label: 'Ik kies later',
          selected: later,
          onTap: () => ref
              .read(setupReminderProvider.notifier)
              .set(later ? _wheelMinutes : null),
        ),
      ],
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
          const SizedBox(height: 32),
          Text(
            'Elke dag een vers op je beginscherm',
            textAlign: TextAlign.center,
            style: onboardingHeading(),
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Text(
              'Zie de tekst van de dag zonder de app te openen. Tik erop voor de uitleg.',
              textAlign: TextAlign.center,
              style: onboardingSub,
            ),
          ),
          const SizedBox(height: 24),
          const Expanded(child: WidgetPhonePreview()),
        ],
      ),
    );
  }
}

class _TrialStep extends StatelessWidget {
  const _TrialStep();

  @override
  Widget build(BuildContext context) {
    final muted = TextStyle(
      fontFamily: AppTheme.sansFontName,
      fontSize: 14,
      height: 1.45,
      color: AppTheme.inkMuted,
    );
    return SingleChildScrollView(
      padding: const EdgeInsets.only(top: 28, bottom: 12),
      child: Column(
        children: [
          SizedBox(
            width: 64 + 14,
            height: 64 + 8,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(15),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x40111827),
                        blurRadius: 24,
                        spreadRadius: -10,
                        offset: Offset(0, 10),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(15),
                    child: Image.asset(
                      'assets/images/app_icon.png',
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                Positioned(
                  left: 64 - 30,
                  top: 64 - 14,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.tealStrong,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: AppTheme.paper, width: 2),
                    ),
                    child: const Text(
                      'PRO',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Text.rich(
            TextSpan(
              children: [
                const TextSpan(text: 'Je plan is klaar.\nOntgrendel het '),
                TextSpan(
                  text: '7 dagen gratis',
                  style: TextStyle(
                    color: AppTheme.logoGreen,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const TextSpan(
                  text: ', omdat je eerst moet zien dat het werkt.',
                ),
              ],
            ),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: AppTheme.serifFontName,
              fontSize: 25,
              height: 1.4,
              color: AppTheme.ink,
            ),
          ),
          const SizedBox(height: 28),
          Container(
            padding: const EdgeInsets.fromLTRB(18, 20, 20, 20),
            decoration: BoxDecoration(
              color: AppTheme.paperRaised,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppTheme.rule),
            ),
            child: Column(
              children: [
                _TimelineRow(
                  icon: Icons.lock_open_rounded,
                  title: 'Vandaag',
                  text:
                      'Alles van Pro open: alle commentaren, de grondtekst en meer vragen aan de assistent.',
                  style: muted,
                ),
                _TimelineRow(
                  icon: Icons.notifications_none_rounded,
                  title: 'Dag 5',
                  text:
                      'We sturen je een herinnering dat je proef bijna voorbij is.',
                  style: muted,
                ),
                _TimelineRow(
                  icon: Icons.event_available_rounded,
                  title: 'Dag 7',
                  text:
                      'Pro start voor € 4,99 per week. Zeg je daarvoor op, dan betaal je niets.',
                  style: muted,
                  last: true,
                ),
              ],
            ),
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
    required this.text,
    required this.style,
    this.last = false,
  });

  final IconData icon;
  final String title;
  final String text;
  final TextStyle style;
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
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppTheme.paper,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppTheme.rule),
                ),
                child: Icon(icon, size: 18, color: AppTheme.inkMuted),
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
              padding: EdgeInsets.only(top: 1, bottom: last ? 0 : 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontFamily: AppTheme.sansFontName,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(text, style: style),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
