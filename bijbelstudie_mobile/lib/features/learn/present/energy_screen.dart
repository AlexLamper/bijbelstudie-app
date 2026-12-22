import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/analytics/analytics.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/lucide_icon.dart';
import '../../premium/present/paywall_route.dart';
import 'learn_ui.dart';

const _perks = [
  'Onbeperkte energie',
  'Alle commentaren met achtergrond',
  'De hele grondtekst',
  'Alle kruisverwijzingen',
  '200 AI-vragen per dag in plaats van 3',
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
    return LearnCentered(
      foot: [
        LearnButton(
          label: 'Neem Pro',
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
          label: 'Morgen verder',
          kind: LearnBtnKind.text,
          onPressed: widget.onClose,
        ),
      ],
      children: [
        LearnMedallion(
          LucideIcon(LucideIcons.zap, size: 28, color: AppTheme.inkMuted),
        ),
        const LearnEyebrow('Je energie is op', center: true),
        Text(
          'Morgen is je energie weer vol',
          textAlign: TextAlign.center,
          style: AppTheme.screenTitle.copyWith(fontSize: 26, height: 1.2),
        ),
        Text(
          'Bijbellezen blijft altijd gratis, en een les die je al begonnen bent maak je gewoon af.',
          textAlign: TextAlign.center,
          style: AppTheme.bodyMuted.copyWith(height: 1.5),
        ),
        LearnCard(
          child: Column(
            children: [
              for (final perk in _perks)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      Icon(Icons.check, size: 18, color: AppTheme.tealStrong),
                      const SizedBox(width: 10),
                      Expanded(child: Text(perk, style: AppTheme.bodyStrong)),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

Future<void> showEnergyScreen(BuildContext context) {
  return Navigator.of(context, rootNavigator: true).push<void>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (context) => Scaffold(
        backgroundColor: AppTheme.surface,
        body: SafeArea(
          child: Column(
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close),
                  tooltip: 'Sluiten',
                ),
              ),
              Expanded(
                child: EnergyView(onClose: () => Navigator.of(context).pop()),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
