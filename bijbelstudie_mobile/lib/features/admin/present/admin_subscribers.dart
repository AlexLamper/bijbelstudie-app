import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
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
    Widget note(String text) =>
        AdminCard(child: Text(text, style: AppTheme.meta));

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
              : AdminCard.rows(
                  child: Column(
                    children: [
                      for (final account in accounts)
                        _SubscriberRow(
                          account: account,
                          trial: segment == 'trial',
                          showRule: account != accounts.last,
                        ),
                    ],
                  ),
                ),
        );
  }
}

class _SubscriberRow extends StatelessWidget {
  const _SubscriberRow({
    required this.account,
    required this.trial,
    required this.showRule,
  });

  final AdminAccount account;
  final bool trial;
  final bool showRule;

  @override
  Widget build(BuildContext context) {
    final (label, tone) = account.hasBillingIssue
        ? ('Betaling te laat', AdminTone.bad)
        : account.needsReconcile
        ? ('Betaald zonder Pro', AdminTone.bad)
        : trial
        ? ('Proefperiode', AdminTone.teal)
        : ('Actief', AdminTone.ok);
    return AdminPersonRow(
      initial: account.initial,
      name: account.displayName,
      line: subscriberLabel(account, trial: trial),
      showRule: showRule,
      onTap: () => showAdminUserSheet(context, account),
      trailing: [AdminTag(label, tone: tone)],
    );
  }
}

/// "Website (Stripe) · per jaar" for a payer; "App Store · tot 19 dec 2026" for
/// a trial.
String subscriberLabel(AdminAccount account, {required bool trial}) {
  final store = account.storePremium && (!trial || account.storeTrial);
  final channel = !store
      ? 'Website (Stripe)'
      : switch (account.storePremiumPlatform) {
          'apple' => 'App Store',
          'google' => 'Google Play',
          _ => 'Store',
        };
  if (!trial) {
    final interval = store
        ? account.storePremiumInterval
        : account.subscriptionInterval;
    final plan = switch (interval) {
      'weekly' => 'per week',
      'monthly' => 'per maand',
      'annual' => 'per jaar',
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
  ].join(' · ');
}
