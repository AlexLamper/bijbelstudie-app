import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_button.dart';
import '../../../core/ui/lucide_icon.dart';
import '../../../core/ui/pressable.dart';
import '../../../i18n/i18n.dart';

export '../../../core/ui/app_button.dart' show AppButtonSize;
export '../../../core/ui/press_down.dart';

/// The building blocks of the learning screens, the app's copy of the
/// website's components/learn/ui.tsx.
enum LearnBtnKind { primary, secondary, text, ok, bad, off }

class LearnButton extends StatelessWidget {
  const LearnButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.kind = LearnBtnKind.primary,
    this.leading,
    this.leadingWidget,
    this.trailing,
    this.raised = false,
    this.size = AppButtonSize.large,
    this.expand = true,
  });

  final String label;
  final VoidCallback? onPressed;

  /// Every button stands on an edge now; kept for the callers.
  final bool raised;
  final LearnBtnKind kind;

  /// In front of the label: play for something that starts, replay for again.
  final IconData? leading;

  /// The same place, for a line icon of the design ([LearnPlay], [LucideIcon]).
  final Widget? leadingWidget;
  final AppButtonSize size;
  final bool expand;

  /// Behind the label: the arrow of a button that moves on.
  final IconData? trailing;

  @override
  Widget build(BuildContext context) => AppButton(
    label: label,
    onPressed: onPressed,
    leading: leading,
    leadingWidget: leadingWidget,
    trailing: trailing,
    size: size,
    expand: expand,
    kind: switch (kind) {
      LearnBtnKind.primary => AppButtonKind.primary,
      LearnBtnKind.secondary => AppButtonKind.secondary,
      LearnBtnKind.text => AppButtonKind.text,
      LearnBtnKind.ok => AppButtonKind.ok,
      LearnBtnKind.bad => AppButtonKind.bad,
      LearnBtnKind.off => AppButtonKind.off,
    },
  );
}

/// The filled play triangle on a button that starts something.
class LearnPlay extends StatelessWidget {
  const LearnPlay({super.key, this.size = 16, this.color = Colors.white});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => SvgPicture.string(
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" '
    'fill="currentColor" stroke="currentColor" stroke-width="2" '
    'stroke-linecap="round" stroke-linejoin="round">${LucideIcons.play}</svg>',
    width: size,
    height: size,
    theme: SvgTheme(currentColor: color),
  );
}

/// The round-less icon button of 44 that closes or goes back.
class LearnIconButton extends StatelessWidget {
  const LearnIconButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.size = 24,
  });

  final String icon;
  final String label;
  final double size;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return IconButton(
      tooltip: label,
      onPressed: AppHaptics.tap(onTap),
      constraints: const BoxConstraints.tightFor(width: 44, height: 44),
      padding: EdgeInsets.zero,
      icon: LucideIcon(icon, size: size, color: AppTheme.inkMuted),
    );
  }
}

/// `bsup`: a full screen that comes up over the path. Without movement when
/// the reader asked for less of it.
Route<T> learnLayer<T>(WidgetBuilder builder) => PageRouteBuilder<T>(
  fullscreenDialog: true,
  transitionDuration: const Duration(milliseconds: 300),
  reverseTransitionDuration: const Duration(milliseconds: 220),
  pageBuilder: (context, _, _) => builder(context),
  transitionsBuilder: (context, animation, _, child) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, child) {
        final t = const Cubic(.32, .72, 0, 1).transform(animation.value);
        return Opacity(
          opacity: .4 + .6 * t,
          child: Transform.translate(
            offset: Offset(0, 60 * (1 - t)),
            child: child,
          ),
        );
      },
    );
  },
);

/// The white screen of [learnLayer]: a cross at the top left, a body that
/// scrolls and the buttons under it.
class LearnLayer extends StatelessWidget {
  const LearnLayer({
    super.key,
    required this.child,
    this.foot = const [],
    this.onClose,
    this.background,
  });

  final Widget child;
  final List<Widget> foot;
  final VoidCallback? onClose;

  /// Behind everything, to the edges of the screen.
  final Widget? background;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Scaffold(
      backgroundColor: AppTheme.surface,
      body: Stack(
        fit: StackFit.expand,
        children: [
          ?background,
          SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 14, 12, 0),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: LearnIconButton(
                      icon: LucideIcons.x,
                      label: tr('learn.learn_ui.sluiten'),
                      onTap: onClose ?? () => Navigator.of(context).pop(),
                    ),
                  ),
                ),
                Expanded(child: child),
                if (foot.isNotEmpty) LearnFoot(foot),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The buttons pinned to the bottom of a screen.
class LearnFoot extends StatelessWidget {
  const LearnFoot(this.children, {super.key, this.bottom = 16});

  final List<Widget> children;
  final double bottom;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(20, 8, 20, bottom),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) const SizedBox(height: 6),
          children[i],
        ],
      ],
    ),
  );
}

/// The bottom sheet of the design: 24 round, with a grip. Its body scrolls when
/// it does not fit.
Future<T?> showLearnSheet<T>(
  BuildContext context, {
  required String label,
  required WidgetBuilder builder,
  bool scroll = true,
}) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: true,
  useRootNavigator: true,
  useSafeArea: true,
  showDragHandle: false,
  backgroundColor: Colors.transparent,
  elevation: 0,
  barrierColor: const Color(0x80000000),
  sheetAnimationStyle: MediaQuery.disableAnimationsOf(context)
      ? AnimationStyle.noAnimation
      : const AnimationStyle(
          curve: Cubic(.32, .72, 0, 1),
          duration: Duration(milliseconds: 280),
          reverseDuration: Duration(milliseconds: 200),
        ),
  builder: (context) {
    AppTheme.dependOn(context);
    final body = Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        24 + MediaQuery.viewPaddingOf(context).bottom,
      ),
      child: builder(context),
    );
    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      explicitChildNodes: true,
      label: label,
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x2E111827),
              blurRadius: 30,
              offset: Offset(0, -8),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 38,
              height: 5,
              margin: const EdgeInsets.only(top: 12, bottom: 14),
              decoration: BoxDecoration(
                color: AppTheme.ruleStrong,
                borderRadius: BorderRadius.circular(9),
              ),
            ),
            Flexible(child: scroll ? SingleChildScrollView(child: body) : body),
          ],
        ),
      ),
    );
  },
);

/// Plays one movement once, [delay] after it appears: [builder] gets 0 to 1
/// along [curve]. At its end at once when the reader asked for less motion.
class LearnReveal extends StatefulWidget {
  const LearnReveal({
    super.key,
    required this.builder,
    required this.child,
    this.delay = Duration.zero,
    this.duration = const Duration(milliseconds: 320),
    this.curve = const Cubic(.2, .8, .3, 1),
  });

  /// `bsrise`: fades in from 10 px below.
  const LearnReveal.rise({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.duration = const Duration(milliseconds: 320),
    this.curve = const Cubic(.2, .8, .3, 1),
  }) : builder = _rise;

  final Widget Function(double t, Widget child) builder;
  final Widget child;
  final Duration delay;
  final Duration duration;
  final Curve curve;

  static Widget _rise(double t, Widget child) => Opacity(
    opacity: t.clamp(0, 1),
    child: Transform.translate(offset: Offset(0, 10 * (1 - t)), child: child),
  );

  @override
  State<LearnReveal> createState() => _LearnRevealState();
}

class _LearnRevealState extends State<LearnReveal>
    with SingleTickerProviderStateMixin {
  late final _play = AnimationController(vsync: this, duration: widget.duration);
  Timer? _wait;
  bool _begun = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_begun) return;
    _begun = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _play.value = 1;
    } else if (widget.delay == Duration.zero) {
      _play.forward();
    } else {
      _wait = Timer(widget.delay, _play.forward);
    }
  }

  @override
  void dispose() {
    _wait?.cancel();
    _play.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _play,
    child: widget.child,
    builder: (context, child) =>
        widget.builder(widget.curve.transform(_play.value), child!),
  );
}

class LearnCard extends StatelessWidget {
  const LearnCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
  });

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.rule),
      ),
      child: child,
    );
  }
}

/// `.card.rows`: rows in one card with a line between them.
class LearnRows extends StatelessWidget {
  const LearnRows(this.children, {super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return LearnCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 3),
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) Divider(height: 1, thickness: 1, color: AppTheme.rule),
            children[i],
          ],
        ],
      ),
    );
  }
}

/// A row of [LearnRows]: something in front, a title and a line under it.
class LearnRow extends StatelessWidget {
  const LearnRow({
    super.key,
    required this.leading,
    required this.title,
    this.text = '',
    this.onTap,
    this.padding = 11,
  });

  final Widget leading;
  final String title;
  final String text;

  /// With a chevron behind it.
  final VoidCallback? onTap;
  final double padding;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final row = Padding(
      padding: EdgeInsets.symmetric(vertical: padding),
      child: Row(
        children: [
          leading,
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTheme.body.copyWith(
                    fontWeight: FontWeight.w600,
                    color: AppTheme.ink,
                  ),
                ),
                if (text.isNotEmpty) Text(text, style: AppTheme.meta),
              ],
            ),
          ),
          if (onTap != null)
            LucideIcon(
              LucideIcons.chevronRight,
              size: 18,
              color: AppTheme.inkFaint,
            ),
        ],
      ),
    );
    if (onTap == null) return row;
    return Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: AppHaptics.tap(onTap),
        child: row,
      ),
    );
  }
}

/// The grey square with an icon in front of a row.
class LearnRowIcon extends StatelessWidget {
  const LearnRowIcon(this.icon, {super.key});

  final String icon;

  @override
  Widget build(BuildContext context) => Container(
    width: 34,
    height: 34,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: AppTheme.paperSunken,
      borderRadius: BorderRadius.circular(10),
    ),
    child: LucideIcon(icon, size: 18, color: AppTheme.inkMuted),
  );
}

class LearnEyebrow extends StatelessWidget {
  const LearnEyebrow(this.text, {super.key, this.color, this.center = false});

  final String text;
  final Color? color;
  final bool center;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Text(
      text.toUpperCase(),
      textAlign: center ? TextAlign.center : TextAlign.start,
      style: AppTheme.eyebrow.copyWith(color: color ?? AppTheme.tealStrong),
    );
  }
}

class LearnTile extends StatelessWidget {
  const LearnTile({
    super.key,
    required this.value,
    required this.label,
    this.accent = false,
    this.big = false,
  });

  final String value;
  final String label;
  final bool accent;
  final bool big;

  @override
  Widget build(BuildContext context) {
    return LearnCard(
      padding: EdgeInsets.symmetric(horizontal: 8, vertical: big ? 22 : 14),
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              maxLines: 1,
              style: AppTheme.h1.copyWith(
                fontSize: big ? 34 : 21,
                fontFeatures: const [FontFeature.tabularFigures()],
                color: accent ? AppTheme.tealStrong : AppTheme.ink,
              ),
            ),
          ),
          SizedBox(height: big ? 6 : 2),
          Text(
            label,
            textAlign: TextAlign.center,
            style: AppTheme.small.copyWith(fontSize: big ? 13 : 12),
          ),
        ],
      ),
    );
  }
}

/// A row of tiles of one height.
class LearnTiles extends StatelessWidget {
  const LearnTiles(this.tiles, {super.key});

  final List<Widget> tiles;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < tiles.length; i++) ...[
            if (i > 0) const SizedBox(width: 10),
            Expanded(child: tiles[i]),
          ],
        ],
      ),
    );
  }
}

/// The green stone on its edge with an icon, at the top of a centred screen:
/// one of the steps on the path, larger.
class LearnMedallion extends StatelessWidget {
  const LearnMedallion(this.icon, {super.key, this.spring = false});

  /// Drawn in white, at 30 or 32.
  final Widget icon;

  /// Jumps in: for the end of a round.
  final bool spring;

  @override
  Widget build(BuildContext context) {
    final stone = Container(
      width: 72,
      height: 66,
      margin: const EdgeInsets.only(bottom: 6),
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        color: AppTheme.lightTeal,
        borderRadius: BorderRadius.all(Radius.elliptical(36, 33)),
        boxShadow: [BoxShadow(color: AppTheme.tealEdge, offset: Offset(0, 6))],
      ),
      child: icon,
    );
    return Center(
      child: spring
          ? LearnReveal(
              duration: const Duration(milliseconds: 720),
              curve: const LearnSpring(),
              builder: (t, child) => Transform.scale(scale: t, child: child),
              child: stone,
            )
          : stone,
    );
  }
}

/// The jump of a mark that lands: past its size, back under it, and still.
class LearnSpring extends Curve {
  const LearnSpring();

  static const _points = <double>[
    0, .2, .448, .701, .924, 1.097, 1.21, 1.266, 1.272, 1.242, 1.188, 1.125, //
    1.063, 1.009, .969, .944, .932, .933, .942, .956, .972, .987, 1, 1.009, //
    1.015, 1.017, 1.016, 1.014, 1.01, 1.006, 1.002, .999, .997, .996, .996, //
    .996, .997, .998, .999, 1, 1, 1.001, 1.001, 1.001, 1,
  ];

  @override
  double transformInternal(double t) {
    final at = t * (_points.length - 1);
    final i = at.floor().clamp(0, _points.length - 2);
    return _points[i] + (_points[i + 1] - _points[i]) * (at - i);
  }
}

/// Centres a column of content and lets it scroll when it does not fit, with
/// the buttons pinned under it.
class LearnCentered extends StatelessWidget {
  const LearnCentered({
    super.key,
    required this.children,
    this.foot = const [],
  });

  final List<Widget> children;
  final List<Widget> foot;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 16),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: (constraints.maxHeight - 22).clamp(
                    0,
                    double.infinity,
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < children.length; i++) ...[
                      if (i > 0) const SizedBox(height: 14),
                      children[i],
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
        if (foot.isNotEmpty) LearnFoot(foot),
      ],
    );
  }
}

/// A pulsing placeholder in the shape of a question, shown the moment a round
/// opens while the server still collects the questions. It replaces a spinner
/// so the screen already looks like the round it is about to become.
class LearnQuestionSkeleton extends StatefulWidget {
  const LearnQuestionSkeleton({super.key});

  @override
  State<LearnQuestionSkeleton> createState() => _LearnQuestionSkeletonState();
}

class _LearnQuestionSkeletonState extends State<LearnQuestionSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _pulse
        ..stop()
        ..value = 1;
    } else if (!_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  Widget _block(double height, {double? width, double radius = 12}) {
    return Container(
      height: height,
      width: width,
      decoration: BoxDecoration(
        color: AppTheme.rule,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: tr('learn.learn_ui.vragen-klaarzetten'),
      liveRegion: true,
      child: ExcludeSemantics(
        child: FadeTransition(
          opacity: Tween<double>(begin: 0.45, end: 1).animate(_pulse),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _block(12, width: 110, radius: 6),
                const SizedBox(height: 10),
                _block(20, radius: 10),
                const SizedBox(height: 8),
                _block(20, width: 220, radius: 10),
                const SizedBox(height: 18),
                for (var i = 0; i < 4; i++) ...[
                  _block(53, radius: 16),
                  const SizedBox(height: 8),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
