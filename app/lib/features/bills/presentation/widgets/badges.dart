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
  );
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
  );
}
