import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/sound/app_sound.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/haptics.dart';
import '../../../core/ui/lucide_icon.dart';
import '../../../core/ui/user_avatar.dart';
import '../../learn/present/learn_ui.dart';
import '../../learn/present/path_art/path_art_view.dart';
import '../domain/pro_gift.dart';
import '../../../i18n/format.dart';
import '../../../i18n/i18n.dart';

final _unlocked = [
  (LucideIcons.zap, tr('premium.pro_gift_screen.onbeperkte-energie')),
  (LucideIcons.messageSquareText, tr('premium.pro_gift_screen.alle-commentaren')),
  (LucideIcons.languages, tr('premium.pro_gift_screen.grondtekst')),
  (LucideIcons.notebookPen, tr('premium.pro_gift_screen.onbeperkt-notities')),
];

/// Opens [ProGiftScreen] over everything. [onSeen] runs once, as soon as the
/// chest is opened or the screen is closed.
Future<void> showProGift(
  BuildContext context, {
  required ProGift gift,
  required VoidCallback onSeen,
  String? myName,
  String? myImage,
}) => Navigator.of(context, rootNavigator: true).push<void>(
  learnLayer(
    (_) => ProGiftScreen(
      gift: gift,
      onSeen: onSeen,
      myName: myName,
      myImage: myImage,
    ),
  ),
);

enum _Phase { shut, shaking, open }

/// "Er ligt een cadeau voor je klaar": Pro given from the admin screen, in the
/// chest the study path uses for its rewards. It trembles, springs open in a
/// burst of light and says what was in it and until when.
///
/// The week of an invite link is the same screen with the other person on it:
/// their picture on the chest, green light, and both faces once it is open.
/// The website's copy is components/pricing/ProGiftDialog.tsx.
class ProGiftScreen extends StatefulWidget {
  const ProGiftScreen({
    super.key,
    required this.gift,
    required this.onSeen,
    this.myName,
    this.myImage,
  });

  final ProGift gift;
  final VoidCallback onSeen;
  final String? myName;
  final String? myImage;

  @override
  State<ProGiftScreen> createState() => _ProGiftScreenState();
}

class _ProGiftScreenState extends State<ProGiftScreen>
    with TickerProviderStateMixin {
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
    duration: const Duration(milliseconds: _burstMs),
  );
  late final _rays = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 26),
  );
  static const _burstMs = 1700;

  _Phase _phase = _Phase.shut;
  bool _seen = false;

  ProGiftFrom? get _from => widget.gift.from;
  bool get _still => MediaQuery.disableAnimationsOf(context);

  /// Gold for a gift from us, green for one between friends.
  Color get _light => _from == null ? AppTheme.straw : const Color(0xFF2DD4BF);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_phase != _Phase.shut) return;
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

  void _markSeen() {
    if (_seen) return;
    _seen = true;
    widget.onSeen();
  }

  Future<void> _open() async {
    if (_phase != _Phase.shut) return;
    _markSeen();
    _wait
      ..stop()
      ..value = 0;
    unawaited(Haptics.mediumImpact());
    if (!_still) {
      setState(() => _phase = _Phase.shaking);
      try {
        await _tremble.forward(from: 0).orCancel;
      } on TickerCanceled {
        return;
      }
      if (!mounted) return;
    }
    AppSound.play(AppSfx.complete);
    unawaited(Haptics.heavyImpact());
    setState(() => _phase = _Phase.open);
    if (_still) {
      _burst.value = 1;
    } else {
      unawaited(_burst.forward(from: 0));
      unawaited(_rays.repeat());
    }
  }

  void _close() => Navigator.of(context).pop();

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final open = _phase == _Phase.open;
    return PopScope<void>(
      onPopInvokedWithResult: (done, _) {
        if (done) _markSeen();
      },
      child: Scaffold(
        backgroundColor: AppTheme.isDark ? AppTheme.paper : AppTheme.surface,
        body: SafeArea(
          child: Stack(
            fit: StackFit.expand,
            // The light runs up behind the status bar.
            clipBehavior: Clip.none,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, box) => SingleChildScrollView(
                        clipBehavior: Clip.none,
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(minHeight: box.maxHeight),
                          child: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 440),
                              child: open ? _won(box.maxHeight) : _waiting(),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (open)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        tr('premium.pro_gift_screen.stopt-vanzelf-je-hoeft-niets-te'),
                        textAlign: TextAlign.center,
                        style: AppTheme.small.copyWith(
                          fontSize: 13,
                          color: AppTheme.inkMuted,
                        ),
                      ),
                    ),
                  LearnFoot([
                    LearnButton(
                      label: open ? tr('premium.pro_gift_screen.aan-de-slag') : tr('premium.pro_gift_screen.open-je-cadeau'),
                      onPressed: switch (_phase) {
                        _Phase.shut => _open,
                        _Phase.shaking => () {},
                        _Phase.open => _close,
                      },
                    ),
                  ]),
                ],
              ),
              Positioned(
                top: 4,
                right: 12,
                child: LearnIconButton(
                  icon: LucideIcons.x,
                  label: tr('premium.pro_gift_screen.sluiten'),
                  onTap: _close,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ------------------------------------------------------------------- shut

  Widget _waiting() {
    final from = _from;
    final (title, text) = switch (from) {
      null => (
        tr('premium.pro_gift_screen.er-ligt-een-cadeau-voor-je'),
        tr('premium.pro_gift_screen.van-bijbelstudie-speciaal-voor-jou'),
      ),
      ProGiftFrom(invitedMe: true) => (
        tr('premium.pro_gift_screen.heeft-een-cadeau-voor-je', {'name': from.name}),
        tr('premium.pro_gift_screen.omdat-je-de-uitnodiging-hebt-aangenomen'),
      ),
      _ => (tr('premium.pro_gift_screen.doet-mee-dankzij-jou', {'name': from.name}), tr('premium.pro_gift_screen.daar-hoort-een-cadeau-bij')),
    };
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          button: true,
          label: tr('premium.pro_gift_screen.open-je-cadeau'),
          child: GestureDetector(
            onTap: _open,
            child: SizedBox.square(
              dimension: 220,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  AnimatedBuilder(
                    animation: Listenable.merge([_wait, _tremble]),
                    child: const ArtPicture(
                      'chestClosed',
                      size: 220,
                      ground: false,
                      still: true,
                    ),
                    builder: (context, child) => Transform(
                      alignment: const Alignment(0, .76),
                      transform: _phase == _Phase.shaking
                          ? _shake(_tremble.value)
                          : _wobble(_wait.value),
                      child: child,
                    ),
                  ),
                  if (from != null)
                    Positioned(
                      right: -9,
                      bottom: 0,
                      child: _face(from.name, from.image, 76),
                    ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Semantics(
          header: true,
          child: Text(
            title,
            textAlign: TextAlign.center,
            style: AppTheme.h1.copyWith(
              fontSize: 26,
              height: 32 / 26,
              fontWeight: FontWeight.w700,
              letterSpacing: -.5,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          text,
          textAlign: TextAlign.center,
          style: AppTheme.body.copyWith(fontSize: 16, height: 1.5),
        ),
      ],
    );
  }

  /// Someone's face in a ring of the page's own colour.
  Widget _face(String name, String? image, double size) => Container(
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: AppTheme.isDark ? AppTheme.paper : AppTheme.surface,
    ),
    child: UserAvatar(name: name, image: image, size: size - 8),
  );

  // ------------------------------------------------------------------- open

  /// A piece of the clock of [_burst], in milliseconds.
  double _at(double from, double length, [Curve curve = Curves.linear]) => curve
      .transform(((_burst.value * _burstMs - from) / length).clamp(0.0, 1.0));

  Widget _won(double height) {
    final from = _from;
    // A small phone: a smaller chest, so nothing falls under the button.
    final chest = (height * (height < 520 ? .2 : .3)).clamp(
      76.0,
      from == null ? 200.0 : 180.0,
    );
    final until = widget.gift.until;
    return AnimatedBuilder(
      animation: _burst,
      builder: (context, _) => Column(
        children: [
          SizedBox(height: (height * .06).clamp(4.0, 46.0)),
          SizedBox.square(dimension: chest, child: _stage(chest)),
          SizedBox(height: from == null ? 24 : 12),
          _rise(
            _at(400, 500, const Cubic(.2, .8, .3, 1)),
            Column(
              children: [
                if (from != null) ...[
                  Semantics(
                    label: tr('premium.pro_gift_screen.en-jij', {'name': from.name}),
                    excludeSemantics: true,
                    child: SizedBox(
                      width: 98,
                      height: 56,
                      child: Stack(
                        children: [
                          Positioned(
                            left: 0,
                            child: _face(from.name, from.image, 56),
                          ),
                          Positioned(
                            right: 0,
                            child: _face(
                              (widget.myName ?? '').trim().split(' ').first,
                              widget.myImage,
                              56,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                Text(
                  from != null && from.both
                      ? tr('premium.pro_gift_screen.jij-en-krijgen-allebei', {'name': from.name})
                      : tr('premium.pro_gift_screen.je-krijgt-cadeau'),
                  textAlign: TextAlign.center,
                  style: AppTheme.bodyStrong.copyWith(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.inkMuted,
                  ),
                ),
                const SizedBox(height: 6),
                Semantics(
                  header: true,
                  child: Text(
                    widget.gift.title,
                    textAlign: TextAlign.center,
                    style: AppTheme.h1.copyWith(
                      fontSize: 34,
                      height: 40 / 34,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -.4,
                      wordSpacing: 2,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  tr('premium.pro_gift_screen.tot-staat-alles-voor-je-open', {'until': dayMonth(until)}),
                  textAlign: TextAlign.center,
                  style: AppTheme.body.copyWith(fontSize: 15),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          for (var row = 0; row < 2; row++) ...[
            if (row > 0) const SizedBox(height: 10),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: _tile(row * 2)),
                  const SizedBox(width: 10),
                  Expanded(child: _tile(row * 2 + 1)),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
        ],
      ),
    );
  }

  Widget _rise(double t, Widget child) => Opacity(
    opacity: t.clamp(0, 1),
    child: Transform.translate(
      offset: Offset(0, 12 * (1 - t)),
      child: Transform.scale(scale: .94 + .06 * t, child: child),
    ),
  );

  Widget _tile(int i) {
    final (icon, label) = _unlocked[i];
    final narrow = MediaQuery.sizeOf(context).width < 350;
    return _rise(
      _at(750 + i * 120, 460, const Cubic(.3, 1.5, .5, 1)),
      // The thick lower edge of the site's keys.
      Container(
        decoration: BoxDecoration(
          color: AppTheme.ruleStrong,
          borderRadius: BorderRadius.circular(14),
        ),
        padding: const EdgeInsets.only(bottom: 2),
        child: Container(
          padding: EdgeInsets.all(narrow ? 8 : 12),
          decoration: BoxDecoration(
            color: AppTheme.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppTheme.rule, width: 1.5),
          ),
          child: Row(
            children: [
              LucideIcon(
                icon,
                size: narrow ? 19 : 22,
                color: AppTheme.isDark
                    ? const Color(0xFF2DD4BF)
                    : AppTheme.lightTealStrong,
              ),
              SizedBox(width: narrow ? 7 : 10),
              Expanded(
                child: Text(
                  label,
                  style: AppTheme.bodyStrong.copyWith(
                    fontSize: narrow ? 12.5 : 14,
                    height: 18 / 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _stage(double chest) {
    final scale = chest / 200;
    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        _wide(
          620 * scale,
          Opacity(
            opacity: _at(0, 500, Curves.easeOut),
            child: RotationTransition(
              turns: _rays,
              child: CustomPaint(
                painter: _BeamsPainter(_light, AppTheme.isDark),
              ),
            ),
          ),
        ),
        _wide(
          360 * scale,
          Transform.scale(
            scale: .4 + .6 * _at(0, 600, Curves.easeOut),
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    _light.withValues(alpha: AppTheme.isDark ? .32 : .5),
                    _light.withValues(alpha: 0),
                  ],
                  stops: const [0, .66],
                ),
              ),
              child: const SizedBox.expand(),
            ),
          ),
        ),
        _wide(
          400 * scale,
          CustomPaint(painter: _ConfettiPainter(_burst.value * _burstMs)),
        ),
        Transform(
          alignment: const Alignment(0, .76),
          transform: _spring(_at(0, 750)),
          child: ArtPicture(
            'chestOpen',
            size: chest,
            ground: false,
            still: true,
          ),
        ),
      ],
    );
  }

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

  // ----------------------------------------------------------- the movement

  static Matrix4 _wobble(double t) => Matrix4.rotationZ(
    _between(t, const [
          (0, 0),
          (.72, 0),
          (.78, -3),
          (.84, 3),
          (.9, -2),
          (.95, 1),
          (1, 0),
        ], Curves.easeInOut) *
        math.pi /
        180,
  );

  static Matrix4 _shake(double t) {
    final turn = _between(t, const [
      (0, 0),
      (.24, 2),
      (.48, 3.5),
      (.6, -4.5),
      (.84, -4),
      (1, 0),
    ]);
    final wide = _between(t, const [
      (0, 1),
      (.24, 1.03),
      (.48, 1.04),
      (.6, 1.05),
      (.84, 1.07),
      (1, 1.14),
    ]);
    final high = _between(t, const [
      (0, 1),
      (.24, .96),
      (.48, .95),
      (.6, .93),
      (.84, .88),
      (1, .76),
    ]);
    return Matrix4.diagonal3Values(wide, high, 1)
      ..rotateZ(turn * math.pi / 180);
  }

  static Matrix4 _spring(double t) {
    double at(List<(double, double)> frames) =>
        _between(t, frames, Curves.ease);
    return Matrix4.translationValues(
      0,
      at(const [(0, 0), (.3, -34), (.56, 0), (.74, -5), (1, 0)]),
      0,
    )..multiply(
      Matrix4.diagonal3Values(
        at(const [(0, 1.14), (.3, .93), (.56, 1.12), (.74, .98), (1, 1)]),
        at(const [(0, .76), (.3, 1.14), (.56, .86), (.74, 1.04), (1, 1)]),
        1,
      ),
    );
  }

  /// The value at [t] of keyframes (share, value), eased per piece.
  static double _between(
    double t,
    List<(double, double)> frames, [
    Curve curve = Curves.linear,
  ]) {
    for (var i = 1; i < frames.length; i++) {
      final (to, b) = frames[i];
      if (t > to) continue;
      final (from, a) = frames[i - 1];
      return a +
          (b - a) * curve.transform(((t - from) / (to - from)).clamp(0, 1));
    }
    return frames.last.$2;
  }
}

/// Twelve beams behind the chest, fading out from the middle.
class _BeamsPainter extends CustomPainter {
  const _BeamsPainter(this.color, this.dark);

  final Color color;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size;
    final beam = color.withValues(alpha: dark ? .15 : .3);
    final paint = Paint()
      ..shader = RadialGradient(
        colors: [beam, beam, color.withValues(alpha: 0)],
        stops: const [0, .26, .96],
      ).createShader(box);
    for (var i = 0; i < 12; i++) {
      canvas.drawArc(
        box,
        (i * 30 - 90) * math.pi / 180,
        11 * math.pi / 180,
        true,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_BeamsPainter old) =>
      old.color != color || old.dark != dark;
}

/// The confetti: it flies out of the chest and stays around it, on the same
/// spots as on the website.
class _ConfettiPainter extends CustomPainter {
  const _ConfettiPainter(this.ms);

  final double ms;

  static const _straw = Color(0xFFF4C95D);
  static const _teal = Color(0xFF0D9488);
  static const _mint = Color(0xFF2DD4BF);
  static const _pale = Color(0xFF5EEAD4);
  static const _flame = Color(0xFFEA580C);

  /// x, y, turn, colour, shape - on a stage of 400.
  static const _bits = <(double, double, double, Color, int)>[
    (-162, -8, 20, _straw, 0),
    (-150, -52, 70, _teal, 1),
    (-138, 44, 10, _mint, 2),
    (-128, -92, 40, _flame, 0),
    (-112, 78, 95, _teal, 0),
    (-104, -66, 15, _pale, 1),
    (-86, -118, 60, _mint, 2),
    (-58, -100, 120, _straw, 0),
    (-34, -132, 30, _teal, 1),
    (6, -122, 75, _flame, 2),
    (34, -138, 10, _pale, 0),
    (62, -104, 50, _mint, 1),
    (92, -122, 100, _straw, 2),
    (108, -72, 25, _teal, 0),
    (130, -96, 80, _pale, 1),
    (146, -40, 45, _flame, 0),
    (160, 4, 110, _mint, 2),
    (140, 40, 15, _teal, 1),
    (118, 80, 65, _straw, 0),
    (-152, 20, 35, _pale, 0),
  ];
  static const _shapes = [(8.0, 8.0, 4.0), (6.0, 12.0, 2.0), (9.0, 5.0, 2.0)];

  @override
  void paint(Canvas canvas, Size size) {
    const curve = Cubic(.2, .8, .3, 1);
    canvas
      ..translate(size.width / 2, size.height / 2)
      ..scale(size.width / 400);
    for (final (i, (x, y, turn, color, shape)) in _bits.indexed) {
      final t = curve.transform(((ms - (i % 5) * 25) / 900).clamp(0.0, 1.0));
      if (t <= 0) continue;
      final (w, h, r) = _shapes[shape];
      canvas
        ..save()
        ..translate(x * t, y * t)
        ..rotate(turn * t * math.pi / 180)
        ..scale(.2 + .8 * t)
        ..drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset.zero, width: w, height: h),
            Radius.circular(r),
          ),
          Paint()..color = color.withValues(alpha: t),
        )
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => old.ms != ms;
}
