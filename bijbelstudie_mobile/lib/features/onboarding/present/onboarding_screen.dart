import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../auth/present/auth_controller.dart';
import '../data/onboarding_storage.dart';
import 'onboarding_ui.dart';

/// The intro: one calm screen instead of the old three pages (Alex, Dec 2026).
/// A nature photo, the logo, one promise, and "Ga verder". The text and the
/// button fade in on open.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _fade = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..forward();

  bool _leaving = false;

  @override
  void dispose() {
    _fade.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    if (_leaving) return;
    _leaving = true;
    // Persist the seen-flag so the intro never reappears on later launches.
    await ref.read(onboardingStorageProvider).markSeen();

    final token = await ref.read(authStorageProvider).getToken();
    final hasSession = token != null && token.isNotEmpty;
    if (mounted) context.go(hasSession ? '/dashboard' : '/login');
  }

  /// Text first, the button half a second later - the canvas's `.fade` and
  /// `.fade2`.
  Widget _fadeIn(Widget child, {required double start}) {
    final curve = CurvedAnimation(
      parent: _fade,
      curve: Interval(start, start + 0.64, curve: Curves.easeOut),
    );
    return FadeTransition(
      opacity: curve,
      child: SlideTransition(
        position: Tween(begin: const Offset(0, 0.04), end: Offset.zero).animate(curve),
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const shadow = [Shadow(color: Color(0x59000000), blurRadius: 3, offset: Offset(0, 1))];
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: const Color(0xFF2B3A40),
        body: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset('assets/images/daytext/266.jpg', fit: BoxFit.cover),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x4D000000), Color(0x61000000), Color(0x9E000000)],
                ),
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Align(alignment: Alignment.centerLeft, child: LogoChip()),
                    Expanded(
                      child: Center(
                        child: _fadeIn(
                          start: 0,
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 4),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'Begrijp wat je leest.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: 36,
                                    height: 1.12,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -0.8,
                                    color: Colors.white,
                                    shadows: shadow,
                                  ),
                                ),
                                SizedBox(height: 12),
                                Text(
                                  'Uitleg, context en de grondtekst naast elk bijbelhoofdstuk.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: 17,
                                    height: 1.5,
                                    color: Color(0xE6FFFFFF),
                                    shadows: shadow,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    _fadeIn(
                      start: 0.36,
                      OnboardingCta(label: 'Ga verder', onPressed: _finish),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
