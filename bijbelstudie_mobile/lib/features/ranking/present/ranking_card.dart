import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_button.dart';
import '../../../core/ui/lucide_icon.dart';
import '../domain/ranking.dart';
import 'ranking_providers.dart';
import '../../../i18n/i18n.dart';

/// The ranking tile on Start. Nothing while loading, on error, or with a
/// server that does not have the ranking yet.
class RankingCard extends ConsumerWidget {
  const RankingCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    AppTheme.dependOn(context);
    final data = ref.watch(rankingProvider(RankingPeriod.all)).value;
    if (data == null) return const SizedBox.shrink();
    final me = data.me;
    final line = me == null
        ? tr('ranking.ranking_card.bekijk-wie-bovenaan-staat')
        : tr('ranking.ranking_card.je-staat-e-met-xp', {'rank': me.rank, 'xp': rankingPoints(me.xp)});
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
                Text(tr('ranking.ranking_card.ranglijst'), style: AppTheme.h3),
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
