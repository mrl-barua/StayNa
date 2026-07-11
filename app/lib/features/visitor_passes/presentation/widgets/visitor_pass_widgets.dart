import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../domain/models.dart';

/// MASTER.md semantic mapping: Approved = success, Pending = warning,
/// Denied = danger; Cancelled stays neutral.
StatusBadge visitorPassStatusBadge(
  BuildContext context,
  VisitorPassStatus status,
) {
  final colors = context.colors;
  return StatusBadge(
    label: status.label,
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
