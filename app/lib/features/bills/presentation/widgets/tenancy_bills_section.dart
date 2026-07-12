import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formats.dart';
import '../../../../core/widgets/async_states.dart';
import '../../../../core/widgets/section_widgets.dart';
import '../../../../l10n/l10n.dart';
import '../../application/bills_providers.dart';
import '../../domain/models.dart';
import 'badges.dart';

/// Owner-facing bill history for one tenancy: the 5 most recent bills with an
/// in-place "Show all" expander and an Add-charge entry point. Embedded in
/// TenantDetailScreen between the Guests and Statement sections.
class TenancyBillsSection extends ConsumerStatefulWidget {
  const TenancyBillsSection({
    super.key,
    required this.tenancyId,
    required this.roomId,
    required this.canAdd,
  });

  final String tenancyId;
  final String roomId;

  /// Archived tenancies cannot receive new charges (server-enforced too).
  final bool canAdd;

  @override
  ConsumerState<TenancyBillsSection> createState() =>
      _TenancyBillsSectionState();
}

class _TenancyBillsSectionState extends ConsumerState<TenancyBillsSection> {
  static const _collapsedCount = 5;
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final bills = ref.watch(tenancyBillsProvider(widget.tenancyId));
    final l10n = context.l10n;
    return Column(
      children: [
        SectionHeader(
          title: l10n.tabBills,
          trailing: widget.canAdd
              ? TextButton(
                  onPressed: () => context.push(
                    '/o/rooms/room/${widget.roomId}'
                    '/tenancy/${widget.tenancyId}/add-charge',
                  ),
                  child: Text(l10n.billsAddChargeAction),
                )
              : null,
        ),
        bills.when(
          loading: () => const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (error, _) => SectionError(
            error: error,
            onRetry: () =>
                ref.invalidate(tenancyBillsProvider(widget.tenancyId)),
          ),
          data: (list) {
            if (list.isEmpty) {
              return SectionHint(l10n.billsNoBillsForTenancy);
            }
            final visible =
                _expanded ? list : list.take(_collapsedCount).toList();
            return Column(
              children: [
                for (final bill in visible) _BillRow(bill: bill),
                if (list.length > _collapsedCount)
                  TextButton(
                    onPressed: () => setState(() => _expanded = !_expanded),
                    child: Text(
                      _expanded
                          ? l10n.billsShowLess
                          : l10n.billsShowAllCount(list.length),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _BillRow extends StatelessWidget {
  const _BillRow({required this.bill});

  final Bill bill;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final theme = Theme.of(context);
    return Column(
      children: [
        ListTile(
          onTap: () => context.push('/o/bills/bill/${bill.id}'),
          leading: Icon(bill.type.icon, color: colors.textSecondary),
          title: Text(bill.description),
          subtitle: Text(
            context.l10n.billsTypeAndDue(
              billTypeLabel(context, bill.type),
              formatDate(bill.dueDate),
            ),
            style: theme.textTheme.bodySmall!
                .copyWith(color: colors.textSecondary),
          ),
          trailing: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                formatPeso(bill.amount),
                style: theme.textTheme.labelMedium!.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 4),
              billStatusBadge(context, bill.status),
            ],
          ),
        ),
        Divider(height: 0.5, indent: 56, color: colors.divider),
      ],
    );
  }
}
