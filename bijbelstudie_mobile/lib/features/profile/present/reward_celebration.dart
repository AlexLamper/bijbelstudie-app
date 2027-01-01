import 'dart:math' as math;

import 'package:flutter/material.dart' hide Ink;
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_button.dart';
import '../../../core/ui/lucide_icon.dart';
import '../../../core/ui/pressable.dart';
import '../../../core/ui/profile_tab_registry.dart';
import '../../dashboard/data/dashboard_models.dart';
import '../../learn/present/path_art/art_kit.dart';
import '../../learn/present/path_art/path_art.dart';
import '../domain/profile_stats.dart';
import 'badges_screen.dart';
import 'reward_art.dart';
import '../../../i18n/format.dart';
import '../../../i18n/i18n.dart';

/// Debug/preview only: `--dart-define=PREVIEW=true --dart-define=PREVIEW_REWARD=true`
/// plays the celebration once when the tab bar first appears.
const bool kPreviewReward = bool.fromEnvironment('PREVIEW_REWARD');

/// One day circle under the text.
class RewardDay {
  const RewardDay({required this.label, required this.done, required this.today});
  final String label;
  final bool done;
  final bool today;
}

/// What the celebration says. Everything comes from real data: the milestone
/// that was just earned and the last seven days.
class RewardCelebrationData {
  const RewardCelebrationData({
    required this.headline,
    required this.body,
    this.title,
    this.medalNumber,
    this.medalArt = 'chestOpen',
    this.tone = BadgeTone.ai,
    this.days,
  });

  /// A reward by its definition, for the celebration and for looking back.
  RewardCelebrationData.badge(BadgeDefinition badge)
    : this(
        headline: badge.label,
        body: badge.description,
        medalArt: badge.medalArt ?? badge.art,
        tone: badge.tone,
      );

  final String? title;

  /// The name of the reward ("Eerste les").
  final String headline;
  final String body;

  /// Streak medals: the number printed under the flame, instead of [medalArt].
  final int? medalNumber;

  /// The drawing on the coin, a key of `artPainters`.
  final String medalArt;

  /// Colours the two ribbons.
  final BadgeTone tone;

  /// Last seven days, for streak celebrations; null omits the row.
  final List<RewardDay>? days;
}

/// Builds the content for a milestone id as `NotificationScheduler` hands them
/// out (`streak-<n>` or `badge-<id>`). [fallbackBody] is the existing milestone
/// copy, used where a badge has no description of its own.
RewardCelebrationData rewardDataForMilestone(
  String? id, {
  required String fallbackTitle,
  required String fallbackBody,
  List<WeekDay> weekDays = const [],
}) {
  if (id != null && id.startsWith('streak-')) {
    final n = int.tryParse(id.substring(7));
    if (n != null) {
      return RewardCelebrationData(
        headline: tr('profile.reward_celebration.op-rij', {'n': n, 'dagen': n == 1 ? tr('profile.reward_celebration.dag') : tr('profile.reward_celebration.dagen')}),
        body: fallbackBody,
        medalNumber: n,
        tone: BadgeTone.flame,
        days: weekDays.length == 7
            ? [
                for (final d in weekDays)
                  RewardDay(
                    label: d.label,
                    done: d.count > 0 || d.frozen,
                    today: d.isToday,
                  ),
              ]
            : null,
      );
    }
  }
  if (id != null && id.startsWith('badge-')) {
    final badgeId = id.substring(6);
    BadgeDefinition? def = BadgeCatalog.serverBadges[badgeId];
    if (def == null) {
      for (final d in BadgeCatalog.milestones) {
        if (d.id == badgeId) def = d;
      }
    }
    if (def != null) return RewardCelebrationData.badge(def);
  }
  return RewardCelebrationData(headline: fallbackTitle, body: fallbackBody);
}

/// Shows the celebration full screen above everything (root navigator), and
/// completes once the medal has landed in the Profiel tab. A [replay] of a
/// reward earned before skips that flight and the dot on the tab.
Future<void> showRewardCelebration(
  BuildContext context,
  RewardCelebrationData data, {
  bool replay = false,
}) async {
  final navigator = Navigator.of(context, rootNavigator: true);
  final toBadges = await navigator.push<bool>(
    PageRouteBuilder<bool>(
      opaque: false,
      transitionDuration: Duration.zero,
      reverseTransitionDuration: Duration.zero,
      pageBuilder: (_, _, _) => RewardCelebration(data: data, replay: replay),
    ),
  );
  // Looking back starts on that screen, so there it is enough to close.
  if (toBadges == true && !replay && navigator.mounted) {
    await navigator.push<void>(
      MaterialPageRoute<void>(builder: (_) => const BadgesScreen()),
    );
  }
}

/// The preview hook: a canned 7-day streak.
Future<void> showRewardCelebrationPreview(BuildContext context) {
  final labels = weekdayInitials;
  return showRewardCelebration(
    context,
    RewardCelebrationData(
      headline: tr('profile.reward_celebration.7-dagen-op-rij'),
      body: tr('profile.reward_celebration.elke-dag-van-deze-week-heb'),
      medalNumber: 7,
      tone: BadgeTone.flame,
      days: [
        for (var i = 0; i < 7; i++)
          RewardDay(label: labels[i], done: true, today: i == 6),
      ],
    ),
  );
}

// ---------------------------------------------------------------------------
// Times in milliseconds since the screen opened. The medal lands at 568.

/// The medal and its ribbons, at the size of the design.
const Size _podium = Size(237.6, 277.2);

/// The middle of the coin on the [_podium].
const Offset _coin = Offset(118.8, 110.88);
const double _coinRadius = 81.84;
const double _flightMs = 900;
const double _introMs = 2600;
const double _tapSpinMs = 1050;

const _cssEase = Cubic(.25, .1, .25, 1);
const _easeInOut = Cubic(.42, 0, .58, 1);
const _easeOutCubic = Cubic(.215, .61, .355, 1);
const _lineCurve = Cubic(.2, .7, .3, 1);
const _popCurve = Cubic(.3, 1.4, .5, 1);

double _at(double ms, double delay, double duration) =>
    ((ms - delay) / duration).clamp(0.0, 1.0);

double _fade(double ms, double delay, double dur, [Curve curve = _cssEase]) =>
    curve.transform(_at(ms, delay, dur));

/// The value of a set of keyframes at [p] (0 - 1). [curves] has the easing of
/// each stretch, or one for all of them.
double _frames(
  double p,
  List<double> stops,
  List<double> values,
  List<Curve> curves,
) {
  if (p <= stops.first) return values.first;
  for (var i = 0; i < stops.length - 1; i++) {
    if (p > stops[i + 1]) continue;
    final q = (p - stops[i]) / (stops[i + 1] - stops[i]);
    final curve = curves.length == 1 ? curves.first : curves[i];
    return values[i] + (values[i + 1] - values[i]) * curve.transform(q);
  }
  return values.last;
}

/// 0 - 1 - 0 every [period], easing in and out both ways, from [delay] on.
double _sway(double ms, double delay, double period) {
  if (ms <= delay) return 0;
  final p = (ms - delay) / period % 1;
  return _easeInOut.transform(p < .5 ? p * 2 : (1 - p) * 2);
}

double _rand(int i, int k) {
  final v = math.sin(i * 12.9898 + k * 78.233) * 43758.5453;
  return v - v.floorToDouble();
}

class RewardCelebration extends ConsumerStatefulWidget {
  const RewardCelebration({
    super.key,
    required this.data,
    this.replay = false,
    this.onDismissed,
  });

  final RewardCelebrationData data;

  /// A reward from before: no flight into the tab bar and no dot there.
  final bool replay;

  /// Called when the overlay is finished and about to close.
  final VoidCallback? onDismissed;

  @override
  ConsumerState<RewardCelebration> createState() => _RewardCelebrationState();
}

class _RewardCelebrationState extends ConsumerState<RewardCelebration>
    with TickerProviderStateMixin {
  /// Drives what never stops: rays, glow, medal, stars and confetti.
  late final Ticker _ticker;
  final ValueNotifier<double> _ms = ValueNotifier(0);

  /// Drives the words and the buttons, which come in once.
  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: _introMs.round()),
  );

  /// The medal on its way to the tab bar, 0 - 1 over [_flightMs].
  late final AnimationController _exit = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: _flightMs.round()),
  )..addListener(_onExit);

  /// When the reader last tapped the medal.
  final ValueNotifier<double> _tapAt = ValueNotifier(double.negativeInfinity);

  bool _expectSent = false;
  bool _finished = false;
  bool _toBadges = false;
  Offset _flight = Offset.zero;
  bool _hasTarget = false;
  bool? _reduced;

  /// Where the middle of the coin is on the screen.
  Offset _centre = Offset.zero;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((elapsed) {
      _ms.value = elapsed.inMicroseconds / 1000.0;
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduced = MediaQuery.disableAnimationsOf(context);
    if (reduced == _reduced) return;
    _reduced = reduced;
    if (reduced) {
      // The last picture at once, standing still.
      _ticker.stop();
      _ms.value = -1;
      _intro.value = 1;
    } else if (!_finished) {
      _ticker.start();
      _intro.forward();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _intro.dispose();
    _exit.dispose();
    _ms.dispose();
    _tapAt.dispose();
    super.dispose();
  }

  void _onExit() {
    final t = _exit.value * _flightMs;
    if (!_expectSent && t >= 500) {
      _expectSent = true;
      if (_hasTarget) ref.read(profileTabFxProvider.notifier).expect();
    }
    if (_exit.isCompleted) _finish();
  }

  void _dismiss({bool toBadges = false}) {
    if (_exit.isAnimating || _finished) return;
    _toBadges = toBadges;
    if (_reduced! || widget.replay || toBadges) {
      _finish();
      return;
    }
    final box = context.findRenderObject();
    final rect = ProfileTabRegistry.targetRect();
    if (rect != null && box is RenderBox && box.hasSize) {
      _flight = box.globalToLocal(rect.center) - _centre;
      _hasTarget = true;
    } else {
      // No tab bar to fly into (a full-screen route covers it): fall towards
      // the bottom-right, where the Profiel tab sits.
      final size = MediaQuery.sizeOf(context);
      _flight = Offset(size.width * .9, size.height - 64) - _centre;
      _hasTarget = false;
    }
    _exit.forward();
  }

  void _finish() {
    if (_finished) return;
    _finished = true;
    _ticker.stop();
    if (!widget.replay) {
      ref.read(profileTabUnreadProvider.notifier).set(true);
      if (_hasTarget) ref.read(profileTabFxProvider.notifier).gulp();
    }
    widget.onDismissed?.call();
    if (mounted) Navigator.of(context).pop(_toBadges);
  }

  void _spin() {
    if (_reduced! || _exit.isAnimating) return;
    AppHaptics.light();
    _tapAt.value = _ms.value;
  }

  Future<void> _share(BuildContext button) async {
    final data = widget.data;
    final what = data.body.replaceFirst(RegExp(r'\.$'), '');
    final box = button.findRenderObject();
    await Share.share(
      tr('profile.reward_celebration.ik-heb-de-beloning-behaald-in', {'headline': data.headline, 'what': what[0].toLowerCase(), 'substring': what.substring(1)}),
      sharePositionOrigin: box is RenderBox
          ? box.localToGlobal(Offset.zero) & box.size
          : null,
    );
  }

  /// 1 until the medal leaves, then to 0 in [duration], [delay] later.
  Animation<double> _out(double duration, [double delay = 0]) =>
      ReverseAnimation(_exit).drive(
        CurveTween(
          curve: Interval(
            1 - (delay + duration) / _flightMs,
            1 - delay / _flightMs,
            curve: _cssEase.flipped,
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final data = widget.data;
    final safe = MediaQuery.paddingOf(context);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _dismiss();
      },
      child: Material(
        type: MaterialType.transparency,
        child: LayoutBuilder(
          builder: (context, c) {
            // On a short screen the medal gives way before the words do.
            final room =
                c.maxHeight -
                safe.vertical -
                _podium.height -
                (data.days == null ? 254 : 332);
            final top = room.clamp(24.0, 146.0);
            final scale = room >= 24
                ? 1.0
                : ((_podium.height + room - 24) / _podium.height).clamp(.55, 1.0);
            _centre = Offset(c.maxWidth / 2, safe.top + top + _coin.dy * scale);

            return Stack(
              fit: StackFit.expand,
              children: [
                FadeTransition(
                  opacity: _out(500, 350),
                  child: _Rise(_intro, delay: 0, duration: 450, curve: _cssEase, child: const _Ground()),
                ),
                IgnorePointer(
                  child: FadeTransition(
                    opacity: _out(600),
                    child: RepaintBoundary(
                      child: CustomPaint(
                        painter: _LightPainter(_ms, _centre, scale, AppTheme.isDark),
                      ),
                    ),
                  ),
                ),
                _confetti(front: false, scale: scale),
                Padding(
                  padding: EdgeInsets.fromLTRB(20, safe.top + top, 20, safe.bottom + 26),
                  child: Column(
                    children: [
                      _medal(data, scale),
                      Expanded(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.only(top: 18, bottom: 8),
                          child: FadeTransition(opacity: _out(220), child: _words(data)),
                        ),
                      ),
                      FadeTransition(opacity: _out(200), child: _buttons()),
                    ],
                  ),
                ),
                _confetti(front: true, scale: scale),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _confetti({required bool front, required double scale}) => IgnorePointer(
    child: FadeTransition(
      opacity: _out(250),
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _ConfettiPainter(_ms, _centre, _coinRadius * scale, front),
        ),
      ),
    ),
  );

  Widget _medal(RewardCelebrationData data, double scale) => Semantics(
    button: true,
    label: tr('profile.reward_celebration.medaille-tik-om-hem-te-draaien', {'headline': data.headline}),
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _spin,
      child: CustomPaint(
        size: _podium * scale,
        painter: _MedalPainter(
          ms: _ms,
          tapAt: _tapAt,
          exit: _exit,
          readFlight: () => _flight,
          data: data,
        ),
      ),
    ),
  );

  Widget _words(RewardCelebrationData data) {
    final days = data.days;
    return Semantics(
      liveRegion: true,
      child: Column(
        children: [
          _Rise(
            _intro,
            delay: 1450,
            child: Text(
              data.title ?? tr('profile.reward_celebration.gefeliciteerd'),
              textAlign: TextAlign.center,
              style: AppTheme.h3.copyWith(color: AppTheme.tealStrong),
            ),
          ),
          const SizedBox(height: 4),
          _Rise(
            _intro,
            delay: 1530,
            child: Text(data.headline, textAlign: TextAlign.center, style: AppTheme.h1),
          ),
          const SizedBox(height: 4),
          _Rise(
            _intro,
            delay: 1610,
            child: Text(data.body, textAlign: TextAlign.center, style: AppTheme.body),
          ),
          if (days != null) ...[
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < days.length; i++) ...[
                  if (i > 0) const SizedBox(width: 10),
                  _DayCircle(_intro, delay: 1690.0 + i * 70, day: days[i]),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buttons() => _Rise(
    _intro,
    delay: 1900,
    child: Column(
      children: [
        Row(
          children: [
            SizedBox(
              width: 136,
              child: Builder(
                builder: (button) => AppButton(
                  label: tr('profile.reward_celebration.delen'),
                  kind: AppButtonKind.secondary,
                  size: AppButtonSize.large,
                  leadingWidget: LucideIcon(
                    LucideIcons.share,
                    size: 18,
                    color: AppTheme.ink,
                  ),
                  onPressed: () => _share(button),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: AppButton(
                key: const ValueKey('rewardCelebrationButton'),
                label: tr('profile.reward_celebration.verder'),
                size: AppButtonSize.large,
                onPressed: _dismiss,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        AppButton(
          label: tr('profile.reward_celebration.bekijk-al-je-beloningen'),
          kind: AppButtonKind.text,
          onPressed: () => _dismiss(toBadges: true),
        ),
      ],
    ),
  );
}

/// Fades its child in and lets it rise 12 px, [delay] ms into the intro.
class _Rise extends StatelessWidget {
  const _Rise(
    this.intro, {
    required this.delay,
    required this.child,
    this.duration = 500,
    this.curve = _lineCurve,
  });

  final Animation<double> intro;
  final double delay;
  final double duration;
  final Curve curve;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: intro,
    child: child,
    builder: (context, child) {
      final t = _fade(intro.value * _introMs, delay, duration, curve);
      return Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, delay == 0 ? 0 : 12 * (1 - t)),
          child: child,
        ),
      );
    },
  );
}

/// The green light from above over the page ground.
class _Ground extends StatelessWidget {
  const _Ground();

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final tint = AppTheme.tealTint;
    return DecoratedBox(
      decoration: BoxDecoration(color: Theme.of(context).scaffoldBackgroundColor),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [tint, tint, tint.withValues(alpha: 0)],
            stops: const [0, .34, .82],
          ),
        ),
      ),
    );
  }
}

class _DayCircle extends StatelessWidget {
  const _DayCircle(this.intro, {required this.delay, required this.day});

  final Animation<double> intro;
  final double delay;
  final RewardDay day;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return AnimatedBuilder(
      animation: intro,
      builder: (context, child) {
        final p = _at(intro.value * _introMs, delay, 400);
        return Opacity(
          opacity: p,
          child: Transform.scale(
            scale: .4 + .6 * _popCurve.transform(p),
            child: child,
          ),
        );
      },
      child: SizedBox(
        width: 34,
        child: Column(
          children: [
            Container(
              width: 32,
              height: 32,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: day.done ? AppTheme.lightTeal : AppTheme.surface,
                border: Border.all(
                  color: day.done
                      ? AppTheme.lightTeal
                      : day.today
                      ? AppTheme.tealStrong
                      : AppTheme.ruleStrong,
                  width: 2,
                ),
              ),
              child: day.done
                  ? const LucideIcon(
                      LucideIcons.check,
                      size: 16,
                      color: Colors.white,
                      strokeWidth: 3,
                    )
                  : null,
            ),
            const SizedBox(height: 6),
            Text(
              day.label,
              maxLines: 1,
              style: AppTheme.small.copyWith(
                fontWeight: FontWeight.w600,
                color: day.today ? AppTheme.tealStrong : AppTheme.inkMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Painters. A clock below zero means: the last picture, standing still.

/// The rays, the glow, the two rings and the flash behind the medal.
class _LightPainter extends CustomPainter {
  _LightPainter(this.ms, this.centre, this.scale, this.dark) : super(repaint: ms);

  final ValueNotifier<double> ms;
  final Offset centre;
  final double scale;
  final bool dark;

  /// `count` rays of [width] degrees from [from] on, fading out from the middle.
  void _rays(
    Canvas c, {
    required double radius,
    required int count,
    required double from,
    required double width,
    required double turned,
    required Color color,
    required double opacity,
  }) {
    final rect = Rect.fromCircle(center: Offset.zero, radius: radius);
    final base = color.withValues(alpha: color.a * opacity);
    final paint = Paint()
      ..shader = RadialGradient(
        colors: [base, base, base.withValues(alpha: 0)],
        stops: const [0, .1, .78],
      ).createShader(rect);
    final rays = Path();
    for (var k = 0; k < count; k++) {
      rays
        ..moveTo(0, 0)
        ..arcTo(
          rect,
          (-90 + from + k * 360 / count) * math.pi / 180,
          width * math.pi / 180,
          false,
        )
        ..close();
    }
    c
      ..save()
      ..rotate(turned * 2 * math.pi)
      ..drawPath(rays, paint)
      ..restore();
  }

  void _glow(Canvas c, double half, List<Color> colors, List<double> stops, double opacity) {
    c.drawCircle(
      Offset.zero,
      half,
      Paint()
        ..shader = RadialGradient(
          colors: [for (final k in colors) k.withValues(alpha: k.a * opacity)],
          stops: stops,
          // A CSS circle reaches to the corner of its box.
        ).createShader(Rect.fromCircle(center: Offset.zero, radius: half * math.sqrt2)),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final ms = this.ms.value;
    final still = ms < 0;
    canvas
      ..save()
      ..translate(centre.dx, centre.dy)
      ..scale(scale);

    final open = still ? 1.0 : _fade(ms, 568, 1000, _easeOutCubic);
    if (open > 0) {
      canvas
        ..save()
        ..scale(.35 + .65 * open);
      _rays(
        canvas,
        radius: 390,
        count: 16,
        from: 0,
        width: 7,
        turned: still ? 0 : ms / 48000,
        color: dark ? const Color(0x1C99F6E4) : const Color(0x210D9488),
        opacity: open,
      );
      _rays(
        canvas,
        radius: 300,
        count: 12,
        from: 11,
        width: 4,
        turned: still ? 0 : -ms / 80000,
        color: dark ? const Color(0x17FFF4DE) : const Color(0x2BDFAA38),
        opacity: open,
      );
      final breath = still ? 0.0 : _sway(ms, 1600, 4500);
      canvas.scale(1 + .1 * breath);
      final (inner, outer) = dark
          ? (const Color(0x3DFFF4DE), const Color(0x292DB4A6))
          : (const Color(0xFFFFFFFF), const Color(0xBFFFFAEB));
      _glow(
        canvas,
        198,
        [inner, outer, outer.withValues(alpha: 0)],
        const [0, .42, .7],
        open * (1 - .25 * breath),
      );
      canvas.restore();
    }

    if (!still) {
      _ring(canvas, _at(ms, 568, 780), 3, AppTheme.lightTeal);
      _ring(canvas, _at(ms, 660, 1000), 2, Ink.strawDark);

      final p = _at(ms, 540, 500);
      if (p > 0 && p < 1) {
        canvas
          ..save()
          ..scale(.5 + .85 * Curves.easeOut.transform(p));
        final (inner, outer) = dark
            ? (const Color(0xBF99F6E4), const Color(0x592DB4A6))
            : (const Color(0xFFFFFFFF), const Color(0xB3FFF4DE));
        _glow(
          canvas,
          145.2,
          [inner, outer, outer.withValues(alpha: 0)],
          const [0, .4, .7],
          _frames(p, const [0, .22, 1], const [0, 1, 0], const [Curves.easeOut]),
        );
        canvas.restore();
      }
    }
    canvas.restore();
  }

  void _ring(Canvas c, double p, double width, Color color) {
    if (p <= 0 || p >= 1) return;
    final scale = .42 + .58 * _easeOutCubic.transform(p);
    final opacity = _frames(p, const [0, .04, 1], const [0, .8, 0], const [_easeOutCubic]);
    c.drawCircle(
      Offset.zero,
      (184.8 - width / 2) * scale,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width * scale
        ..color = color.withValues(alpha: opacity),
    );
  }

  @override
  bool shouldRepaint(_LightPainter old) =>
      old.centre != centre || old.scale != scale || old.dark != dark;
}

/// The coin with its ribbons and the stars around it.
class _MedalPainter extends CustomPainter {
  _MedalPainter({
    required this.ms,
    required this.tapAt,
    required this.exit,
    required this.readFlight,
    required this.data,
  }) : super(repaint: Listenable.merge([ms, tapAt, exit]));

  final ValueNotifier<double> ms;
  final ValueNotifier<double> tapAt;
  final Animation<double> exit;

  /// Known only once the medal leaves.
  final Offset Function() readFlight;
  final RewardCelebrationData data;

  static const _rad = math.pi / 180;

  static final _ribbonLeft = Path()
    ..addPolygon(const [
      Offset(64, 126), Offset(86, 134), Offset(76, 200), Offset(64, 189), Offset(52, 197), //
    ], true);
  static final _ribbonRight = Path()
    ..addPolygon(const [
      Offset(116, 126), Offset(94, 134), Offset(104, 200), Offset(116, 189), Offset(128, 197), //
    ], true);

  /// (x, y, size, colour, delay)
  static const _stars = [
    (221.76, 29.04, 26.0, Color(0xFFF4C95D), 1350.0),
    (5.28, 52.8, 20.0, Color(0xFF2DB4A6), 1500.0),
    (245.52, 137.28, 16.0, Color(0xFF2DB4A6), 1650.0),
    (-13.2, 155.76, 24.0, Color(0xFFF4C95D), 1750.0),
    (29.04, 5.28, 13.0, Color(0xFFF4C95D), 1600.0),
    (205.92, 200.64, 13.0, Color(0xFF99D9CF), 1850.0),
  ];

  static final _star = Path()
    ..moveTo(12, 0)
    ..cubicTo(12.9, 7.6, 16.4, 11.1, 24, 12)
    ..cubicTo(16.4, 12.9, 12.9, 16.4, 12, 24)
    ..cubicTo(11.1, 16.4, 7.6, 12.9, 0, 12)
    ..cubicTo(7.6, 11.1, 11.1, 7.6, 12, 0)
    ..close();

  (Color, Color) get _ribbon => switch (data.tone) {
    BadgeTone.flame => (const Color(0xFFC2410C), const Color(0xFFEA580C)),
    BadgeTone.ai => (Ink.purpleDark, Ink.purple),
    _ => (const Color(0xFF0F766E), Ink.teal),
  };

  @override
  void paint(Canvas canvas, Size size) {
    final ms = this.ms.value;
    final still = ms < 0;
    canvas
      ..save()
      ..scale(size.width / _podium.width);

    final out = exit.value * _flightMs;
    if (out < 250) _paintStars(canvas, ms, still, 1 - out / 250);

    canvas.save();
    if (exit.value > 0) _fly(canvas, exit.value, size.width / _podium.width);
    if (!still) {
      canvas.translate(0, -6 * _sway(ms, 2600, 3600));
      _fall(canvas, _at(ms, 150, 950));
      _bounce(canvas, _at(ms, 568, 460));
    }
    _paintMedal(canvas, ms, still);
    canvas
      ..restore()
      ..restore();
  }

  void _fly(Canvas c, double t, double scale) {
    final flight = readFlight() / scale;
    var dx = 0.0, dy = 0.0, size = 1.0;
    if (t > .18) {
      dx = flight.dx * const Cubic(.3, .1, .4, 1).transform((t - .18) / .82);
    }
    if (t <= .2) {
      dy = -36 * const Cubic(.3, 0, .4, 1).transform(t / .2);
      size = 1 + .06 * const Cubic(.4, 0, .7, 1).transform(t / .2);
    } else {
      final u = (t - .2) / .8;
      dy = -36 + (flight.dy + 36) * const Cubic(.55, 0, .9, .5).transform(u);
      size = 1.06 - .96 * const Cubic(.4, 0, .7, 1).transform(u);
    }
    c
      ..translate(_coin.dx + dx, _coin.dy + dy)
      ..scale(size)
      ..translate(-_coin.dx, -_coin.dy);
  }

  void _fall(Canvas c, double p) {
    const stops = [0.0, .44, .64, .84, .92, 1.0];
    const curves = [
      Cubic(.45, .05, .85, .6),
      Cubic(.2, .7, .4, 1),
      Cubic(.6, 0, .8, .4),
      Curves.easeOut,
      Curves.easeIn,
    ];
    final y = _frames(p, stops, const [-470, 0, -38, 0, -7, 0], curves);
    final turn = _frames(p, stops, const [-16, 0, 3, 0, 0, 0], curves);
    final scale = _frames(p, stops, const [1.3, 1, 1, 1, 1, 1], curves);
    final (cx, cy) = (_podium.width / 2, _podium.height / 2);
    c
      ..translate(cx, cy + y)
      ..rotate(turn * _rad)
      ..scale(scale)
      ..translate(-cx, -cy);
  }

  void _bounce(Canvas c, double p) {
    const stops = [0.0, .18, .46, .74, 1.0];
    final sx = _frames(p, stops, const [1, 1.12, .95, 1.02, 1], const [Curves.easeOut]);
    final sy = _frames(p, stops, const [1, .86, 1.06, .985, 1], const [Curves.easeOut]);
    c
      ..translate(118.8, 198)
      ..scale(sx, sy)
      ..translate(-118.8, -198);
  }

  /// The turn of the coin about its upright axis, in degrees.
  double _turn(double ms) {
    final spin = _frames(
      _at(ms, 620, 1200),
      const [0, .76, .89, 1],
      const [0, 378, 355, 360],
      const [Cubic(.35, .1, .3, 1), _easeInOut, _easeInOut],
    );
    final tap = _frames(
      _at(ms, tapAt.value, _tapSpinMs),
      const [0, .78, 1],
      const [0, 374, 360],
      const [Cubic(.25, .4, .3, 1), _easeInOut],
    );
    return spin + (tapAt.value.isFinite ? tap : 0);
  }

  /// Draws [body] on a layer [depth] behind the face of the turned coin.
  void _layer(Canvas c, double turn, double depth, VoidCallback body) {
    const eye = Offset(118.8, 109.56);
    final m = Matrix4.translationValues(eye.dx, eye.dy, 0)
      ..multiply(Matrix4.identity()..setEntry(3, 2, -1 / 1000))
      ..multiply(Matrix4.translationValues(0, 0, -6))
      ..multiply(Matrix4.rotationY(turn))
      ..multiply(Matrix4.translationValues(-eye.dx, -eye.dy, 6 - depth));
    c
      ..save()
      ..transform(m.storage);
    body();
    c.restore();
  }

  void _paintMedal(Canvas c, double ms, bool still) {
    final turn = (still ? 0.0 : _turn(ms)) * _rad;
    final front = math.cos(turn) >= 0;
    if (turn % (2 * math.pi) == 0) {
      // Facing us: no need for the layers behind it.
      _paintRibbons(c, ms, still);
      _paintFront(c, ms, still);
      return;
    }
    void side(double depth) => _layer(
      c,
      turn,
      depth,
      () => c.box(37.49, 28.25, 162.62, 171.86, _coinRadius, const Color(0xFFB07C1B)),
    );
    void ribbons() => _layer(c, turn, 6, () => _paintRibbons(c, ms, still));
    if (front) {
      side(10);
      side(8);
      ribbons();
      side(6);
      side(4);
      side(2);
      _layer(c, turn, 0, () => _paintFront(c, ms, still));
    } else {
      side(2);
      side(4);
      ribbons();
      side(6);
      side(8);
      side(10);
      _layer(c, turn, 12, () => _paintDisc(c, const Color(0xFFEDBB48)));
    }
  }

  void _paintDisc(Canvas c, Color face) {
    c
      ..save()
      ..scale(_podium.width / 180)
      ..drawCircle(const Offset(90, 90), 62, fill(const Color(0xFFB07C1B)))
      ..drawCircle(const Offset(90, 83), 62, fill(Ink.straw))
      ..drawCircle(const Offset(90, 83), 49, fill(face))
      ..drawCircle(const Offset(90, 83), 49, line(Ink.strawDark, 2.5))
      ..restore();
  }

  void _paintFront(Canvas c, double ms, bool still) {
    _paintDisc(c, Ink.cream);
    final number = data.medalNumber;
    if (number == null) {
      c
        ..save()
        ..translate(64.68, 55.44)
        ..scale(108 / 200);
      artPainters[data.medalArt]?.call(c, still ? 0 : ms / 1000);
      c.restore();
    } else {
      _paintStreak(c, number);
    }

    // A streak of light over the coin now and then.
    if (still || ms < 1500) return;
    final p = ((ms - 1500) % 5200) / 5200 / .17;
    if (p >= 1) return;
    const width = _coinRadius * 2 * .46, height = _coinRadius * 2 * 1.3;
    final x = width * (-1.7 + 4.7 * const Cubic(.4, .1, .4, 1).transform(p));
    c
      ..save()
      ..clipPath(
        Path()
          ..addOval(
            const Rect.fromLTWH(36.96, 27.72, _coinRadius * 2, _coinRadius * 2),
          ),
      )
      ..translate(36.96 + x + width / 2, 27.72 + _coinRadius)
      ..skew(math.tan(-18 * _rad), 0);
    final rect = Rect.fromCenter(center: Offset.zero, width: width, height: height);
    const clear = Color(0x00FFFFFF), light = Color(0xBFFFFFFF);
    c
      ..drawRect(
        rect,
        Paint()
          ..shader = const LinearGradient(
            colors: [clear, light, light, clear, Color(0x66FFFFFF), clear],
            stops: [0, .42, .52, .78, .86, .96],
          ).createShader(rect),
      )
      ..restore();
  }

  /// The flame with the number of days under it.
  void _paintStreak(Canvas c, int number) {
    c
      ..save()
      ..translate(118.8 - 26, 54)
      ..scale(52 / 24)
      ..drawPath(flameOuter, fill(const Color(0xFFEA580C)))
      ..drawPath(flameInner, fill(Ink.straw))
      ..restore();
    final text = TextPainter(
      textDirection: TextDirection.ltr,
      text: TextSpan(
        text: '$number',
        style: const TextStyle(
          fontFamily: AppTheme.sansFontName,
          fontSize: 38,
          height: 1,
          letterSpacing: -1,
          fontWeight: FontWeight.w700,
          color: Color(0xFFC2410C),
        ),
      ),
    )..layout();
    text
      ..paint(c, Offset(118.8 - text.width / 2, 112))
      ..dispose();
  }

  void _paintRibbons(Canvas c, double ms, bool still) {
    final (left, right) = _ribbon;
    _paintRibbon(c, ms, still, _ribbonLeft, left, const Offset(102.96, 153.12), 99, 9.19, 1, 800, 3100);
    _paintRibbon(c, ms, still, _ribbonRight, right, const Offset(134.64, 153.12), 138.6, -9.19, -1, 890, 3300);
  }

  /// One ribbon: rolls down from behind the coin, swings out and then rocks.
  void _paintRibbon(
    Canvas c,
    double ms,
    bool still,
    Path shape,
    Color color,
    Offset pin,
    double x,
    double slant,
    int side,
    double delay,
    double rockDelay,
  ) {
    var swing = 0.0;
    if (!still) {
      swing = _frames(
        _at(ms, delay, 2300),
        const [0, .16, .32, .48, .64, .8, 1],
        const [24, 13, -9, 6, -3.5, 1.5, 0],
        const [_easeInOut],
      );
      swing += 2.2 * _sway(ms, rockDelay, 3600);
    }
    c.turned(pin.dx, pin.dy, swing * side * _rad, () {
      final p = still ? 1.0 : _at(ms, delay, 600);
      final rolled = const Cubic(.3, .75, .35, 1).transform(p);
      final foot = 161.04 + 110.88 * rolled;
      if (p < 1) {
        // Only what has rolled out of the coin, along the ribbon's own slant.
        c
          ..save()
          ..translate(x, 171.6)
          ..rotate(slant * _rad)
          ..translate(-x, -171.6)
          ..clipRect(Rect.fromLTWH(x - 29.04, foot - 110.88, 58.08, 110.88))
          ..translate(x, 171.6)
          ..rotate(-slant * _rad)
          ..translate(-x, -171.6);
      }
      c
        ..save()
        ..scale(_podium.width / 180)
        ..drawPath(shape, fill(color))
        ..restore();
      if (p >= 1) return;
      c.restore();
      // The roll that is still to come undone.
      c.turned(x, 171.6, slant * _rad, () {
        final sx = _frames(p, const [0, .8], const [1.1, 1], const [Curves.linear]);
        final sy = _frames(p, const [0, .8, 1], const [1.5, .8, .2], const [Curves.linear]);
        final opacity = _frames(p, const [.8, 1], const [1, 0], const [Curves.linear]);
        c.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(x, foot - 1.32),
              width: 35.64 * sx,
              height: 13.2 * sy,
            ),
            Radius.circular(6.6 * sy),
          ),
          fill(Color.lerp(Colors.black, color, .82)!.withValues(alpha: opacity)),
        );
      });
    });
  }

  void _paintStars(Canvas c, double ms, bool still, double opacity) {
    for (final (x, y, size, color, delay) in _stars) {
      var pop = 1.0, seen = 1.0, twinkle = 0.0;
      if (!still) {
        final p = _at(ms, delay, 500);
        if (p == 0) continue;
        pop = _popCurve.transform(p);
        seen = pop.clamp(0.0, 1.0);
        twinkle = _sway(ms, delay + 1000, 2800);
      }
      final scale = math.max(0.0, pop) * (1 - .45 * twinkle);
      c
        ..save()
        ..translate(x + size / 2, y + size / 2)
        ..rotate(-60 * (1 - pop) * _rad)
        ..scale(size / 24 * scale)
        ..translate(-12, -12)
        ..drawPath(
          _star,
          fill(color.withValues(alpha: seen * (1 - .55 * twinkle) * opacity)),
        )
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_MedalPainter old) => old.data != data;
}

/// One snippet. Its place follows from the time alone, with fixed "chance".
class _Piece {
  _Piece(int i, Offset from, double radius, double screen)
    : rain = i >= 88,
      front = i % 4 == 1,
      color = _colors[i % _colors.length],
      shape = i % 7 == 0
          ? 0
          : i % 5 == 0
          ? 1
          : 2,
      drag = 2.5 + _rand(i, 6) * .9,
      width = 6.5 + _rand(i, 9) * 4,
      height = 10 + _rand(i, 10) * 6,
      turn = (_rand(i, 11) - .5) * 9,
      tilt = 5 + _rand(i, 12) * 8,
      phase = _rand(i, 13) * 6.28,
      wave = 8 + _rand(i, 14) * 16 {
    if (rain) {
      start = 1000 + _rand(i, 3) * 1500;
      life = 3000;
      gravity = 520;
      origin = Offset(_rand(i, 4) * screen, -24);
      speed = Offset((_rand(i, 5) - .5) * 60, 60);
    } else {
      final angle = -math.pi / 2 + (_rand(i, 1) - .5) * math.pi * 1.75;
      final v = 330 + _rand(i, 2) * 790;
      start = 556 + _rand(i, 3) * 60;
      life = 2300 + _rand(i, 8) * 900;
      gravity = 700 + _rand(i, 7) * 260;
      origin = from + Offset.fromDirection(angle, radius * .7);
      speed = Offset.fromDirection(angle, v);
    }
  }

  static const _colors = [
    Color(0xFF2DB4A6),
    Color(0xFF0D9488),
    Color(0xFFF4C95D),
    Color(0xFFFBDF93),
    Color(0xFFEE7B62),
    Color(0xFF99E0D6),
    Color(0xFFDFAA38),
  ];

  final bool rain, front;
  final Color color;

  /// 0 streamer, 1 round, 2 snippet.
  final int shape;
  final double drag, width, height, turn, tilt, phase, wave;
  late final double start, life, gravity;
  late final Offset origin, speed;
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.ms, this.centre, this.radius, this.front) : super(repaint: ms);

  final ValueNotifier<double> ms;
  final Offset centre;
  final double radius;

  /// A quarter of the snippets flies in front of the medal.
  final bool front;

  List<_Piece>? _pieces;

  @override
  void paint(Canvas canvas, Size size) {
    final ms = this.ms.value;
    if (ms < 556 || ms > 5600) return;
    if (!front) _sparks(canvas, (ms - 556) / 480);

    final pieces = _pieces ??= [
      for (var i = 0; i < 116; i++) _Piece(i, centre, radius, size.width),
    ];
    for (final p in pieces) {
      final age = ms - p.start;
      if (p.front != front || age <= 0 || age >= p.life) continue;
      final t = age / 1000;
      final e = (1 - math.exp(-p.drag * t)) / p.drag;
      final x =
          p.origin.dx +
          p.speed.dx * e +
          math.sin(t * 2.6 + p.phase) * p.wave * math.min(1, t);
      final y = p.origin.dy + p.speed.dy * e + p.gravity / p.drag * (t - e);
      if (y > size.height + 30) continue;
      final opacity = math.min(1.0, (p.life - age) / 600);
      canvas
        ..save()
        ..translate(x, y)
        ..rotate(p.phase + p.turn * e * 2 + math.sin(t * 2.6 + p.phase) * .4);
      if (p.shape == 0) {
        final path = Path();
        for (var j = 0; j <= 24; j++) {
          final q = j - 12.0, z = math.sin(j * .5 + t * p.tilt) * 3.6;
          j == 0 ? path.moveTo(q, z) : path.lineTo(q, z);
        }
        canvas.drawPath(path, line(p.color.withValues(alpha: opacity), 3.2));
      } else {
        final side = math.cos(t * p.tilt + p.phase);
        final paint = fill(p.color.withValues(alpha: opacity * (side < 0 ? .78 : 1)));
        canvas.scale(1, math.max(.12, side.abs()));
        if (p.shape == 1) {
          canvas.drawCircle(Offset.zero, p.width / 2, paint);
        } else {
          canvas.drawRect(
            Rect.fromCenter(center: Offset.zero, width: p.width, height: p.height),
            paint,
          );
        }
      }
      canvas.restore();
    }
  }

  /// Eighteen short lines that shoot away where the medal lands.
  void _sparks(Canvas canvas, double s) {
    if (s <= 0 || s >= 1) return;
    final e = 1 - math.pow(1 - s, 3).toDouble();
    for (var i = 0; i < 18; i++) {
      final angle = i / 18 * 2 * math.pi + .1;
      final from = radius * (1.02 + .85 * e);
      final to = from + radius * (i.isOdd ? .2 : .36) * (1 - s);
      canvas.drawLine(
        centre + Offset.fromDirection(angle, from),
        centre + Offset.fromDirection(angle, to),
        line(
          (i.isOdd ? const Color(0xFFF4C95D) : const Color(0xFF2DB4A6)).withValues(
            alpha: 1 - s * s,
          ),
          i.isOdd ? 4 : 3,
        ),
      );
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) =>
      old.centre != centre || old.radius != radius;
}
