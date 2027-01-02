import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/ui/lucide_icon.dart';
import '../../../friends/present/friends_entry_providers.dart';
import '../../../friends/present/friends_providers.dart';
import '../../../../i18n/i18n.dart';

/// The vriendenkring button: a circle with a "two people" icon, a small red
/// badge with the number of new posts, or - with no number to show - a plain
/// red dot when there is a reason to go there anyway
/// ([friendsEntryDotProvider]: contacts not connected, a verzoek waiting, or
/// someone new under "Mensen die je misschien kent").
class FriendsCircleButton extends ConsumerWidget {
  const FriendsCircleButton({super.key, this.size = 44});

  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    AppTheme.dependOn(context);
    final scheme = Theme.of(context).colorScheme;
    final badge = ref.watch(friendsBadgeProvider);
    final dot = badge == 0 && ref.watch(friendsEntryDotProvider);

    return Tooltip(
      message: tr('dashboard.widgets.home_header_actions.vriendenkring'),
      child: Semantics(
        button: true,
        label: badge == 0
            ? (dot ? tr('dashboard.widgets.home_header_actions.vriendenkring-er-is-iets-nieuws') : tr('dashboard.widgets.home_header_actions.vriendenkring'))
            : badge == 1
                ? tr('dashboard.widgets.home_header_actions.vriendenkring-nieuw', {'badge': badge, 'berichten': tr('dashboard.widgets.home_header_actions.bericht')})
                : tr('dashboard.widgets.home_header_actions.vriendenkring-nieuw-meervoud', {'badge': badge, 'berichten': tr('dashboard.widgets.home_header_actions.berichten')}),
        child: SizedBox.square(
          dimension: size,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Material(
                color: Colors.transparent,
                shape: const CircleBorder(),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () => context.push('/vriendenkring'),
                  child: SizedBox.square(
                    dimension: size,
                    child: Center(
                      child: LucideIcon(LucideIcons.users, size: 24, color: AppTheme.ink),
                    ),
                  ),
                ),
              ),
              if (badge > 0)
                Positioned(
                  top: 1,
                  right: 0,
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 18),
                    height: 18,
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppTheme.destructive,
                      borderRadius: BorderRadius.circular(AppTheme.radiusPill),
                      border: Border.all(color: scheme.surface, width: 2),
                    ),
                    child: Text(
                      badge > 9 ? '9+' : '$badge',
                      style: const TextStyle(
                        fontSize: 10,
                        height: 1,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              if (dot)
                Positioned(
                  top: 0,
                  right: 0,
                  child: Container(
                    key: const ValueKey('friends-entry-dot'),
                    width: 13,
                    height: 13,
                    decoration: BoxDecoration(
                      color: AppTheme.destructive,
                      shape: BoxShape.circle,
                      border: Border.all(color: scheme.surface, width: 2),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The streak button: a pill with an orange flame and the number of days in a
/// row beside it. Orange is the flame's alone on this screen; nothing else
/// warns in colour here.
class StreakFlamePill extends StatelessWidget {
  const StreakFlamePill({
    super.key,
    required this.label,
    required this.semanticsLabel,
    this.icon = Icons.local_fire_department,
    this.dormant = false,
    this.frozen = false,
    this.height = 44,
    this.padding = 12,
    this.scale = 1,
  });

  /// "1", or "3/5" for a reader on a week goal.
  final String label;
  final String semanticsLabel;

  /// Replaced by a check for a week-goal reader: a flame would be a lie there.
  final IconData icon;

  /// Nothing going yet: the mark stays, muted, so the explainer is still a tap
  /// away and the header does not change shape.
  final bool dormant;

  /// The run is standing on a banked freeze rather than on today's reading: the
  /// same pill, a snowflake instead of the flame, in [AppTheme.frost]. Nothing
  /// else about it changes - a reader should recognise it as the same thing in
  /// another state, not wonder what new badge they earned.
  final bool frozen;

  final double height;

  /// Left and right inside the pill.
  final double padding;

  /// Grows the icon and the number along with a bigger pill.
  final double scale;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final scheme = Theme.of(context).colorScheme;
    final tint = dormant
        ? AppTheme.inkMuted
        : (frozen ? AppTheme.frost : AppTheme.flame);
    final mark = frozen && !dormant ? Icons.ac_unit : icon;

    return Semantics(
      label: semanticsLabel,
      child: Container(
        height: height,
        constraints: BoxConstraints(minWidth: height),
        padding: EdgeInsets.symmetric(horizontal: padding),
        decoration: BoxDecoration(
          color: scheme.surface,
          borderRadius: BorderRadius.circular(AppTheme.radiusPill),
          border: Border.all(color: scheme.outline),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(mark, size: 17 * scale, color: tint),
            const SizedBox(width: 4),
            Text(
              label,
              style: AppTheme.bodyStrong.copyWith(
                fontSize: 14.5 * scale,
                fontWeight: FontWeight.w700,
                height: 1,
                color: dormant ? AppTheme.inkMuted : AppTheme.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
