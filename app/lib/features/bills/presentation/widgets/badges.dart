import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../../../l10n/l10n.dart';
import '../../domain/models.dart';

/// Localized bill status label — the enum itself has no BuildContext.
String billStatusLabel(BuildContext context, BillStatus status) {
  final l10n = context.l10n;
  return switch (status) {
    BillStatus.unpaid => l10n.billsStatusUnpaid,
    BillStatus.partial => l10n.billsStatusPartial,
    BillStatus.paid => l10n.billsStatusPaid,
    BillStatus.overdue => l10n.billsStatusOverdue,
  };
}

/// MASTER.md semantic mapping: Paid/Accepted = success, Partial/Pending =
/// warning, Overdue/Rejected = danger; not-yet-due Unpaid stays neutral.
StatusBadge billStatusBadge(BuildContext context, BillStatus status) {
  final colors = context.colors;
  return StatusBadge(
    label: billStatusLabel(context, status),
    color: switch (status) {
      BillStatus.paid => colors.success,
      BillStatus.partial => colors.warning,
      BillStatus.overdue => colors.danger,
      BillStatus.unpaid => colors.textSecondary,
    },
    icon: switch (status) {
      BillStatus.paid => Icons.check_circle_outline,
      BillStatus.partial => Icons.timelapse,
      BillStatus.overdue => Icons.error_outline,
      BillStatus.unpaid => Icons.schedule,
    },
  );
}

/// Icon per bill category, for list/detail headers.
extension BillTypeIcon on BillType {
  IconData get icon => switch (this) {
        BillType.rent => Icons.home_outlined,
        BillType.guest => Icons.group_outlined,
        BillType.extra => Icons.receipt_long_outlined,
        BillType.order => Icons.shopping_cart_outlined,
      };
}

/// Localized "Type" row label — the enum itself has no BuildContext.
String billTypeLabel(BuildContext context, BillType type) {
  final l10n = context.l10n;
  return switch (type) {
    BillType.rent => l10n.billsTypeLabelRent,
    BillType.guest => l10n.billsTypeLabelGuest,
    BillType.extra => l10n.billsTypeLabelExtra,
    BillType.order => l10n.billsTypeLabelOrder,
  };
}

/// Localized card/header subtitle — the enum itself has no BuildContext.
String billTypeSubtitle(BuildContext context, BillType type) {
  final l10n = context.l10n;
  return switch (type) {
    BillType.rent => l10n.billsTypeSubtitleRent,
    // Same copy as the label — a guest fee reads the same either way.
    BillType.guest => l10n.billsTypeLabelGuest,
    BillType.extra => l10n.billsTypeSubtitleExtra,
    BillType.order => l10n.billsTypeSubtitleOrder,
  };
}

/// Localized payment status label — the enum itself has no BuildContext.
String paymentStatusLabel(BuildContext context, PaymentStatus status) {
  final l10n = context.l10n;
  return switch (status) {
    PaymentStatus.accepted => l10n.paymentsStatusAccepted,
    PaymentStatus.pending => l10n.paymentsStatusPending,
    PaymentStatus.rejected => l10n.paymentsStatusRejected,
  };
}

StatusBadge paymentStatusBadge(BuildContext context, PaymentStatus status) {
  final colors = context.colors;
  return StatusBadge(
    label: paymentStatusLabel(context, status),
    color: switch (status) {
      PaymentStatus.accepted => colors.success,
      PaymentStatus.pending => colors.warning,
      PaymentStatus.rejected => colors.danger,
    },
    icon: switch (status) {
      PaymentStatus.accepted => Icons.check_circle_outline,
      PaymentStatus.pending => Icons.schedule,
      PaymentStatus.rejected => Icons.cancel_outlined,
    },
  );
}
