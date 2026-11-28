import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:printing/printing.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formats.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/widgets/async_states.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../l10n/l10n.dart';
import '../application/statements_providers.dart';
import '../data/statements_repository.dart';
import '../domain/models.dart';

/// A tenancy's Statement of Account: a ledger for a date range, with memos and
/// a PDF export. Reachable by the owner (Pro-gated upstream) and the tenant
/// (403 surfaced gracefully here when the owner isn't Pro).
class StatementScreen extends ConsumerStatefulWidget {
  const StatementScreen({super.key, required this.tenancyId});

  final String tenancyId;

  @override
  ConsumerState<StatementScreen> createState() => _StatementScreenState();
}

class _StatementScreenState extends ConsumerState<StatementScreen> {
  /// Null until the user picks a range; the backend then defaults to
  /// move-in → today and we seed the picker from the response's period.
  DateTime? _from;
  DateTime? _to;
  bool _exporting = false;

  String? get _fromArg => _from == null ? null : StatementRange.ymd(_from!);
  String? get _toArg => _to == null ? null : StatementRange.ymd(_to!);

  Future<void> _pickRange(Statement statement) async {
    final initialFrom = _from ?? statement.from;
    final initialTo = _to ?? statement.to;
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      initialDateRange: DateTimeRange(start: initialFrom, end: initialTo),
    );
    if (picked == null) return;
    setState(() {
      _from = picked.start;
      _to = picked.end;
    });
  }

  Future<void> _exportPdf() async {
    setState(() => _exporting = true);
    try {
      final bytes = await ref.read(statementsRepositoryProvider).statementPdf(
            widget.tenancyId,
            StatementRange(from: _from, to: _to),
          );
      await Printing.sharePdf(
        bytes: bytes,
        filename: 'soa-${_fromArg ?? 'start'}-to-${_toArg ?? 'today'}.pdf',
      );
    } catch (e) {
      if (!mounted) return;
      Haptics.warning();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(apiErrorMessage(e))),
      );
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = statementProvider(
      widget.tenancyId,
      fromDate: _fromArg,
      toDate: _toArg,
    );
    final statement = ref.watch(provider);
    final l10n = context.l10n;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.statementsTitle),
        actions: [
          if (statement.hasValue)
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
                    tooltip: l10n.statementsExportPdfTooltip,
                    icon: const Icon(Icons.ios_share_outlined),
                    onPressed: _exportPdf,
                  ),
        ],
      ),
      body: statement.when(
        loading: () => const SkeletonList(),
        error: (error, _) => ErrorRetryView(
          error: error,
          onRetry: () => ref.invalidate(provider),
        ),
        data: (data) => RefreshIndicator(
          onRefresh: () => ref.refresh(provider.future),
          child: ListView(
            padding: const EdgeInsets.only(bottom: 32),
            children: [
              _StatementHeader(statement: data),
              _PeriodCard(
                statement: data,
                onEditRange: () => _pickRange(data),
              ),
              SectionHeader(title: l10n.statementsLedgerSection),
              _LedgerCard(statement: data),
              SectionHeader(title: l10n.statementsMemosSection),
              _MemosCard(memos: data.memos),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatementHeader extends StatelessWidget {
  const _StatementHeader({required this.statement});

  final Statement statement;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(statement.houseName, style: theme.textTheme.titleMedium),
              const SizedBox(height: 2),
              Text(
                statement.houseAddress,
                style: theme.textTheme.bodySmall!
                    .copyWith(color: colors.textSecondary),
              ),
              const SizedBox(height: 12),
              _HeaderRow(
                  label: context.l10n.paymentsFieldTenant,
                  value: statement.tenantName),
              _HeaderRow(
                  label: context.l10n.paymentsFieldRoom,
                  value: statement.roomName),
              _HeaderRow(
                  label: context.l10n.statementsFieldOwner,
                  value: statement.ownerName),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeaderRow extends StatelessWidget {
  const _HeaderRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          SizedBox(
            width: 64,
            child: Text(label,
                style: theme.textTheme.bodyMedium!
                    .copyWith(color: colors.textSecondary)),
          ),
          Expanded(
            child: Text(value, style: theme.textTheme.bodyMedium),
          ),
        ],
      ),
    );
  }
}

class _PeriodCard extends StatelessWidget {
  const _PeriodCard({required this.statement, required this.onEditRange});

  final Statement statement;
  final VoidCallback onEditRange;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Card(
        child: ListTile(
          leading: Icon(Icons.date_range_outlined, color: colors.textSecondary),
          title: Text(
            '${formatDate(statement.from)} – ${formatDate(statement.to)}',
            style: theme.textTheme.titleSmall,
          ),
          subtitle: Text(
            context.l10n.statementsGeneratedOn(
                formatDate(statement.generatedAt)),
            style: theme.textTheme.bodySmall!
                .copyWith(color: colors.textSecondary),
          ),
          trailing: TextButton(
            onPressed: onEditRange,
            child: Text(context.l10n.statementsChangeRangeButton),
          ),
        ),
      ),
    );
  }
}

class _LedgerCard extends StatelessWidget {
  const _LedgerCard({required this.statement});

  final Statement statement;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Card(
        child: Column(
          children: [
            _LedgerRow(
              date: null,
              description: l10n.statementsOpeningBalance,
              amount: null,
              balance: statement.openingBalance,
              emphasize: true,
            ),
            if (statement.entries.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(
                    horizontal: 16, vertical: 16),
                child: Text(
                  l10n.statementsNoEntriesMessage,
                  style: Theme.of(context)
                      .textTheme
                      .bodyMedium!
                      .copyWith(color: colors.textSecondary),
                ),
              )
            else
              for (final entry in statement.entries)
                _LedgerRow(
                  date: entry.date,
                  description: entry.description,
                  amount: entry.charge != null
                      ? '+${formatMoneyString(entry.charge!)}'
                      : entry.payment != null
                          ? formatMoneyString('-${entry.payment!}')
                          : null,
                  amountColor:
                      entry.payment != null ? colors.success : null,
                  balance: entry.balance,
                ),
            Divider(height: 0.5, color: colors.divider),
            _TotalsRow(
              label: l10n.statementsTotalCharges,
              value: formatMoneyString(statement.totalCharges),
            ),
            _TotalsRow(
              label: l10n.statementsTotalPayments,
              value: formatMoneyString(statement.totalPayments),
              valueColor: colors.success,
            ),
            _LedgerRow(
              date: null,
              description: l10n.statementsClosingBalance,
              amount: null,
              balance: statement.closingBalance,
              emphasize: true,
            ),
          ],
        ),
      ),
    );
  }
}

class _LedgerRow extends StatelessWidget {
  const _LedgerRow({
    required this.date,
    required this.description,
    required this.amount,
    required this.balance,
    this.amountColor,
    this.emphasize = false,
  });

  final DateTime? date;
  final String description;
  final String? amount;
  final String balance;
  final Color? amountColor;
  final bool emphasize;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.colors;
    final titleStyle = emphasize
        ? theme.textTheme.titleSmall
        : theme.textTheme.bodyMedium;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(description, style: titleStyle),
                if (date != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    formatDate(date!),
                    style: theme.textTheme.bodySmall!
                        .copyWith(color: colors.textSecondary),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (amount != null)
                Text(
                  amount!,
                  style: theme.textTheme.bodyMedium!.copyWith(
                    color: amountColor ?? colors.textPrimary,
                  ),
                ),
              Text(
                formatMoneyString(balance),
                style: (emphasize
                        ? theme.textTheme.titleSmall
                        : theme.textTheme.bodySmall)!
                    .copyWith(
                  color: emphasize ? colors.textPrimary : colors.textSecondary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TotalsRow extends StatelessWidget {
  const _TotalsRow({required this.label, required this.value, this.valueColor});

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(label,
                style: theme.textTheme.bodyMedium!
                    .copyWith(color: colors.textSecondary)),
          ),
          Text(
            value,
            style: theme.textTheme.bodyMedium!
                .copyWith(color: valueColor ?? colors.textPrimary),
          ),
        ],
      ),
    );
  }
}

class _MemosCard extends StatelessWidget {
  const _MemosCard({required this.memos});

  final StatementMemos memos;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Card(
        child: Column(
          children: [
            _MemoTile(
              label: l10n.statementsDepositHeldLabel,
              value: formatMoneyString(memos.depositHeld),
            ),
            _MemoTile(
              label: l10n.statementsAdvanceHeldLabel,
              value: formatMoneyString(memos.advanceHeld),
            ),
            _MemoTile(
              label: l10n.billsPendingReviewLabel,
              value: memos.pendingCount == 0
                  ? l10n.statementsPendingNone
                  : '${memos.pendingCount} · '
                      '${formatMoneyString(memos.pendingTotal)}',
              last: true,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Text(
                l10n.statementsMemosFootnote,
                style: Theme.of(context)
                    .textTheme
                    .bodySmall!
                    .copyWith(color: colors.textSecondary),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MemoTile extends StatelessWidget {
  const _MemoTile({
    required this.label,
    required this.value,
    this.last = false,
  });

  final String label;
  final String value;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.colors;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              Expanded(
                child: Text(label,
                    style: theme.textTheme.bodyMedium!
                        .copyWith(color: colors.textSecondary)),
              ),
              Text(value, style: theme.textTheme.bodyMedium),
            ],
          ),
        ),
        if (!last) Divider(height: 0.5, indent: 16, color: colors.divider),
      ],
    );
  }
}
