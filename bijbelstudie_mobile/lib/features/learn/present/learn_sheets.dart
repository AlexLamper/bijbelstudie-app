import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/notifications/retention_store.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/lucide_icon.dart';
import '../../dashboard/present/dashboard_providers.dart';
import '../../dashboard/present/streak_detail_sheet.dart';
import '../../dashboard/present/widgets/streak_ring.dart';
import '../data/learn_models.dart';
import '../data/learn_repository.dart';
import 'learn_ui.dart';

/// "Je leesreeks", the sheet the app already has, closing on "Verder".
Future<void> showReeksSheet(BuildContext context, WidgetRef ref) {
  final cadence = resolveStreakCadence(ref);
  final done = ref.read(retentionStoreProvider.notifier).completionsThisWeek;
  // Starts the request if nothing has yet; the sheet follows it as it lands.
  ref.read(dashboardProvider);
  return showStreakPopupSheet(
    context,
    cadence: cadence,
    completionsThisWeek: done,
    dismissLabel: 'Verder',
  );
}

const _how = <(String, String, String)>[
  (LucideIcons.play, 'Les afronden: +15 XP', 'De volgende stap gaat open'),
  (LucideIcons.brain, 'Oefenen: +10 XP', 'Vragen over de les die je net deed'),
  (
    LucideIcons.crown,
    'Tussentoets: +30 XP',
    '8 van de 10 goed om door te gaan',
  ),
  (
    LucideIcons.chest,
    'Beloning na 3 lessen',
    'Extra XP en een reeks-bevriezer',
  ),
  (LucideIcons.flame, 'Reeks', 'Minstens 1 les of ronde per dag'),
  (
    LucideIcons.refreshCw,
    'Herhalen',
    'Fouten komen terug na 1, 3, 7 en 21 dagen',
  ),
];

/// A full screen with a close button in the corner.
class _Screen extends StatelessWidget {
  const _Screen({required this.children, required this.foot});

  final List<Widget> children;
  final List<Widget> foot;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Scaffold(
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
              child: LearnCentered(foot: foot, children: children),
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> showHowSheet(BuildContext context) {
  return Navigator.of(context, rootNavigator: true).push<void>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (context) {
        AppTheme.dependOn(context);
        return Scaffold(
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
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // The title sits higher, with air under it.
                        const SizedBox(height: 4),
                        Text(
                          'Zo maak je vooruitgang',
                          style: AppTheme.screenTitle.copyWith(fontSize: 24),
                        ),
                        const SizedBox(height: 28),
                        LearnCard(
                          child: Column(
                            children: [
                              for (final (icon, title, text) in _how)
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 10,
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 34,
                                        height: 34,
                                        alignment: Alignment.center,
                                        decoration: BoxDecoration(
                                          color: AppTheme.paperSunken,
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                        ),
                                        child: LucideIcon(
                                          icon,
                                          size: 17,
                                          color: AppTheme.inkMuted,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              title,
                                              style: AppTheme.bodyStrong,
                                            ),
                                            Text(
                                              text,
                                              style: AppTheme.caption.copyWith(
                                                fontSize: 13,
                                                color: AppTheme.inkMuted,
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
                        const SizedBox(height: 16),
                        Text(
                          'Geen hartjes en geen competitie: een fout is iets om te herhalen.',
                          style: AppTheme.caption.copyWith(
                            fontSize: 13,
                            color: AppTheme.inkMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                // The button is pinned to the bottom, clear of the content.
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                  child: LearnButton(
                    label: 'Begrepen',
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

/// The reward after three lessons. True once it has been claimed.
Future<bool> showChestScreen(
  BuildContext context, {
  required LearnNode node,
  required String studyId,
}) async {
  final claimed = await Navigator.of(context, rootNavigator: true).push<bool>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => _ChestScreen(node: node, studyId: studyId),
    ),
  );
  return claimed ?? false;
}

class _ChestScreen extends ConsumerStatefulWidget {
  const _ChestScreen({required this.node, required this.studyId});

  final LearnNode node;
  final String studyId;

  @override
  ConsumerState<_ChestScreen> createState() => _ChestScreenState();
}

class _ChestScreenState extends ConsumerState<_ChestScreen> {
  bool _busy = false;
  String? _error;

  Future<void> _claim() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(learnRepositoryProvider)
          .claimChest(widget.studyId, widget.node.part);
      if (mounted) Navigator.of(context).pop(true);
    } on LearnException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return _Screen(
      foot: [
        LearnButton(label: 'Pak je beloning', onPressed: _busy ? null : _claim),
      ],
      children: [
        LearnMedallion(
          LucideIcon(LucideIcons.chest, size: 28, color: AppTheme.inkMuted),
        ),
        Text(
          'Beloning!',
          textAlign: TextAlign.center,
          style: AppTheme.screenTitle.copyWith(fontSize: 28),
        ),
        Text(
          '${widget.node.subtitle}.',
          textAlign: TextAlign.center,
          style: AppTheme.bodyMuted,
        ),
        const LearnTiles([
          LearnTile(value: '+20', label: 'extra XP'),
          LearnTile(value: '1', label: 'reeks-bevriezer', accent: true),
        ]),
        if (_error != null)
          Text(
            _error!,
            textAlign: TextAlign.center,
            style: AppTheme.caption.copyWith(color: AppTheme.destructive),
          ),
      ],
    );
  }
}
