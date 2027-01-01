import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/sound/app_sound.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/lucide_icon.dart';
import '../../learn/present/learn_ui.dart';
import '../../learn/present/path_art/path_art_view.dart';
import '../../learn/present/streak_flame.dart';
import '../../../core/ui/haptics.dart';
import '../../../i18n/i18n.dart';

/// The end of a lesson, told in a picture: a ring that fills to the score, the
/// XP counting up and confetti when the ring lands.
class LessonFinishView extends StatefulWidget {
  const LessonFinishView({
    super.key,
    required this.title,
    required this.xp,
    required this.correct,
    required this.total,
    this.streak,
    required this.nextLabel,
    required this.onDone,
    this.notes = 0,
  });

  final String title;
  final int xp;
  final int correct;

  /// Questions asked; 0 shows a full ring without a score.
  final int total;
  final int? streak;

  /// Written down along the way.
  final int notes;
  final String nextLabel;
  final VoidCallback onDone;

  @override
  State<LessonFinishView> createState() => _LessonFinishViewState();
}

class _LessonFinishViewState extends State<LessonFinishView>
    with SingleTickerProviderStateMixin {
  static const _length = Duration(milliseconds: 2800);

  /// The point in the timeline where the ring is full.
  static const _landed = 0.42;

  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: _length,
  );
  late final List<_Bit> _bits = _makeBits();
  final _timers = <Timer>[];
  bool _begun = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_begun) return;
    _begun = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.value = 1;
      _celebrate();
      return;
    }
    _c.forward();
    // Light ticks while the ring climbs, then the landing.
    for (final ms in const [250, 500, 750, 1000]) {
      _timers.add(
        Timer(
          Duration(milliseconds: ms),
          () => unawaited(Haptics.selectionClick()),
        ),
      );
    }
    _timers.add(
      Timer(
        Duration(milliseconds: (_length.inMilliseconds * _landed).round()),
        _celebrate,
      ),
    );
  }

  void _celebrate() {
    AppSound.play(AppSfx.complete);
    unawaited(Haptics.heavyImpact());
    for (final ms in const [130, 260]) {
      _timers.add(
        Timer(
          Duration(milliseconds: ms),
          () => unawaited(Haptics.mediumImpact()),
        ),
      );
    }
  }

  @override
  void dispose() {
    for (final t in _timers) {
      t.cancel();
    }
    _c.dispose();
    super.dispose();
  }

  static List<_Bit> _makeBits() {
    final r = math.Random(7);
    return [
      for (var i = 0; i < 54; i++)
        _Bit(
          angle: -math.pi / 2 + (r.nextDouble() - 0.5) * math.pi * 1.7,
          speed: 0.45 + r.nextDouble() * 0.75,
          spin: (r.nextDouble() - 0.5) * 14,
          size: 6 + r.nextDouble() * 6,
          color: i % 4,
          round: i % 3 == 0,
        ),
    ];
  }

  double _part(double from, double to, [Curve curve = Curves.easeOutCubic]) =>
      curve.transform(((_c.value - from) / (to - from)).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final score = widget.total == 0
        ? 1.0
        : (widget.correct / widget.total).clamp(0.0, 1.0);
    final still = MediaQuery.disableAnimationsOf(context);
    return Scaffold(
      backgroundColor: AppTheme.paper,
      body: SafeArea(
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final ring = _part(0.02, _landed, Curves.easeInOutCubic);
            final pop = _part(_landed, 0.6, Curves.elasticOut);
            final below = _part(_landed, 0.62);
            return Stack(
              fit: StackFit.expand,
              children: [
                if (!still)
                  IgnorePointer(
                    child: CustomPaint(
                      painter: _ConfettiPainter(
                        bits: _bits,
                        t: ((_c.value - _landed) / (1 - _landed)).clamp(0, 1),
                        colors: [
                          AppTheme.teal,
                          AppTheme.lightFlame,
                          AppTheme.positiveFill,
                          AppTheme.straw,
                        ],
                      ),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
                  child: Column(
                    children: [
                      Expanded(
                        child: Center(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _ring(score, ring, pop),
                                const SizedBox(height: 26),
                                SizedBox(
                                  width: 320,
                                  child: Text(
                                    widget.title,
                                    textAlign: TextAlign.center,
                                    style: AppTheme.h1,
                                  ),
                                ),
                                const SizedBox(height: 18),
                                Opacity(
                                  opacity: below,
                                  child: Transform.translate(
                                    offset: Offset(0, 18 * (1 - below)),
                                    child: _rewards(),
                                  ),
                                ),
                                if (widget.notes > 0) ...[
                                  const SizedBox(height: 16),
                                  Opacity(
                                    opacity: below,
                                    child: Text(
                                      widget.notes == 1
                                          ? tr('leerpad.leerpad_finish.je-notitie-staat-bij-notities')
                                          : tr('leerpad.leerpad_finish.je-notities-staan-bij-notities', {'notes': widget.notes}),
                                      style: AppTheme.meta,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                      LearnButton(
                        label: widget.nextLabel,
                        trailing: Icons.arrow_forward_rounded,
                        onPressed: widget.onDone,
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _ring(double score, double fill, double pop) {
    return Semantics(
      label: widget.total == 0
          ? tr('leerpad.leerpad_finish.klaar')
          : tr('leerpad.leerpad_finish.van-goed', {'correct': widget.correct, 'total': widget.total}),
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: 230,
        child: CustomPaint(
          painter: _RingPainter(
            value: score * fill,
            rays: _part(_landed, 0.62),
            track: AppTheme.rule,
            arc: AppTheme.teal,
            ray: AppTheme.lightFlame,
          ),
          child: Center(
            child: Transform.scale(
              scale: 1 + 0.12 * math.sin(pop * math.pi).abs() * (1 - pop * 0.5),
              child: widget.total == 0
                  ? LucideIcon(
                      LucideIcons.check,
                      size: 96,
                      strokeWidth: 2.6,
                      color: AppTheme.teal,
                    )
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          '${(widget.correct * fill).round()}',
                          style: AppTheme.statNumber.copyWith(
                            fontSize: 68,
                            height: 1,
                            letterSpacing: -1,
                            color: AppTheme.ink,
                          ),
                        ),
                        Text(
                          '/${widget.total}',
                          style: AppTheme.statNumber.copyWith(
                            fontSize: 28,
                            height: 1,
                            letterSpacing: -1,
                            color: AppTheme.inkMuted,
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _rewards() {
    final xp = (widget.xp * _part(_landed, 0.72)).round();
    final streak = widget.streak;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.xp > 0)
          _Reward(
            label: tr('leerpad.leerpad_finish.xp', {'xp': widget.xp}),
            padding: const EdgeInsets.fromLTRB(10, 8, 16, 8),
            children: [
              const ArtPicture('bolt', size: 30, ground: false),
              const SizedBox(width: 4),
              Text('+', style: _Reward.type),
              const SizedBox(width: 4),
              Text('$xp', style: _Reward.type),
              const SizedBox(width: 4),
              Text(tr('leerpad.leerpad_finish.xp-2'), style: _Reward.type),
            ],
          ),
        if (widget.xp > 0 && streak != null && streak > 0)
          const SizedBox(width: 12),
        if (streak != null && streak > 0)
          _Reward(
            label: tr('leerpad.leerpad_finish.leesreeks', {'streak': streak}),
            padding: const EdgeInsets.fromLTRB(12, 8, 16, 8),
            children: [
              const StreakFlame(size: 26),
              const SizedBox(width: 7),
              Text('$streak', style: _Reward.type),
            ],
          ),
      ],
    );
  }
}

class _Reward extends StatelessWidget {
  const _Reward({
    required this.label,
    required this.padding,
    required this.children,
  });

  final String label;
  final EdgeInsets padding;
  final List<Widget> children;

  static TextStyle get type => TextStyle(
    fontFamily: AppTheme.sansFontName,
    fontSize: 20,
    fontWeight: FontWeight.w700,
    height: 1.5,
    leadingDistribution: TextLeadingDistribution.even,
    color: AppTheme.ink,
    fontFeatures: const [FontFeature.tabularFigures()],
  );

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: label,
      excludeSemantics: true,
      child: Container(
        padding: padding,
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppTheme.rule),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: children),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter({
    required this.value,
    required this.rays,
    required this.track,
    required this.arc,
    required this.ray,
  });

  final double value;
  final double rays;
  final Color track;
  final Color arc;
  final Color ray;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    const width = 18.0;
    const radius = 84.0;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..color = track;
    canvas.drawCircle(centre, radius, paint);
    if (value > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: centre, radius: radius),
        -math.pi / 2,
        math.pi * 2 * value,
        false,
        paint
          ..color = arc
          ..strokeCap = StrokeCap.round,
      );
    }
    if (rays > 0) {
      // They come out together: a little larger and into sight.
      final size = 0.82 + 0.18 * rays;
      final line = Paint()
        ..color = ray.withValues(alpha: rays)
        ..strokeWidth = 4 * size
        ..strokeCap = StrokeCap.round;
      for (var i = 0; i < 12; i++) {
        final dir = Offset.fromDirection(i * math.pi / 6 + math.pi / 12) * size;
        const start = radius + 20;
        canvas.drawLine(
          centre + dir * start,
          centre + dir * (start + (i.isEven ? 11.0 : 6.0)),
          line,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.value != value ||
      old.rays != rays ||
      old.arc != arc ||
      old.track != track;
}

class _Bit {
  const _Bit({
    required this.angle,
    required this.speed,
    required this.spin,
    required this.size,
    required this.color,
    required this.round,
  });

  final double angle;
  final double speed;
  final double spin;
  final double size;
  final int color;
  final bool round;
}

/// Thrown from the ring, then falling and fading.
class _ConfettiPainter extends CustomPainter {
  const _ConfettiPainter({
    required this.bits,
    required this.t,
    required this.colors,
  });

  final List<_Bit> bits;
  final double t;
  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0 || t >= 1) return;
    final from = Offset(size.width / 2, size.height * 0.346);
    final out = 1 - math.pow(1 - t, 3).toDouble();
    final fade = t < 0.7 ? 1.0 : (1 - t) / 0.3;
    for (final b in bits) {
      final reach = size.width * 0.62 * b.speed * out;
      final at =
          from +
          Offset.fromDirection(b.angle, reach) +
          Offset(0, size.height * 0.5 * t * t);
      final paint = Paint()
        ..color = colors[b.color % colors.length].withValues(alpha: fade);
      canvas
        ..save()
        ..translate(at.dx, at.dy)
        ..rotate(b.spin * t);
      if (b.round) {
        canvas.drawCircle(Offset.zero, b.size / 2, paint);
      } else {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset.zero,
              width: b.size,
              height: b.size * 0.55,
            ),
            const Radius.circular(2),
          ),
          paint,
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => old.t != t;
}
