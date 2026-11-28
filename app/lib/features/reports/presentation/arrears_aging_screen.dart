import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/file_share.dart';
import '../../../core/utils/formats.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_controls.dart';
import '../../../core/widgets/async_states.dart';
import '../../../core/widgets/list_row.dart';
import '../../../core/widgets/pill_nav_bar.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../l10n/l10n.dart';
import '../application/reports_providers.dart';
import '../data/reports_repository.dart';
import '../domain/models.dart';

List<double> _row(BucketTotals b) => [b.b1_30, b.b31_60, b.b61_90, b.b90];

class ArrearsAgingScreen extends ConsumerWidget {
  const ArrearsAgingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final report = ref.watch(arrearsReportProvider);
    final canExport = report.valueOrNull?.isEmpty == false;
    return Scaffold(
      appBar: AppTopBar(
        title: l10n.reportsArrearsAgingTitle,
        actions: [
          Center(
            child: AppButton(
              kind: AppButtonKind.plain,
              label: l10n.reportsExportTooltip,
              onPressed:
                  canExport ? () => _showExportSheet(context, ref) : null,
            ),
          ),
        ],
      ),
      body: report.when(
        loading: () => const SkeletonList(rows: 5),
        error: (e, _) => ErrorRetryView(
          error: e,
          onRetry: () => ref.invalidate(arrearsReportProvider),
        ),
        data: (r) => r.isEmpty
            ? RefreshableEmpty(
                onRefresh: () => ref.refresh(arrearsReportProvider.future),
                child: EmptyStateView(
                  title: l10n.arrearsEmptyTitle,
                  message: l10n.arrearsEmptyMessage,
                ),
              )
            : RefreshIndicator(
                onRefresh: () => ref.refresh(arrearsReportProvider.future),
                child: ListView(
                  padding: EdgeInsets.only(
                    top: Insets.sm,
                    bottom: navBarInset(context),
                  ),
                  children: [
                    _TotalsHeader(byBucket: r.byBucket, total: r.total),
                    SectionHeader(title: l10n.reportsSectionByHouse),
                    for (final h in r.houses) _HouseTile(house: h),
                  ],
                ),
              ),
      ),
    );
  }

  void _showExportSheet(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListRow(
              title: l10n.reportsExportAsPdf,
              onTap: () {
                Navigator.pop(sheetContext);
                _export(context, ref, _ExportFormat.pdf);
              },
            ),
            ListRow(
              title: l10n.reportsExportAsCsv,
              onTap: () {
                Navigator.pop(sheetContext);
                _export(context, ref, _ExportFormat.csv);
              },
            ),
            ListRow(
              title: l10n.reportsExportAsXlsx,
              onTap: () {
                Navigator.pop(sheetContext);
                _export(context, ref, _ExportFormat.xlsx);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _export(BuildContext context, WidgetRef ref, _ExportFormat fmt) async {
    final messenger = ScaffoldMessenger.of(context);
    final l10n = context.l10n;
    final repo = ref.read(reportsRepositoryProvider);
    messenger.showSnackBar(SnackBar(content: Text(l10n.reportsPreparingExport)));
    try {
      final bytes = switch (fmt) {
        _ExportFormat.pdf => await repo.arrearsPdf(),
        _ExportFormat.csv => await repo.arrearsCsv(),
        _ExportFormat.xlsx => await repo.arrearsXlsx(),
      };
      final ext = switch (fmt) {
        _ExportFormat.pdf => 'pdf',
        _ExportFormat.csv => 'csv',
        _ExportFormat.xlsx => 'xlsx',
      };
      final mime = switch (fmt) {
        _ExportFormat.pdf => 'application/pdf',
        _ExportFormat.csv => 'text/csv',
        _ExportFormat.xlsx =>
          'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      };
      await shareBytes(
        bytes: bytes,
        filename: 'arrears-aging.$ext',
        mimeType: mime,
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(apiErrorMessage(e, l10n))));
    }
  }
}

enum _ExportFormat { pdf, csv, xlsx }

/// The butter total (money still owed) over a 2×2 grid of age buckets.
class _TotalsHeader extends StatelessWidget {
  const _TotalsHeader({required this.byBucket, required this.total});
  final BucketTotals byBucket;
  final double total;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final vals = _row(byBucket);
    final bucketLabels = [
      l10n.arrearsBucket0to30,
      l10n.arrearsBucket31to60,
      l10n.arrearsBucket61to90,
      l10n.arrearsBucket90plus,
    ];
    Widget tile(int i) => Expanded(
          child: HeroCard(
            tone: HeroTone.surface,
            compact: true,
            label: l10n.arrearsBucketDays(bucketLabels[i]),
            amount: formatPeso(vals[i]),
          ),
        );
    return Padding(
      padding: Insets.screenH,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          HeroCard(
            tone: HeroTone.butter,
            label: l10n.arrearsTotalOverdueLabel,
            amount: formatPeso(total),
          ),
          Gaps.h12,
          Row(children: [tile(0), Gaps.w12, tile(1)]),
          Gaps.h12,
          Row(children: [tile(2), Gaps.w12, tile(3)]),
        ],
      ),
    );
  }
}

class _HouseTile extends StatelessWidget {
  const _HouseTile({required this.house});
  final ArrearsHouse house;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, Insets.md),
      child: AppCard(
        padding: const EdgeInsets.symmetric(vertical: Insets.xs),
        child: ExpansionTile(
          // No divider lines when open.
          shape: const Border(),
          collapsedShape: const Border(),
          tilePadding:
              const EdgeInsets.symmetric(horizontal: Insets.cardPad),
          title: Text(house.houseName, style: text.titleMedium),
          subtitle: Text(
            context.l10n.arrearsHouseOverdue(formatPeso(house.total)),
            style: text.bodySmall,
          ),
          children: [for (final t in house.tenants) _TenantTile(tenant: t)],
        ),
      ),
    );
  }
}

class _TenantTile extends StatelessWidget {
  const _TenantTile({required this.tenant});
  final ArrearsTenant tenant;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final text = Theme.of(context).textTheme;
    return ExpansionTile(
      shape: const Border(),
      collapsedShape: const Border(),
      tilePadding: const EdgeInsets.symmetric(horizontal: Insets.cardPad),
      title: Row(
        children: [
          Flexible(
            child: Text(
              tenant.tenantName ?? l10n.arrearsUnclaimedTenancy,
              style: text.titleMedium,
            ),
          ),
          if (tenant.movedOut) ...[
            Gaps.w8,
            StatusBadge(
              label: l10n.arrearsMovedOutBadge,
              color: colors.textSecondary,
            ),
          ],
        ],
      ),
      subtitle: Text(
        l10n.arrearsOwesAmount(formatPeso(tenant.total)),
        style: text.bodySmall,
      ),
      children: [
        for (final b in tenant.bills)
          ListRow(
            title: l10n.arrearsBillDue(b.type, formatDate(b.dueDate)),
            subtitle: '${l10n.daysOverdue(b.daysPastDue)}'
                '${b.bucket == 'b90' ? l10n.arrearsBucket90Suffix : ''}',
            trailing: AmountText(formatPeso(b.remaining)),
            chevron: true,
            onTap: () => context.push('/o/bills/bill/${b.billId}'),
          ),
      ],
    );
  }
}
