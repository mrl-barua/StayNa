import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/file_share.dart';
import '../../../core/utils/formats.dart';
import '../../../core/widgets/async_states.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../l10n/l10n.dart';
import '../../dashboard/domain/dashboard_summary.dart';
import '../../dashboard/presentation/widgets/kpi_card.dart';
import '../../dashboard/presentation/widgets/revenue_chart.dart';
import '../../rooms/application/rooms_providers.dart';
import '../application/reports_providers.dart';
import '../data/reports_repository.dart';
import '../domain/models.dart';

enum _RangePreset { m3, m6, m12, custom }

enum _ExportFormat { csv, xlsx }

/// Owner Pro revenue report: monthly revenue + occupancy trend over a
/// preset/custom range, optionally scoped to one house, with CSV/XLSX export.
/// Sibling to ArrearsAgingScreen — same loading/error/empty/export shell.
class RevenueReportScreen extends ConsumerStatefulWidget {
  const RevenueReportScreen({super.key});

  @override
  ConsumerState<RevenueReportScreen> createState() =>
      _RevenueReportScreenState();
}

class _RevenueReportScreenState extends ConsumerState<RevenueReportScreen> {
  _RangePreset _preset = _RangePreset.m12;
  DateTime? _from;
  DateTime? _to;
  String? _houseId;
  bool _exporting = false;

  static String _ymd(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  String? get _fromArg => _from == null ? null : _ymd(_from!);
  String? get _toArg => _to == null ? null : _ymd(_to!);

  void _applyPreset(_RangePreset preset) {
    if (preset == _RangePreset.custom) {
      _pickCustomRange();
      return;
    }
    final months = switch (preset) {
      _RangePreset.m3 => 3,
      _RangePreset.m6 => 6,
      _RangePreset.m12 => 12,
      _RangePreset.custom => 12,
    };
    final now = DateTime.now();
    final toMonthStart = DateTime(now.year, now.month, 1);
    final fromMonthStart = DateTime(
      toMonthStart.year,
      toMonthStart.month - (months - 1),
      1,
    );
    setState(() {
      _preset = preset;
      _from = fromMonthStart;
      _to = now;
    });
  }

  Future<void> _pickCustomRange() async {
    final now = DateTime.now();
    final initialFrom = _from ?? DateTime(now.year, now.month - 11, 1);
    final initialTo = _to ?? now;
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: now,
      initialDateRange: DateTimeRange(start: initialFrom, end: initialTo),
    );
    if (picked == null) return;
    setState(() {
      _preset = _RangePreset.custom;
      _from = picked.start;
      _to = picked.end;
    });
  }

  Future<void> _export(_ExportFormat fmt) async {
    setState(() => _exporting = true);
    final messenger = ScaffoldMessenger.of(context);
    final l10n = context.l10n;
    try {
      final repo = ref.read(reportsRepositoryProvider);
      final bytes = fmt == _ExportFormat.csv
          ? await repo.revenueCsv(from: _fromArg, to: _toArg, houseId: _houseId)
          : await repo.revenueXlsx(
              from: _fromArg,
              to: _toArg,
              houseId: _houseId,
            );
      await shareBytes(
        bytes: bytes,
        filename: 'revenue-report.${fmt == _ExportFormat.csv ? 'csv' : 'xlsx'}',
        mimeType: fmt == _ExportFormat.csv
            ? 'text/csv'
            : 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(apiErrorMessage(e, l10n))));
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  void _showExportSheet() {
    final l10n = context.l10n;
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.table_chart_outlined),
              title: Text(l10n.reportsExportAsCsv),
              onTap: () {
                Navigator.pop(sheetContext);
                _export(_ExportFormat.csv);
              },
            ),
            ListTile(
              leading: const Icon(Icons.grid_on_outlined),
              title: Text(l10n.reportsExportAsXlsx),
              onTap: () {
                Navigator.pop(sheetContext);
                _export(_ExportFormat.xlsx);
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final provider = revenueReportProvider(
      fromDate: _fromArg,
      toDate: _toArg,
      houseId: _houseId,
    );
    final report = ref.watch(provider);
    final canExport = report.hasValue;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.reportsRevenueReportTitle),
        actions: [
          _exporting
              ? const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16),
                  child: Center(
                    child: SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                )
              : IconButton(
                  icon: const Icon(Icons.ios_share),
                  tooltip: l10n.reportsExportTooltip,
                  onPressed: canExport ? _showExportSheet : null,
                ),
        ],
      ),
      body: Column(
        children: [
          _FiltersBar(
            preset: _preset,
            houseId: _houseId,
            onPresetChanged: _applyPreset,
            onHouseChanged: (id) => setState(() => _houseId = id),
          ),
          Expanded(
            child: report.when(
              loading: () => const SkeletonList(),
              error: (e, _) => ErrorRetryView(
                error: e,
                onRetry: () => ref.invalidate(provider),
              ),
              data: (r) => r.isEmpty
                  ? RefreshableEmpty(
                      onRefresh: () => ref.refresh(provider.future),
                      child: EmptyStateView(
                        icon: Icons.trending_up,
                        title: l10n.revenueEmptyTitle,
                        message: l10n.revenueEmptyMessage,
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: () => ref.refresh(provider.future),
                      child: ListView(
                        padding: const EdgeInsets.only(bottom: 32),
                        children: [
                          _TotalsHeader(report: r),
                          const _EmailSubscriptionToggle(),
                          Padding(
                            padding:
                                const EdgeInsets.symmetric(horizontal: 16),
                            child: RevenueChart(
                              series: [
                                for (final m in r.months)
                                  RevenuePoint(
                                    month: m.month,
                                    collected: m.revenue,
                                  ),
                              ],
                            ),
                          ),
                          Gaps.h16,
                          SectionHeader(
                              title: l10n.reportsSectionMonthlyBreakdown),
                          _MonthlyTable(months: r.months),
                          if (r.houses.length > 1) ...[
                            SectionHeader(title: l10n.reportsSectionByHouse),
                            for (final h in r.houses) _HouseTile(house: h),
                          ],
                        ],
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FiltersBar extends ConsumerWidget {
  const _FiltersBar({
    required this.preset,
    required this.houseId,
    required this.onPresetChanged,
    required this.onHouseChanged,
  });

  final _RangePreset preset;
  final String? houseId;
  final ValueChanged<_RangePreset> onPresetChanged;
  final ValueChanged<String?> onHouseChanged;

  static String _presetLabel(AppLocalizations l10n, _RangePreset p) =>
      switch (p) {
        _RangePreset.m3 => l10n.reportsPreset3Months,
        _RangePreset.m6 => l10n.reportsPreset6Months,
        _RangePreset.m12 => l10n.reportsPreset12Months,
        _RangePreset.custom => l10n.reportsPresetCustom,
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final houses = ref.watch(roomsOverviewProvider).valueOrNull ?? const [];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final p in _RangePreset.values)
                ChoiceChip(
                  label: Text(_presetLabel(l10n, p)),
                  selected: preset == p,
                  onSelected: (_) => onPresetChanged(p),
                ),
            ],
          ),
          if (houses.isNotEmpty) ...[
            Gaps.h8,
            DropdownButtonFormField<String?>(
              initialValue: houseId,
              decoration: InputDecoration(labelText: l10n.reportsHouseFilterLabel),
              items: [
                DropdownMenuItem(
                    value: null, child: Text(l10n.reportsAllHousesOption)),
                for (final h in houses)
                  DropdownMenuItem(
                    value: h.house.id,
                    child: Text(h.house.name),
                  ),
              ],
              onChanged: onHouseChanged,
            ),
          ],
          Gaps.h8,
        ],
      ),
    );
  }
}

class _TotalsHeader extends StatelessWidget {
  const _TotalsHeader({required this.report});

  final RevenueReport report;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final avgOccupancy = report.months.isEmpty
        ? 0.0
        : report.months.map((m) => m.occupancyRate).reduce((a, b) => a + b) /
            report.months.length;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Expanded(
            child: KpiCard(
              label: l10n.revenueKpiTotalRevenue,
              value: formatPeso(report.totalRevenue),
              icon: Icons.trending_up,
            ),
          ),
          Gaps.w12,
          Expanded(
            child: KpiCard(
              label: l10n.revenueKpiAvgOccupancy,
              value: '${(avgOccupancy * 100).round()}%',
              icon: Icons.meeting_room_outlined,
            ),
          ),
        ],
      ),
    );
  }
}

/// Owner opt-in toggle for the monthly emailed report exports (revenue +
/// arrears XLSX, mailed on the 1st of each month by the backend cron).
/// Reads current state from `emailSubscriptionProvider`, PATCHes on toggle,
/// and reverts + snackbars on failure.
class _EmailSubscriptionToggle extends ConsumerStatefulWidget {
  const _EmailSubscriptionToggle();

  @override
  ConsumerState<_EmailSubscriptionToggle> createState() =>
      _EmailSubscriptionToggleState();
}

class _EmailSubscriptionToggleState
    extends ConsumerState<_EmailSubscriptionToggle> {
  bool _busy = false;
  // Optimistic local override; null means "trust the provider's fetched
  // value" (initial load, or after a successful revert).
  bool? _overrideValue;

  Future<void> _toggle(bool value) async {
    final previous = _overrideValue;
    setState(() {
      _overrideValue = value;
      _busy = true;
    });
    try {
      final state = await ref
          .read(reportsRepositoryProvider)
          .setEmailSubscription(value);
      if (!mounted) return;
      setState(() => _overrideValue = state.enabled);
      ref.invalidate(emailSubscriptionProvider);
    } catch (e) {
      if (!mounted) return;
      setState(() => _overrideValue = previous);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(apiErrorMessage(e, context.l10n))),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final subscription = ref.watch(emailSubscriptionProvider);
    return subscription.when(
      loading: () => const SizedBox.shrink(),
      error: (_, __) => const SizedBox.shrink(),
      data: (state) {
        final value = _overrideValue ?? state.enabled;
        return Card(
          margin: const EdgeInsets.symmetric(horizontal: 16),
          child: SwitchListTile(
            value: value,
            onChanged: _busy ? null : _toggle,
            title: Text(l10n.revenueEmailMonthlyToggleTitle),
            subtitle: Text(
              l10n.revenueEmailMonthlyToggleSubtitle,
              style: TextStyle(color: colors.textSecondary),
            ),
          ),
        );
      },
    );
  }
}

class _MonthlyTable extends StatelessWidget {
  const _MonthlyTable({required this.months});

  final List<RevenueMonth> months;

  static String _monthAbbrev(AppLocalizations l10n, int mm) => switch (mm) {
        1 => l10n.reportsMonthJan,
        2 => l10n.reportsMonthFeb,
        3 => l10n.reportsMonthMar,
        4 => l10n.reportsMonthApr,
        5 => l10n.reportsMonthMay,
        6 => l10n.reportsMonthJun,
        7 => l10n.reportsMonthJul,
        8 => l10n.reportsMonthAug,
        9 => l10n.reportsMonthSep,
        10 => l10n.reportsMonthOct,
        11 => l10n.reportsMonthNov,
        _ => l10n.reportsMonthDec,
      };

  static String _monthLabel(AppLocalizations l10n, String ym) {
    final parts = ym.split('-');
    if (parts.length < 2) return ym;
    final mm = int.tryParse(parts[1]) ?? 0;
    final name = (mm >= 1 && mm <= 12) ? _monthAbbrev(l10n, mm) : ym;
    return '$name ${parts[0]}';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Card(
        child: Column(
          children: [
            for (final m in months)
              ListTile(
                title: Text(_monthLabel(l10n, m.month)),
                trailing: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      formatPeso(m.revenue),
                      style: Theme.of(context).textTheme.labelMedium,
                    ),
                    Text(
                      l10n.revenueOccupiedPercent(
                          (m.occupancyRate * 100).round()),
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall!
                          .copyWith(color: colors.textSecondary),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _HouseTile extends StatelessWidget {
  const _HouseTile({required this.house});

  final RevenueHouseBreakdown house;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ExpansionTile(
      title: Text(
        house.houseName,
        style: Theme.of(context).textTheme.titleMedium,
      ),
      subtitle: Text(l10n.revenueHouseTotal(formatPeso(house.total))),
      children: [
        for (final m in house.months)
          ListTile(
            contentPadding: const EdgeInsets.only(left: 32, right: 16),
            title: Text(_MonthlyTable._monthLabel(l10n, m.month)),
            trailing: Text(formatPeso(m.revenue)),
          ),
      ],
    );
  }
}
