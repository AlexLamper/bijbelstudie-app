import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_button.dart';
import '../../../core/ui/lucide_icon.dart';
import '../domain/ranking.dart';
import 'ranking_providers.dart';

/// The ranking tile on Start. Nothing while loading, on error, or with a
/// server that does not have the ranking yet.
class RankingCard extends ConsumerWidget {
  const RankingCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    AppTheme.dependOn(context);
    final data = ref.watch(rankingProvider(RankingPeriod.month)).value;
    if (data == null) return const SizedBox.shrink();
    final me = data.me;
    final line = me == null
        ? 'Bekijk wie deze maand bovenaan staat'
        : 'Je staat ${me.rank}e met ${rankingPoints(me.xp)} XP deze maand';
    return AppTile(
      onTap: () => context.push('/ranglijst'),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppTheme.paperSunken,
              borderRadius: BorderRadius.circular(12),
            ),
            child: LucideIcon(LucideIcons.trophy, size: 21, color: AppTheme.inkMuted),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Ranglijst', style: AppTheme.h3),
                Text(line, style: AppTheme.meta),
              ],
            ),
          ),
          const SizedBox(width: 12),
          LucideIcon(LucideIcons.chevronRight, size: 18, color: AppTheme.inkMuted),
        ],
      ),
    );
  }
}
