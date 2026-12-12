import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_widgets.dart';
import '../../../core/ui/skeleton.dart';
import '../domain/admin_entities.dart';
import 'admin_common.dart';
import 'admin_providers.dart';
import 'admin_user_sheet.dart';

/// Every account in one billing segment: `paying` or `trial`.
class AdminSubscriberList extends ConsumerWidget {
  const AdminSubscriberList({super.key, required this.segment});

  final String segment;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    AppTheme.dependOn(context);
    Widget note(String text) => AppCard(
      radius: AppTheme.radiusMd,
      child: Text(text, style: AppTheme.bodyMuted),
    );

    return ref
        .watch(adminSegmentProvider(segment))
        .when(
          loading: () => const SkeletonCard(child: SkeletonText(lines: 3)),
          error: (_, _) => note('Deze lijst kon niet worden geladen.'),
          data: (accounts) => accounts.isEmpty
              ? note(
                  segment == 'trial'
                      ? 'Niemand zit nu in een proefperiode.'
                      : 'Nog geen betalende gebruikers.',
                )
              : AppCard(
                  radius: AppTheme.radiusMd,
                  padding: EdgeInsets.zero,
                  clip: true,
                  child: Column(
                    children: [
                      for (final account in accounts)
                        AdminAccountRow(
                          account: account,
                          trailing: subscriberLabel(
                            account,
                            trial: segment == 'trial',
                          ),
                          showRule: account != accounts.last,
                        ),
                    ],
                  ),
                ),
        );
  }
}

/// "Stripe · jaar" for a payer; "App Store · tot 19 dec" for a trial.
String subscriberLabel(AdminAccount account, {required bool trial}) {
  final store = account.storePremium && (!trial || account.storeTrial);
  final channel = !store
      ? 'Stripe'
      : switch (account.storePremiumPlatform) {
          'apple' => 'App Store',
          'google' => 'Play',
          _ => 'Store',
        };
  if (!trial) {
    final interval = store
        ? account.storePremiumInterval
        : account.subscriptionInterval;
    final plan = switch (interval) {
      'weekly' => 'week',
      'monthly' => 'maand',
      'annual' => 'jaar',
      _ => null,
    };
    return plan == null ? channel : '$channel · $plan';
  }
  final end = store ? account.storePremiumExpiresAt : account.currentPeriodEnd;
  final cancelled = store ? account.storeCancelled : account.cancelAtPeriodEnd;
  return [
    channel,
    if (end != null) 'tot ${adminDate(end.toLocal())}',
    if (cancelled) 'opgezegd',
  ].join('\n');
}
