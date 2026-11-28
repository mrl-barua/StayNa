import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/formats.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/async_states.dart';
import '../../../../core/widgets/list_row.dart';
import '../../../../core/widgets/skeleton.dart';
import '../../../../l10n/l10n.dart';
import '../../application/dashboard_providers.dart';
import '../../domain/dashboard_summary.dart';
import 'attention_list.dart';
import 'kpi_card.dart';
import 'occupancy_donut.dart';
import 'revenue_chart.dart';

/// The Pro analytics block atop the owner Dashboard: the collected-this-month
/// hero, overdue and occupancy tiles, a revenue trend, report links and a
/// "needs attention" list. Owns its async state so it loads and refreshes
/// independently of the subscription card below it.
class DashboardAnalyticsSection extends ConsumerWidget {
  const DashboardAnalyticsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(dashboardSummaryProvider);
    return summary.when(
      loading: () => const _AnalyticsSkeleton(),
      error: (error, _) => ErrorRetryView(
        error: error,
        onRetry: () => ref.invalidate(dashboardSummaryProvider),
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
    final overdue = summary.overdueBills.total;
    void openArrears() => context.push('/o/dashboard/arrears');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: Insets.screenH,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              HeroCard(
                label: l10n.dashboardCollectedThisMonthLabel,
                amount: formatPeso(summary.collectedThisMonth),
                footer: summary.pendingPayments.count > 0
                    ? _ReviewStrip(pending: summary.pendingPayments)
                    : null,
              ),
              Gaps.h12,
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      // Butter only while money is actually owed.
                      child: HeroCard(
                        tone:
                            overdue > 0 ? HeroTone.butter : HeroTone.surface,
                        compact: true,
                        label: l10n.dashboardOverdueBillsLabel,
                        amount: formatPeso(overdue),
                        onTap: openArrears,
                      ),
                    ),
                    Gaps.w12,
                    Expanded(
                      child: OccupancyDonut(occupancy: summary.occupancy),
                    ),
                  ],
                ),
              ),
              Gaps.h12,
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: KpiCard(
                        label: l10n.dashboardOutstandingLabel,
                        value: formatPeso(summary.outstanding),
                      ),
                    ),
                    Gaps.w12,
                    Expanded(
                      child: KpiCard(
                        label: l10n.dashboardActiveTenantsLabel,
                        value: '${summary.activeTenants}',
                      ),
                    ),
                  ],
                ),
              ),
              Gaps.h12,
              RevenueChart(series: summary.revenueSeries),
            ],
          ),
        ),
        SectionHeader(title: l10n.dashboardSectionReports),
        Padding(
          padding: Insets.screenH,
          child: AppCard(
            padding: const EdgeInsets.symmetric(vertical: Insets.sm),
            child: Column(
              children: [
                ListRow(
                  title: l10n.reportsArrearsAgingTitle,
                  chevron: true,
                  onTap: openArrears,
                ),
                ListRow(
                  title: l10n.reportsRevenueReportTitle,
                  chevron: true,
                  onTap: () => context.push('/o/dashboard/revenue'),
                ),
                ListRow(
                  title: l10n.reportsPnlTitle,
                  chevron: true,
                  onTap: () => context.push('/o/dashboard/pnl'),
                ),
              ],
            ),
          ),
        ),
        SectionHeader(title: l10n.dashboardSectionNeedsAttention),
        Padding(
          padding: Insets.screenH,
          child: AttentionList(summary: summary),
        ),
      ],
    );
  }
}

/// The strip inside the hero: how many payments wait for review, and a pill
/// that opens the review queue.
class _ReviewStrip extends StatelessWidget {
  const _ReviewStrip({required this.pending});

  final MoneyCount pending;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(
        Insets.lg,
        Insets.xs,
        Insets.xs,
        Insets.xs,
      ),
      decoration: ShapeDecoration(
        color: colors.inkRaised,
        shape: const StadiumBorder(),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              l10n.dashboardPaymentsToReviewCount('${pending.count}'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: text.labelMedium!.copyWith(color: colors.onInk),
            ),
          ),
          Gaps.w8,
          FilledButton(
            onPressed: () => context.go('/o/payments'),
            style: FilledButton.styleFrom(
              backgroundColor: colors.onInk,
              foregroundColor: colors.ink,
              minimumSize: const Size(Sizes.tap, Sizes.tap),
              padding: const EdgeInsets.symmetric(horizontal: Insets.lg),
              textStyle: text.labelMedium,
            ),
            child: Text(
              '${l10n.dashboardReviewAction} ${formatPeso(pending.total)}',
            ),
          ),
        ],
      ),
    );
  }
}

class _AnalyticsSkeleton extends StatelessWidget {
  const _AnalyticsSkeleton();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, 0),
      child: Column(
        children: [
          SkeletonBox(
            width: double.infinity,
            height: 200,
            radius: AppRadius.card,
          ),
          Gaps.h12,
          Row(
            children: [
              Expanded(child: SkeletonBox(height: 120, radius: AppRadius.card)),
              Gaps.w12,
              Expanded(child: SkeletonBox(height: 120, radius: AppRadius.card)),
            ],
          ),
        ],
      ),
    );
  }
}
