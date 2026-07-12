import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/file_share.dart';
import '../../../core/utils/formats.dart';
import '../../../core/widgets/app_illustrations.dart';
import '../../../core/widgets/async_states.dart';
import '../../../core/widgets/skeleton.dart';
import '../application/reports_providers.dart';
import '../data/reports_repository.dart';
import '../domain/models.dart';

const _bucketLabels = ['0–30', '31–60', '61–90', '90+'];

List<double> _row(BucketTotals b) => [b.b1_30, b.b31_60, b.b61_90, b.b90];

class ArrearsAgingScreen extends ConsumerWidget {
  const ArrearsAgingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final report = ref.watch(arrearsReportProvider);
    final canExport = report.valueOrNull?.isEmpty == false;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Arrears aging'),
        actions: [
          IconButton(
            icon: const Icon(Icons.ios_share),
            tooltip: 'Export',
            onPressed: canExport ? () => _showExportSheet(context, ref) : null,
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
                child: const EmptyStateView(
                  icon: Icons.verified_outlined,
                  illustration: AppIllustrationKind.allCaughtUp,
                  title: 'No arrears',
                  message: "Everyone's paid up — no overdue balances.",
                ),
              )
            : RefreshIndicator(
                onRefresh: () => ref.refresh(arrearsReportProvider.future),
                child: ListView(
                  children: [
                    _TotalsHeader(byBucket: r.byBucket, total: r.total),
                    for (final h in r.houses) _HouseTile(house: h),
                  ],
                ),
              ),
      ),
    );
  }

  void _showExportSheet(BuildContext context, WidgetRef ref) {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.picture_as_pdf_outlined),
              title: const Text('Export as PDF'),
              onTap: () {
                Navigator.pop(sheetContext);
                _export(context, ref, _ExportFormat.pdf);
              },
            ),
            ListTile(
              leading: const Icon(Icons.table_chart_outlined),
              title: const Text('Export as CSV'),
              onTap: () {
                Navigator.pop(sheetContext);
                _export(context, ref, _ExportFormat.csv);
              },
            ),
            ListTile(
              leading: const Icon(Icons.grid_on_outlined),
              title: const Text('Export as XLSX'),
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
    final repo = ref.read(reportsRepositoryProvider);
    messenger.showSnackBar(const SnackBar(content: Text('Preparing export…')));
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
      messenger.showSnackBar(SnackBar(content: Text(apiErrorMessage(e))));
    }
  }
}

enum _ExportFormat { pdf, csv, xlsx }

class _TotalsHeader extends StatelessWidget {
  const _TotalsHeader({required this.byBucket, required this.total});
  final BucketTotals byBucket;
  final double total;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.colors;
    final vals = _row(byBucket);
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Total overdue ${formatPeso(total)}',
            style: theme.textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (var i = 0; i < 4; i++)
                Expanded(
                  child: Column(
                    children: [
                      Text(_bucketLabels[i], style: theme.textTheme.bodySmall),
                      Text(
                        formatPeso(vals[i]),
                        style: theme.textTheme.labelMedium!.copyWith(
                          color: i == 3 && vals[i] > 0
                              ? colors.danger
                              : colors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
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
    return ExpansionTile(
      title: Text(
        house.houseName,
        style: Theme.of(context).textTheme.titleMedium,
      ),
      subtitle: Text('Overdue ${formatPeso(house.total)}'),
      children: [for (final t in house.tenants) _TenantTile(tenant: t)],
    );
  }
}

class _TenantTile extends StatelessWidget {
  const _TenantTile({required this.tenant});
  final ArrearsTenant tenant;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return ExpansionTile(
      tilePadding: const EdgeInsets.only(left: 32, right: 16),
      title: Row(
        children: [
          Expanded(child: Text(tenant.tenantName ?? 'Unclaimed tenancy')),
          if (tenant.movedOut)
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: colors.textSecondary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                'Moved out',
                style: Theme.of(context)
                    .textTheme
                    .labelSmall!
                    .copyWith(color: colors.textSecondary),
              ),
            ),
        ],
      ),
      subtitle: Text('Owes ${formatPeso(tenant.total)}'),
      children: [
        for (final b in tenant.bills)
          ListTile(
            contentPadding:
                const EdgeInsets.only(left: 48, right: 16),
            title: Text('${b.type} · due ${formatDate(b.dueDate)}'),
            subtitle: Text(
              '${b.daysPastDue} days overdue${b.bucket == 'b90' ? ' · 90+' : ''}',
              style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                    color: b.bucket == 'b90'
                        ? colors.danger
                        : colors.textSecondary,
                  ),
            ),
            trailing: Text(
              formatPeso(b.remaining),
              style: Theme.of(context).textTheme.labelMedium,
            ),
            onTap: () => context.push('/o/bills/bill/${b.billId}'),
          ),
      ],
    );
  }
}
