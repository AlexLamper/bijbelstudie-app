import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_widgets.dart';
import '../../../core/ui/skeleton.dart';
import '../domain/admin_entities.dart';
import 'admin_common.dart';
import 'admin_providers.dart';

/// The Betalingen tab - every payment that came in, newest first.
///
/// The overview tab answers "how is the product doing" with counts and an MRR
/// derived from them. This answers "wat is er betaald", which no derived
/// figure can: a renewal at an older price, a refund, a failed SEPA debit and
/// a sandbox purchase all look the same in a subscriber count.
///
/// Four things per row and nothing else: when, how much, what for, and who.
/// Same list as the website's `/beheer/betalingen` - both read
/// `lib/adminPayments.ts`.
class AdminPaymentsTab extends ConsumerWidget {
  const AdminPaymentsTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final log = ref.watch(adminPaymentsProvider);

    return RefreshIndicator(
      color: AppTheme.teal,
      onRefresh: () async {
        ref.invalidate(adminPaymentsProvider);
        await ref.read(adminPaymentsProvider.future);
      },
      child: log.when(
        loading: () => ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
          children: const [
            SkeletonCard(height: 120, child: SkeletonText(lines: 3)),
            SizedBox(height: 12),
            SkeletonCard(height: 260, child: SkeletonText(lines: 8)),
          ],
        ),
        error: (error, _) => ListView(
          padding: const EdgeInsets.symmetric(vertical: 24),
          children: [
            AdminErrorState(
              error: error,
              onRetry: () => ref.invalidate(adminPaymentsProvider),
            ),
          ],
        ),
        data: (data) => _List(log: data),
      ),
    );
  }
}

class _List extends StatefulWidget {
  const _List({required this.log});

  final AdminPaymentLog log;

  @override
  State<_List> createState() => _ListState();
}

class _ListState extends State<_List> {
  /// Null shows every channel.
  PaymentSource? _source;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final log = widget.log;
    final all = log.payments;
    final payments = _source == null
        ? all
        : all.where((p) => p.source == _source).toList(growable: false);

    // Only money that actually arrived is totalled, per currency: a refund, a
    // failed debit and a sandbox purchase are all in the list but none of
    // them is income, and one sum over the lot would be a wrong number on an
    // admin screen.
    final totals = <String, int>{};
    for (final payment in payments) {
      if (!payment.counts || payment.amountCents == null) continue;
      totals[payment.currency] =
          (totals[payment.currency] ?? 0) + payment.amountCents!;
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      children: [
        AdminCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('In deze lijst', style: AppTheme.small),
              Text(
                totals.isEmpty
                    ? 'Nog niets binnengekomen'
                    : totals.entries
                          .map((e) => _money(e.value, e.key))
                          .join(' · '),
                style: AppTheme.h1,
              ),
              Text(
                '${payments.length} betaling${payments.length == 1 ? '' : 'en'}, '
                'nieuwste eerst. Website uit Stripe; App Store en Play uit '
                'RevenueCat.',
                style: AppTheme.small,
              ),
              if (log.degraded.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  'Niet geladen: ${log.degraded.join(', ')}. De lijst is '
                  'daarom niet compleet.',
                  style: AppTheme.caption.copyWith(color: AppTheme.danger),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final (source, label) in const [
                (null, 'Alles'),
                (PaymentSource.stripe, 'Stripe (web)'),
                (PaymentSource.appStore, 'App Store'),
                (PaymentSource.playStore, 'Google Play'),
              ]) ...[
                AppFilterPill(
                  label:
                      '$label (${source == null ? all.length : all.where((p) => p.source == source).length})',
                  selected: _source == source,
                  onTap: () => setState(() => _source = source),
                ),
                const SizedBox(width: 8),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (payments.isEmpty)
          const AppEmptyState(
            icon: Icons.receipt_long_outlined,
            title: 'Nog geen betalingen',
            description:
                'Zodra er iemand betaalt, staat die betaling hier binnen enkele '
                'seconden.',
          )
        else
          AdminCard.rows(
            child: Column(
              children: [
                for (var i = 0; i < payments.length; i++) ...[
                  if (i > 0) const RuleLine(),
                  _Row(payment: payments[i]),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.payment});

  final AdminPayment payment;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final who = payment.name.isNotEmpty
        ? payment.name
        : payment.email.isNotEmpty
        ? payment.email
        : 'Onbekend';
    final amountColor = payment.counts
        ? AppTheme.positiveInk
        : payment.status == PaymentStatus.failed
        ? AppTheme.danger
        : AppTheme.inkMuted;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  who,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.body.copyWith(
                    color: AppTheme.ink,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  payment.description,
                  style: AppTheme.small,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  '${adminRelative(payment.paidAt)} · ${_sourceLabel(payment.source)}',
                  style: AppTheme.small,
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                payment.amountCents == null
                    ? '-'
                    : _money(payment.amountCents!, payment.currency),
                style: AppTheme.body.copyWith(
                  fontWeight: FontWeight.w700,
                  color: amountColor,
                ),
              ),
              if (payment.status != PaymentStatus.paid || payment.sandbox) ...[
                const SizedBox(height: 4),
                Text(
                  payment.sandbox
                      ? 'test'
                      : _statusLabel(payment.status),
                  style: AppTheme.small.copyWith(
                    color: payment.status == PaymentStatus.failed
                        ? AppTheme.danger
                        : AppTheme.inkFaint,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// `€ 89,99`, and `USD 12,99` for anything else: a store can charge in the
/// reader's own currency, and printing that with a euro sign would be a wrong
/// number rather than a formatting slip.
String _money(int cents, String currency) {
  final amount = adminEuro(cents / 100).replaceFirst('€ ', '');
  return currency == 'EUR' ? '€ $amount' : '$currency $amount';
}

String _sourceLabel(PaymentSource source) => switch (source) {
  PaymentSource.stripe => 'Website (Stripe)',
  PaymentSource.appStore => 'App Store',
  PaymentSource.playStore => 'Google Play',
  PaymentSource.store => 'App',
};

String _statusLabel(PaymentStatus status) => switch (status) {
  PaymentStatus.refunded => 'terugbetaald',
  PaymentStatus.failed => 'mislukt',
  PaymentStatus.pending => 'nog niet betaald',
  PaymentStatus.paid => '',
};
