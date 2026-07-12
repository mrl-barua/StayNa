import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../../../l10n/l10n.dart';
import '../../domain/models.dart';

/// Color + icon + label per MASTER.md — never color alone.
StatusBadge orderStatusBadge(BuildContext context, OrderStatus status) {
  final colors = context.colors;
  return StatusBadge(
    label: orderStatusLabel(context, status),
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

/// Localized display label for an [OrderStatus].
String orderStatusLabel(BuildContext context, OrderStatus status) {
  final l10n = context.l10n;
  return switch (status) {
    OrderStatus.pending => l10n.orderStatusPending,
    OrderStatus.confirmed => l10n.orderStatusConfirmed,
    OrderStatus.fulfilled => l10n.orderStatusFulfilled,
    OrderStatus.declined => l10n.orderStatusDeclined,
    OrderStatus.cancelled => l10n.orderStatusCancelled,
    OrderStatus.refunded => l10n.orderStatusRefunded,
  };
}

/// Localized display label for an [OrderSlot].
String orderSlotLabel(BuildContext context, OrderSlot slot) {
  final l10n = context.l10n;
  return switch (slot) {
    OrderSlot.morning => l10n.orderSlotMorning,
    OrderSlot.afternoon => l10n.orderSlotAfternoon,
    OrderSlot.evening => l10n.orderSlotEvening,
  };
}
