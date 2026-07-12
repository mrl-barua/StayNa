import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formats.dart';
import '../../../../l10n/l10n.dart';
import '../../domain/dashboard_summary.dart';

/// "Needs attention" list: the few things the owner should act on. Each row
/// jumps to where it can be acted on — payments to the review queue, overdue
/// bills to the owner-wide bills screen (pre-filtered), tickets to the queue.
/// Shows an all-clear when empty.
class AttentionList extends StatelessWidget {
  const AttentionList({super.key, required this.summary});

  final DashboardSummary summary;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;

    if (!summary.hasAttentionItems) {
      return const _AllCaughtUp();
    }

    final rows = <Widget>[
      if (summary.pendingPayments.count > 0)
        _AttentionRow(
          icon: Icons.payments_outlined,
          color: colors.accent,
          title: l10n.dashboardPaymentsToReviewLabel,
          detail: l10n.dashboardAttentionCountAndAmount(
            summary.pendingPayments.count,
            formatPeso(summary.pendingPayments.total),
          ),
          onTap: () => context.go('/o/payments'),
        ),
      if (summary.overdueBills.count > 0)
        _AttentionRow(
          icon: Icons.warning_amber_outlined,
          color: colors.danger,
          title: l10n.dashboardOverdueBillsLabel,
          detail: l10n.dashboardAttentionCountAndAmount(
            summary.overdueBills.count,
            formatPeso(summary.overdueBills.total),
          ),
          onTap: () => context.push('/o/dashboard/arrears'),
        ),
      if (summary.openTickets > 0)
        _AttentionRow(
          icon: Icons.confirmation_number_outlined,
          color: colors.warning,
          title: l10n.dashboardOpenTicketsLabel,
          detail: '${summary.openTickets}',
          onTap: () => context.go('/o/tickets'),
        ),
    ];

    return Card(
      margin: EdgeInsets.zero,
      child: Column(children: rows),
    );
  }
}

class _AttentionRow extends StatelessWidget {
  const _AttentionRow({
    required this.icon,
    required this.color,
    required this.title,
    required this.detail,
    this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String detail;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.colors;
    return ListTile(
      onTap: onTap,
      leading: Icon(icon, color: color),
      title: Text(title, style: theme.textTheme.bodyLarge),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(detail,
              style: theme.textTheme.bodyMedium!
                  .copyWith(color: colors.textSecondary)),
          if (onTap != null) ...[
            const SizedBox(width: 4),
            Icon(Icons.chevron_right, size: 18, color: colors.textSecondary),
          ],
        ],
      ),
    );
  }
}

class _AllCaughtUp extends StatelessWidget {
  const _AllCaughtUp();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.colors;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Icon(Icons.check_circle_outline, color: colors.success),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                context.l10n.dashboardAllCaughtUpMessage,
                style: theme.textTheme.bodyMedium,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
