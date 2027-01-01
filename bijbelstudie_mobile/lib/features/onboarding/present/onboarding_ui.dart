import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_button.dart';
import '../../../core/ui/pressable.dart';
import '../../learn/present/path_art/art_layout.dart';
import '../../learn/present/path_art/path_art.dart';
import '../../learn/present/path_art/path_art_view.dart';
import '../../../i18n/i18n.dart';

/// Building blocks for the onboarding (intro, login, the questions, the trial
/// screen), matching the approved Claude Design canvas of Dec 2026.

/// One of the moving drawings, [size] across. A name the app has no painter
/// for takes no room.
class LivingDrawing extends StatelessWidget {
  const LivingDrawing(this.name, {super.key, required this.size});

  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    if (!artPainters.containsKey(name)) return const SizedBox.shrink();
    return SizedBox.square(
      dimension: size,
      child: PathArtView(
        art: PlacedArt(
          name: name,
          rect: Rect.zero,
          lesson: '',
          mirrored: false,
          awake: true,
        ),
      ),
    );
  }
}

/// The large button of the questions: green with a chevron behind the word,
/// white with a grey edge for [secondary], flat grey while there is no answer.
class OnboardingCta extends StatelessWidget {
  const OnboardingCta({
    super.key,
    required this.label,
    required this.onPressed,
    this.secondary = false,
    this.loading = false,
    this.chevron = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool secondary;
  final bool loading;
  final bool chevron;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: AppButton(
        label: label,
        size: AppButtonSize.large,
        kind: onPressed == null && !loading
            ? AppButtonKind.off
            : secondary
            ? AppButtonKind.secondary
            : AppButtonKind.primary,
        loading: loading,
        trailing: secondary || !chevron ? null : Icons.chevron_right_rounded,
        onPressed: onPressed,
      ),
    );
  }
}

/// The 12 high progress bar at the top of every question.
class OnboardingProgress extends StatelessWidget {
  const OnboardingProgress({super.key, required this.value});

  final double value;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final still = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      label: tr('onboarding.onboarding_ui.voortgang'),
      value: '${(value * 100).round()}%',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(999),
        child: ColoredBox(
          color: AppTheme.rule,
          child: SizedBox(
            height: 12,
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: value),
              duration: still ? Duration.zero : const Duration(milliseconds: 380),
              curve: Curves.easeOutCubic,
              builder: (context, v, _) => FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: v.clamp(0.0, 1.0),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: AppTheme.lightTeal,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One answer: a tile with a round check on the right.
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
    AppTheme.dependOn(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: AppTile(
        selected: selected,
        onTap: () {
          AppHaptics.selection();
          onTap();
        },
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 24),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: AppTheme.body.copyWith(
                    fontSize: 14.5,
                    height: 1.5,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.ink,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              RoundCheck(selected: selected),
            ],
          ),
        ),
      ),
    );
  }
}

/// The 24 round radio of a choice.
class RoundCheck extends StatelessWidget {
  const RoundCheck({super.key, required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: selected
            ? (AppTheme.isDark ? AppTheme.tealFill : AppTheme.lightTeal)
            : Colors.transparent,
        border: selected ? null : Border.all(color: AppTheme.ruleStrong, width: 1.5),
      ),
      child: selected
          ? const Icon(Icons.check_rounded, size: 16, color: Colors.white)
          : null,
    );
  }
}

TextStyle onboardingHeading({TextAlign? align}) => TextStyle(
  fontFamily: AppTheme.displayFontName,
  fontSize: 24,
  height: 1.25,
  fontWeight: FontWeight.w700,
  letterSpacing: -0.4,
  color: AppTheme.ink,
);

TextStyle get onboardingSub => TextStyle(
  fontFamily: AppTheme.sansFontName,
  fontSize: 14.5,
  height: 1.55,
  color: AppTheme.inkSoft,
);
