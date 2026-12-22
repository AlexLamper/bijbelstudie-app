import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/profile_tab_registry.dart';
import '../../dashboard/data/dashboard_models.dart';
import '../domain/profile_stats.dart';

/// Debug/preview only: `--dart-define=PREVIEW=true --dart-define=PREVIEW_REWARD=true`
/// plays the celebration once when the tab bar first appears.
const bool kPreviewReward = bool.fromEnvironment('PREVIEW_REWARD');

// The celebration is a night scene on its own dark scrim in both themes, so it
// carries its own palette (owner-approved design `Beloning`) instead of theme
// tokens.
const _teal = Color(0xFF2DB4A6);
const _tealDark = Color(0xFF0F766E);
const _disc = Color(0xFF11312E);
const _orange = Color(0xFFFB923C);
const _orangeLight = Color(0xFFFED7AA);
const _onTeal = Color(0xFF0B1F1D);
const _ink = Color(0xFFE5E5E5);
const _inkSoft = Color(0xFFABABAB);
const _scrim = Color(0xFF0E0E0E);
const _confettiColors = [
  Color(0xFF2DB4A6),
  Color(0xFF2DD4BF),
  Color(0xFFFB923C),
  Color(0xFFFDBA74),
  Color(0xFFE5E5E5),
  Color(0xFF99F6E4),
];

const _out = Cubic(.2, .7, .3, 1);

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
    this.title = 'Gefeliciteerd!',
    this.medalNumber,
    this.medalIcon,
    this.days,
  });

  final String title;

  /// The teal line under the title ("Je hebt een reeks van 7 dagen").
  final String headline;
  final String body;

  /// Streak medals: the number printed under the flame.
  final int? medalNumber;

  /// Other badges: their own icon replaces the flame.
  final IconData? medalIcon;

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
        headline: 'Je hebt een reeks van $n ${n == 1 ? 'dag' : 'dagen'}',
        body: fallbackBody,
        medalNumber: n,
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
    if (def != null) {
      return RewardCelebrationData(
        headline: def.label,
        body: def.description,
        medalIcon: def.icon,
      );
    }
  }
  return RewardCelebrationData(
    headline: fallbackTitle,
    body: fallbackBody,
    medalIcon: Icons.workspace_premium,
  );
}

/// Shows the celebration full screen above everything (root navigator), and
/// completes once the medal has landed in the Profiel tab.
Future<void> showRewardCelebration(
  BuildContext context,
  RewardCelebrationData data,
) {
  return Navigator.of(context, rootNavigator: true).push<void>(
    PageRouteBuilder<void>(
      opaque: false,
      transitionDuration: Duration.zero,
      reverseTransitionDuration: Duration.zero,
      pageBuilder: (_, _, _) => RewardCelebration(data: data),
    ),
  );
}

/// The preview hook: a canned 7-day streak.
Future<void> showRewardCelebrationPreview(BuildContext context) {
  const labels = ['Ma', 'Di', 'Wo', 'Do', 'Vr', 'Za', 'Zo'];
  return showRewardCelebration(
    context,
    RewardCelebrationData(
      headline: 'Je hebt een reeks van 7 dagen',
      body: 'Elke dag van deze week heb je gelezen. Houd het vuur brandend, '
          'morgen begint week twee.',
      medalNumber: 7,
      days: [
        for (var i = 0; i < 7; i++)
          RewardDay(label: labels[i], done: true, today: i == 6),
      ],
    ),
  );
}

// ---------------------------------------------------------------------------

const double _sceneW = 390;
const double _sceneH = 844;
const Offset _medalCentre = Offset(195, 254);
const double _flightMs = 900;
const double _confettiMs = 1600;

double _fade(double ms, double delay, double dur, [Curve curve = Curves.ease]) {
  return curve.transform(((ms - delay) / dur).clamp(0.0, 1.0));
}

double _rand(int i, int k) {
  final v = math.sin(i * 12.9898 + k * 78.233) * 43758.5453;
  return v - v.floorToDouble();
}

class RewardCelebration extends ConsumerStatefulWidget {
  const RewardCelebration({super.key, required this.data, this.onDismissed});

  final RewardCelebrationData data;

  /// Called when the overlay is finished and about to close.
  final VoidCallback? onDismissed;

  @override
  ConsumerState<RewardCelebration> createState() => _RewardCelebrationState();
}

class _RewardCelebrationState extends ConsumerState<RewardCelebration>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final ValueNotifier<double> _ms = ValueNotifier(0);

  double? _exitAt;
  bool _expectSent = false;
  bool _finished = false;
  Offset _flight = const Offset(156, 528);
  bool _hasTarget = false;
  bool _reduced = false;
  bool _reducedKnown = false;

  double _scale = 1;
  Offset _origin = Offset.zero;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick)..start();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduced = MediaQuery.disableAnimationsOf(context);
    if (!_reducedKnown || reduced != _reduced) {
      _reducedKnown = true;
      _reduced = reduced;
      if (reduced) {
        _ticker.stop();
        _ms.value = 4000;
      } else if (!_ticker.isActive && !_finished) {
        _ticker.start();
      }
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _ms.dispose();
    super.dispose();
  }

  void _tick(Duration elapsed) {
    final ms = elapsed.inMicroseconds / 1000.0;
    _ms.value = ms;
    final exitAt = _exitAt;
    if (exitAt == null) return;
    final t = ms - exitAt;
    if (!_expectSent && t >= 500) {
      _expectSent = true;
      if (_hasTarget) ref.read(profileTabFxProvider.notifier).expect();
    }
    if (t >= _flightMs) _finish();
  }

  void _dismiss() {
    if (_exitAt != null || _finished) return;
    if (_reduced) {
      _finish();
      return;
    }
    final box = context.findRenderObject();
    final rect = ProfileTabRegistry.targetRect();
    if (rect != null && box is RenderBox && box.hasSize) {
      final local = box.globalToLocal(rect.center);
      final scene = Offset((local.dx - _origin.dx) / _scale, (local.dy - _origin.dy) / _scale);
      _flight = scene - _medalCentre;
      _hasTarget = true;
    } else {
      // No tab bar to fly into (a full-screen route covers it): fall towards
      // the bottom-right, where the Profiel tab sits.
      _flight = const Offset(155, 526);
      _hasTarget = false;
    }
    _exitAt = _ms.value;
    _ms.value = _ms.value; // repaint
  }

  void _finish() {
    if (_finished) return;
    _finished = true;
    _ticker.stop();
    ref.read(profileTabUnreadProvider.notifier).set(true);
    if (_hasTarget && !_reduced) ref.read(profileTabFxProvider.notifier).gulp();
    widget.onDismissed?.call();
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _dismiss();
      },
      child: Material(
        type: MaterialType.transparency,
        child: LayoutBuilder(
          builder: (context, c) {
            final s = math.min(c.maxWidth / _sceneW, c.maxHeight / _sceneH).clamp(0.5, 1.15);
            _scale = s;
            _origin = Offset((c.maxWidth - _sceneW * s) / 2, (c.maxHeight - _sceneH * s) / 2);
            return ValueListenableBuilder<double>(
              valueListenable: _ms,
              builder: (context, ms, _) => _buildFrame(c, ms),
            );
          },
        ),
      ),
    );
  }

  Widget _buildFrame(BoxConstraints c, double ms) {
    final exit = _exitAt == null ? null : (ms - _exitAt!);
    double outFade(double dur, [double delay = 0]) =>
        exit == null ? 1 : 1 - _fade(exit, delay, dur);

    final scrim = 0.90 * _fade(ms, 0, 450) * outFade(500, 350);
    final data = widget.data;

    return Stack(
      fit: StackFit.expand,
      children: [
        IgnorePointer(child: ColoredBox(color: _scrim.withValues(alpha: scrim))),
        Positioned(
          left: _origin.dx,
          top: _origin.dy,
          width: _sceneW,
          height: _sceneH,
          child: Transform.scale(
            scale: _scale,
            alignment: Alignment.topLeft,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: IgnorePointer(
                    child: CustomPaint(
                      painter: _RaysPainter(ms: ms, group: outFade(600), reduced: _reduced),
                    ),
                  ),
                ),
                if (!_reduced)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: Opacity(
                        opacity: outFade(250),
                        child: CustomPaint(painter: _ConfettiPainter(ms)),
                      ),
                    ),
                  ),
                _buildMedal(ms, exit),
                _buildText(ms, outFade(220), data),
                _buildButton(ms, exit, outFade(200)),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMedal(double ms, double? exit) {
    // Pop-in, per-interval easing like the CSS keyframes.
    const stops = [0.0, 0.4, 0.6, 0.78, 1.0];
    const scales = [0.25, 1.13, 0.95, 1.03, 1.0];
    const rots = [-14.0, 4.0, -2.0, 0.5, 0.0];
    final p = _reduced ? 1.0 : ((ms - 200) / 900).clamp(0.0, 1.0);
    var i = 0;
    while (i < 3 && p > stops[i + 1]) {
      i++;
    }
    final q = _out.transform(((p - stops[i]) / (stops[i + 1] - stops[i])).clamp(0.0, 1.0));
    var scale = scales[i] + (scales[i + 1] - scales[i]) * q;
    final rot = (rots[i] + (rots[i + 1] - rots[i]) * q) * math.pi / 180;
    final opacity = _reduced ? 1.0 : (p / 0.4).clamp(0.0, 1.0);

    var dx = 0.0, dy = 0.0, fly = 1.0;
    if (exit != null) {
      final t = (exit / _flightMs).clamp(0.0, 1.0);
      if (t > 0.18) {
        dx = _flight.dx * const Cubic(.3, .1, .4, 1).transform((t - 0.18) / 0.82);
      }
      if (t <= 0.2) {
        dy = -36 * const Cubic(.3, 0, .4, 1).transform(t / 0.2);
        fly = 1 + 0.06 * const Cubic(.4, 0, .7, 1).transform(t / 0.2);
      } else {
        final u = (t - 0.2) / 0.8;
        dy = -36 + (_flight.dy + 36) * const Cubic(.55, 0, .9, .5).transform(u);
        fly = 1.06 - 0.96 * const Cubic(.4, 0, .7, 1).transform(u);
      }
    }
    scale *= fly;

    const align = Alignment(0, (84 - 105) / 105);
    return Positioned(
      left: 105,
      top: 170,
      width: 180,
      height: 210,
      child: IgnorePointer(
        child: Transform.translate(
          offset: Offset(dx, dy),
          child: Transform(
            alignment: align,
            transform: Matrix4.identity()
              ..rotateZ(rot)
              ..scaleByDouble(scale, scale, 1, 1),
            child: Opacity(
              opacity: opacity,
              child: CustomPaint(
                painter: _MedalPainter(
                  number: widget.data.medalNumber,
                  icon: widget.data.medalIcon,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _line(double ms, double delay, double fadeOut, Widget child) {
    final t = _reduced ? 1.0 : _fade(ms, delay, 500, _out);
    return Opacity(
      opacity: (t * fadeOut).clamp(0.0, 1.0),
      child: Transform.translate(offset: Offset(0, 12 * (1 - t)), child: child),
    );
  }

  Widget _buildText(double ms, double fadeOut, RewardCelebrationData data) {
    TextStyle style(double size, double height, FontWeight w, Color color, [double ls = 0]) =>
        TextStyle(
          fontFamily: AppTheme.sansFontName,
          fontSize: size,
          height: height / size,
          fontWeight: w,
          color: color,
          letterSpacing: ls,
          decoration: TextDecoration.none,
        );
    return Positioned(
      left: 24,
      right: 24,
      top: 404,
      child: IgnorePointer(
        child: Semantics(
          liveRegion: true,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _line(
                ms,
                750,
                fadeOut,
                Text(
                  data.title,
                  textAlign: TextAlign.center,
                  style: style(28, 34, FontWeight.w800, _ink, -0.56),
                ),
              ),
              const SizedBox(height: 6),
              _line(
                ms,
                830,
                fadeOut,
                Text(
                  data.headline,
                  textAlign: TextAlign.center,
                  style: style(17, 22, FontWeight.w600, _teal),
                ),
              ),
              const SizedBox(height: 10),
              _line(
                ms,
                910,
                fadeOut,
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 290),
                  child: Text(
                    data.body,
                    textAlign: TextAlign.center,
                    style: style(15, 22, FontWeight.w400, _inkSoft),
                  ),
                ),
              ),
              if (data.days != null) ...[
                const SizedBox(height: 24),
                Opacity(
                  opacity: fadeOut,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < data.days!.length; i++) ...[
                        if (i > 0) const SizedBox(width: 10),
                        _dayCircle(ms, i, data.days![i], style),
                      ],
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _dayCircle(
    double ms,
    int i,
    RewardDay day,
    TextStyle Function(double, double, FontWeight, Color, [double]) style,
  ) {
    final raw = _reduced ? 1.0 : ((ms - (1000 + i * 70)) / 400).clamp(0.0, 1.0);
    final pop = const Cubic(.3, 1.4, .5, 1).transform(raw);
    final scale = 0.4 + 0.6 * pop;
    return Opacity(
      opacity: raw,
      child: Transform.scale(
        scale: scale,
        child: SizedBox(
          width: 34,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 32,
                height: 32,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: day.done ? _teal : Colors.transparent,
                  border: day.done
                      ? null
                      : Border.all(color: const Color(0xFF3A3A3A), width: 1.5),
                  boxShadow: day.today
                      ? const [
                          BoxShadow(color: _teal, spreadRadius: 4),
                          BoxShadow(color: Color(0xFF121212), spreadRadius: 2),
                        ]
                      : null,
                ),
                child: day.done
                    ? CustomPaint(size: const Size(16, 16), painter: _CheckPainter())
                    : null,
              ),
              const SizedBox(height: 6),
              Text(
                day.label,
                maxLines: 1,
                style: style(12, 16, FontWeight.w600, day.today ? _teal : _inkSoft),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildButton(double ms, double? exit, double fadeOut) {
    final t = _reduced ? 1.0 : _fade(ms, 1400, 500, _out);
    return Positioned(
      left: 24,
      right: 24,
      top: 688,
      height: 52,
      child: Opacity(
        opacity: (t * fadeOut).clamp(0.0, 1.0),
        child: Transform.translate(
          offset: Offset(0, 12 * (1 - t)),
          child: IgnorePointer(
            ignoring: t < 0.5 || exit != null,
            child: Semantics(
              button: true,
              label: 'Geweldig',
              excludeSemantics: true,
              child: GestureDetector(
                key: const ValueKey('rewardCelebrationButton'),
                behavior: HitTestBehavior.opaque,
                onTap: _dismiss,
                child: Container(
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: _teal,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Text(
                    'Geweldig',
                    style: TextStyle(
                      fontFamily: AppTheme.sansFontName,
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: _onTeal,
                      decoration: TextDecoration.none,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Painters

class _RaysPainter extends CustomPainter {
  _RaysPainter({required this.ms, required this.group, required this.reduced});

  final double ms;
  final double group;
  final bool reduced;

  void _rays(
    Canvas canvas, {
    required double radius,
    required int count,
    required double widthDeg,
    required double offsetDeg,
    required double fadeEnd,
    required Color color,
    required double rotation,
    required double alpha,
  }) {
    if (alpha <= 0) return;
    final rect = Rect.fromCircle(center: Offset.zero, radius: radius);
    final paint = Paint()
      ..shader = RadialGradient(
        colors: [
          color.withValues(alpha: color.a * alpha),
          color.withValues(alpha: color.a * alpha),
          color.withValues(alpha: 0),
        ],
        stops: [0, 0.10, fadeEnd],
      ).createShader(rect);
    canvas.save();
    canvas.translate(_medalCentre.dx, _medalCentre.dy);
    canvas.rotate(rotation);
    final step = 2 * math.pi / count;
    final w = widthDeg * math.pi / 180;
    for (var k = 0; k < count; k++) {
      final a = -math.pi / 2 + offsetDeg * math.pi / 180 + k * step;
      canvas.drawPath(
        Path()
          ..moveTo(0, 0)
          ..arcTo(rect, a, w, false)
          ..close(),
        paint,
      );
    }
    canvas.restore();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final rot = reduced ? 0.0 : ms / 48000 * 2 * math.pi;
    final rotB = reduced ? 0.0 : -ms / 80000 * 2 * math.pi;
    final fa = reduced ? 1.0 : _fade(ms, 300, 1400);
    final fb = reduced ? 1.0 : _fade(ms, 400, 1600);
    final fg = reduced ? 1.0 : _fade(ms, 250, 1000);

    // Glow (with its slow breathing from 1.3 s on).
    var glowScale = 1.0;
    var glowOpacity = fg;
    if (!reduced && ms >= 1300) {
      final u = ((ms - 1300) / 4500) % 1.0;
      final tri = u < 0.5 ? Curves.easeInOut.transform(u * 2) : Curves.easeInOut.transform((1 - u) * 2);
      glowScale = 1 + 0.1 * tri;
      glowOpacity = 1 - 0.25 * tri;
    }
    final glowAlpha = glowOpacity * group;
    if (glowAlpha > 0) {
      const r = 180.0;
      final rect = Rect.fromCircle(center: Offset.zero, radius: 254.558);
      final paint = Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFFFF4DE).withValues(alpha: 0.20 * glowAlpha),
            const Color(0xFF2DB4A6).withValues(alpha: 0.14 * glowAlpha),
            const Color(0xFF2DB4A6).withValues(alpha: 0),
          ],
          stops: const [0, 0.45, 0.70],
        ).createShader(rect);
      canvas.save();
      canvas.translate(_medalCentre.dx, _medalCentre.dy);
      canvas.scale(glowScale);
      canvas.drawCircle(Offset.zero, r, paint);
      canvas.restore();
    }

    _rays(
      canvas,
      radius: 320,
      count: 16,
      widthDeg: 5,
      offsetDeg: 0,
      fadeEnd: 0.54,
      color: const Color(0xFF99F6E4).withValues(alpha: 0.11),
      rotation: rot,
      alpha: fa * group,
    );
    _rays(
      canvas,
      radius: 250,
      count: 12,
      widthDeg: 3,
      offsetDeg: 11,
      fadeEnd: 0.62,
      color: const Color(0xFFFFF4DE).withValues(alpha: 0.09),
      rotation: rotB,
      alpha: fb * group,
    );
  }

  @override
  bool shouldRepaint(_RaysPainter old) =>
      old.ms != ms || old.group != group || old.reduced != reduced;
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.ms);

  final double ms;
  static const _n = 26;
  static const _curve = Cubic(.25, .6, .45, 1);

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < _n; i++) {
      final delay = 500 + _rand(i, 7) * 120;
      final p = (ms - delay) / _confettiMs;
      if (p <= 0 || p >= 1) continue;

      final a = i / _n * 2 * math.pi + _rand(i, 1) * 0.5;
      final rad = 70 + _rand(i, 2) * 70;
      final x = math.cos(a) * rad;
      final apex = math.sin(a) * rad * 0.55 - 55 - _rand(i, 3) * 25;
      final fall = 90 + _rand(i, 4) * 140;
      final w = 5.0 + (_rand(i, 5) * 3).floor();
      final h = i % 3 == 0 ? w : w + 4;
      final r = (_rand(i, 6) - 0.5) * 720 * math.pi / 180;

      double ox, oy, sc, rot, op;
      if (p < 0.42) {
        final q = _curve.transform(p / 0.42);
        ox = 0.8 * x * q;
        oy = apex * q;
        sc = 0.5 + 0.5 * q;
        rot = 0.45 * r * q;
      } else {
        final q = _curve.transform((p - 0.42) / 0.58);
        ox = 0.8 * x + 0.2 * x * q;
        oy = apex + (fall - apex) * q;
        sc = 1;
        rot = 0.45 * r + 0.55 * r * q;
      }
      if (p < 0.1) {
        op = _curve.transform(p / 0.1);
      } else if (p < 0.42) {
        op = 1;
      } else {
        op = 1 - _curve.transform((p - 0.42) / 0.58);
      }

      canvas.save();
      canvas.translate(_medalCentre.dx + ox, _medalCentre.dy + oy);
      canvas.rotate(rot);
      canvas.scale(sc);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: w, height: h),
          const Radius.circular(1.5),
        ),
        Paint()..color = _confettiColors[i % _confettiColors.length].withValues(alpha: op),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => old.ms != ms;
}

class _MedalPainter extends CustomPainter {
  _MedalPainter({this.number, this.icon});

  final int? number;
  final IconData? icon;

  @override
  void paint(Canvas canvas, Size size) {
    // Ribbons.
    canvas.drawPath(
      Path()
        ..moveTo(64, 126)
        ..lineTo(86, 134)
        ..lineTo(76, 200)
        ..lineTo(64, 189)
        ..lineTo(52, 197)
        ..close(),
      Paint()..color = _tealDark,
    );
    canvas.drawPath(
      Path()
        ..moveTo(116, 126)
        ..lineTo(94, 134)
        ..lineTo(104, 200)
        ..lineTo(116, 189)
        ..lineTo(128, 197)
        ..close(),
      Paint()..color = _teal,
    );

    // Disc, rim and inner ring.
    const c = Offset(90, 84);
    canvas.drawCircle(c, 62, Paint()..color = _disc);
    canvas.drawCircle(
      c,
      62,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = _teal,
    );
    canvas.drawCircle(
      c,
      51,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = _teal.withValues(alpha: 0.3),
    );

    if (number == null && icon != null) {
      final tp = TextPainter(
        text: TextSpan(
          text: String.fromCharCode(icon!.codePoint),
          style: TextStyle(
            fontFamily: icon!.fontFamily,
            package: icon!.fontPackage,
            fontSize: 56,
            color: _orange,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, c - Offset(tp.width / 2, tp.height / 2));
      return;
    }

    // Flame: translate(90 80) scale(.78) translate(-110 -110).
    canvas.save();
    canvas.translate(90, 80);
    canvas.scale(0.78);
    canvas.translate(-110, -110);
    canvas.drawPath(
      Path()
        ..moveTo(110, 72)
        ..cubicTo(119, 87, 135, 96, 135, 119)
        ..cubicTo(135, 136, 124, 147, 110, 147)
        ..cubicTo(96, 147, 85, 136, 85, 119)
        ..cubicTo(85, 106, 91, 98, 96, 92)
        ..cubicTo(97, 101, 100, 105, 104, 106)
        ..cubicTo(103, 94, 103, 84, 110, 72)
        ..close(),
      Paint()..color = _orange,
    );
    canvas.drawPath(
      Path()
        ..moveTo(110, 104)
        ..cubicTo(116, 114, 123, 118, 123, 129)
        ..cubicTo(123, 138, 117, 144, 110, 144)
        ..cubicTo(103, 144, 97, 138, 97, 129)
        ..cubicTo(97, 120, 105, 115, 110, 104)
        ..close(),
      Paint()..color = _orangeLight,
    );
    canvas.restore();

    if (number != null) {
      final tp = TextPainter(
        text: TextSpan(
          text: '$number',
          style: const TextStyle(
            fontFamily: AppTheme.sansFontName,
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: Color(0xFF3A2413),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final base = tp.computeDistanceToActualBaseline(TextBaseline.alphabetic);
      tp.paint(canvas, Offset(90 - tp.width / 2, 103 - base));
    }
  }

  @override
  bool shouldRepaint(_MedalPainter old) => old.number != number || old.icon != icon;
}

class _CheckPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    // m5 12.5 4.5 4.5L19 7.5 in a 24 box.
    final k = size.width / 24;
    canvas.drawPath(
      Path()
        ..moveTo(5 * k, 12.5 * k)
        ..lineTo(9.5 * k, 17 * k)
        ..lineTo(19 * k, 7.5 * k),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3 * k
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = _onTeal,
    );
  }

  @override
  bool shouldRepaint(_CheckPainter old) => false;
}
