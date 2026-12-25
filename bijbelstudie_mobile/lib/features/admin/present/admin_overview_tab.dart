import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/skeleton.dart';
import '../domain/admin_entities.dart';
import 'admin_common.dart';
import 'admin_providers.dart';
import 'admin_subscribers.dart';
import 'admin_user_sheet.dart';

/// The overview tab - everything `/admin` renders in the browser, stacked for
/// a phone: the headline figures, the two growth charts, content counts,
/// billing health, revenue, the newest signups and the short funnel.
class AdminOverviewTab extends ConsumerWidget {
  const AdminOverviewTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(adminStatsProvider);

    return RefreshIndicator(
      color: AppTheme.teal,
      onRefresh: () async {
        ref.invalidate(adminStatsProvider);
        ref.invalidate(adminInsightsProvider(30));
        ref.invalidate(adminUsersProvider);
        ref.invalidate(adminSegmentProvider);
        await ref.read(adminStatsProvider.future);
      },
      child: stats.when(
        loading: () => ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
          children: const [
            SkeletonCard(height: 96, child: SkeletonText(lines: 2)),
            SizedBox(height: 12),
            SkeletonCard(height: 96, child: SkeletonText(lines: 2)),
            SizedBox(height: 12),
            SkeletonCard(height: 180, child: SkeletonText(lines: 4)),
            SizedBox(height: 12),
            SkeletonCard(height: 180, child: SkeletonText(lines: 4)),
          ],
        ),
        error: (error, _) => ListView(
          padding: const EdgeInsets.symmetric(vertical: 24),
          children: [
            AdminErrorState(
              error: error,
              onRetry: () => ref.invalidate(adminStatsProvider),
            ),
          ],
        ),
        data: (data) => _Overview(stats: data),
      ),
    );
  }
}

class _Overview extends ConsumerWidget {
  const _Overview({required this.stats});

  final AdminStats stats;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final users = stats.users;
    final billing = stats.billing;
    final revenue = stats.revenue;
    final content = stats.content;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      children: [
        if (stats.degraded.isNotEmpty) ...[
          _DegradedBanner(labels: stats.degraded),
          const SizedBox(height: 16),
        ],

        // Headline figures.
        AdminMetricGrid(
          tiles: [
            AdminMetricTile(
              label: 'Totaal gebruikers',
              value: adminNumber(users.total),
              delta: users.newLast7d == null
                  ? null
                  : '+${adminNumber(users.newLast7d)} deze week',
            ),
            AdminMetricTile(
              label: 'Betalende abonnees',
              value: adminNumber(users.paying),
              // Who signed up since 1 December 2026 and paid: the server
              // counts from there (lib/adminCohorts.ts on the website).
              delta: '${adminPercent(users.premiumPercent)} conversie sinds 1 dec',
            ),
            AdminMetricTile(
              label: revenue.store.configured
                  ? 'MRR (alle kanalen)'
                  : 'MRR (geschat)',
              value: adminEuro(revenue.headlineMrrEur),
              delta: '${adminEuro(revenue.headlineArrEur)} ARR',
            ),
            AdminMetricTile(
              label: 'Actieve streaks',
              value: adminNumber(users.activeStreak),
              delta:
                  '${adminNumber(users.admins)} ${users.admins == 1 ? 'beheerder' : 'beheerders'}',
            ),
          ],
        ),
        AdminSection(
          users.paying == null
              ? 'Betalende gebruikers'
              : 'Betalende gebruikers (${adminNumber(users.paying)})',
          description: 'Website (Stripe), App Store en Google Play',
        ),
        const AdminSubscriberList(segment: 'paying'),
        AdminSection(
          users.trials == null
              ? 'In proefperiode'
              : 'In proefperiode (${adminNumber(users.trials)})',
          description: (users.trialsCancelled ?? 0) > 0
              ? '${adminNumber(users.trialsCancelled)} al opgezegd en betaalt dus niet'
              : 'Betaalgegevens staan klaar, eerste betaling volgt',
        ),
        const AdminSubscriberList(segment: 'trial'),
        AdminSection(
          'Groei',
          description: 'Per dag, laatste 30 dagen',
        ),
        const _OverviewCharts(),
        AdminSection(
          'Content en gebruik',
        ),
        AdminCard.rows(
          child: Column(
            children: [
              AdminStatRow(
                label: 'Notities',
                value: adminNumber(content.notes),
              ),
              AdminStatRow(
                label: 'Notities deze week',
                value: adminNumber(content.notesLast7d),
              ),
              AdminStatRow(
                label: 'Leessessies',
                value: adminNumber(content.readingSessions),
              ),
              AdminStatRow(
                label: 'Sessies deze week',
                value: adminNumber(content.sessionsLast7d),
              ),
              AdminStatRow(
                label: 'Studiegroepen',
                value: adminNumber(content.groups),
              ),
              AdminStatRow(
                label: 'Leesplannen',
                value: adminNumber(content.plans),
                showRule: false,
              ),
            ],
          ),
        ),
        AdminSection(
          'Platforms',
          description: 'Waar accounts zijn aangemaakt en wat ze gebruiken',
        ),
        _PlatformsCard(platforms: stats.platforms, total: users.total),
        AdminSection(
          'Abonnementen',
          description: 'Wie betaalt er, en waar hapert het',
        ),
        AdminCard.rows(
          child: Column(
            children: [
              AdminStatRow(
                label: 'Stripe-abonnees',
                value: adminNumber(users.stripeSubscribers),
              ),
              AdminStatRow(
                label: 'Store-abonnees',
                value: adminNumber(users.storeSubscribers),
              ),
              AdminStatRow(
                label: 'Maandabonnementen',
                value: adminNumber(billing.monthlySubscribers),
              ),
              AdminStatRow(
                label: 'Jaarabonnementen',
                value: adminNumber(billing.annualSubscribers),
              ),
              AdminStatRow(
                label: 'Interval onbekend',
                value: adminNumber(billing.unknownInterval),
                emphasis: (billing.unknownInterval ?? 0) > 0,
              ),
              AdminStatRow(
                label: 'Gratis Pro-toegang',
                value: adminNumber(users.comped),
              ),
              AdminStatRow(
                label: 'Betaalproblemen',
                value: adminNumber(billing.withBillingIssue),
                emphasis: (billing.withBillingIssue ?? 0) > 0,
              ),
              AdminStatRow(
                label: 'Zegt op na deze periode',
                value: adminNumber(billing.cancelAtPeriodEnd),
              ),
              AdminStatRow(
                label: 'Gepauzeerd',
                value: adminNumber(billing.paused),
              ),
              AdminStatRow(
                label: 'Betaald zonder Pro',
                value: adminNumber(billing.possiblyMissedWebhooks),
                emphasis: (billing.possiblyMissedWebhooks ?? 0) > 0,
                showRule: false,
              ),
            ],
          ),
        ),
        if (billing.byStatus != null && billing.byStatus!.isNotEmpty) ...[
          const SizedBox(height: 10),
          AdminCard(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Stripe-status', style: AppTheme.bodyStrong),
                const SizedBox(height: 6),
                for (final entry in billing.byStatus!.entries.toList())
                  AdminStatRow(
                    label: _statusLabels[entry.key] ?? entry.key,
                    value: adminNumber(entry.value),
                    emphasis:
                        entry.value > 0 &&
                        const {'past_due', 'unpaid', 'incomplete'}
                            .contains(entry.key),
                    showRule: entry.key != billing.byStatus!.keys.last,
                  ),
              ],
            ),
          ),
        ],
        AdminSection(
          'Omzet',
          description: revenue.store.configured
              ? 'Stripe en RevenueCat samen, bruto vóór commissie van Apple en Google'
              : 'Afgeleid van de actieve abonnementen',
        ),
        AdminCard.rows(
          child: Column(
            children: [
              AdminStatRow(
                label: revenue.store.configured ? 'MRR (totaal)' : 'MRR',
                value: adminEuro(revenue.headlineMrrEur),
              ),
              AdminStatRow(
                label: revenue.store.configured ? 'ARR (totaal)' : 'ARR',
                value: adminEuro(revenue.headlineArrEur),
              ),
              if (revenue.store.configured) ...[
                AdminStatRow(
                  label: 'MRR via Stripe (web)',
                  value: adminEuro(revenue.mrrEur),
                ),
                AdminStatRow(
                  label: 'MRR via de apps (RevenueCat)',
                  value: adminEuro(revenue.store.mrrEur),
                ),
                AdminStatRow(
                  label: 'Omzet apps (${revenue.store.revenuePeriod ?? 'recent'})',
                  value: adminEuro(revenue.store.revenueEur),
                ),
              ],
              AdminStatRow(
                label: 'Maandprijs',
                value: adminEuro(revenue.priceEur),
              ),
              AdminStatRow(
                label: 'Jaarprijs',
                value: adminEuro(revenue.annualPriceEur),
                showRule: false,
              ),
            ],
          ),
        ),
        const _RecentSignups(),
        const AdminSection('Vandaag'),
        AdminCard.rows(
          child: Column(
            children: [
              AdminStatRow(
                label: 'Nieuwe aanmeldingen (24 uur)',
                value: adminNumber(users.newLast24h),
              ),
              AdminStatRow(
                label: 'Nieuw in 7 dagen',
                value: adminNumber(users.newLast7d),
              ),
              AdminStatRow(
                label: 'Nieuw in 30 dagen',
                value: adminNumber(users.newLast30d),
              ),
              AdminStatRow(
                label: 'Notities deze week',
                value: adminNumber(content.notesLast7d),
              ),
              AdminStatRow(
                label: 'Sessies deze week',
                value: adminNumber(content.sessionsLast7d),
                showRule: false,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Two questions kept apart: "aangemaakt op" is one platform per account and
/// adds up to the total; "actief" counts an account on every client it used in
/// 30 days, so it does not - the overlap row says by how much.
class _PlatformsCard extends StatelessWidget {
  const _PlatformsCard({required this.platforms, required this.total});

  final AdminPlatformStats platforms;
  final int? total;

  String _withShare(int? value) {
    if (value == null) return '-';
    final t = total;
    if (t == null || t == 0) return adminNumber(value);
    return '${adminNumber(value)} (${(value * 100 / t).round()}%)';
  }

  @override
  Widget build(BuildContext context) {
    final signups = platforms.signups;
    final recent = platforms.signupsLast30d;
    final active = platforms.active30d;
    String signupValue(String key) {
      final base = _withShare(signups?[key]);
      final added = recent?[key] ?? 0;
      return added > 0 ? '$base  +${adminNumber(added)}' : base;
    }

    return AdminCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Aangemaakt op', style: AppTheme.bodyStrong),
          const SizedBox(height: 6),
          AdminStatRow(label: 'iOS-app', value: signupValue('ios')),
          AdminStatRow(label: 'Android-app', value: signupValue('android')),
          AdminStatRow(label: 'Website', value: signupValue('web')),
          AdminStatRow(
            label: 'Onbekend',
            value: signupValue('unknown'),
            showRule: false,
          ),
          const SizedBox(height: 14),
          Text('Actief in 30 dagen', style: AppTheme.bodyStrong),
          const SizedBox(height: 6),
          for (final p in ClientPlatform.values)
            AdminStatRow(
              label: p == ClientPlatform.web ? 'Website' : '${p.label}-app',
              value: adminNumber(active?[p]),
            ),
          AdminStatRow(
            label: 'Op meerdere platforms',
            value: adminNumber(platforms.activeMulti),
          ),
          AdminStatRow(
            label: 'Actieve accounts',
            value: adminNumber(platforms.activeAny),
            showRule: false,
          ),
          const SizedBox(height: 4),
          Text(
            '+ is nieuw in 30 dagen. Onbekend zijn accounts van voor deze meting.',
            style: AppTheme.caption.copyWith(color: AppTheme.inkMuted),
          ),
          const SizedBox(height: 10),
        ],
      ),
    );
  }
}

/// Dutch names for the Stripe subscription statuses.
const _statusLabels = <String, String>{
  'active': 'Actief',
  'trialing': 'Proefperiode',
  'past_due': 'Betaling te laat',
  'unpaid': 'Onbetaald',
  'canceled': 'Opgezegd',
  'paused': 'Gepauzeerd',
  'incomplete': 'Niet afgerond',
  'incomplete_expired': 'Niet afgerond (verlopen)',
};

/// The two charts the website's overview shows, off the 30-day insights call.
class _OverviewCharts extends ConsumerWidget {
  const _OverviewCharts();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final insights = ref.watch(adminInsightsProvider(30));

    return insights.when(
      loading: () => const Column(
        children: [
          SkeletonCard(height: 150, child: SkeletonText(lines: 3)),
          SizedBox(height: 10),
          SkeletonCard(height: 150, child: SkeletonText(lines: 3)),
        ],
      ),
      error: (error, _) => AdminCard(
        child: Text(
          error is Exception
              ? 'Grafieken konden niet worden geladen.'
              : 'Grafieken konden niet worden geladen.',
          style: AppTheme.bodyMuted,
        ),
      ),
      data: (data) => Column(
        children: [
          AdminSeriesChart(title: 'Aanmeldingen', series: data.signups),
          AdminSeriesChart(title: 'Leessessies', series: data.readingSessions),
        ],
      ),
    );
  }
}

/// The five newest accounts, tappable straight through to the same detail
/// sheet the users tab opens.
class _RecentSignups extends ConsumerWidget {
  const _RecentSignups();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final users = ref.watch(adminUsersProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const AdminSection('Recente aanmeldingen'),
        users.when(
          loading: () => const SkeletonCard(child: SkeletonText(lines: 4)),
          error: (error, _) => AdminCard(
            child: Text(
              'Gebruikers konden niet worden geladen.',
              style: AppTheme.meta,
            ),
          ),
          data: (list) {
            if (list.isEmpty) {
              return AdminCard(
                child: Text('Nog geen gebruikers.', style: AppTheme.meta),
              );
            }
            final recent = list.take(5).toList();
            return AdminCard.rows(
              child: Column(
                children: [
                  for (final account in recent)
                    AdminAccountRow(
                      account: account,
                      trailing: adminRelative(account.createdAt),
                      showRule: account != recent.last,
                    ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}

/// The "one or more figures are unknown" banner. The website shows the same
/// list; a dash on a card means the number below is in here.
class _DegradedBanner extends StatelessWidget {
  const _DegradedBanner({required this.labels});

  final List<String> labels;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return AdminCard(
      color: AppTheme.flameTint,
      borderColor: AppTheme.flame.withValues(alpha: 0.35),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.warning_amber_outlined, size: 16, color: AppTheme.flame),
              const SizedBox(width: 8),
              Text('Niet alles kon worden gelezen', style: AppTheme.bodyStrong),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Deze cijfers staan op een streepje: ${labels.join(', ')}.',
            style: AppTheme.bodyMuted,
          ),
        ],
      ),
    );
  }
}
