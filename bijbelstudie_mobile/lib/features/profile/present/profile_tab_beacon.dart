import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/preview_config.dart';
import '../../../core/ui/profile_tab_registry.dart';
import 'reward_celebration.dart';

const _teal = Color(0xFF2DB4A6);
const _orange = Color(0xFFFB923C);

/// Wraps the Profiel tab icon in the bottom bar.
///
/// - Exposes the icon's screen position to the reward celebration, so the
///   medal can fly into it.
/// - Plays the "expects" swell and the "gulp" (scale pulse + one ripple) when
///   the medal arrives ([profileTabFxProvider]).
/// - Shows the orange dot while [profileTabUnreadProvider] is set, and clears
///   it as soon as the Profiel tab is the active one.
class ProfileTabBeacon extends ConsumerStatefulWidget {
  const ProfileTabBeacon({super.key, required this.active, required this.child});

  /// Whether Profiel is the selected tab.
  final bool active;
  final Widget child;

  @override
  ConsumerState<ProfileTabBeacon> createState() => _ProfileTabBeaconState();
}

class _ProfileTabBeaconState extends ConsumerState<ProfileTabBeacon>
    with TickerProviderStateMixin {
  final GlobalKey _iconKey = GlobalKey(debugLabel: 'profileTabIcon');

  late final AnimationController _expect = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 300),
  );
  late final AnimationController _gulp = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 600),
  );
  late final AnimationController _ripple = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  );
  // 300 ms of delay, then the 450 ms pop.
  late final AnimationController _dot = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 750),
  );

  /// True once the dot arrived by animation; until then (a dot restored
  /// without a flight, reduced motion) it simply shows.
  bool _dotAnimated = false;

  static final _gulpScale = TweenSequence<double>([
    TweenSequenceItem(tween: Tween(begin: 1.18, end: 1.36), weight: 30),
    TweenSequenceItem(tween: Tween(begin: 1.36, end: 0.90), weight: 25),
    TweenSequenceItem(tween: Tween(begin: 0.90, end: 1.05), weight: 23),
    TweenSequenceItem(tween: Tween(begin: 1.05, end: 1.0), weight: 22),
  ]);

  @override
  void initState() {
    super.initState();
    ProfileTabRegistry.attach(_iconKey, _isVisible);
    _clearIfActive();
    // Design preview: `--dart-define=PREVIEW=true --dart-define=PREVIEW_REWARD=true`
    // plays the celebration once on the first frame of the tab bar.
    if (PreviewConfig.enabled && kPreviewReward) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) showRewardCelebrationPreview(context);
      });
    }
  }

  bool _isVisible() {
    if (!mounted) return false;
    return ModalRoute.of(context)?.isCurrent ?? true;
  }

  @override
  void didUpdateWidget(ProfileTabBeacon old) {
    super.didUpdateWidget(old);
    _clearIfActive();
  }

  void _clearIfActive() {
    if (!widget.active) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !widget.active) return;
      if (ref.read(profileTabUnreadProvider)) {
        ref.read(profileTabUnreadProvider.notifier).set(false);
      }
    });
  }

  @override
  void dispose() {
    ProfileTabRegistry.detach(_iconKey);
    _expect.dispose();
    _gulp.dispose();
    _ripple.dispose();
    _dot.dispose();
    super.dispose();
  }

  void _onFx(ProfileTabFx fx) {
    switch (fx.phase) {
      case ProfileTabFxPhase.idle:
        break;
      case ProfileTabFxPhase.expect:
        _expect.forward(from: 0);
      case ProfileTabFxPhase.gulp:
        _dotAnimated = true;
        _expect.value = 1;
        _gulp.forward(from: 0).whenComplete(() {
          if (mounted) _expect.value = 0;
        });
        _ripple.forward(from: 0);
        _dot.forward(from: 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(profileTabFxProvider, (_, next) => _onFx(next));
    final unread = ref.watch(profileTabUnreadProvider);
    if (!unread) _dotAnimated = false;

    return AnimatedBuilder(
      animation: Listenable.merge([_expect, _gulp, _ripple, _dot]),
      builder: (context, _) {
        final expectV = Curves.easeOut.transform(_expect.value);
        final expectT = expectV;
        double scale = 1 + 0.18 * expectV;
        if (_gulp.isAnimating) {
          scale = _gulpScale.transform(
            const Cubic(.3, .7, .4, 1).transform(_gulp.value),
          );
        }
        final rippleT = Curves.easeOut.transform(_ripple.value);
        final showRipple = _ripple.isAnimating;
        final dotScale = !_dotAnimated
            ? 1.0
            : const Interval(0.4, 1, curve: Cubic(.3, 1.5, .5, 1))
                  .transform(_dot.value)
                  .clamp(0.0, 1.5);

        return Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            if (showRipple)
              Positioned.fill(
                left: -5,
                top: -5,
                right: -5,
                bottom: -5,
                child: IgnorePointer(
                  child: Opacity(
                    opacity: (0.9 * (1 - rippleT)).clamp(0.0, 1.0),
                    child: Transform.scale(
                      scale: 0.6 + 1.6 * rippleT,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: _teal, width: 2),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            Transform.scale(
              scale: scale,
              child: DecoratedBox(
                position: DecorationPosition.foreground,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: expectT > 0 && !_gulp.isAnimating
                      ? Border.all(
                          color: _teal.withValues(alpha: 0.5 * expectT),
                          width: 2,
                        )
                      : null,
                ),
                child: KeyedSubtree(key: _iconKey, child: widget.child),
              ),
            ),
            if (unread && dotScale > 0)
              Positioned(
                right: -4,
                top: -3,
                child: IgnorePointer(
                  child: Transform.scale(
                    scale: dotScale,
                    child: Container(
                      key: const ValueKey('profileTabDot'),
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: _orange,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Theme.of(context).colorScheme.surface,
                          width: 2,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
