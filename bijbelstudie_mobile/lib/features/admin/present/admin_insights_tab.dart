import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/skeleton.dart';
import '../domain/admin_entities.dart';
import 'admin_common.dart';
import 'admin_providers.dart';

/// The insights tab - the website's `/admin/insights` page stacked for a
/// phone: a range picker, the traffic split, every day-series as a bar chart,
/// the most-viewed pages and clicked targets, and the study funnel.
class AdminInsightsTab extends ConsumerStatefulWidget {
  const AdminInsightsTab({super.key});

  @override
  ConsumerState<AdminInsightsTab> createState() => _AdminInsightsTabState();
}

class _AdminInsightsTabState extends ConsumerState<AdminInsightsTab> {
  /// The server clamps to 7...365; these are the three the website offers.
  int _days = 30;

  @override
  Widget build(BuildContext context) {
    final insights = ref.watch(adminInsightsProvider(_days));

    return RefreshIndicator(
      color: AppTheme.teal,
      onRefresh: () async {
        ref.invalidate(adminInsightsProvider(_days));
        await ref.read(adminInsightsProvider(_days).future);
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        children: [
          _RangePicker(
            days: _days,
            onChanged: (value) => setState(() => _days = value),
          ),
          const SizedBox(height: 14),
          ...insights.when(
            loading: () => const [
              SkeletonCard(height: 120, child: SkeletonText(lines: 3)),
              SizedBox(height: 12),
              SkeletonCard(height: 180, child: SkeletonText(lines: 4)),
              SizedBox(height: 12),
              SkeletonCard(height: 180, child: SkeletonText(lines: 4)),
            ],
            error: (error, _) => [
              AdminErrorState(
                error: error,
                onRetry: () => ref.invalidate(adminInsightsProvider(_days)),
              ),
            ],
            data: (data) => _sections(data),
          ),
        ],
      ),
    );
  }

  List<Widget> _sections(AdminInsights data) {
    final study = data.study;
    return [
      AdminMetricGrid(
        tiles: [
          AdminMetricTile(
            label: 'Unieke bezoekers',
            value: adminNumber(data.traffic.uniqueVisitors),
          ),
          AdminMetricTile(
            label: 'Paginaweergaven',
            value: adminNumber(data.traffic.totalViews),
          ),
          AdminMetricTile(
            label: 'Ingelogd',
            value: adminNumber(data.traffic.loggedInViews),
          ),
          AdminMetricTile(
            label: 'Uitgelogd',
            value: adminNumber(data.traffic.loggedOutViews),
          ),
        ],
      ),

      const AdminSection('Per dag'),
      AdminSeriesChart(title: 'Aanmeldingen', series: data.signups),
      AdminSeriesChart(title: 'Paginaweergaven', series: data.pageViews),
      AdminSeriesChart(title: 'Leessessies', series: data.readingSessions),
      AdminSeriesChart(title: 'Notities', series: data.notes),
      AdminSeriesChart(title: 'Lessen afgerond', series: data.lessonsCompleted),
      AdminSeriesChart(title: 'Nieuwe abonnees', series: data.newSubscribers),
      AdminSeriesChart(title: 'Opzeggingen', series: data.cancellations),

      const AdminSection('Meest bekeken'),
      if (data.topPages.isEmpty)
        const _EmptyCard(text: 'Nog geen paginaweergaven in deze periode.')
      else
        AdminCard.rows(
          child: Column(
            children: [
              for (var i = 0; i < data.topPages.length; i++)
                AdminStatRow(
                  label: data.topPages[i].label,
                  value:
                      '${adminNumber(data.topPages[i].views)} × · '
                      '${adminNumber(data.topPages[i].visitors)} bezoekers',
                  showRule: i < data.topPages.length - 1,
                ),
            ],
          ),
        ),

      const AdminSection('Meest geklikt'),
      if (data.topClicks.isEmpty)
        const _EmptyCard(text: 'Nog geen kliks geregistreerd in deze periode.')
      else
        AdminCard.rows(
          child: Column(
            children: [
              for (var i = 0; i < data.topClicks.length; i++)
                AdminStatRow(
                  label: data.topClicks[i].target,
                  value: adminNumber(data.topClicks[i].count),
                  showRule: i < data.topClicks.length - 1,
                ),
            ],
          ),
        ),

      const AdminSection('Voortgang'),
      AdminMetricGrid(
        tiles: [
          AdminMetricTile(
            label: 'Actieve deelnames',
            value: adminNumber(study.enrollmentsActive),
          ),
          AdminMetricTile(
            label: 'Afgeronde deelnames',
            value: adminNumber(study.enrollmentsCompleted),
          ),
          AdminMetricTile(
            label: 'Actieve deelnemers',
            value: adminNumber(study.activeStudents),
          ),
          AdminMetricTile(
            label: 'Quizscore',
            // Null when nothing is graded yet - a dash, not 0%.
            value: study.quizAccuracy == null
                ? '-'
                : adminPercent(study.quizAccuracy!.toDouble()),
          ),
        ],
      ),
      const SizedBox(height: 10),
      AdminCard.rows(
        child: Column(
          children: [
            AdminStatRow(
              label: 'Totaal deelnames',
              value: adminNumber(study.enrollmentsTotal),
            ),
            AdminStatRow(
              label: 'Reflecties geschreven',
              value: adminNumber(study.reflectionsWritten),
            ),
            AdminStatRow(
              label: 'Quizpogingen',
              value: adminNumber(study.quizAttempts),
            ),
            AdminStatRow(
              label: 'Quizzen nagekeken',
              value: adminNumber(study.quizzesGraded),
              showRule: false,
            ),
          ],
        ),
      ),

      if (study.perStudy.isNotEmpty) ...[
        const AdminSection('Trechter', description: 'Per studie'),
        AdminCard.rows(
          child: Column(
            children: [
              for (var i = 0; i < study.perStudy.length; i++)
                AdminStatRow(
                  label: study.perStudy[i].title,
                  value:
                      '${adminNumber(study.perStudy[i].completed)} / '
                      '${adminNumber(study.perStudy[i].enrollments)}',
                  showRule: i < study.perStudy.length - 1,
                ),
            ],
          ),
        ),
      ],
    ];
  }
}

class _RangePicker extends StatelessWidget {
  const _RangePicker({required this.days, required this.onChanged});

  final int days;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppTheme.paperSunken,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.rule),
      ),
      child: Row(
        children: [
          for (final (i, value) in const [7, 30, 90].indexed) ...[
            if (i > 0) const SizedBox(width: 2),
            Expanded(
              child: Semantics(
                button: true,
                selected: value == days,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onChanged(value),
                  child: Container(
                    height: 32,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: value == days
                          ? AppTheme.surface
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(9),
                      boxShadow: value == days
                          ? const [
                              BoxShadow(
                                color: Color(0x1F111827),
                                blurRadius: 3,
                                offset: Offset(0, 1),
                              ),
                            ]
                          : null,
                    ),
                    child: Text(
                      '$value dagen',
                      style: AppTheme.meta.copyWith(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: value == days ? AppTheme.ink : AppTheme.inkMuted,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return AdminCard(
      child: Text(
        text,
        style: AppTheme.meta,
      ),
    );
  }
}
