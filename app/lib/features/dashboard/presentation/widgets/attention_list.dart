import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/formats.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/list_row.dart';
import '../../../../l10n/l10n.dart';
import '../../domain/dashboard_summary.dart';

/// "Needs attention" list: the few things the owner should act on. Each row
/// jumps to where it can be acted on — payments to the review queue, overdue
/// bills to the arrears report, tickets to the queue. Shows an all-clear when
/// empty.
class AttentionList extends StatelessWidget {
  const AttentionList({super.key, required this.summary});

  final DashboardSummary summary;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;

    if (!summary.hasAttentionItems) {
      return AppCard(
        child: Text(
          l10n.dashboardAllCaughtUpMessage,
          style: text.bodyLarge!.copyWith(color: context.colors.textSecondary),
        ),
      );
    }

    return AppCard(
      padding: const EdgeInsets.symmetric(vertical: Insets.sm),
      child: Column(
        children: [
          if (summary.pendingPayments.count > 0)
            ListRow(
              title: l10n.dashboardPaymentsToReviewLabel,
              trailing: Text(
                l10n.dashboardAttentionCountAndAmount(
                  summary.pendingPayments.count,
                  formatPeso(summary.pendingPayments.total),
                ),
                style: text.labelMedium,
              ),
              chevron: true,
              onTap: () => context.go('/o/payments'),
            ),
          if (summary.overdueBills.count > 0)
            ListRow(
              title: l10n.dashboardOverdueBillsLabel,
              trailing: Text(
                l10n.dashboardAttentionCountAndAmount(
                  summary.overdueBills.count,
                  formatPeso(summary.overdueBills.total),
                ),
                style: text.labelMedium,
              ),
              chevron: true,
              onTap: () => context.push('/o/dashboard/arrears'),
            ),
          if (summary.openTickets > 0)
            ListRow(
              title: l10n.dashboardOpenTicketsLabel,
              trailing:
                  Text('${summary.openTickets}', style: text.labelMedium),
              chevron: true,
              onTap: () => context.go('/o/tickets'),
            ),
        ],
      ),
    );
  }
}
