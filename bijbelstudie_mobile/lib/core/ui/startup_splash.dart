import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// In-app startup animation, shown once per cold start right after the native
/// launch screen.
///
/// The icon and the wordmark fade in (icon also scales 0.92 -> 1, wordmark
/// rises 6 dp, 250 ms later), hold briefly, then the whole overlay fades away
/// to reveal the real app. The [child] is built from the first frame and keeps
/// loading underneath; the splash never blocks it and never absorbs touches.
///
/// Timeline (2000 ms): icon 0-600, wordmark 250-850, hold to 1400, overlay
/// fade-out 1400-2000. With reduced motion the logo is static for 600 ms and
/// the overlay fades out in 500 ms.
class StartupSplash extends StatefulWidget {
  const StartupSplash({super.key, required this.child, this.enabled = true});

  final Widget child;

  /// When false the child is shown as is (previews).
  final bool enabled;

  static const Duration fullDuration = Duration(milliseconds: 2000);
  static const Duration reducedDuration = Duration(milliseconds: 1100);

  /// Plays once per process. Survives the `MaterialApp` rebuilds that a theme
  /// switch causes (its key discards the subtree), so the splash neither
  /// restarts nor replays on a theme change or on resume.
  static final Stopwatch _clock = Stopwatch();
  static bool _finished = false;

  /// Test hook: lets a test play the splash again.
  @visibleForTesting
  static void debugReset() {
    _clock
      ..stop()
      ..reset();
    _finished = false;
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
  static const _curve = Cubic(0.22, 0.8, 0.3, 1);

  AnimationController? _controller;
  bool _reduced = false;

  bool get _active => widget.enabled && !StartupSplash._finished;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller != null || !_active) return;
    _reduced = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final total =
        _reduced ? StartupSplash.reducedDuration : StartupSplash.fullDuration;
    final c = AnimationController(vsync: this, duration: total);
    // Resume where an earlier instance left off (see [StartupSplash._clock]).
    final elapsed = StartupSplash._clock.isRunning
        ? StartupSplash._clock.elapsedMilliseconds
        : 0;
    if (!StartupSplash._clock.isRunning) StartupSplash._clock.start();
    c.value = (elapsed / total.inMilliseconds).clamp(0.0, 1.0);
    c.addStatusListener((s) {
      if (s == AnimationStatus.completed) {
        StartupSplash._finished = true;
        if (mounted) setState(() {});
      }
    });
    c.forward();
    _controller = c;
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Animation<double> _interval(double a, double b) => CurvedAnimation(
        parent: _controller!,
        curve: Interval(a, b, curve: _curve),
      );

  @override
  Widget build(BuildContext context) {
    final c = _controller;
    if (c == null || !_active) return widget.child;

    final Animation<double> icon;
    final Animation<double> word;
    final Animation<double> overlay;
    if (_reduced) {
      icon = const AlwaysStoppedAnimation(1);
      word = const AlwaysStoppedAnimation(1);
      overlay = _interval(600 / 1100, 1.0);
    } else {
      icon = _interval(0.0, 0.30);
      word = _interval(0.125, 0.425);
      overlay = _interval(0.70, 1.0);
    }

    return Stack(
      fit: StackFit.expand,
      textDirection: TextDirection.ltr,
      children: [
        widget.child,
        IgnorePointer(
          child: ExcludeSemantics(
            child: FadeTransition(
              opacity: ReverseAnimation(overlay),
              child: ColoredBox(
                key: const ValueKey('startup-splash'),
                color: AppTheme.paper,
                child: Align(
                  // Group centre sits slightly above the middle (415 / 844).
                  alignment: const Alignment(0, -0.016),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FadeTransition(
                        opacity: icon,
                        child: ScaleTransition(
                          scale: Tween<double>(begin: 0.92, end: 1.0)
                              .animate(icon),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(22),
                            child: Image.asset(
                              'assets/images/app_icon.png',
                              width: 96,
                              height: 96,
                              fit: BoxFit.cover,
                              gaplessPlayback: true,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                      FadeTransition(
                        opacity: word,
                        child: SlideTransition(
                          position: Tween<Offset>(
                            begin: const Offset(0, 6 / 30),
                            end: Offset.zero,
                          ).animate(word),
                          child: Text(
                            'BijbelStudie',
                            textDirection: TextDirection.ltr,
                            style: TextStyle(
                              fontFamily: AppTheme.sansFontName,
                              fontSize: 24,
                              height: 30 / 24,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.48,
                              color: AppTheme.ink,
                              decoration: TextDecoration.none,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
