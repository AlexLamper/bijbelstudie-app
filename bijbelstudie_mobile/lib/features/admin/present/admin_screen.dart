import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_widgets.dart';
import '../../../core/ui/lucide_icon.dart';
import 'admin_insights_tab.dart';
import 'admin_overview_tab.dart';
import 'admin_payments_tab.dart';
import 'admin_providers.dart';
import 'admin_users_tab.dart';

/// The beheer screen: the website's `/admin` overview, `/admin/insights`,
/// `/admin/users` and the payment log as four tabs.
///
/// [isAdminProvider] only decides whether this screen is *shown*. Every call it
/// makes hits `/api/v1/admin/*`, which re-reads the account server-side and
/// answers 403 to anyone else - so reaching this route without the rights
/// yields empty error states, never data.
class AdminScreen extends ConsumerWidget {
  const AdminScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    AppTheme.dependOn(context);
    final isAdmin = ref.watch(isAdminProvider);

    if (!isAdmin) {
      return Scaffold(
        backgroundColor: AppTheme.paper,
        body: SafeArea(
          child: Column(
            children: const [
              _Header(),
              Expanded(
                child: AppEmptyState(
                  icon: Icons.lock_outline,
                  title: 'Geen toegang',
                  description: 'Dit account heeft geen beheerdersrechten.',
                ),
              ),
            ],
          ),
        ),
      );
    }

    TextStyle tab(FontWeight weight) => TextStyle(
      fontFamily: AppTheme.sansFontName,
      fontSize: 13,
      fontWeight: weight,
    );

    return DefaultTabController(
      length: 4,
      child: Scaffold(
        backgroundColor: AppTheme.surface,
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              const _Header(),
              Container(
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: AppTheme.rule)),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: TabBar(
                  labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                  labelColor: AppTheme.tealStrong,
                  unselectedLabelColor: AppTheme.inkMuted,
                  labelStyle: tab(FontWeight.w700),
                  unselectedLabelStyle: tab(FontWeight.w600),
                  dividerHeight: 0,
                  indicatorSize: TabBarIndicatorSize.tab,
                  indicator: UnderlineTabIndicator(
                    borderSide: BorderSide(color: AppTheme.teal, width: 3),
                  ),
                  tabs: const [
                    Tab(text: 'Overzicht', height: 42),
                    Tab(text: 'Betalingen', height: 42),
                    Tab(text: 'Inzichten', height: 42),
                    Tab(text: 'Gebruikers', height: 42),
                  ],
                ),
              ),
              Expanded(
                child: Material(
                  color: AppTheme.paper,
                  child: const TabBarView(
                    children: [
                      AdminOverviewTab(),
                      AdminPaymentsTab(),
                      AdminInsightsTab(),
                      AdminUsersTab(),
                    ],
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

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return SizedBox(
      height: 62,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 14, 12, 8),
        child: Row(
          children: [
            IconButton(
              tooltip: 'Terug',
              onPressed: () => Navigator.of(context).maybePop(),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints.tightFor(width: 40, height: 40),
              style: IconButton.styleFrom(
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              icon: LucideIcon(
                LucideIcons.chevronLeft,
                size: 25,
                color: AppTheme.inkMuted,
              ),
            ),
            const SizedBox(width: 2),
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  'Beheer',
                  maxLines: 1,
                  style: AppTheme.h1.copyWith(fontSize: 22, height: 1.2),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
