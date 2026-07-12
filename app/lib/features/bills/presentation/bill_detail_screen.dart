import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/file_share.dart';
import '../../../core/utils/formats.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/widgets/async_states.dart';
import '../../../core/widgets/auth_image.dart';
import '../../../core/widgets/section_widgets.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../l10n/l10n.dart';
import '../../dashboard/application/dashboard_providers.dart';
import '../../payments/application/payments_providers.dart';
import '../../payments/data/payments_repository.dart';
import '../application/bills_providers.dart';
import '../data/bills_repository.dart';
import '../domain/models.dart';
import 'widgets/badges.dart';

class BillDetailScreen extends ConsumerWidget {
  const BillDetailScreen({
    super.key,
    required this.billId,
    this.canSubmitPayment = true,
    this.canVoid = false,
  });

  final String billId;

  /// Tenants can submit a payment from here; owners open the same screen to
  /// review and so see no submit action (the owner-wide bills drill-down).
  final bool canSubmitPayment;

  /// Owners can void (cancel) the bill; the reason is shown to the tenant.
  final bool canVoid;

  Future<void> _voidBill(BuildContext context, WidgetRef ref, Bill bill) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => _VoidBillDialog(bill: bill),
    );
    if (reason == null || !context.mounted) return;
    Haptics.warning();
    try {
      await ref.read(billsRepositoryProvider).voidBill(billId, reason: reason);
      ref.invalidate(billDetailProvider(billId));
      ref.invalidate(tenancyBillsProvider);
      ref.invalidate(ownerBillsProvider);
      ref.invalidate(pendingPaymentsProvider);
      ref.invalidate(dashboardSummaryProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(context.l10n.billsBillVoided)));
        context.pop();
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(apiErrorMessage(e))));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bill = ref.watch(billDetailProvider(billId));
    final l10n = context.l10n;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.billsDetailTitle),
        actions: [
          if (canVoid && bill.valueOrNull != null)
            IconButton(
              tooltip: l10n.billsVoidBillAction,
              icon: const Icon(Icons.block_outlined),
              onPressed: () => _voidBill(context, ref, bill.valueOrNull!),
            ),
        ],
      ),
      body: bill.when(
        loading: () => const SkeletonList(rows: 4),
        error: (error, _) => ErrorRetryView(
          error: error,
          onRetry: () => ref.invalidate(billDetailProvider(billId)),
        ),
        data: (bill) => RefreshIndicator(
          onRefresh: () => ref.refresh(billDetailProvider(billId).future),
          child: ListView(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: _BillSummaryCard(bill: bill),
              ),
              SectionHeader(title: l10n.billsDetailsSectionTitle),
              DetailRow(
                label: l10n.billsFieldType,
                value: billTypeLabel(context, bill.type),
              ),
              DetailRow(
                label: l10n.billsFieldBilledAmount,
                value: formatPeso(bill.amount),
                tabular: true,
              ),
              DetailRow(
                  label: l10n.billsFieldDueDate,
                  value: formatDate(bill.dueDate)),
              DetailRow(
                label: l10n.billsFieldPaymentsSubmitted,
                value: '${bill.payments.length}',
                tabular: true,
              ),
              SectionHeader(
                title: l10n.billsSectionPaymentHistory,
                trailing: bill.payments.isEmpty
                    ? null
                    : Text(
                        '${bill.payments.length}',
                        style: Theme.of(context).textTheme.labelSmall!.copyWith(
                              color: context.colors.textSecondary,
                            ),
                      ),
              ),
              if (bill.payments.isEmpty)
                const _NoPaymentsYet()
              else
                for (final payment in bill.payments)
                  _PaymentRow(payment: payment),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
      bottomNavigationBar: canSubmitPayment && bill.valueOrNull?.isSettled == false
          ? Container(
              decoration: BoxDecoration(
                color: context.colors.surface,
                border: Border(
                  top: BorderSide(color: context.colors.divider, width: 0.5),
                ),
              ),
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                  child: FilledButton(
                    onPressed: () => context.push(
                      '/t/bills/bill/$billId/pay',
                      extra: bill.valueOrNull,
                    ),
                    child: Text(l10n.billsSubmitPaymentAction),
                  ),
                ),
              ),
            )
          : null,
    );
  }
}

/// Hero card: identity row, headline amount, due status, and a flat
/// segmented progress bar (paid / pending review / remaining) with legend.
class _BillSummaryCard extends StatelessWidget {
  const _BillSummaryCard({required this.bill});

  final Bill bill;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.colors;
    final l10n = context.l10n;
    final isDark = theme.brightness == Brightness.dark;

    final (heroAmount, heroCaption) = switch (bill) {
      Bill(isSettled: true) => (bill.amount, l10n.billsHeroPaidInFull),
      Bill(approvedTotal: > 0) => (
          bill.remaining,
          l10n.billsHeroRemainingOfTotal(formatPeso(bill.amount)),
        ),
      _ => (bill.amount, l10n.billsHeroTotalDue),
    };

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: colors.accent
                        .withValues(alpha: isDark ? 0.20 : 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    bill.type.icon,
                    color: colors.accent,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(bill.description, style: theme.textTheme.titleLarge),
                      Text(
                        billTypeSubtitle(context, bill.type),
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                billStatusBadge(context, bill.status),
              ],
            ),
            const SizedBox(height: 20),
            Text(
              formatPeso(heroAmount),
              style: theme.textTheme.displaySmall!.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            Text(
              heroCaption,
              style: theme.textTheme.bodyMedium!
                  .copyWith(color: colors.textSecondary),
            ),
            if (!bill.isSettled) ...[
              const SizedBox(height: 12),
              _DueChip(dueDate: bill.dueDate),
            ],
            if (bill.amount > 0) ...[
              const SizedBox(height: 20),
              _PaymentProgressBar(bill: bill),
              const SizedBox(height: 12),
              _LegendRow(
                color: colors.success,
                label: l10n.billsLegendPaid,
                amount: bill.approvedTotal,
              ),
              if (bill.pendingTotal > 0)
                _LegendRow(
                  color: colors.warning,
                  label: l10n.billsPendingReviewLabel,
                  amount: bill.pendingTotal,
                ),
              if (!bill.isSettled && bill.remaining > 0)
                _LegendRow(
                  color: colors.textSecondary,
                  label: l10n.billsLegendRemaining,
                  amount: bill.remaining,
                ),
            ],
          ],
        ),
      ),
    );
  }
}

/// "Due in 3 days" / "2 days overdue" pill, colored by urgency.
class _DueChip extends StatelessWidget {
  const _DueChip({required this.dueDate});

  final DateTime dueDate;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final l10n = context.l10n;
    final days = DateUtils.dateOnly(dueDate)
        .difference(DateUtils.dateOnly(DateTime.now()))
        .inDays;
    final label = days < 0 ? l10n.daysOverdue(-days) : l10n.dueInDays(days);
    final color = switch (days) {
      < 0 => colors.danger,
      0 || 1 => colors.warning,
      <= 3 => colors.warning,
      _ => colors.textSecondary,
    };
    return Row(
      children: [
        Icon(Icons.event_outlined, size: 16, color: color),
        const SizedBox(width: 6),
        Text(
          '$label · ${formatDate(dueDate)}',
          style:
              Theme.of(context).textTheme.labelMedium!.copyWith(color: color),
        ),
      ],
    );
  }
}

/// Flat segmented bar: paid (success) → pending (warning) → remaining
/// (divider). Static by design — no width animation (MASTER motion rules).
class _PaymentProgressBar extends StatelessWidget {
  const _PaymentProgressBar({required this.bill});

  final Bill bill;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final total = [
      bill.amount,
      bill.approvedTotal + bill.pendingTotal,
    ].reduce((a, b) => a > b ? a : b);
    final rest =
        (total - bill.approvedTotal - bill.pendingTotal).clamp(0.0, total);

    int flexOf(double part) => ((part / total) * 1000).round();

    return Semantics(
      label: context.l10n.billsPaymentProgressSemantics(
        formatPeso(bill.approvedTotal),
        formatPeso(bill.amount),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(999),
        child: SizedBox(
          height: 8,
          child: Row(
            children: [
              if (bill.approvedTotal > 0)
                Expanded(
                  flex: flexOf(bill.approvedTotal),
                  child: ColoredBox(color: colors.success),
                ),
              if (bill.pendingTotal > 0)
                Expanded(
                  flex: flexOf(bill.pendingTotal),
                  child: ColoredBox(color: colors.warning),
                ),
              if (rest > 0)
                Expanded(
                  flex: flexOf(rest),
                  child: ColoredBox(color: colors.divider),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LegendRow extends StatelessWidget {
  const _LegendRow({
    required this.color,
    required this.label,
    required this.amount,
  });

  final Color color;
  final String label;
  final double amount;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: theme.textTheme.bodyMedium!
                  .copyWith(color: context.colors.textSecondary),
            ),
          ),
          Text(
            formatPeso(amount),
            style: theme.textTheme.labelMedium!.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _NoPaymentsYet extends StatelessWidget {
  const _NoPaymentsYet();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: Column(
        children: [
          Icon(Icons.receipt_long_outlined,
              size: 32, color: context.colors.textSecondary),
          const SizedBox(height: 8),
          Text(context.l10n.billsNoPaymentsYetTitle,
              style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(
            context.l10n.billsNoPaymentsYetBody,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _PaymentRow extends ConsumerStatefulWidget {
  const _PaymentRow({required this.payment});

  final PaymentSubmission payment;

  @override
  ConsumerState<_PaymentRow> createState() => _PaymentRowState();
}

class _PaymentRowState extends ConsumerState<_PaymentRow> {
  bool _sharingReceipt = false;

  Future<void> _shareReceipt() async {
    setState(() => _sharingReceipt = true);
    try {
      final bytes = await ref
          .read(paymentsRepositoryProvider)
          .receiptPdf(widget.payment.id);
      await shareBytes(
        bytes: bytes,
        filename: 'receipt-${widget.payment.id}.pdf',
        mimeType: 'application/pdf',
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(apiErrorMessage(e))));
      }
    } finally {
      if (mounted) setState(() => _sharingReceipt = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final payment = widget.payment;
    final colors = context.colors;
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final rejected = payment.status == PaymentStatus.rejected;
    final accepted = payment.status == PaymentStatus.accepted;
    return Column(
      children: [
        ListTile(
          // Settlement rows (deposit applied at move-out) have no proof photo.
          onTap: payment.isDepositSettlement
              ? null
              : () => showAuthImageViewer(context, payment.proofPath),
          leading: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              width: 44,
              height: 44,
              child: payment.isDepositSettlement
                  ? ColoredBox(
                      color: colors.background,
                      child: Icon(Icons.savings_outlined,
                          color: colors.textSecondary),
                    )
                  : AuthImage(path: payment.proofPath, cacheWidth: 44),
            ),
          ),
          title: Text(
            formatPeso(payment.amount),
            style: theme.textTheme.titleMedium!.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          subtitle: Text(
            payment.isDepositSettlement
                ? l10n.paymentsDepositSettlementSubtitle
                : payment.decidedAt == null
                    ? l10n.paymentsSubmittedOn(
                        formatRelativeDate(l10n, payment.createdAt))
                    : l10n.paymentsSubmittedAndReviewed(
                        formatRelativeDate(l10n, payment.createdAt),
                        formatDate(payment.decidedAt!),
                      ),
            style: theme.textTheme.bodySmall!
                .copyWith(color: colors.textSecondary),
          ),
          trailing: accepted
              ? Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    paymentStatusBadge(context, payment.status),
                    _sharingReceipt
                        ? const Padding(
                            padding: EdgeInsets.all(8),
                            child: SizedBox(
                              width: 16,
                              height: 16,
                              child:
                                  CircularProgressIndicator(strokeWidth: 2),
                            ),
                          )
                        : IconButton(
                            tooltip: l10n.paymentsShareReceiptTooltip,
                            icon: const Icon(Icons.receipt_long_outlined),
                            visualDensity: VisualDensity.compact,
                            onPressed: _shareReceipt,
                          ),
                  ],
                )
              : paymentStatusBadge(context, payment.status),
        ),
        if (rejected && payment.rejectReason != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(72, 0, 16, 12),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: colors.danger.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.error_outline, size: 16, color: colors.danger),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      payment.rejectReason!,
                      style: theme.textTheme.bodySmall!
                          .copyWith(color: colors.danger),
                    ),
                  ),
                ],
              ),
            ),
          ),
        Divider(height: 0.5, indent: 72, color: colors.divider),
      ],
    );
  }
}

/// Confirm-void dialog: requires a reason (relayed to the tenant) and warns
/// contextually when accepted or pending payments exist. Returns the trimmed
/// reason via Navigator.pop, or null on cancel.
class _VoidBillDialog extends StatefulWidget {
  const _VoidBillDialog({required this.bill});

  final Bill bill;

  @override
  State<_VoidBillDialog> createState() => _VoidBillDialogState();
}

class _VoidBillDialogState extends State<_VoidBillDialog> {
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final theme = Theme.of(context);
    final l10n = context.l10n;
    return AlertDialog(
      title: Text(l10n.billsVoidDialogTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.billsVoidDialogBody),
          if (widget.bill.approvedTotal > 0) ...[
            const SizedBox(height: 12),
            _WarningRow(
              color: colors.danger,
              text: l10n.billsVoidWarningAccepted,
            ),
          ],
          if (widget.bill.pendingTotal > 0) ...[
            const SizedBox(height: 12),
            _WarningRow(
              color: colors.warning,
              text: l10n.billsVoidWarningPending,
            ),
          ],
          const SizedBox(height: 16),
          TextField(
            controller: _reason,
            maxLines: 2,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: l10n.billsVoidReasonLabel,
              hintText: l10n.billsVoidReasonHint,
              hintStyle: theme.textTheme.bodyMedium!
                  .copyWith(color: colors.textSecondary),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: colors.danger),
          onPressed: _reason.text.trim().isEmpty
              ? null
              : () => Navigator.pop(context, _reason.text.trim()),
          child: Text(l10n.billsVoidBillAction),
        ),
      ],
    );
  }
}

class _WarningRow extends StatelessWidget {
  const _WarningRow({required this.color, required this.text});

  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.error_outline, size: 16, color: color),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style:
                Theme.of(context).textTheme.bodySmall!.copyWith(color: color),
          ),
        ),
      ],
    );
  }
}
