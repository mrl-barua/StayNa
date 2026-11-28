import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:printing/printing.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/formats.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_controls.dart';
import '../../../core/widgets/async_states.dart';
import '../../../core/widgets/list_row.dart';
import '../../../core/widgets/pill_nav_bar.dart';
import '../../../core/widgets/section_widgets.dart';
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
      appBar: AppTopBar(
        // The short title leaves room for the Export pill.
        title: l10n.tenancyStatementButton,
        actions: [
          if (statement.hasValue)
            Center(
              child: AppButton(
                kind: AppButtonKind.plain,
                label: l10n.statementsExportPdfTooltip,
                busy: _exporting,
                onPressed: _exportPdf,
              ),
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
            padding: EdgeInsets.only(
              top: Insets.sm,
              bottom: navBarInset(context),
            ),
            children: [
              _StatementHeader(statement: data),
              Gaps.h12,
              _PeriodPill(
                statement: data,
                onEditRange: () => _pickRange(data),
              ),
              SectionHeader(title: l10n.statementsLedgerSection),
              _LedgerCard(statement: data),
              Gaps.h12,
              Padding(
                padding: Insets.screenH,
                child: HeroCard(
                  label: l10n.statementsClosingBalance,
                  amount: formatMoneyString(data.closingBalance),
                  // Butter only while the tenant still owes.
                  tone: double.parse(data.closingBalance) > 0
                      ? HeroTone.butter
                      : HeroTone.ink,
                ),
              ),
              Gaps.h12,
              _Group(
                children: [
                  DetailRow(
                    label: l10n.statementsTotalCharges,
                    value: formatMoneyString(data.totalCharges),
                    tabular: true,
                  ),
                  DetailRow(
                    label: l10n.statementsTotalPayments,
                    value: formatMoneyString(data.totalPayments),
                    tabular: true,
                  ),
                ],
              ),
              SectionHeader(title: l10n.statementsMemosSection),
              _MemosCard(memos: data.memos),
            ],
          ),
        ),
      ),
    );
  }
}

/// One card of rows at the screen margin.
class _Group extends StatelessWidget {
  const _Group({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: Insets.screenH,
      child: AppCard(
        padding: const EdgeInsets.symmetric(vertical: Insets.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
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
    final text = Theme.of(context).textTheme;
    final l10n = context.l10n;
    return _Group(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            Insets.cardPad,
            Insets.md,
            Insets.cardPad,
            Insets.sm,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(statement.houseName, style: text.titleLarge),
              Gaps.h4,
              Text(
                statement.houseAddress,
                style: text.bodyMedium!
                    .copyWith(color: context.colors.textSecondary),
              ),
            ],
          ),
        ),
        DetailRow(label: l10n.paymentsFieldTenant, value: statement.tenantName),
        DetailRow(label: l10n.paymentsFieldRoom, value: statement.roomName),
        DetailRow(label: l10n.statementsFieldOwner, value: statement.ownerName),
      ],
    );
  }
}

class _PeriodPill extends StatelessWidget {
  const _PeriodPill({required this.statement, required this.onEditRange});

  final Statement statement;
  final VoidCallback onEditRange;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: Insets.screenH,
      child: Material(
        color: context.colors.surface,
        shape: const StadiumBorder(),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            Insets.xl,
            Insets.sm,
            Insets.sm,
            Insets.sm,
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${formatDate(statement.from)} – '
                      '${formatDate(statement.to)}',
                      style: text.titleSmall,
                    ),
                    Text(
                      context.l10n.statementsGeneratedOn(
                        formatDate(statement.generatedAt),
                      ),
                      style: text.bodySmall,
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: onEditRange,
                child: Text(context.l10n.statementsChangeRangeButton),
              ),
            ],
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
    return _Group(
      children: [
        _LedgerRow(
          description: l10n.statementsOpeningBalance,
          balance: statement.openingBalance,
        ),
        if (statement.entries.isEmpty)
          SectionHint(l10n.statementsNoEntriesMessage)
        else
          for (final entry in statement.entries)
            _LedgerRow(
              date: entry.date,
              description: entry.description,
              // One sign each, through the central formatter.
              amount: entry.charge != null
                  ? '+${formatMoneyString(entry.charge!)}'
                  : entry.payment != null
                      ? formatMoneyString('-${entry.payment!}')
                      : null,
              amountColor: entry.payment != null ? colors.success : null,
              balance: entry.balance,
            ),
        _LedgerRow(
          description: l10n.statementsClosingBalance,
          balance: statement.closingBalance,
        ),
      ],
    );
  }
}

/// A ledger line: description and date on the left, the signed amount and the
/// running balance on the right. Without an [amount] (opening and closing
/// rows) the balance itself is the figure.
class _LedgerRow extends StatelessWidget {
  const _LedgerRow({
    required this.description,
    required this.balance,
    this.date,
    this.amount,
    this.amountColor,
  });

  final DateTime? date;
  final String description;
  final String? amount;
  final String balance;
  final Color? amountColor;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final running = formatMoneyString(balance);
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: Insets.cardPad,
        vertical: Insets.md,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(description, style: text.titleMedium),
                if (date != null)
                  Text(formatDate(date!), style: text.bodySmall),
              ],
            ),
          ),
          Gaps.w12,
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              AmountText(amount ?? running, color: amountColor),
              if (amount != null)
                Text(
                  context.l10n.statementsBalanceLabel(running),
                  style: text.bodySmall,
                ),
            ],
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
    final l10n = context.l10n;
    return _Group(
      children: [
        DetailRow(
          label: l10n.statementsDepositHeldLabel,
          value: formatMoneyString(memos.depositHeld),
          tabular: true,
        ),
        DetailRow(
          label: l10n.statementsAdvanceHeldLabel,
          value: formatMoneyString(memos.advanceHeld),
          tabular: true,
        ),
        DetailRow(
          label: l10n.billsPendingReviewLabel,
          value: memos.pendingCount == 0
              ? l10n.statementsPendingNone
              : '${memos.pendingCount} · '
                  '${formatMoneyString(memos.pendingTotal)}',
          tabular: true,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            Insets.cardPad,
            Insets.sm,
            Insets.cardPad,
            Insets.md,
          ),
          child: Text(
            l10n.statementsMemosFootnote,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      ],
    );
  }
}
