import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formats.dart';
import '../../../../core/widgets/async_states.dart';
import '../../../../core/widgets/skeleton.dart';
import '../../../../l10n/l10n.dart';
import '../../application/dashboard_providers.dart';
import '../../domain/dashboard_summary.dart';
import 'attention_list.dart';
import 'kpi_card.dart';
import 'occupancy_donut.dart';
import 'revenue_chart.dart';

/// The Pro analytics block atop the owner Dashboard: KPI cards, a revenue
/// trend, occupancy, and a "needs attention" list. Owns its async state so it
/// loads and refreshes independently of the subscription card below it.
class DashboardAnalyticsSection extends ConsumerWidget {
  const DashboardAnalyticsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(dashboardSummaryProvider);
    return summary.when(
      loading: () => const _AnalyticsSkeleton(),
      error: (error, _) => SizedBox(
        height: 240,
        child: ErrorRetryView(
          error: error,
          onRetry: () => ref.invalidate(dashboardSummaryProvider),
        ),
      ),
      data: (data) => _Analytics(summary: data),
    );
  }
}

class _Analytics extends StatelessWidget {
  const _Analytics({required this.summary});

  final DashboardSummary summary;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final hasOutstanding = summary.outstanding > 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(title: l10n.dashboardSectionThisMonth),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: KpiCard(
                  label: l10n.dashboardCollectedLabel,
                  value: formatPeso(summary.collectedThisMonth),
                  icon: Icons.trending_up,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: KpiCard(
                  label: l10n.dashboardOutstandingLabel,
                  value: formatPeso(summary.outstanding),
                  valueColor: hasOutstanding ? colors.warning : null,
                  icon: Icons.account_balance_wallet_outlined,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: RevenueChart(series: summary.revenueSeries),
        ),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: OccupancyDonut(occupancy: summary.occupancy)),
              const SizedBox(width: 12),
              Expanded(
                child: KpiCard(
                  label: l10n.dashboardActiveTenantsLabel,
                  value: '${summary.activeTenants}',
                  icon: Icons.people_outline,
                ),
              ),
            ],
          ),
        ),
        SectionHeader(title: l10n.dashboardSectionReports),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => context.push('/o/dashboard/arrears'),
                  icon: const Icon(Icons.receipt_long_outlined),
                  label: Text(l10n.reportsArrearsAgingTitle),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => context.push('/o/dashboard/revenue'),
                  icon: const Icon(Icons.trending_up),
                  label: Text(l10n.reportsRevenueReportTitle),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: OutlinedButton.icon(
            onPressed: () => context.push('/o/dashboard/pnl'),
            icon: const Icon(Icons.calculate_outlined),
            label: Text(l10n.reportsPnlTitle),
          ),
        ),
        SectionHeader(title: l10n.dashboardSectionNeedsAttention),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: AttentionList(summary: summary),
        ),
      ],
    );
  }
}

class _AnalyticsSkeleton extends StatelessWidget {
  const _AnalyticsSkeleton();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.fromLTRB(16, 24, 16, 0),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(child: SkeletonBox(height: 88, radius: 12)),
              SizedBox(width: 12),
              Expanded(child: SkeletonBox(height: 88, radius: 12)),
            ],
          ),
          SizedBox(height: 12),
          SkeletonBox(width: double.infinity, height: 200, radius: 12),
        ],
      ),
    );
  }
}
