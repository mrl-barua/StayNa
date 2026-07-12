import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../../../l10n/l10n.dart';
import '../../domain/models.dart';

/// Localized display label for a visitor pass lifecycle status.
String visitorPassStatusLabel(BuildContext context, VisitorPassStatus status) {
  final l10n = context.l10n;
  return switch (status) {
    VisitorPassStatus.pending => l10n.visitorPassStatusPending,
    VisitorPassStatus.approved => l10n.visitorPassStatusApproved,
    VisitorPassStatus.denied => l10n.visitorPassStatusDenied,
    VisitorPassStatus.cancelled => l10n.visitorPassStatusCancelled,
  };
}

/// MASTER.md semantic mapping: Approved = success, Pending = warning,
/// Denied = danger; Cancelled stays neutral.
StatusBadge visitorPassStatusBadge(
  BuildContext context,
  VisitorPassStatus status,
) {
  final colors = context.colors;
  return StatusBadge(
    label: visitorPassStatusLabel(context, status),
    color: switch (status) {
      VisitorPassStatus.approved => colors.success,
      VisitorPassStatus.pending => colors.warning,
      VisitorPassStatus.denied => colors.danger,
      VisitorPassStatus.cancelled => colors.textSecondary,
    },
    icon: switch (status) {
      VisitorPassStatus.approved => Icons.check_circle_outline,
      VisitorPassStatus.pending => Icons.schedule,
      VisitorPassStatus.denied => Icons.cancel_outlined,
      VisitorPassStatus.cancelled => Icons.block,
    },
  );
}
