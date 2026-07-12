import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../domain/models.dart';

/// Color + icon + label per MASTER.md — never color alone.
StatusBadge orderStatusBadge(BuildContext context, OrderStatus status) {
  final colors = context.colors;
  return StatusBadge(
    label: status.label,
    color: switch (status) {
      OrderStatus.pending => colors.warning,
      OrderStatus.confirmed => colors.accent,
      OrderStatus.fulfilled => colors.success,
      OrderStatus.declined => colors.danger,
      OrderStatus.cancelled => colors.textSecondary,
      OrderStatus.refunded => colors.danger,
    },
    icon: switch (status) {
      OrderStatus.pending => Icons.schedule,
      OrderStatus.confirmed => Icons.check_circle_outline,
      OrderStatus.fulfilled => Icons.local_shipping_outlined,
      OrderStatus.declined => Icons.cancel_outlined,
      OrderStatus.cancelled => Icons.block,
      OrderStatus.refunded => Icons.replay_outlined,
    },
  );
}
