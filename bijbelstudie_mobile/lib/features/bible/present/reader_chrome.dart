import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../onboarding/present/tour_controller.dart';

/// Whether the app chrome around the reader - its own top bar and the shell's
/// bottom tab bar - is currently shown.
///
/// The reader owns the *decision* (it is the only screen that watches the
/// scroll direction) but the tab bar is built by `MainScaffold`, which sits
/// above every tab. A provider is the only place both can meet.
///
/// Contract: default `true`; the reader flips it while the chapter is scrolled
/// and restores it when it is left. `MainScaffold` additionally ignores this
/// value outside `/read`, so no other screen can ever be stranded without a
/// tab bar even if a reset were missed.
class ReaderChromeVisibility extends Notifier<bool> {
  /// The guided tour points at the reader's top bar and at the tab bar, so the
  /// chrome is pinned while it runs. Opening a chapter restores the saved
  /// scroll offset with a jump the reader reads as scrolling down, which used
  /// to slide both bars away and leave the tour spotlighting empty space.
  /// Watching the tour also resets the chrome to shown when it starts or ends.
  @override
  bool build() {
    ref.watch(tourControllerProvider.select((tour) => tour.active));
    return true;
  }

  void setVisible(bool visible) {
    if (!visible && ref.read(tourControllerProvider).active) return;
    if (state == visible) return;
    // A list can come to rest while it is being laid out, when nothing may be
    // rebuilt.
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (ref.mounted) setVisible(visible);
      });
      return;
    }
    state = visible;
  }

  void show() => setVisible(true);

  void hide() => setVisible(false);
}

final readerChromeVisibleProvider = NotifierProvider<ReaderChromeVisibility, bool>(
  ReaderChromeVisibility.new,
);

/// The same for the Studie half of `/studie`: whether its title row is at full
/// height and the commentary's source and verse pickers are shown. Apart from
/// [readerChromeVisibleProvider], so each half keeps its own state.
final materialsChromeVisibleProvider = NotifierProvider<ReaderChromeVisibility, bool>(
  ReaderChromeVisibility.new,
);

/// Turns the scrolling of one list into "show" (true), "hide" (false) or "leave
/// it" (null) for the bars around it: down hides them, up brings them back, and
/// they always return at either end.
class ChromeScrollTracker {
  ChromeScrollTracker({this.dragsOnly = false});

  /// Ignore scrolling the reader did not start with a finger, such as the jump
  /// to a verse.
  final bool dragsOnly;

  /// Scrolled distance in one direction since the last change. The bars only
  /// move once it passes [_deadzone], so a few pixels of jitter, a bounce, or a
  /// fingertip wobble cannot flicker them.
  double _accum = 0;
  bool _dragged = false;
  static const double _deadzone = 28;

  /// Below this the content is barely taller than the screen and hiding the
  /// bars would only cost the reader their navigation.
  static const double _minExtent = 160;

  void reset() => _accum = 0;

  bool? read(ScrollNotification notification) {
    final next = _read(notification);
    if (next != null) _accum = 0;
    return next;
  }

  bool? _read(ScrollNotification notification) {
    if (notification.depth != 0) return null;
    final metrics = notification.metrics;
    if (metrics.axis != Axis.vertical) return null;

    if (notification is ScrollStartNotification) {
      _dragged = notification.dragDetails != null;
      return null;
    }

    if (notification is ScrollEndNotification) {
      // Resting at either end always shows the bars: there is nothing left to
      // read into, and the user needs a way onward.
      return metrics.pixels <= metrics.minScrollExtent + 4 ||
              metrics.pixels >= metrics.maxScrollExtent - 4
          ? true
          : null;
    }

    if (notification is! ScrollUpdateNotification) return null;
    if (metrics.maxScrollExtent < _minExtent) return true;
    // At the very top, or bouncing past either end: never a deliberate move.
    if (metrics.pixels <= metrics.minScrollExtent + 4) return true;
    if (metrics.pixels > metrics.maxScrollExtent) return null;
    if (dragsOnly && !_dragged) return null;

    final delta = notification.scrollDelta ?? 0;
    if (delta == 0) return null;
    // A change of direction starts the deadzone over.
    if (delta.isNegative != _accum.isNegative) _accum = 0;
    _accum += delta;

    if (_accum > _deadzone) return false;
    if (_accum < -_deadzone) return true;
    return null;
  }
}

/// How tall the reader's bottom chapter pager (Vorige / Volgende) is right
/// now, including the bottom inset it takes over when the tab bar slides away.
///
/// The background-music pill floats a fixed distance above the pager, and is
/// built by `MainScaffold`, which cannot see the reader's layout - so the
/// reader measures it ([ReaderPagerMeasure]) and publishes it here.
class ReaderPagerHeight extends Notifier<double> {
  @override
  double build() => 58;

  void set(double height) {
    if (state != height) state = height;
  }
}

final readerPagerHeightProvider = NotifierProvider<ReaderPagerHeight, double>(
  ReaderPagerHeight.new,
);

/// Reports [child]'s height after every layout that changes it, one frame
/// late (a provider cannot change during layout).
class ReaderPagerMeasure extends SingleChildRenderObjectWidget {
  const ReaderPagerMeasure({super.key, required this.onHeight, super.child});

  final ValueChanged<double> onHeight;

  @override
  RenderObject createRenderObject(BuildContext context) => RenderReaderPagerMeasure(onHeight);

  @override
  void updateRenderObject(BuildContext context, RenderReaderPagerMeasure renderObject) {
    renderObject.onHeight = onHeight;
  }
}

class RenderReaderPagerMeasure extends RenderProxyBox {
  RenderReaderPagerMeasure(this.onHeight);

  ValueChanged<double> onHeight;
  double? _reported;

  @override
  void performLayout() {
    super.performLayout();
    final height = size.height;
    if (height == _reported) return;
    _reported = height;
    WidgetsBinding.instance.addPostFrameCallback((_) => onHeight(height));
  }
}

/// Slides a bar out along its own axis and collapses the space it held, in one
/// motion, so the content next to it moves in step instead of jumping.
///
/// [axisAlignment] is -1 for a bar pinned to the top (it slides up out of view)
/// and 1 for a bar pinned to the bottom.
///
/// Falls back to an instant toggle when the platform asks for reduced motion.
class ReaderChromeReveal extends StatefulWidget {
  const ReaderChromeReveal({
    super.key,
    required this.visible,
    required this.axisAlignment,
    required this.child,
  });

  final bool visible;
  final double axisAlignment;
  final Widget child;

  static const Duration duration = Duration(milliseconds: 220);

  @override
  State<ReaderChromeReveal> createState() => _ReaderChromeRevealState();
}

class _ReaderChromeRevealState extends State<ReaderChromeReveal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: ReaderChromeReveal.duration,
    value: widget.visible ? 1 : 0,
  );

  late final Animation<double> _curve = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeOutCubic,
    reverseCurve: Curves.easeInCubic,
  );

  bool get _reducedMotion => MediaQuery.maybeOf(context)?.disableAnimations ?? false;

  @override
  void didUpdateWidget(covariant ReaderChromeReveal oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.visible == widget.visible) return;

    if (_reducedMotion) {
      _controller.value = widget.visible ? 1 : 0;
    } else if (widget.visible) {
      _controller.forward();
    } else {
      _controller.reverse();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Position and opacity move together, on the same curve, so the bar
    // reads as floating away rather than shrinking or snapping: it slides
    // off along its own axis while it fades, and the space it held
    // collapses in the same motion so the content next to it glides into
    // place instead of jumping once the bar is gone.
    final offset = widget.axisAlignment < 0
        ? Tween<Offset>(begin: const Offset(0, -1), end: Offset.zero)
        : Tween<Offset>(begin: const Offset(0, 1), end: Offset.zero);
    return ClipRect(
      child: SizeTransition(
        sizeFactor: _curve,
        axisAlignment: widget.axisAlignment,
        child: SlideTransition(
          position: offset.animate(_curve),
          child: FadeTransition(opacity: _curve, child: widget.child),
        ),
      ),
    );
  }
}
