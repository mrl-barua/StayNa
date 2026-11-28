import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/formats.dart';
import '../../../../core/widgets/list_row.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../../../l10n/l10n.dart';
import '../../domain/models.dart';

/// MASTER.md status chips: Open = neutral, In progress = info,
/// Resolved = success.
Color ticketStatusColor(BuildContext context, TicketStatus status) {
  final colors = context.colors;
  return switch (status) {
    TicketStatus.open => colors.textSecondary,
    TicketStatus.inProgress => colors.info,
    TicketStatus.resolved => colors.success,
  };
}

IconData ticketStatusIcon(TicketStatus status) => switch (status) {
      TicketStatus.open => Icons.error_outline,
      TicketStatus.inProgress => Icons.timelapse,
      TicketStatus.resolved => Icons.check_circle_outline,
    };

/// Localized display label for a ticket lifecycle status.
String ticketStatusLabel(BuildContext context, TicketStatus status) {
  final l10n = context.l10n;
  return switch (status) {
    TicketStatus.open => l10n.ticketsStatusOpen,
    TicketStatus.inProgress => l10n.ticketsStatusInProgress,
    TicketStatus.resolved => l10n.ticketsStatusResolved,
  };
}

StatusBadge ticketStatusBadge(BuildContext context, TicketStatus status) {
  return StatusBadge(
    label: ticketStatusLabel(context, status),
    color: ticketStatusColor(context, status),
  );
}

IconData ticketCategoryIcon(TicketCategory category) => switch (category) {
      TicketCategory.maintenance => Icons.build_outlined,
      TicketCategory.neighbor => Icons.volume_up_outlined,
      TicketCategory.billing => Icons.receipt_long_outlined,
      TicketCategory.other => Icons.help_outline,
    };

/// Localized display label for a ticket category.
String ticketCategoryLabel(BuildContext context, TicketCategory category) {
  final l10n = context.l10n;
  return switch (category) {
    TicketCategory.maintenance => l10n.ticketsCategoryMaintenance,
    TicketCategory.neighbor => l10n.ticketsCategoryNeighbor,
    TicketCategory.billing => l10n.ticketsCategoryBilling,
    TicketCategory.other => l10n.ticketsCategoryOther,
  };
}

/// Ticket row shared by the tenant and owner lists; the owner variant adds
/// who filed it and where. Trailing carries the status chip with the comment
/// count beneath it. Sits in an `AppCard` with vertical-only padding.
class TicketRow extends StatelessWidget {
  const TicketRow({
    super.key,
    required this.ticket,
    required this.onTap,
    this.showTenant = false,
  });

  final Ticket ticket;
  final VoidCallback onTap;
  final bool showTenant;

  @override
  Widget build(BuildContext context) {
    final meta = '${ticketCategoryLabel(context, ticket.category)} · '
        '${formatRelativeDate(context.l10n, ticket.createdAt)}';
    return ListRow(
      onTap: onTap,
      title: ticket.title,
      subtitle: showTenant
          ? '${ticket.tenantName} · ${ticket.roomName}, '
              '${ticket.houseName}\n$meta'
          : meta,
      trailing: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          ticketStatusBadge(context, ticket.status),
          if (ticket.commentCount > 0) ...[
            Gaps.h4,
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.chat_bubble_outline,
                  size: IconSizes.sm,
                  color: context.colors.textSecondary,
                ),
                Gaps.w4,
                Text(
                  '${ticket.commentCount}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Open → In progress → Resolved as three pill bars with their labels: steps
/// already reached are filled and their labels set in the stronger weight,
/// upcoming steps sit on the sunk tone with muted labels (the word and the
/// weight carry the state, colour only backs it up).
class TicketStatusStepper extends StatelessWidget {
  const TicketStatusStepper({super.key, required this.status});

  final TicketStatus status;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = Theme.of(context).textTheme;
    final active = status.index;
    final steps = TicketStatus.values;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < steps.length; i++) ...[
          if (i > 0) Gaps.w8,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  height: Insets.sm,
                  decoration: ShapeDecoration(
                    shape: const StadiumBorder(),
                    color: i > active
                        ? colors.sunk
                        // The current step takes its status colour; Open's
                        // neutral would read as "not reached", so it is ink.
                        : i == active && i > 0
                            ? ticketStatusColor(context, steps[i])
                            : colors.textPrimary,
                  ),
                ),
                Gaps.h8,
                Text(
                  ticketStatusLabel(context, steps[i]),
                  style: i > active
                      ? text.bodySmall
                      : text.labelSmall!.copyWith(color: colors.textPrimary),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
