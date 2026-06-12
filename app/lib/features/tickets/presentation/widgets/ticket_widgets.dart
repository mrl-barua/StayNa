import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formats.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../domain/models.dart';

/// MASTER.md semantic mapping: Resolved = success, In progress = accent
/// (being worked on), Open = warning (needs attention).
StatusBadge ticketStatusBadge(BuildContext context, TicketStatus status) {
  final colors = context.colors;
  return StatusBadge(
    label: status.label,
    color: switch (status) {
      TicketStatus.open => colors.warning,
      TicketStatus.inProgress => colors.accent,
      TicketStatus.resolved => colors.success,
    },
  );
}

IconData ticketCategoryIcon(TicketCategory category) => switch (category) {
      TicketCategory.maintenance => Icons.build_outlined,
      TicketCategory.neighbor => Icons.volume_up_outlined,
      TicketCategory.billing => Icons.receipt_long_outlined,
      TicketCategory.other => Icons.help_outline,
    };

/// Feed-style ticket row shared by the tenant and owner lists; the owner
/// variant adds who filed it and where.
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
    final meta = StringBuffer(
        '${ticket.category.label} · Filed ${formatDate(ticket.createdAt)}');
    if (ticket.commentCount > 0) {
      meta.write(
          ' · ${ticket.commentCount} comment${ticket.commentCount == 1 ? '' : 's'}');
    }
    return Column(
      children: [
        ListTile(
          onTap: onTap,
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
          title: Text(ticket.title, style: theme.textTheme.titleMedium),
          subtitle: Text(
            showTenant
                ? '${ticket.tenantName} · ${ticket.roomName}, '
                    '${ticket.houseName}\n$meta'
                : meta.toString(),
            style: theme.textTheme.bodySmall!
                .copyWith(color: colors.textSecondary),
          ),
          isThreeLine: showTenant,
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ticketStatusBadge(context, ticket.status),
              const SizedBox(width: 4),
              Icon(Icons.chevron_right, color: colors.textSecondary),
            ],
          ),
        ),
        Divider(height: 0.5, indent: 72, color: colors.divider),
      ],
    );
  }
}
