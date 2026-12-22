import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/pressable.dart';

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
    this.trailing,
    this.raised = false,
  });

  final String label;
  final VoidCallback? onPressed;

  /// Stands on a darker edge and goes down when pressed, like the path's tiles.
  final bool raised;
  final LearnBtnKind kind;

  /// In front of the label: play for something that starts, replay for again.
  final IconData? leading;

  /// Behind the label: the arrow of a button that moves on.
  final IconData? trailing;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final (bg, fg, border) = switch (kind) {
      LearnBtnKind.primary => (AppTheme.teal, Colors.white, null),
      LearnBtnKind.secondary => (
        AppTheme.surface,
        AppTheme.ink,
        AppTheme.ruleStrong,
      ),
      LearnBtnKind.text => (Colors.transparent, AppTheme.tealStrong, null),
      LearnBtnKind.ok => (AppTheme.positive, Colors.white, null),
      LearnBtnKind.bad => (AppTheme.destructive, Colors.white, null),
      LearnBtnKind.off => (AppTheme.rule, AppTheme.inkFaint, null),
    };
    final enabled = onPressed != null && kind != LearnBtnKind.off;
    if (raised) {
      return Opacity(
        opacity: onPressed == null ? 0.6 : 1,
        child: Semantics(
          button: true,
          enabled: enabled,
          child: PressDown(
            enabled: enabled,
            depth: 4,
            radius: BorderRadius.circular(12),
            edge: border ?? edgeOf(bg),
            onTap: AppHaptics.tap(onPressed),
            child: Container(
              constraints: const BoxConstraints(minHeight: 48),
              width: double.infinity,
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(12),
                border: border == null ? null : Border.all(color: border),
              ),
              child: _content(fg),
            ),
          ),
        ),
      );
    }
    return Pressable(
      enabled: enabled,
      child: Opacity(
        opacity: onPressed == null && kind != LearnBtnKind.off ? 0.6 : 1,
        child: Material(
          color: bg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: border == null ? BorderSide.none : BorderSide(color: border),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: enabled ? AppHaptics.tap(onPressed) : null,
            child: Container(
              constraints: const BoxConstraints(minHeight: 48),
              width: double.infinity,
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: _content(fg),
            ),
          ),
        ),
      ),
    );
  }

  Widget _content(Color fg) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      if (leading != null) ...[
        Icon(leading, size: 20, color: fg),
        const SizedBox(width: 6),
      ],
      Flexible(
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: AppTheme.bodyStrong.copyWith(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: fg,
          ),
        ),
      ),
      if (trailing != null) ...[
        const SizedBox(width: 8),
        Icon(trailing, size: 18, color: fg),
      ],
    ],
  );
}

/// The darker side of a raised thing in [fill]: always darker than the face, in
/// both themes, so it reads as a shadow.
Color edgeOf(Color fill) =>
    Color.lerp(fill, Colors.black, AppTheme.isDark ? .34 : .2)!;

/// A face on an [edge] that sinks into it while a finger is on it.
class PressDown extends StatefulWidget {
  const PressDown({
    super.key,
    required this.child,
    required this.edge,
    required this.radius,
    required this.onTap,
    this.depth = 6,
    this.pressedScale = 0.98,
    this.enabled = true,
  });

  final Widget child;
  final Color edge;
  final BorderRadius radius;
  final double depth;

  /// How much smaller the face gets while it is pushed in.
  final double pressedScale;
  final bool enabled;
  final VoidCallback? onTap;

  @override
  State<PressDown> createState() => _PressDownState();
}

class _PressDownState extends State<PressDown> {
  /// A quick tap lifts the finger before the push is visible, so the face
  /// stays in for at least this long.
  static const _minHold = Duration(milliseconds: 140);

  bool _down = false;
  bool _lifted = false;
  Offset _start = Offset.zero;
  Timer? _hold;

  void _set(bool down) {
    if (mounted && _down != down) setState(() => _down = down);
  }

  void _press(PointerDownEvent event) {
    _start = event.position;
    _lifted = false;
    _hold?.cancel();
    _hold = Timer(_minHold, () {
      _hold = null;
      if (_lifted) _set(false);
    });
    _set(true);
  }

  void _lift() {
    _lifted = true;
    if (_hold == null) _set(false);
  }

  /// The finger turned into a scroll: let go at once.
  void _cancel() {
    _hold?.cancel();
    _hold = null;
    _set(false);
  }

  @override
  void dispose() {
    _hold?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final down = _down && widget.enabled;
    final depth = widget.depth;
    // In fast, back out with a little spring.
    final duration = Duration(milliseconds: down ? 60 : 220);
    final curve = down ? Curves.easeOut : Curves.easeOutBack;
    // Raw pointers, not onTapDown: inside a scroll view that one waits, and a
    // quick tap would show nothing at all.
    return Listener(
      onPointerDown: widget.enabled ? _press : null,
      onPointerMove: (event) {
        if ((event.position - _start).distance > kTouchSlop) _cancel();
      },
      onPointerUp: (_) => _lift(),
      onPointerCancel: (_) => _cancel(),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.enabled ? widget.onTap : null,
        child: Padding(
          padding: EdgeInsets.only(bottom: depth),
          child: AnimatedScale(
            scale: down ? widget.pressedScale : 1,
            duration: duration,
            curve: curve,
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: down ? 1 : 0),
              duration: duration,
              curve: curve,
              child: widget.child,
              builder: (context, t, child) => Transform.translate(
                offset: Offset(0, (depth - 1) * t),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: widget.radius,
                    boxShadow: [
                      BoxShadow(
                        color: widget.edge,
                        // The spring overshoots; the edge never turns inside out.
                        offset: Offset(0, math.max(1, depth - (depth - 1) * t)),
                      ),
                    ],
                  ),
                  child: child,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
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
      style: AppTheme.groupLabel.copyWith(
        fontSize: 11,
        color: color ?? AppTheme.tealStrong,
      ),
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
          Text(
            value,
            style: AppTheme.statNumber.copyWith(
              fontSize: big ? 34 : 21,
              color: accent ? AppTheme.tealStrong : AppTheme.ink,
            ),
          ),
          SizedBox(height: big ? 6 : 2),
          Text(
            label,
            textAlign: TextAlign.center,
            style: AppTheme.caption.copyWith(
              fontSize: big ? 13 : 12,
              color: AppTheme.inkMuted,
            ),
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

/// The soft square with an icon that heads a centred screen.
class LearnMedallion extends StatelessWidget {
  const LearnMedallion(this.icon, {super.key});

  final Widget icon;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Center(
      child: Container(
        width: 56,
        height: 56,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(16),
        ),
        child: icon,
      ),
    );
  }
}

/// Centres a column of content and lets it scroll when it does not fit, with
/// the buttons under it.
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
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight - 36),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ...children.expand((c) => [c, const SizedBox(height: 14)]),
              if (foot.isNotEmpty) const SizedBox(height: 4),
              ...foot.expand((c) => [c, const SizedBox(height: 6)]),
            ],
          ),
        ),
      ),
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
  )..repeat(reverse: true);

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
      label: 'Vragen klaarzetten',
      liveRegion: true,
      child: ExcludeSemantics(
        child: FadeTransition(
          opacity: Tween<double>(begin: 0.45, end: 1).animate(_pulse),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _block(8, radius: 99),
                const SizedBox(height: 20),
                _block(12, width: 110, radius: 6),
                const SizedBox(height: 12),
                _block(22),
                const SizedBox(height: 8),
                _block(22, width: 220),
                const SizedBox(height: 22),
                for (var i = 0; i < 4; i++) ...[
                  _block(56, radius: 14),
                  const SizedBox(height: 10),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
