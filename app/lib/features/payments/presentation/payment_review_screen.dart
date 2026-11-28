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
import '../../../core/widgets/auth_image.dart';
import '../../../core/widgets/labeled_text_field.dart';
import '../../../core/widgets/pill_nav_bar.dart';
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
        appBar: AppTopBar(title: l10n.paymentsReviewTitle),
        body: const SkeletonList(),
      ),
      error: (error, _) => Scaffold(
        appBar: AppTopBar(title: l10n.paymentsReviewTitle),
        body: ErrorRetryView(
          error: error,
          onRetry: () => ref.invalidate(paymentByIdProvider(paymentId)),
        ),
      ),
      data: (resolved) => resolved == null
          ? Scaffold(
              appBar: AppTopBar(title: l10n.paymentsGenericTitle),
              body: EmptyStateView(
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
      appBar: AppTopBar(
        title: l10n.paymentsReviewTitle,
        actions: [
          Center(child: paymentStatusBadge(context, payment.status)),
          if (payment.status == PaymentStatus.accepted)
            _sharingReceipt
                ? const SizedBox.square(
                    dimension: Sizes.control,
                    child: Center(
                      child: SizedBox.square(
                        dimension: IconSizes.md,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    ),
                  )
                : CircleButton(
                    icon: Icons.ios_share,
                    tooltip: l10n.paymentsShareReceiptTooltip,
                    onPressed: () => _shareReceipt(payment),
                  ),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          Insets.lg,
          Insets.sm,
          Insets.lg,
          navBarInset(context),
        ),
        children: [
          HeroCard(
            label: l10n.paymentsReviewHeroLabel(payment.tenantName),
            amount: formatPeso(payment.amount),
            note: l10n.paymentsReviewHeroNote(
              payment.billDescription,
              formatPeso(payment.billAmount),
            ),
          ),
          Gaps.h12,
          // Settlement rows (deposit/advance applied at move-out) carry no
          // proof photo — say so in the photo's place.
          if (payment.isDepositSettlement)
            AppCard(
              color: colors.sunk,
              child: Text(
                l10n.paymentsDepositSettlementSubtitle,
                style: theme.textTheme.bodyMedium,
              ),
            )
          else
            ClipRRect(
              borderRadius: AppRadius.cardAll,
              child: GestureDetector(
                onTap: () => showAuthImageViewer(context, payment.proofPath),
                child: AspectRatio(
                  aspectRatio: 4 / 3,
                  child: AuthImage(path: payment.proofPath),
                ),
              ),
            ),
          Gaps.h12,
          AppCard(
            padding: const EdgeInsets.symmetric(vertical: Insets.sm),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DetailRow(
                  label: l10n.paymentsFieldRoom,
                  value: '${payment.roomName}, ${payment.houseName}',
                ),
                DetailRow(
                  label: l10n.paymentsFieldBillDue,
                  value: formatDate(payment.billDueDate),
                ),
                DetailRow(
                  label: l10n.paymentsFieldSubmitted,
                  value: formatDate(payment.createdAt),
                ),
                if (payment.decidedAt != null)
                  DetailRow(
                    label: l10n.paymentsFieldDecided,
                    value: formatDate(payment.decidedAt!),
                  ),
                if (payment.status == PaymentStatus.rejected &&
                    payment.rejectReason != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      Insets.cardPad,
                      Insets.xs,
                      Insets.cardPad,
                      Insets.md,
                    ),
                    child: AppCard(
                      nested: true,
                      color: colors.overdueBg,
                      padding: const EdgeInsets.all(Insets.md),
                      child: Text(
                        payment.rejectReason!,
                        style: theme.textTheme.bodySmall!
                            .copyWith(color: colors.danger),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: payment.isPending
          ? BottomActions(
              children: [
                AppButton(
                  kind: AppButtonKind.danger,
                  large: true,
                  label: l10n.paymentsRejectButton,
                  onPressed: _busy ? null : () => _openRejectSheet(payment),
                ),
                AppButton(
                  large: true,
                  busy: _busy,
                  label: l10n.paymentsAcceptButton,
                  onPressed: () => _accept(payment),
                ),
              ],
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
        left: Insets.lg,
        right: Insets.lg,
        top: Insets.lg,
        bottom: MediaQuery.of(context).viewInsets.bottom + Insets.lg,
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
            Gaps.h16,
            AppButton(
              kind: AppButtonKind.dangerConfirm,
              label: l10n.paymentsRejectPaymentButton,
              onPressed: _confirm,
            ),
          ],
        ),
      ),
    );
  }
}
