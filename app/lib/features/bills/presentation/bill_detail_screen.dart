import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/file_share.dart';
import '../../../core/utils/formats.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_controls.dart';
import '../../../core/widgets/async_states.dart';
import '../../../core/widgets/auth_image.dart';
import '../../../core/widgets/list_row.dart';
import '../../../core/widgets/pill_nav_bar.dart';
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
    final loaded = bill.valueOrNull;

    return Scaffold(
      appBar: AppTopBar(
        title: l10n.billsDetailTitle,
        actions: [
          if (loaded != null)
            Center(child: billStatusBadge(context, loaded.status)),
          if (canVoid && loaded != null)
            CircleButton(
              icon: Icons.block_outlined,
              tooltip: l10n.billsVoidBillAction,
              color: context.colors.overdueBg,
              onPressed: () => _voidBill(context, ref, loaded),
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
            padding: EdgeInsets.fromLTRB(
              Insets.lg,
              Insets.sm,
              Insets.lg,
              navBarInset(context),
            ),
            children: [
              _Ticket(bill: bill),
              Gaps.h12,
              _DetailsCard(bill: bill),
              Gaps.h12,
              _PaymentsCard(bill: bill),
            ],
          ),
        ),
      ),
      bottomNavigationBar: canSubmitPayment && loaded?.isSettled == false
          ? BottomActions(
              children: [
                AppButton(
                  label: l10n.billsSubmitPaymentAction,
                  large: true,
                  onPressed: () => context.push(
                    '/t/bills/bill/$billId/pay',
                    extra: loaded,
                  ),
                ),
              ],
            )
          : null,
    );
  }
}

/// The bill ticket: what is left to pay (butter while money is owed), the
/// paid share, and due / type / billed facts.
class _Ticket extends StatelessWidget {
  const _Ticket({required this.bill});

  final Bill bill;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final settled = bill.isSettled;
    final type = billTypeLabel(context, bill.type);
    final typeNote = billTypeSubtitle(context, bill.type);
    final days = DateUtils.dateOnly(bill.dueDate)
        .difference(DateUtils.dateOnly(DateTime.now()))
        .inDays;
    return BillTicket(
      settled: settled,
      label: settled ? l10n.billsHeroPaidInFull : l10n.billsTicketLeftToPay,
      amount: formatPeso(settled ? bill.amount : bill.remaining),
      // A zero-amount bill has nothing to divide by.
      progress: bill.amount > 0 ? bill.approvedTotal / bill.amount : 0,
      progressStart: l10n.billsTicketPaidCaption(formatPeso(bill.approvedTotal)),
      progressEnd: l10n.billsTicketOfTotal(formatPeso(bill.amount)),
      progressSemanticLabel: l10n.billsPaymentProgressSemantics(
        formatPeso(bill.approvedTotal),
        formatPeso(bill.amount),
      ),
      facts: [
        TicketFact(
          label: l10n.billsTicketDueLabel,
          value: formatDateShort(bill.dueDate),
          note: settled
              ? '${bill.dueDate.year}'
              : days < 0
                  ? l10n.daysOverdue(-days)
                  : l10n.dueInDays(days),
        ),
        TicketFact(
          label: l10n.billsFieldType,
          value: type,
          // Guest fees use one phrase for both; do not say it twice.
          note: typeNote == type ? null : typeNote,
        ),
        TicketFact(
          label: l10n.billsTicketBilledLabel,
          value: formatPeso(bill.amount),
          note: l10n.billsTicketPaymentsCount('${bill.payments.length}'),
        ),
      ],
    );
  }
}

/// What does not fit the ticket: the full description, the exact due date,
/// and any amount still waiting for review.
class _DetailsCard extends StatelessWidget {
  const _DetailsCard({required this.bill});

  final Bill bill;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    return AppCard(
      padding: const EdgeInsets.symmetric(vertical: Insets.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              Insets.cardPad,
              Insets.sm,
              Insets.cardPad,
              Insets.xs,
            ),
            child: Text(bill.description, style: text.titleLarge),
          ),
          DetailRow(
            label: l10n.billsFieldDueDate,
            value: formatDate(bill.dueDate),
          ),
          DetailRow(
            label: l10n.billsFieldBilledAmount,
            value: formatPeso(bill.amount),
            tabular: true,
          ),
          DetailRow(
            label: l10n.billsLegendPaid,
            value: formatPeso(bill.approvedTotal),
            tabular: true,
          ),
          if (bill.pendingTotal > 0)
            DetailRow(
              label: l10n.billsPendingReviewLabel,
              value: formatPeso(bill.pendingTotal),
              tabular: true,
            ),
          if (!bill.isSettled && bill.remaining > 0)
            DetailRow(
              label: l10n.billsLegendRemaining,
              value: formatPeso(bill.remaining),
              tabular: true,
            ),
        ],
      ),
    );
  }
}

class _PaymentsCard extends StatelessWidget {
  const _PaymentsCard({required this.bill});

  final Bill bill;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    return AppCard(
      padding: const EdgeInsets.symmetric(vertical: Insets.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              Insets.cardPad,
              Insets.sm,
              Insets.cardPad,
              Insets.xs,
            ),
            child: Text(l10n.billsSectionPaymentHistory,
                style: text.titleLarge),
          ),
          if (bill.payments.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: Insets.cardPad,
                vertical: Insets.sm,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l10n.billsNoPaymentsYetTitle, style: text.titleMedium),
                  Gaps.h4,
                  Text(l10n.billsNoPaymentsYetBody, style: text.bodySmall),
                ],
              ),
            )
          else
            for (final payment in bill.payments) _PaymentRow(payment: payment),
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
    final l10n = context.l10n;
    final rejected = payment.status == PaymentStatus.rejected;
    final accepted = payment.status == PaymentStatus.accepted;
    final badge = paymentStatusBadge(context, payment.status);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListRow(
          // Settlement rows (deposit applied at move-out) have no proof photo.
          onTap: payment.isDepositSettlement
              ? null
              : () => showAuthImageViewer(context, payment.proofPath),
          title: formatPeso(payment.amount),
          subtitle: payment.isDepositSettlement
              ? l10n.paymentsDepositSettlementSubtitle
              : payment.decidedAt == null
                  ? l10n.paymentsSubmittedOn(
                      formatRelativeDate(l10n, payment.createdAt))
                  : l10n.paymentsSubmittedAndReviewed(
                      formatRelativeDate(l10n, payment.createdAt),
                      formatDate(payment.decidedAt!),
                    ),
          trailing: accepted
              ? Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    badge,
                    Gaps.w8,
                    _sharingReceipt
                        ? const SizedBox.square(
                            dimension: Sizes.control,
                            child: Center(
                              child: SizedBox.square(
                                dimension: IconSizes.md,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              ),
                            ),
                          )
                        : CircleButton(
                            icon: Icons.ios_share,
                            tooltip: l10n.paymentsShareReceiptTooltip,
                            color: colors.background,
                            onPressed: _shareReceipt,
                          ),
                  ],
                )
              : badge,
        ),
        if (rejected && payment.rejectReason != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              Insets.cardPad,
              0,
              Insets.cardPad,
              Insets.md,
            ),
            child: AppCard(
              nested: true,
              color: colors.overdueBg,
              padding: const EdgeInsets.all(Insets.md),
              child: Text(
                payment.rejectReason!,
                style: Theme.of(context)
                    .textTheme
                    .bodySmall!
                    .copyWith(color: colors.danger),
              ),
            ),
          ),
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
    final text = Theme.of(context).textTheme;
    final l10n = context.l10n;
    return AlertDialog(
      title: Text(l10n.billsVoidDialogTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.billsVoidDialogBody),
          if (widget.bill.approvedTotal > 0) ...[
            Gaps.h12,
            Text(
              l10n.billsVoidWarningAccepted,
              style: text.bodySmall!.copyWith(color: colors.danger),
            ),
          ],
          if (widget.bill.pendingTotal > 0) ...[
            Gaps.h12,
            Text(
              l10n.billsVoidWarningPending,
              style: text.bodySmall!.copyWith(color: colors.warning),
            ),
          ],
          Gaps.h16,
          TextField(
            controller: _reason,
            maxLines: 2,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: l10n.billsVoidReasonLabel,
              hintText: l10n.billsVoidReasonHint,
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.commonCancel),
        ),
        AppButton(
          kind: AppButtonKind.dangerConfirm,
          label: l10n.billsVoidBillAction,
          onPressed: _reason.text.trim().isEmpty
              ? null
              : () => Navigator.pop(context, _reason.text.trim()),
        ),
      ],
    );
  }
}
