import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../domain/models.dart';

/// MASTER.md semantic mapping: Paid/Accepted = success, Partial/Pending =
/// warning, Overdue/Rejected = danger; not-yet-due Unpaid stays neutral.
StatusBadge billStatusBadge(BuildContext context, BillStatus status) {
  final colors = context.colors;
  return StatusBadge(
    label: status.label,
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

StatusBadge paymentStatusBadge(BuildContext context, PaymentStatus status) {
  final colors = context.colors;
  return StatusBadge(
    label: status.label,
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
