import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/notifications/notification_scheduler.dart';
import '../../../core/notifications/retention_store.dart';
import '../../../core/sound/app_sound.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_widgets.dart';
import '../../../core/ui/haptics.dart';
import '../../../core/ui/lucide_icon.dart';
import '../../daily_goal/domain/daily_goal.dart';
import '../../daily_goal/present/daily_goal_providers.dart';
import '../../daily_goal/present/daily_goal_sheet.dart';
import '../../dashboard/data/dashboard_models.dart';
import '../../dashboard/present/dashboard_providers.dart';
import '../../dashboard/present/widgets/streak_ring.dart';
import '../../progress_tree/present/progress_tree_providers.dart';
import '../data/learn_models.dart';
import '../data/learn_repository.dart';
import 'learn_ui.dart';
import 'path_art/path_art_view.dart';
import 'streak_flame.dart';

// ---------------------------------------------------------------- the streak

/// "Je leesreeks": how long it runs, the last seven days and the freezes. A
/// reader on a rhythm of so many times a week sees the week goal instead.
Future<void> showReeksSheet(BuildContext context, WidgetRef ref) {
  final cadence = resolveStreakCadence(ref);
  final done = ref.read(retentionStoreProvider.notifier).completionsThisWeek;
  // Starts the request if nothing has yet; the sheet follows it as it lands.
  ref.read(dashboardProvider);
  return showLearnSheet(
    context,
    label: cadence.model == RetentionModel.weekGoal
        ? 'Je weekdoel'
        : 'Je leesreeks',
    builder: (_) => _StreakSheet(cadence: cadence, completionsThisWeek: done),
  );
}

const _weekdays = ['Ma', 'Di', 'Wo', 'Do', 'Vr', 'Za', 'Zo'];

String _days(int n) => n == 1 ? '1 dag' : '$n dagen';

class _StreakSheet extends ConsumerWidget {
  const _StreakSheet({
    required this.cadence,
    required this.completionsThisWeek,
  });

  final CadenceInfo cadence;
  final int completionsThisWeek;

  bool get _weekGoal => cadence.model == RetentionModel.weekGoal;

  String get _rhythm {
    final times = '${cadence.weekGoalTarget}x per week';
    if (cadence.fixedWeekdays.isEmpty) return times;
    final days = cadence.fixedWeekdays.toList()..sort();
    return '$times (${days.map((d) => _weekdays[d - 1]).join(', ')})';
  }

  static String _freezeLine(int freezes, bool holding) {
    if (holding) {
      return 'Een vriesdag houdt je reeks heel voor de dag die je oversloeg. '
          'Je hebt er nog $freezes over. Lees je vandaag, dan loopt je reeks gewoon door.';
    }
    if (freezes > 0) {
      return 'Je hebt $freezes ${freezes == 1 ? 'vriesdag' : 'vriesdagen'} gespaard: '
          'mis je een dag, dan blijft je reeks staan. '
          'Je krijgt er een bij elke zevende dag op rij.';
    }
    return 'Nog geen vriesdagen. Lees zeven dagen op rij, dan krijg je er een: '
        'die vangt een dag op die je mist.';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    AppTheme.dependOn(context);
    final current = ref.watch(currentStreakProvider);
    final week = ref.watch(dashboardProvider).value?.weekDays ?? const [];
    final tree = ref.watch(treeStateProvider).value;
    final streak = current?.streak ?? 0;
    final holding = current?.freezeHolding ?? false;
    final best = tree?.longestStreak ?? 0;
    final still =
        (tree?.reducedMotion ?? false) ||
        MediaQuery.disableAnimationsOf(context);

    final count = _weekGoal
        ? '$completionsThisWeek van de ${cadence.weekGoalTarget} keer deze week'
        : streak > 0
        ? '${_days(streak)} op rij'
        : 'Lees vandaag een hoofdstuk en je reeks begint';

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            if (_weekGoal)
              SizedBox.square(
                dimension: 44,
                child: Center(
                  child: LucideIcon(
                    LucideIcons.calendarCheck,
                    size: 34,
                    color: AppTheme.inkMuted,
                  ),
                ),
              )
            else if (holding && streak > 0)
              SizedBox.square(
                dimension: 44,
                child: Center(
                  child: LucideIcon(
                    LucideIcons.snowflake,
                    size: 36,
                    color: AppTheme.frost,
                  ),
                ),
              )
            else
              StreakFlame(size: 44, lit: streak > 0),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _weekGoal ? 'Je weekdoel' : 'Je leesreeks',
                    style: AppTheme.h2,
                  ),
                  Text(
                    count,
                    style: AppTheme.meta.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppTheme.tealStrong,
                    ),
                  ),
                  if (!_weekGoal && best > 0)
                    Text(
                      streak >= best
                          ? 'Je beste reeks tot nu toe'
                          : 'Beste reeks: ${_days(best)}',
                      style: AppTheme.small,
                    ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        _Week(days: week, still: still),
        const SizedBox(height: 20),
        Text(
          _weekGoal
              ? 'Je doel: $_rhythm een hoofdstuk lezen of een les afronden.'
              : 'Elke dag een hoofdstuk lezen of een les afronden houdt je reeks lopend.',
          style: AppTheme.body,
        ),
        if (!_weekGoal) ...[
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 1),
                child: LucideIcon(
                  LucideIcons.snowflake,
                  size: 16,
                  color: AppTheme.frost,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _freezeLine(current?.freezes ?? 0, holding),
                  style: AppTheme.meta,
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 20),
        LearnButton(
          label: 'Verder',
          trailing: Icons.arrow_forward_rounded,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}

/// The last seven days; the ones that count pop in from left to right.
class _Week extends StatelessWidget {
  const _Week({required this.days, required this.still});

  final List<WeekDay> days;
  final bool still;

  @override
  Widget build(BuildContext context) {
    final week = days.length == 7
        ? days
        : [
            for (final label in _weekdays)
              WeekDay(label: label, count: 0, heightPct: 0, isToday: false),
          ];
    return Row(
      children: [
        for (final (i, day) in week.indexed)
          Expanded(
            child: Semantics(
              label: day.count > 0
                  ? '${day.label}: gelezen'
                  : day.frozen
                  ? '${day.label}: vriesdag gebruikt, je reeks bleef staan'
                  : '${day.label}: niets gelezen',
              excludeSemantics: true,
              child: Column(
                children: [
                  _dot(day, i),
                  const SizedBox(height: 6),
                  Text(
                    day.label,
                    style: AppTheme.small.copyWith(
                      fontWeight: day.isToday
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: day.isToday
                          ? AppTheme.tealStrong
                          : AppTheme.inkMuted,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _dot(WeekDay day, int order) {
    final done = day.count > 0;
    final frozen = !done && day.frozen;
    final dot = Container(
      width: 30,
      height: 30,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: done
            ? AppTheme.lightTeal
            : frozen
            ? AppTheme.frost
            : AppTheme.rule,
        // The two rings around today: white, then green.
        boxShadow: day.isToday
            ? [
                const BoxShadow(color: AppTheme.lightTeal, spreadRadius: 4),
                BoxShadow(color: AppTheme.surface, spreadRadius: 2),
              ]
            : null,
      ),
      child: done
          ? const LucideIcon(
              LucideIcons.check,
              size: 15,
              color: Colors.white,
              strokeWidth: 3,
            )
          : frozen
          ? const LucideIcon(
              LucideIcons.snowflake,
              size: 15,
              color: Colors.white,
            )
          : null,
    );
    if (still || !(done || frozen)) return dot;
    return LearnReveal(
      delay: Duration(milliseconds: 80 * order),
      duration: const Duration(milliseconds: 500),
      curve: const Cubic(.34, 1.56, .64, 1),
      builder: (t, child) => Opacity(
        opacity: t.clamp(0, 1),
        child: Transform.translate(
          offset: Offset(0, 8 * (1 - t)),
          child: Transform.scale(scale: .92 + .08 * t, child: child),
        ),
      ),
      child: dot,
    );
  }
}

// ------------------------------------------------------------- how it works

const _how = <(String, String, String)>[
  (LucideIcons.play, 'Les afronden: +15 XP', 'De volgende stap gaat open'),
  (LucideIcons.brain, 'Oefenen: +10 XP', 'Vragen over de les die je net deed'),
  (
    LucideIcons.crown,
    '$testTitle: +30 XP',
    '8 van de 10 goed om door te gaan',
  ),
  (
    LucideIcons.chest,
    'Beloning na 3 lessen',
    'Extra XP en een reeks-bevriezer',
  ),
  (LucideIcons.flame, 'Reeks', 'Minstens 1 les of ronde per dag'),
  (
    LucideIcons.refreshCw,
    'Herhalen',
    'Fouten komen terug na 1, 3, 7 en 21 dagen',
  ),
];

/// "Zo maak je vooruitgang": today's goal and what earns XP. The reading goal
/// in minutes is one tap further.
Future<void> showHowSheet(BuildContext context, LearnState state) =>
    Navigator.of(
      context,
      rootNavigator: true,
    ).push<void>(learnLayer((_) => _HowScreen(state: state)));

class _HowScreen extends ConsumerWidget {
  const _HowScreen({required this.state});

  final LearnState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    AppTheme.dependOn(context);
    final live = ref.watch(learnStateProvider).value ?? state;
    final goal = live.xpGoal;
    final done = goal > 0 && live.xpToday >= goal;
    return LearnLayer(
      foot: [
        LearnButton(
          label: 'Begrepen',
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
        children: [
          Semantics(
            header: true,
            child: Text('Zo maak je vooruitgang', style: AppTheme.h1),
          ),
          const SizedBox(height: 18),
          LearnCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                const ArtPicture('bolt', size: 48, ground: false),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Verdien $goal XP',
                              style: AppTheme.h3,
                            ),
                          ),
                          Text(
                            '${live.xpToday} / $goal',
                            style: AppTheme.meta.copyWith(
                              fontWeight: FontWeight.w700,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      SiteProgressBar(
                        value: goal <= 0 ? 0 : live.xpToday / goal,
                        height: 12,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                ArtPicture(
                  done ? 'chestOpen' : 'chestClosed',
                  size: 44,
                  ground: false,
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          LearnRows([
            for (final (icon, title, text) in _how)
              LearnRow(
                leading: LearnRowIcon(icon),
                title: title,
                text: text,
              ),
            const _ReadingGoalRow(),
          ]),
          const SizedBox(height: 14),
          Text(
            'Een fout kost je niets: die vraag komt gewoon nog een keer terug.',
            style: AppTheme.meta,
          ),
        ],
      ),
    );
  }
}

/// The daily goal in minutes, with the way to change it.
class _ReadingGoalRow extends ConsumerWidget {
  const _ReadingGoalRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final DailyGoalProgress p = ref.watch(
      dailyGoalProvider.select((s) => s.progress),
    );
    return LearnRow(
      leading: const LearnRowIcon(LucideIcons.timer),
      title: 'Je dagdoel: ${p.minutes} minuten lezen',
      text: p.reached
          ? 'Vandaag gehaald: +10 XP'
          : '${p.minutesRead} van ${p.minutes} minuten vandaag',
      onTap: () => showDailyGoalSheet(context),
    );
  }
}

// ---------------------------------------------------------------- the reward

/// The reward after three lessons. True once it has been claimed.
Future<bool> showChestScreen(
  BuildContext context, {
  required LearnNode node,
  required String studyId,
}) async {
  final claimed = await Navigator.of(context, rootNavigator: true).push<bool>(
    learnLayer((_) => LearnChestScreen(node: node, studyId: studyId)),
  );
  return claimed ?? false;
}

enum _Chest { shut, shaking, open }

/// The chest: it trembles harder and harder (.85 s), springs open in a burst of
/// light, and what was in it flies to its own tile.
class LearnChestScreen extends ConsumerStatefulWidget {
  const LearnChestScreen({
    super.key,
    required this.node,
    required this.studyId,
  });

  final LearnNode node;
  final String studyId;

  @override
  ConsumerState<LearnChestScreen> createState() => _LearnChestScreenState();
}

class _LearnChestScreenState extends ConsumerState<LearnChestScreen>
    with TickerProviderStateMixin {
  /// The odd wobble while it waits.
  late final _wait = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  );
  late final _tremble = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 850),
  );

  /// Everything after the lid flies up, on one clock.
  late final _burst = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1700),
  );
  late final _rays = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 26),
  );

  _Chest _phase = _Chest.shut;
  bool _claimed = false;
  String? _error;
  bool get _still => MediaQuery.disableAnimationsOf(context);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_phase != _Chest.shut) return;
    if (_still) {
      _wait.stop();
    } else if (!_wait.isAnimating) {
      _wait.repeat();
    }
  }

  @override
  void dispose() {
    _wait.dispose();
    _tremble.dispose();
    _burst.dispose();
    _rays.dispose();
    super.dispose();
  }

  Future<void> _open() async {
    if (_phase != _Chest.shut) return;
    setState(() {
      _phase = _Chest.shaking;
      _error = null;
    });
    _wait
      ..stop()
      ..value = 0;
    unawaited(Haptics.mediumImpact());
    try {
      // Both: the reward is only shown once the server has given it.
      await Future.wait([
        ref
            .read(learnRepositoryProvider)
            .claimChest(widget.studyId, widget.node.part),
        if (!_still) _tremble.forward(from: 0).orCancel,
      ], eagerError: true);
    } on LearnException catch (e) {
      if (!mounted) return;
      setState(() {
        _phase = _Chest.shut;
        _error = e.message;
      });
      if (!_still) _wait.repeat();
      return;
    } on TickerCanceled {
      return;
    }
    if (!mounted) return;
    _claimed = true;
    AppSound.play(AppSfx.complete);
    unawaited(Haptics.heavyImpact());
    setState(() => _phase = _Chest.open);
    if (_still) {
      _burst.value = 1;
    } else {
      unawaited(_burst.forward(from: 0));
      unawaited(_rays.repeat());
    }
  }

  /// Closed while the claim is on its way: the path has to look again.
  void _leave() =>
      Navigator.of(context).pop(_claimed || _phase == _Chest.shaking);

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final open = _phase == _Chest.open;
    return PopScope<bool>(
      canPop: false,
      onPopInvokedWithResult: (done, _) {
        if (!done) _leave();
      },
      child: LearnLayer(
        onClose: _leave,
        foot: [
          LearnButton(
            label: open ? 'Verder' : 'Open de kist',
            onPressed: switch (_phase) {
              _Chest.shut => _open,
              _Chest.shaking => () {},
              _Chest.open => _leave,
            },
          ),
        ],
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            clipBehavior: Clip.none,
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: (constraints.maxHeight - 28).clamp(
                  0,
                  double.infinity,
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(
                    height: math.min(230, constraints.maxHeight * .5),
                    child: _stage(),
                  ),
                  const SizedBox(height: 18),
                  ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 168),
                    child: open ? _won() : _waiting(),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _waiting() => SizedBox(
    width: double.infinity,
    child: Column(
      children: [
        Text(
          'Je beloning ligt klaar',
          textAlign: TextAlign.center,
          style: AppTheme.h1,
        ),
        const SizedBox(height: 4),
        Text(
          '${widget.node.subtitle}.',
          textAlign: TextAlign.center,
          style: AppTheme.body.copyWith(color: AppTheme.inkMuted),
        ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          Text(
            _error!,
            textAlign: TextAlign.center,
            style: AppTheme.meta.copyWith(color: AppTheme.danger),
          ),
        ],
      ],
    ),
  );

  /// A piece of the clock of [_burst], in milliseconds.
  double _at(double from, double length, [Curve curve = Curves.linear]) {
    final ms = _burst.value * 1700;
    return curve.transform(((ms - from) / length).clamp(0.0, 1.0));
  }

  Widget _won() => AnimatedBuilder(
    animation: _burst,
    builder: (context, _) {
      final head = _at(500, 400, const Cubic(.2, .8, .3, 1));
      return Column(
        children: [
          Opacity(
            opacity: head.clamp(0, 1),
            child: Transform.translate(
              offset: Offset(0, 10 * (1 - head)),
              child: Text(
                'Goed gedaan!',
                textAlign: TextAlign.center,
                style: AppTheme.h1,
              ),
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: _prize(
                  1020,
                  const ArtPicture('bolt', size: 26, ground: false, still: true),
                  '+${(20 * _at(1080, 500)).round()}',
                  'extra XP',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _prize(
                  1160,
                  const LucideIcon(
                    LucideIcons.snowflake,
                    size: 22,
                    color: AppTheme.lightFrost,
                    strokeWidth: 2.4,
                  ),
                  '+1',
                  'vriesdag',
                ),
              ),
            ],
          ),
        ],
      );
    },
  );

  Widget _prize(double from, Widget icon, String value, String label) {
    final t = _at(from, 460);
    const curve = Cubic(.3, 1.5, .5, 1);
    // .86 up to 1.07 at 55%, back to 1.
    final scale = t < .55
        ? .86 + .21 * curve.transform(t / .55)
        : 1.07 - .07 * curve.transform((t - .55) / .45);
    return Opacity(
      opacity: (t / .55).clamp(0, 1),
      child: Transform.scale(
        scale: scale,
        child: LearnCard(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 16),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  icon,
                  const SizedBox(width: 6),
                  Text(
                    value,
                    style: AppTheme.h1.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              Text(label, style: AppTheme.small),
            ],
          ),
        ),
      ),
    );
  }

  Widget _stage() => AnimatedBuilder(
    animation: Listenable.merge([_wait, _tremble, _burst, _rays]),
    builder: (context, _) {
      final open = _phase == _Chest.open;
      final light = _light();
      return Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          if (light.$1 > 0)
            _wide(
              360,
              Opacity(
                opacity: light.$1,
                child: Transform.scale(
                  scale: light.$2,
                  child: const DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          Color(0x80F4C95D),
                          Color(0x33F4C95D),
                          Color(0x00F4C95D),
                        ],
                        stops: [0, .38, .68],
                      ),
                    ),
                    child: SizedBox.expand(),
                  ),
                ),
              ),
            ),
          if (open) ...[
            _wide(
              620,
              Opacity(
                opacity: _at(0, 700, Curves.easeOut),
                child: Transform.rotate(
                  angle: _rays.value * 2 * math.pi,
                  child: const CustomPaint(painter: _RaysPainter()),
                ),
              ),
            ),
            if (_at(0, 600) < 1) _ring(_at(0, 600, Curves.easeOut)),
          ],
          Semantics(
            button: !open,
            label: open ? null : 'Open de kist',
            child: GestureDetector(
              onTap: open ? null : _open,
              child: Transform(
                alignment: const Alignment(0, .76),
                transform: _chestMove(),
                child: ArtPicture(open ? 'chestOpen' : 'chestClosed', size: 188),
              ),
            ),
          ),
          if (open && !_still) ...[
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(painter: _SparksPainter(_burst.value * 1.7)),
              ),
            ),
            _flying(
              _at(100, 1050),
              -1,
              const ArtPicture('bolt', size: 58, ground: false, still: true),
            ),
            _flying(
              _at(240, 1050),
              1,
              const LucideIcon(
                LucideIcons.snowflake,
                size: 46,
                color: AppTheme.lightFrost,
                strokeWidth: 2.2,
              ),
            ),
          ],
        ],
      );
    },
  );

  /// Something larger than the stage, in its middle.
  Widget _wide(double size, Widget child) => Positioned.fill(
    child: IgnorePointer(
      child: OverflowBox(
        maxWidth: size,
        maxHeight: size,
        child: SizedBox.square(dimension: size, child: child),
      ),
    ),
  );

  Widget _ring(double t) => IgnorePointer(
    child: Opacity(
      opacity: .95 * (1 - t),
      child: Transform.scale(
        scale: .5 + 2 * t,
        child: Container(
          width: 150,
          height: 150,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: AppTheme.straw, width: 5),
          ),
        ),
      ),
    ),
  );

  /// Opacity and size of the glow: `ks-gloed`, then `ks-flits`.
  (double, double) _light() {
    switch (_phase) {
      case _Chest.shut:
        return (0, .4);
      case _Chest.shaking:
        final t = Curves.easeIn.transform(_tremble.value);
        return (.85 * t, .4 + .35 * t);
      case _Chest.open:
        final t = _at(0, 1100);
        if (t < .18) {
          final p = Curves.easeOut.transform(t / .18);
          return (.85 + .15 * p, .75 + .7 * p);
        }
        final p = Curves.easeOut.transform((t - .18) / .82);
        return (1 - .25 * p, 1.45 - .45 * p);
    }
  }

  Matrix4 _chestMove() {
    switch (_phase) {
      case _Chest.shut:
        // ks-wacht
        final turn = _between(_wait.value, const [
          (0, 0),
          (.72, 0),
          (.78, -3),
          (.84, 3),
          (.9, -2),
          (.95, 1),
          (1, 0),
        ], Curves.easeInOut);
        return Matrix4.rotationZ(turn * math.pi / 180);
      case _Chest.shaking:
        final t = _tremble.value;
        final turn = _between(t, const [
          (0, 0),
          (.12, -1.5),
          (.24, 2),
          (.36, -3),
          (.48, 3.5),
          (.6, -4.5),
          (.72, 4.5),
          (.84, -4),
          (1, 0),
        ]);
        final wide = _between(t, const [
          (0, 1),
          (.12, 1.03),
          (.24, 1.03),
          (.36, 1.04),
          (.48, 1.04),
          (.6, 1.05),
          (.72, 1.06),
          (.84, 1.07),
          (1, 1.14),
        ]);
        final high = _between(t, const [
          (0, 1),
          (.12, .96),
          (.24, .96),
          (.36, .95),
          (.48, .95),
          (.6, .93),
          (.72, .91),
          (.84, .88),
          (1, .76),
        ]);
        return Matrix4.diagonal3Values(wide, high, 1)
          ..rotateZ(turn * math.pi / 180);
      case _Chest.open:
        // ks-spring
        final t = _at(0, 750);
        Curve curve(double at) => at < .3
            ? const Cubic(.2, .8, .3, 1)
            : at < .56
            ? const Cubic(.6, 0, .9, .6)
            : Curves.ease;
        double piece(List<(double, double)> points) =>
            _between(t, points, curve(t));
        return Matrix4.translationValues(
          0,
          piece(const [(0, 0), (.3, -34), (.56, 0), (.74, -5), (1, 0)]),
          0,
        )..multiply(
          Matrix4.diagonal3Values(
            piece(const [
              (0, 1.14),
              (.3, .93),
              (.56, 1.12),
              (.74, .98),
              (1, 1),
            ]),
            piece(const [
              (0, .76),
              (.3, 1.14),
              (.56, .86),
              (.74, 1.04),
              (1, 1),
            ]),
            1,
          ),
        );
    }
  }

  /// What was in the chest, up in an arc and down to its tile: `ks-links` and
  /// `ks-rechts`.
  Widget _flying(double t, double side, Widget child) {
    if (t <= 0 || t >= 1) return const SizedBox.shrink();
    const up = Cubic(.2, .8, .4, 1);
    const down = Cubic(.6, 0, .8, .5);
    final curve = t < .44 ? up : (t < .88 ? down : Curves.ease);
    double at(List<(double, double)> points) => _between(t, points, curve);
    final x = at(const [(0, 0), (.44, 62), (.88, 90), (1, 90)]) * side;
    final y = at(const [(0, 0), (.44, -118), (.88, 196), (1, 214)]);
    final scale = at(const [(0, .3), (.44, 1.12), (.88, .8), (1, .35)]);
    final turn = side < 0
        ? at(const [(0, 0), (.44, -10), (.88, 0), (1, 0)])
        : at(const [(0, 0), (.44, 24), (.88, 60), (1, 70)]);
    final opacity = t < .16
        ? t / .16
        : t > .88
        ? (1 - t) / .12
        : 1.0;
    return IgnorePointer(
      child: Transform.translate(
        offset: Offset(x, y - 18),
        child: Transform.rotate(
          angle: turn * math.pi / 180,
          child: Transform.scale(
            scale: scale,
            child: Opacity(opacity: opacity.clamp(0, 1), child: child),
          ),
        ),
      ),
    );
  }
}

/// The value at [t] of keyframes (share, value), eased per piece by [curve].
double _between(
  double t,
  List<(double, double)> frames, [
  Curve curve = Curves.linear,
]) {
  for (var i = 1; i < frames.length; i++) {
    final (to, b) = frames[i];
    if (t > to) continue;
    final (from, a) = frames[i - 1];
    return a + (b - a) * curve.transform(((t - from) / (to - from)).clamp(0, 1));
  }
  return frames.last.$2;
}

/// Beams of light behind the open chest, fading out from the middle.
class _RaysPainter extends CustomPainter {
  const _RaysPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    final radius = size.width / 2;
    const beam = 9 * math.pi / 180;
    final paint = Paint()
      ..shader = const RadialGradient(
        colors: [
          Color(0x00F4C95D),
          Color(0x42F4C95D),
          Color(0x42F4C95D),
          Color(0x00F4C95D),
        ],
        stops: [0, .12, .121, .78],
      ).createShader(Rect.fromCircle(center: centre, radius: radius));
    for (var i = 0; i < 15; i++) {
      canvas.drawArc(
        Rect.fromCircle(center: centre, radius: radius),
        i * 24 * math.pi / 180 - math.pi / 2,
        beam,
        true,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_RaysPainter old) => false;
}

/// The thirteen bits that fly out: `ks-vonk`.
class _SparksPainter extends CustomPainter {
  const _SparksPainter(this.seconds);

  final double seconds;

  static const _straw = Color(0xFFF4C95D);
  static const _teal = Color(0xFF2BB5A5);
  static const _coral = Color(0xFFEF7C62);
  static const _mint = Color(0xFF9BE3D9);

  /// Direction in degrees, how far, colour, delay in seconds.
  static const _bits = <(double, double, Color, double)>[
    (-165, 150, _straw, 0),
    (-150, 118, _teal, .03),
    (-138, 170, _coral, .02),
    (-124, 132, _straw, .05),
    (-112, 182, _mint, 0),
    (-100, 140, _straw, .04),
    (-90, 190, _teal, .02),
    (-79, 136, _coral, .05),
    (-68, 178, _straw, .01),
    (-56, 128, _teal, .04),
    (-43, 172, _straw, 0),
    (-30, 120, _mint, .03),
    (-16, 152, _coral, .02),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    const curve = Cubic(.15, .7, .35, 1);
    for (final (i, (angle, far, color, delay)) in _bits.indexed) {
      final t = (seconds - delay) / .95;
      if (t <= 0 || t >= 1) continue;
      final out = t < .6;
      final p = curve.transform(out ? t / .6 : (t - .6) / .4);
      final opacity = t < .14 ? t / .14 : (out ? 1.0 : 1 - p);
      final n = i + 1;
      final (double w, double h, double r) = n % 4 == 0
          ? (6, 14, 3)
          : n % 3 == 0
          ? (8, 8, 4)
          : (10, 10, 3);
      canvas
        ..save()
        ..translate(size.width / 2, size.height * .44)
        ..rotate(angle * math.pi / 180)
        ..translate(
          out ? 10 + (far - 10) * p : far + 14 * p,
          out ? 0 : 26 * p,
        )
        ..rotate((out ? 140 * p : 140 + 90 * p) * math.pi / 180)
        ..scale(out ? .4 + .6 * p : 1 - .3 * p);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: w, height: h),
          Radius.circular(r),
        ),
        Paint()..color = color.withValues(alpha: opacity),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_SparksPainter old) => old.seconds != seconds;
}
