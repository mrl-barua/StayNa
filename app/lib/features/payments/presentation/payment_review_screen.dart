import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/file_share.dart';
import '../../../core/utils/formats.dart';
import '../../../core/widgets/async_states.dart';
import '../../../core/widgets/auth_image.dart';
import '../../../core/widgets/labeled_text_field.dart';
import '../../../core/widgets/section_widgets.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../l10n/l10n.dart';
import '../../bills/application/bills_providers.dart';
import '../../bills/domain/models.dart';
import '../../bills/presentation/widgets/badges.dart';
import '../../dashboard/application/dashboard_providers.dart';
import '../application/payments_providers.dart';
import '../data/payments_repository.dart';
import '../domain/models.dart';

/// Owner reviews one payment proof and accepts/rejects it. [payment] is the
/// fast path (tapped from the queue); when null — a cold notification/deep-link
/// tap — the payment is fetched by [paymentId] so the screen still resolves.
class PaymentReviewScreen extends ConsumerWidget {
  const PaymentReviewScreen({super.key, required this.paymentId, this.payment});

  final String paymentId;
  final PaymentReview? payment;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final passed = payment;
    if (passed != null) return _PaymentReviewBody(payment: passed);

    final l10n = context.l10n;
    final async = ref.watch(paymentByIdProvider(paymentId));
    return async.when(
      loading: () => Scaffold(
        appBar: AppBar(title: Text(l10n.paymentsReviewTitle)),
        body: const SkeletonList(),
      ),
      error: (error, _) => Scaffold(
        appBar: AppBar(title: Text(l10n.paymentsReviewTitle)),
        body: ErrorRetryView(
          error: error,
          onRetry: () => ref.invalidate(paymentByIdProvider(paymentId)),
        ),
      ),
      data: (resolved) => resolved == null
          ? Scaffold(
              appBar: AppBar(title: Text(l10n.paymentsGenericTitle)),
              body: EmptyStateView(
                icon: Icons.payments_outlined,
                title: l10n.paymentsNotFoundEmptyTitle,
                message: l10n.paymentsNotFoundEmptyMessage,
              ),
            )
          : _PaymentReviewBody(payment: resolved),
    );
  }
}

class _PaymentReviewBody extends ConsumerStatefulWidget {
  const _PaymentReviewBody({required this.payment});

  final PaymentReview payment;

  @override
  ConsumerState<_PaymentReviewBody> createState() => _PaymentReviewBodyState();
}

class _PaymentReviewBodyState extends ConsumerState<_PaymentReviewBody> {
  bool _busy = false;
  bool _sharingReceipt = false;

  Future<void> _shareReceipt(PaymentReview payment) async {
    setState(() => _sharingReceipt = true);
    try {
      final bytes =
          await ref.read(paymentsRepositoryProvider).receiptPdf(payment.id);
      await shareBytes(
        bytes: bytes,
        filename: 'receipt-${payment.id}.pdf',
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

  Future<void> _decide(Future<void> Function() action, String message) async {
    setState(() => _busy = true);
    try {
      await action();
      // A decision moves a row out of Pending and into History — refresh both.
      ref.invalidate(pendingPaymentsProvider);
      ref.invalidate(paymentHistoryProvider);
      // An accepted payment changes the bill's paid state everywhere it shows
      // (tab caches stay alive under the StatefulShellRoute) — mirror the
      // void-bill invalidation set.
      ref.invalidate(billDetailProvider(widget.payment.billId));
      ref.invalidate(tenancyBillsProvider);
      ref.invalidate(ownerBillsProvider);
      ref.invalidate(dashboardSummaryProvider);
      if (mounted) {
        context.pop();
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(message)));
      }
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(apiErrorMessage(e))));
      }
    }
  }

  /// Accepting a payment posts it to the ledger, so confirm first — mirrors the
  /// reject flow's reason sheet (both money actions are gated).
  Future<void> _accept(PaymentReview payment) async {
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.paymentsAcceptDialogTitle),
        content: Text(
          l10n.paymentsAcceptDialogBody(
            formatPeso(payment.amount),
            payment.tenantName,
            payment.billDescription,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(l10n.paymentsAcceptButton),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _decide(
      () => ref.read(paymentsRepositoryProvider).accept(payment.id),
      l10n.paymentsAcceptedSnackbar,
    );
  }

  Future<void> _openRejectSheet(PaymentReview payment) async {
    final reason = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => const _RejectReasonSheet(),
    );
    if (reason == null || !mounted) return;
    await _decide(
      () => ref
          .read(paymentsRepositoryProvider)
          .reject(payment.id, reason: reason),
      context.l10n.paymentsRejectedSnackbar,
    );
  }

  @override
  Widget build(BuildContext context) {
    final payment = widget.payment;
    final theme = Theme.of(context);
    final colors = context.colors;
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.paymentsReviewTitle),
        actions: [
          if (payment.status == PaymentStatus.accepted)
            _sharingReceipt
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
                    tooltip: l10n.paymentsShareReceiptTooltip,
                    icon: const Icon(Icons.receipt_long_outlined),
                    onPressed: () => _shareReceipt(payment),
                  ),
        ],
      ),
      body: ListView(
        children: [
          // Settlement rows (deposit/advance applied at move-out) carry no
          // proof photo — show a labeled placeholder instead of a broken image.
          if (payment.isDepositSettlement)
            AspectRatio(
              aspectRatio: 4 / 3,
              child: ColoredBox(
                color: colors.background,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.savings_outlined,
                        size: 48, color: colors.textSecondary),
                    const SizedBox(height: 8),
                    Text(
                      l10n.paymentsDepositSettlementSubtitle,
                      style: theme.textTheme.bodyMedium!
                          .copyWith(color: colors.textSecondary),
                    ),
                  ],
                ),
              ),
            )
          else
            GestureDetector(
              onTap: () => showAuthImageViewer(context, payment.proofPath),
              child: AspectRatio(
                aspectRatio: 4 / 3,
                child: AuthImage(path: payment.proofPath),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Row(
              children: [
                Text(formatPeso(payment.amount),
                    style: theme.textTheme.headlineMedium),
                const SizedBox(width: 12),
                paymentStatusBadge(context, payment.status),
              ],
            ),
          ),
          if (payment.status == PaymentStatus.rejected &&
              payment.rejectReason != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                payment.rejectReason!,
                style: theme.textTheme.bodyMedium!
                    .copyWith(color: colors.danger),
              ),
            ),
          SectionHeader(title: l10n.billsDetailsSectionTitle),
          DetailRow(labelWidth: 96,
              label: l10n.paymentsFieldTenant, value: payment.tenantName),
          DetailRow(labelWidth: 96,
              label: l10n.paymentsFieldRoom,
              value: '${payment.roomName}, ${payment.houseName}'),
          DetailRow(labelWidth: 96,
            label: l10n.paymentsFieldBill,
            value: '${payment.billDescription} '
                '(${formatPeso(payment.billAmount)})',
          ),
          DetailRow(labelWidth: 96,
              label: l10n.paymentsFieldBillDue,
              value: formatDate(payment.billDueDate)),
          DetailRow(labelWidth: 96,
              label: l10n.paymentsFieldSubmitted,
              value: formatDate(payment.createdAt)),
          if (payment.decidedAt != null)
            DetailRow(labelWidth: 96,
                label: l10n.paymentsFieldDecided,
                value: formatDate(payment.decidedAt!)),
          const SizedBox(height: 24),
        ],
      ),
      bottomNavigationBar: payment.isPending
          ? SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed:
                            _busy ? null : () => _openRejectSheet(payment),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: colors.danger,
                        ),
                        child: Text(l10n.paymentsRejectButton),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton(
                        onPressed: _busy ? null : () => _accept(payment),
                        child: _busy
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: Colors.white),
                              )
                            : Text(l10n.paymentsAcceptButton),
                      ),
                    ),
                  ],
                ),
              ),
            )
          : null,
    );
  }
}

/// Rejection requires a reason shown to the tenant (DESIGN.md).
class _RejectReasonSheet extends StatefulWidget {
  const _RejectReasonSheet();

  @override
  State<_RejectReasonSheet> createState() => _RejectReasonSheetState();
}

class _RejectReasonSheetState extends State<_RejectReasonSheet> {
  final _reason = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  void _confirm() {
    final reason = _reason.text.trim();
    if (reason.isEmpty) {
      setState(
          () => _error = context.l10n.paymentsRejectReasonRequired);
      return;
    }
    Navigator.pop(context, reason);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LabeledTextField(
              label: l10n.paymentsRejectReasonLabel,
              controller: _reason,
              hint: l10n.paymentsRejectReasonHint,
              errorText: _error,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _confirm(),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _confirm,
              style: FilledButton.styleFrom(
                backgroundColor: context.colors.danger,
              ),
              child: Text(l10n.paymentsRejectPaymentButton),
            ),
          ],
        ),
      ),
    );
  }
}
