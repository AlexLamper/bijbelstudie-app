import 'dart:async';
import 'dart:io' show Platform;
import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../features/auth/present/splash_screen.dart'
    show BijbelStudieWordmark;
import '../theme/app_theme.dart';

/// The app icon over the wordmark, exactly as the native launch screens show
/// it (`LaunchImage` on iOS, `launch_logo` on Android are renders of this
/// widget). Change it and those have to be rendered again.
class StartupLogo extends StatelessWidget {
  const StartupLogo({super.key});

  static const size = Size(220, 170);

  @override
  Widget build(BuildContext context) {
    return SizedBox.fromSize(
      size: size,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: Image.asset(
              'assets/images/app_icon.png',
              width: 96,
              height: 96,
              fit: BoxFit.cover,
              gaplessPlayback: true,
            ),
          ),
          const SizedBox(height: 22),
          // The launch image cannot follow the text size setting, so neither
          // does this one: the two have to be the same picture.
          MediaQuery.withNoTextScaling(
            // Above every Material, where text falls back to Flutter's yellow
            // underlined "no style" style.
            child: const DefaultTextStyle(
              style: TextStyle(decoration: TextDecoration.none),
              child: BijbelStudieWordmark(fontSize: 26),
            ),
          ),
        ],
      ),
    );
  }
}

/// The one startup screen: the logo stands still from the native launch screen
/// on, and once the first real screen is ready underneath, the reader zooms
/// through it into the app.
///
/// The [child] is built from the first frame and keeps loading underneath; the
/// splash never blocks it and never absorbs touches. [appReady] is called by
/// the launch route when it has navigated on.
class StartupSplash extends StatefulWidget {
  const StartupSplash({super.key, required this.child, this.enabled = true});

  final Widget child;

  /// When false the child is shown as is (previews).
  final bool enabled;

  /// The logo is never on screen shorter than this, or it reads as a flicker.
  static const minimum = Duration(milliseconds: 900);

  /// Between the launch route navigating on and the zoom: the page transition
  /// of the first screen plays out unseen, instead of sliding in behind the
  /// logo.
  static const settle = Duration(milliseconds: 550);
  static const zoom = Duration(milliseconds: 620);

  /// Longer than the launch route's own watchdog. Whatever happened, the app
  /// is shown.
  static const limit = Duration(seconds: 14);

  /// Plays once per process. Survives the `MaterialApp` rebuilds that a theme
  /// switch causes (its key discards the subtree), so the splash neither
  /// restarts nor replays on a theme change or on resume.
  static final Stopwatch _clock = Stopwatch();
  static bool _finished = false;
  static final ValueNotifier<bool> _ready = ValueNotifier(false);

  /// True while the logo covers the app.
  static bool get covering => _clock.isRunning && !_finished;

  /// The first real screen is there: the logo may go.
  static void appReady() => _ready.value = true;

  /// Test hook: lets a test play the splash again.
  @visibleForTesting
  static void debugReset() {
    _clock
      ..stop()
      ..reset();
    _finished = false;
    _ready.value = false;
  }

  /// True under `flutter test`, where the splash is skipped so tests that pump
  /// the whole app are neither slowed nor broken.
  static bool get runningInTest {
    if (kIsWeb) return false;
    try {
      return Platform.environment.containsKey('FLUTTER_TEST');
    } catch (_) {
      return false;
    }
  }

  @override
  State<StartupSplash> createState() => _StartupSplashState();
}

class _StartupSplashState extends State<StartupSplash>
    with SingleTickerProviderStateMixin {
  late final AnimationController _zoom = AnimationController(
    vsync: this,
    duration: StartupSplash.zoom,
  )..addStatusListener((status) {
    if (status == AnimationStatus.completed) _finish();
  });
  Timer? _wait;
  Timer? _limit;

  bool get _active => widget.enabled && !StartupSplash._finished;

  @override
  void initState() {
    super.initState();
    if (!_active) return;
    StartupSplash._clock.start();
    StartupSplash._ready.addListener(_schedule);
    _limit = Timer(StartupSplash.limit, _start);
    if (StartupSplash._ready.value) _schedule();
  }

  @override
  void dispose() {
    StartupSplash._ready.removeListener(_schedule);
    _wait?.cancel();
    _limit?.cancel();
    _zoom.dispose();
    super.dispose();
  }

  void _schedule() {
    if (!StartupSplash._ready.value) return;
    final left = StartupSplash.minimum - StartupSplash._clock.elapsed;
    _wait?.cancel();
    _wait = Timer(
      left > StartupSplash.settle ? left : StartupSplash.settle,
      _start,
    );
  }

  void _start() {
    _limit?.cancel();
    if (mounted && _active && !_zoom.isAnimating) _zoom.forward();
  }

  void _finish() {
    StartupSplash._finished = true;
    StartupSplash._clock.stop();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    // One tree shape before, during and after, so the app under the splash
    // keeps its state when the splash goes.
    return AnimatedBuilder(
      animation: _zoom,
      builder: (context, child) {
        final t = _active ? _zoom.value : 1.0;
        final move = still ? 1.0 : Curves.easeOutCubic.transform(t);
        return Stack(
          fit: StackFit.expand,
          textDirection: TextDirection.ltr,
          children: [
            // Behind the app while it is still smaller than the screen.
            if (_active) ColoredBox(color: AppTheme.paper),
            // The app comes towards the reader from just behind the logo.
            Transform.scale(
              key: const ValueKey('startup-app'),
              scale: lerpDouble(0.9, 1, move)!,
              child: child,
            ),
            if (_active)
              IgnorePointer(
                child: ExcludeSemantics(child: _cover(t, still)),
              ),
          ],
        );
      },
      child: widget.child,
    );
  }

  Widget _cover(double t, bool still) {
    // The paper goes first, so the app is seen through the growing logo.
    final paper = 1 - const Interval(0.12, 0.7, curve: Curves.easeInOut).transform(t);
    final logo = 1 - const Interval(0.25, 0.8, curve: Curves.easeIn).transform(t);
    final scale = still ? 1.0 : 1 + 3.2 * Curves.easeInCubic.transform(t);
    return Stack(
      key: const ValueKey('startup-splash'),
      fit: StackFit.expand,
      textDirection: TextDirection.ltr,
      children: [
        ColoredBox(color: AppTheme.paper.withValues(alpha: paper)),
        Center(
          child: Opacity(
            opacity: logo,
            child: Transform.scale(scale: scale, child: const StartupLogo()),
          ),
        ),
      ],
    );
  }
}
