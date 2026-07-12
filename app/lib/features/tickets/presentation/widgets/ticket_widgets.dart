import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formats.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../../../l10n/l10n.dart';
import '../../domain/models.dart';

/// MASTER.md semantic mapping: Resolved = success, In progress = accent
/// (being worked on), Open = warning (needs attention).
Color ticketStatusColor(BuildContext context, TicketStatus status) {
  final colors = context.colors;
  return switch (status) {
    TicketStatus.open => colors.warning,
    TicketStatus.inProgress => colors.accent,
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
    icon: ticketStatusIcon(status),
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

/// Feed-style ticket row shared by the tenant and owner lists; the owner
/// variant adds who filed it and where. Trailing carries the status badge
/// with the comment count tucked beneath it.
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
    final colors = context.colors;
    final theme = Theme.of(context);
    final meta = '${ticketCategoryLabel(context, ticket.category)} · '
        '${formatRelativeDate(context.l10n, ticket.createdAt)}';
    return Column(
      children: [
        ListTile(
          onTap: onTap,
          minVerticalPadding: 12,
          leading: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: colors.background,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: colors.divider, width: 0.5),
            ),
            child: Icon(
              ticketCategoryIcon(ticket.category),
              color: colors.textSecondary,
            ),
          ),
          title: Text(
            ticket.title,
            style: theme.textTheme.titleMedium,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: Text(
            showTenant
                ? '${ticket.tenantName} · ${ticket.roomName}, '
                    '${ticket.houseName}\n$meta'
                : meta,
            style: theme.textTheme.bodySmall!
                .copyWith(color: colors.textSecondary),
          ),
          isThreeLine: showTenant,
          trailing: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              ticketStatusBadge(context, ticket.status),
              if (ticket.commentCount > 0) ...[
                const SizedBox(height: 4),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.chat_bubble_outline,
                        size: 13, color: colors.textSecondary),
                    const SizedBox(width: 3),
                    Text('${ticket.commentCount}',
                        style: theme.textTheme.bodySmall),
                  ],
                ),
              ],
            ],
          ),
        ),
        Divider(height: 0.5, indent: 72, color: colors.divider),
      ],
    );
  }
}

/// Compact Open → In progress → Resolved lifecycle line for the detail
/// header. Completed steps render as success checks, the current step in its
/// status color, upcoming steps muted (color + icon + label, never color
/// alone).
class TicketStatusStepper extends StatelessWidget {
  const TicketStatusStepper({super.key, required this.status});

  final TicketStatus status;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final active = status.index;
    final steps = TicketStatus.values;
    return Row(
      children: [
        for (var i = 0; i < steps.length; i++) ...[
          if (i > 0)
            Expanded(
              child: Container(
                height: 1,
                margin: const EdgeInsets.symmetric(horizontal: 8),
                color: i <= active ? colors.success : colors.divider,
              ),
            ),
          _Step(
            label: ticketStatusLabel(context, steps[i]),
            icon: i < active
                ? Icons.check_circle
                : i == active
                    ? ticketStatusIcon(steps[i])
                    : Icons.radio_button_unchecked,
            color: i < active
                ? colors.success
                : i == active
                    ? ticketStatusColor(context, steps[i])
                    : colors.textSecondary,
            emphasized: i == active,
          ),
        ],
      ],
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({
    required this.label,
    required this.icon,
    required this.color,
    required this.emphasized,
  });

  final String label;
  final IconData icon;
  final Color color;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 4),
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall!.copyWith(
                color: color,
                fontWeight: emphasized ? FontWeight.w600 : FontWeight.w500,
              ),
        ),
      ],
    );
  }
}
