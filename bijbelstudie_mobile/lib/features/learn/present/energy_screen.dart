import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/analytics/analytics.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/lucide_icon.dart';
import '../../premium/present/paywall_route.dart';
import 'learn_ui.dart';
import 'path_art/path_art_view.dart';
import '../../../i18n/i18n.dart';

final _perks = [
  tr('learn.energy_screen.onbeperkte-energie'),
  tr('learn.energy_screen.alle-commentaren-met-achtergrond'),
  tr('learn.energy_screen.de-hele-grondtekst'),
  tr('learn.energy_screen.alle-kruisverwijzingen'),
  tr('learn.energy_screen.200-ai-vragen-per-dag-in'),
];

/// "Je energie is op". The prices stay on the paywall itself, which reads them
/// from the store.
class EnergyView extends ConsumerStatefulWidget {
  const EnergyView({super.key, required this.onClose});

  final VoidCallback onClose;

  @override
  ConsumerState<EnergyView> createState() => _EnergyViewState();
}

class _EnergyViewState extends ConsumerState<EnergyView> {
  @override
  void initState() {
    super.initState();
    ref.read(analyticsProvider).track(AnalyticsEvents.paywallHit, {
      'surface': 'lessons',
    });
  }

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        const Align(alignment: Alignment.bottomCenter, child: _Dunes()),
        LearnCentered(
          foot: [
            LearnButton(
              label: tr('learn.energy_screen.neem-pro'),
              trailing: Icons.arrow_forward_rounded,
              onPressed: () {
                ref.read(analyticsProvider).track(
                  AnalyticsEvents.paywallCtaClicked,
                  {'surface': 'lessons'},
                );
                openPaywall(context, gate: PaywallGate.lessons);
              },
            ),
            LearnButton(
              label: tr('learn.energy_screen.morgen-verder'),
              kind: LearnBtnKind.text,
              size: AppButtonSize.medium,
              onPressed: widget.onClose,
            ),
            const SizedBox(height: 6),
          ],
          children: [
            LearnReveal.rise(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Center(
                    child: ArtPicture(
                      'bolt',
                      size: 112,
                      ground: false,
                      awake: false,
                    ),
                  ),
                  const SizedBox(height: 10),
                  LearnEyebrow(tr('learn.energy_screen.je-energie-is-op'), center: true),
                  const SizedBox(height: 4),
                  Text(
                    tr('learn.energy_screen.morgen-is-je-energie-weer-vol'),
                    textAlign: TextAlign.center,
                    style: AppTheme.h1,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    tr('learn.energy_screen.bijbellezen-blijft-altijd-gratis-en-een'),
                    textAlign: TextAlign.center,
                    style: AppTheme.body,
                  ),
                  const SizedBox(height: 20),
                  LearnCard(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                    child: Column(
                      children: [
                        for (final perk in _perks)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 7),
                            child: Row(
                              children: [
                                LucideIcon(
                                  LucideIcons.check,
                                  size: 18,
                                  color: AppTheme.tealStrong,
                                  strokeWidth: 2.6,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    perk,
                                    style: AppTheme.body.copyWith(
                                      fontWeight: FontWeight.w600,
                                      color: AppTheme.ink,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Two low dunes at the foot of the screen, as behind the path.
class _Dunes extends StatelessWidget {
  const _Dunes();

  @override
  Widget build(BuildContext context) => const IgnorePointer(
    child: CustomPaint(
      size: Size(double.infinity, 130),
      painter: _DunesPainter(),
    ),
  );
}

class _DunesPainter extends CustomPainter {
  const _DunesPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 390, 1);
    void dune(double alpha, double top, void Function(Path p) crest) {
      final p = Path()..moveTo(0, top);
      crest(p);
      p
        // On under the home indicator.
        ..lineTo(390, 180)
        ..lineTo(0, 180)
        ..close();
      canvas.drawPath(
        p,
        Paint()..color = AppTheme.straw.withValues(alpha: alpha),
      );
    }

    dune(
      .12,
      34,
      (p) => p
        ..cubicTo(70, 6, 150, 50, 230, 30)
        ..cubicTo(310, 10, 340, 10, 390, 32),
    );
    dune(
      .18,
      82,
      (p) => p
        ..cubicTo(80, 56, 150, 96, 240, 74)
        ..cubicTo(330, 52, 350, 62, 390, 84),
    );
  }

  @override
  bool shouldRepaint(_DunesPainter old) => false;
}

Future<void> showEnergyScreen(BuildContext context) => Navigator.of(
  context,
  rootNavigator: true,
).push<void>(
  learnLayer(
    (context) => LearnLayer(
      child: EnergyView(onClose: () => Navigator.of(context).pop()),
    ),
  ),
);
