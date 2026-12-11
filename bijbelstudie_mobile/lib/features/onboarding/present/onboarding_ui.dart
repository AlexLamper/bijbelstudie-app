import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../../../core/ui/pressable.dart';
import '../../../core/theme/app_theme.dart';

/// Building blocks for the onboarding (intro, login, the questions, the trial
/// screen), matching the approved Claude Design canvas of Dec 2026.

/// The website's logo green. Fixed rather than [AppTheme.logoGreen] because
/// it is used as a button fill with white text, which needs the dark green in
/// both brightness modes.
const Color onboardingGreen = Color(0xFF0D7A66);

/// App icon plus wordmark on a translucent, blurred chip - legible on any
/// photo without a solid white block.
class LogoChip extends StatelessWidget {
  const LogoChip({super.key});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          padding: const EdgeInsets.fromLTRB(6, 6, 12, 6),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.asset(
                  'assets/images/app_icon.png',
                  width: 30,
                  height: 30,
                  fit: BoxFit.cover,
                ),
              ),
              const SizedBox(width: 9),
              const Text.rich(
                TextSpan(
                  style: TextStyle(
                    fontFamily: AppTheme.displayFontName,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.4,
                    color: Color(0xFF111827),
                  ),
                  children: [
                    TextSpan(text: 'Bijbel'),
                    TextSpan(
                      text: 'Studie',
                      style: TextStyle(color: onboardingGreen),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 56px button. Primary is the green fill with a simple chevron at the right
/// edge; secondary is the white outline without one.
class OnboardingCta extends StatelessWidget {
  const OnboardingCta({
    super.key,
    required this.label,
    required this.onPressed,
    this.secondary = false,
    this.loading = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool secondary;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !loading;
    final fg = secondary ? AppTheme.ink : Colors.white;
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 160),
      opacity: enabled || loading ? 1 : 0.45,
      child: Material(
        color: secondary ? AppTheme.paperRaised : onboardingGreen,
        borderRadius: BorderRadius.circular(10),
        elevation: 0,
        shadowColor: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: enabled ? AppHaptics.tap(onPressed) : null,
          child: Container(
            height: 56,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: secondary ? Border.all(color: AppTheme.rule) : null,
              boxShadow: secondary || !enabled
                  ? null
                  : [
                      BoxShadow(
                        color: onboardingGreen.withValues(alpha: 0.45),
                        blurRadius: 24,
                        spreadRadius: -8,
                        offset: const Offset(0, 10),
                      ),
                    ],
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (loading)
                  SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2, color: fg),
                  )
                else
                  Text(
                    label,
                    style: TextStyle(
                      fontFamily: AppTheme.sansFontName,
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: fg,
                    ),
                  ),
                if (!secondary && !loading)
                  Positioned(
                    right: 16,
                    child: Icon(Icons.chevron_right_rounded, color: fg, size: 24),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Thin rounded progress bar at the top of every question.
class OnboardingProgress extends StatelessWidget {
  const OnboardingProgress({super.key, required this.value});

  final double value;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: value),
        duration: const Duration(milliseconds: 380),
        curve: Curves.easeOutCubic,
        builder: (context, v, _) => LinearProgressIndicator(
          value: v,
          minHeight: 6,
          backgroundColor: AppTheme.rule,
          color: AppTheme.teal,
        ),
      ),
    );
  }
}

/// One answer row: label and a round check on the right.
class OnboardingOption extends StatelessWidget {
  const OnboardingOption({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? AppTheme.tealTint : AppTheme.paperRaised,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: AppHaptics.select(onTap),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            constraints: const BoxConstraints(minHeight: 56),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: selected ? AppTheme.teal : AppTheme.rule,
                width: selected ? 1.5 : 1,
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontFamily: AppTheme.sansFontName,
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                      color: AppTheme.ink,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: selected ? AppTheme.teal : Colors.transparent,
                    border: selected
                        ? null
                        : Border.all(color: AppTheme.inkMuted.withValues(alpha: 0.45), width: 1.5),
                  ),
                  child: selected
                      ? const Icon(Icons.check_rounded, size: 15, color: Colors.white)
                      : null,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

TextStyle onboardingHeading({TextAlign? align}) => TextStyle(
  fontFamily: AppTheme.displayFontName,
  fontSize: 28,
  height: 1.15,
  fontWeight: FontWeight.w700,
  letterSpacing: -0.5,
  color: AppTheme.ink,
);

TextStyle get onboardingSub => TextStyle(
  fontFamily: AppTheme.sansFontName,
  fontSize: 16,
  height: 1.5,
  color: AppTheme.inkSoft,
);
