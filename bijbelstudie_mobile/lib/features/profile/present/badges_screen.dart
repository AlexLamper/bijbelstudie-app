import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_widgets.dart';
import '../../../core/ui/page_header.dart';
import '../../../core/ui/skeleton.dart';
import '../../dashboard/present/dashboard_providers.dart';
import '../domain/profile_stats.dart';
import 'profile_stats_provider.dart';
import 'profile_ui.dart';
import 'reward_art.dart';
import 'reward_celebration.dart';
import '../../../i18n/i18n.dart';

/// Every reward: the ones the reader has, as gold coins, and under them what is
/// still to be earned, grey with a padlock. A coin plays its celebration again;
/// a grey one tells how far along the reader is.
class BadgesScreen extends ConsumerWidget {
  const BadgesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    AppTheme.dependOn(context);
    final stats = ref.watch(profileStatsProvider);
    final badges = ref.watch(profileBadgesProvider);
    final earned = badges.where((badge) => badge.unlocked).length;

    return Scaffold(
      backgroundColor: AppTheme.surface,
      body: Column(
        children: [
          PageHeader(
            title: tr('profile.badges_screen.beloningen'),
            surface: true,
            hairline: true,
            topInset: MediaQuery.paddingOf(context).top,
            onBack: () => Navigator.of(context).maybePop(),
            trailing: badges.isEmpty
                ? null
                : Text(tr('profile.badges_screen.van-verdiend', {'earned': earned, 'badges': badges.length}), style: AppTheme.meta),
          ),
          Expanded(
            child: stats.when(
              loading: () => const _BadgesSkeleton(),
              error: (_, _) => ProfileLoadError(
                title: tr('profile.badges_screen.beloningen-niet-geladen'),
                // The badges are measured against `/dashboard`; that is the
                // request to repeat.
                onRetry: () => ref.invalidate(dashboardProvider),
              ),
              data: (_) => _BadgeList(badges: badges),
            ),
          ),
        ],
      ),
    );
  }
}

/// Three next to each other on a phone, more on a tablet.
int _columns(double width) => math.max(3, width ~/ 136);

const double _gapAcross = 10;
const double _gapDown = 22;

class _BadgeList extends StatelessWidget {
  const _BadgeList({required this.badges});

  final List<BadgeProgress> badges;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final earned = [for (final b in badges) if (b.unlocked) b];
    final rest = [for (final b in badges) if (!b.unlocked) b];

    return LayoutBuilder(
      builder: (context, box) {
        final columns = _columns(box.maxWidth - 40);
        return ListView(
          padding: EdgeInsets.fromLTRB(
            20,
            20,
            20,
            28 + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            SiteProgressBar(
              value: badges.isEmpty ? 0 : earned.length / badges.length,
              height: 12,
            ),
            const SizedBox(height: 20),
            _Heading(tr('profile.badges_screen.verdiend'), earned.length),
            if (earned.isEmpty)
              Text(
                tr('profile.badges_screen.nog-geen-beloning-verdiend-elke-dag'),
                style: AppTheme.body,
              ),
            ..._rows(earned, columns),
            Padding(
              padding: const EdgeInsets.only(top: 22, bottom: 18),
              child: Divider(height: 1, thickness: 1, color: AppTheme.rule),
            ),
            _Heading(tr('profile.badges_screen.nog-te-verdienen'), rest.length),
            if (rest.isEmpty)
              Text(tr('profile.badges_screen.je-hebt-ze-allemaal-nieuwe-volgen'), style: AppTheme.body),
            ..._rows(rest, columns),
          ],
        );
      },
    );
  }

  Iterable<Widget> _rows(List<BadgeProgress> list, int columns) sync* {
    for (var from = 0; from < list.length; from += columns) {
      yield Padding(
        padding: EdgeInsets.only(top: from == 0 ? 0 : _gapDown),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = from; i < from + columns; i++) ...[
              if (i > from) const SizedBox(width: _gapAcross),
              Expanded(
                child: i < list.length
                    ? _BadgeTile(badge: list[i])
                    : const SizedBox.shrink(),
              ),
            ],
          ],
        ),
      );
    }
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.title, this.count);

  final String title;
  final int count;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Text.rich(
      TextSpan(
        text: '$title  ',
        style: AppTheme.h3,
        children: [
          TextSpan(
            text: count == 1 ? tr('profile.badges_screen.1-beloning') : tr('profile.badges_screen.beloningen-2', {'count': count}),
            style: AppTheme.meta,
          ),
        ],
      ),
    ),
  );
}

class _BadgeTile extends StatelessWidget {
  const _BadgeTile({required this.badge});

  final BadgeProgress badge;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final definition = badge.definition;
    final earned = badge.unlocked;

    return Semantics(
      button: true,
      label: earned
          ? tr('profile.badges_screen.bekijk-opnieuw', {'label': definition.label})
          : tr('profile.badges_screen.nog-te-verdienen-2', {'label': definition.label, 'description': definition.description}),
      excludeSemantics: true,
      child: Pressable(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: AppHaptics.tap(
            earned
                ? () => showRewardCelebration(
                    context,
                    RewardCelebrationData.badge(definition),
                    replay: true,
                  )
                : () => showBadgeDetailSheet(context, badge),
          ),
          child: Column(
            children: [
              RewardMedal(
                art: definition.art,
                size: 84,
                artSize: 60,
                earned: earned,
              ),
              const SizedBox(height: 8),
              Text(
                definition.label,
                textAlign: TextAlign.center,
                style: AppTheme.meta.copyWith(
                  fontWeight: FontWeight.w700,
                  color: earned ? AppTheme.ink : AppTheme.inkMuted,
                ),
              ),
              Text(
                definition.description,
                textAlign: TextAlign.center,
                style: AppTheme.small,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// What a reward asks for, and how far along the reader is with it.
Future<void> showBadgeDetailSheet(BuildContext context, BadgeProgress badge) =>
    showProfileSheet<void>(
      context,
      builder: (context) {
        AppTheme.dependOn(context);
        final definition = badge.definition;
        final remaining = badge.remainingLabel;
        // The website awards these; the app has no count to show.
        final counted = definition.target > 0;
        return Column(
          children: [
            const SizedBox(height: 8),
            RewardMedal(
              art: definition.art,
              size: 112,
              artSize: 80,
              earned: badge.unlocked,
            ),
            const SizedBox(height: 14),
            Text(definition.label, textAlign: TextAlign.center, style: AppTheme.h2),
            const SizedBox(height: 4),
            Text(
              definition.description,
              textAlign: TextAlign.center,
              style: AppTheme.body,
            ),
            if (counted && !badge.unlocked) ...[
              const SizedBox(height: 18),
              SiteProgressBar(value: badge.fraction, height: 12),
              const SizedBox(height: 8),
              Row(
                children: [
                  Text(
                    tr('profile.badges_screen.van', {'badge': badge.value, 'target': definition.target}),
                    style: AppTheme.meta.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppTheme.ink,
                    ),
                  ),
                  if (remaining != null) ...[
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        remaining,
                        textAlign: TextAlign.end,
                        style: AppTheme.meta,
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ],
        );
      },
    );

class _BadgesSkeleton extends StatelessWidget {
  const _BadgesSkeleton();

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final columns = _columns(box.maxWidth - 40);
      return ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Skeleton(height: 12, radius: 999),
          const SizedBox(height: 20),
          const Align(
            alignment: Alignment.centerLeft,
            child: Skeleton(height: 18, width: 160),
          ),
          for (var row = 0; row < 3; row++)
            Padding(
              padding: EdgeInsets.only(top: row == 0 ? 14 : _gapDown),
              child: Row(
                children: [
                  for (var i = 0; i < columns; i++)
                    const Expanded(
                      child: Column(
                        children: [
                          Skeleton.circle(84),
                          SizedBox(height: 14),
                          Skeleton(height: 12, width: 72),
                          SizedBox(height: 6),
                          Skeleton(height: 10, width: 88),
                        ],
                      ),
                    ),
                ],
              ),
            ),
        ],
      );
    },
  );
}
