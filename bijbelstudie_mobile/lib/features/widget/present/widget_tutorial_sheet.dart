import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../onboarding/present/onboarding_ui.dart';
import '../data/widget_tutorial_pip.dart' show widgetTutorialAnimation;
import '../../../i18n/i18n.dart';

List<String> get _steps => defaultTargetPlatform == TargetPlatform.iOS
    ? [
        tr('widget.widget_tutorial_sheet.houd-een-lege-plek-op-je'),
        tr('widget.widget_tutorial_sheet.tik-linksboven-op-wijzig-en-dan'),
        tr('widget.widget_tutorial_sheet.zoek-naar-bijbelstudie-en-kies-een'),
        tr('widget.widget_tutorial_sheet.tik-op-voeg-widget-toe'),
      ]
    : [
        tr('widget.widget_tutorial_sheet.houd-een-lege-plek-op-je-2'),
        tr('widget.widget_tutorial_sheet.tik-op-widgets'),
        tr('widget.widget_tutorial_sheet.zoek-naar-bijbelstudie'),
        tr('widget.widget_tutorial_sheet.houd-de-widget-vast-en-sleep'),
      ];

/// The in-app tutorial: the clip on a loop with the steps written under it.
/// Shown where the widget cannot be pinned (Android launchers without pin
/// support) or Picture-in-Picture is not possible (iOS).
Future<void> showWidgetTutorialSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppTheme.paperRaised,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (context) => const _WidgetTutorialSheet(),
  );
}

class _WidgetTutorialSheet extends StatelessWidget {
  const _WidgetTutorialSheet();

  @override
  Widget build(BuildContext context) {
    final steps = _steps;
    final videoHeight = (MediaQuery.sizeOf(context).height * 0.42).clamp(220.0, 420.0);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(tr('widget.widget_tutorial_sheet.zo-zet-je-de-widget-op'), style: onboardingHeading()),
          const SizedBox(height: 16),
          Center(
            child: SizedBox(
              height: videoHeight,
              child: const WidgetTutorialVideo(),
            ),
          ),
          const SizedBox(height: 20),
          for (var i = 0; i < steps.length; i++) ...[
            _Step(number: i + 1, text: steps[i]),
            const SizedBox(height: 12),
          ],
          const SizedBox(height: 8),
          OnboardingCta(label: tr('widget.widget_tutorial_sheet.begrepen'), onPressed: () => Navigator.of(context).pop()),
        ],
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.number, required this.text});

  final int number;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 28,
          height: 28,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: AppTheme.tealTint, shape: BoxShape.circle),
          child: Text(
            '$number',
            style: TextStyle(
              fontFamily: AppTheme.sansFontName,
              fontWeight: FontWeight.w700,
              color: AppTheme.tealStrong,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(child: Text(text, style: onboardingSub)),
      ],
    );
  }
}

/// The tutorial animation for this platform, on a loop (an animated WebP
/// loops by itself), in a 9:16 frame with rounded corners.
class WidgetTutorialVideo extends StatelessWidget {
  const WidgetTutorialVideo({super.key});

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 9 / 16,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppTheme.rule),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(17),
          child: ColoredBox(
            color: AppTheme.paperSunken,
            child: Image.asset(
              widgetTutorialAnimation,
              fit: BoxFit.cover,
              gaplessPlayback: true,
              semanticLabel: tr('widget.widget_tutorial_sheet.animatie-zo-zet-je-de-widget'),
              // The steps under it still say everything.
              errorBuilder: (context, error, stack) => const SizedBox.shrink(),
            ),
          ),
        ),
      ),
    );
  }
}

/// iOS, once the tutorial floats in Picture-in-Picture: the app cannot send
/// itself to the home screen, so this asks the reader to go there. Closes on
/// its own when they come back to the app. True when the reader asked for the
/// steps in the app instead.
Future<bool> showWidgetPipHint(BuildContext context) async {
  final showHere = await showModalBottomSheet<bool>(
    context: context,
    backgroundColor: AppTheme.paperRaised,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (context) => const _WidgetPipHint(),
  );
  return showHere ?? false;
}

class _WidgetPipHint extends StatefulWidget {
  const _WidgetPipHint();

  @override
  State<_WidgetPipHint> createState() => _WidgetPipHintState();
}

class _WidgetPipHintState extends State<_WidgetPipHint> {
  AppLifecycleListener? _lifecycle;
  bool _wentAway = false;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onHide: () => _wentAway = true,
      onResume: () {
        if (_wentAway && mounted) Navigator.of(context).maybePop();
      },
    );
  }

  @override
  void dispose() {
    _lifecycle?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(tr('widget.widget_tutorial_sheet.ga-naar-je-beginscherm'), style: onboardingHeading()),
            const SizedBox(height: 12),
            Text(
              tr('widget.widget_tutorial_sheet.de-uitleg-blijft-in-een-klein'),
              style: onboardingSub,
            ),
            const SizedBox(height: 24),
            OnboardingCta(label: tr('widget.widget_tutorial_sheet.begrepen'), onPressed: () => Navigator.of(context).pop()),
            const SizedBox(height: 12),
            OnboardingCta(
              label: tr('widget.widget_tutorial_sheet.toon-de-uitleg-hier'),
              secondary: true,
              onPressed: () => Navigator.of(context).pop(true),
            ),
          ],
        ),
      ),
    );
  }
}
