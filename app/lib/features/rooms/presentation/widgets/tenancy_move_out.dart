import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/api/api_client.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/formats.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/labeled_text_field.dart';
import '../../../../l10n/l10n.dart';
import '../../../bills/application/bills_providers.dart';
import '../../../dashboard/application/dashboard_providers.dart';
import '../../../subscription/application/subscription_providers.dart';
import '../../application/rooms_providers.dart';
import '../../data/rooms_repository.dart';
import '../../domain/models.dart';

/// Confirm-then-archive for a tenancy (move out, or cancel a pending invite),
/// shared by the room detail's tenant actions and the tenancy detail screen.
/// The dialog takes an optional note and, when a deposit/advance is held, the
/// option to apply it to outstanding bills. [onArchived] runs after success.
Future<void> confirmMoveOut(
  BuildContext context,
  WidgetRef ref, {
  required String roomId,
  required Tenancy tenancy,
  VoidCallback? onArchived,
}) async {
  final l10n = context.l10n;
  final noteController = TextEditingController();
  final isInvite = tenancy.status == TenancyStatus.invited;
  final heldTotal = tenancy.depositHeld + tenancy.advanceHeld;
  final canApplyHeld = !isInvite && heldTotal > 0;
  // Captured by the checkbox inside the dialog; read after it confirms.
  var applyHeld = false;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (dialogContext, setDialogState) => AlertDialog(
        title: Text(
          isInvite
              ? l10n.inviteCancelConfirmTitle(tenancy.tenantName)
              : l10n.tenancyMoveOutConfirmTitle(tenancy.tenantName),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isInvite
                    ? l10n.inviteCancelConfirmBody
                    : l10n.tenancyMoveOutConfirmBody,
              ),
              if (canApplyHeld) ...[
                Gaps.h8,
                CheckboxListTile(
                  value: applyHeld,
                  onChanged: (value) =>
                      setDialogState(() => applyHeld = value ?? false),
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: Text(
                    l10n.tenancyApplyHeldFundsTitle(formatPeso(heldTotal)),
                  ),
                  subtitle: _OutstandingHint(tenancyId: tenancy.id),
                ),
              ],
              Gaps.h8,
              LabeledTextField(
                label: l10n.tenancyMoveOutNoteLabel,
                controller: noteController,
                hint: isInvite ? null : l10n.tenancyMoveOutNoteHint,
                textCapitalization: TextCapitalization.sentences,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(l10n.tenancyKeepAction),
          ),
          AppButton(
            kind: AppButtonKind.dangerConfirm,
            label:
                isInvite ? l10n.inviteCancelAction : l10n.tenancyMoveOutAction,
            onPressed: () => Navigator.pop(dialogContext, true),
          ),
        ],
      ),
    ),
  );
  if (confirmed != true) {
    noteController.dispose();
    return;
  }
  try {
    final settlement = await ref.read(roomsRepositoryProvider).archiveTenancy(
          tenancy.id,
          moveOutNote: noteController.text.trim(),
          applyHeldFunds: applyHeld,
        );
    ref.invalidate(roomDetailProvider(roomId));
    ref.invalidate(roomsOverviewProvider);
    // Freeing a slot moves the occupancy KPI and the plan's tenant count.
    ref.invalidate(dashboardSummaryProvider);
    ref.invalidate(subscriptionProvider);
    // Ghost bills are voided and settlement payments may have landed.
    ref.invalidate(tenancyBillsProvider(tenancy.id));
    if (context.mounted) {
      final message = isInvite
          ? l10n.inviteCancelledSnack
          : settlement == null
              ? l10n.tenancyMovedOutSnack(tenancy.tenantName)
              : l10n.tenancyMovedOutWithSettlementSnack(
                    tenancy.tenantName,
                    formatPeso(settlement.appliedTotal),
                  ) +
                  (settlement.refundDue > 0
                      ? l10n.tenancyRefundDueSuffix(
                          formatPeso(settlement.refundDue),
                        )
                      : '');
      // The root messenger outlives a screen that [onArchived] pops.
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
      onArchived?.call();
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(apiErrorMessage(e, l10n))));
    }
  } finally {
    noteController.dispose();
  }
}

/// Live "Outstanding: ₱X" line under the apply-held-funds checkbox, so the
/// owner sees what the deposit would cover before confirming. Non-blocking:
/// while loading or on error the choice is still available.
class _OutstandingHint extends ConsumerWidget {
  const _OutstandingHint({required this.tenancyId});

  final String tenancyId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bills = ref.watch(tenancyBillsProvider(tenancyId));
    final l10n = context.l10n;
    return Text(
      bills.when(
        loading: () => l10n.tenancyCheckingOutstanding,
        error: (_, __) => l10n.tenancyAppliedOldestFirst,
        data: (list) {
          final outstanding = list.fold<double>(
            0,
            (sum, bill) => sum + bill.remaining,
          );
          return outstanding > 0
              ? l10n.tenancyOutstandingAmount(formatPeso(outstanding))
              : l10n.tenancyNoOutstanding;
        },
      ),
    );
  }
}
