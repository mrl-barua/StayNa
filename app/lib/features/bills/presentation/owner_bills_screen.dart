import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formats.dart';
import '../../../core/widgets/async_states.dart';
import '../../../core/widgets/skeleton.dart';
import '../application/bills_providers.dart';
import '../domain/models.dart';
import '../domain/owner_bill.dart';
import 'widgets/badges.dart';

/// Owner-wide bills: every bill across the owner's tenancies, filterable by
/// derived status. Reached from the dashboard's "Overdue bills" attention row
/// (pre-filtered to overdue). Each row carries its tenant/room/house context
/// and opens the shared bill detail.
class OwnerBillsScreen extends ConsumerStatefulWidget {
  const OwnerBillsScreen({super.key, this.initialStatus});

  /// Pre-selected status filter; null means "All".
  final BillStatus? initialStatus;

  @override
  ConsumerState<OwnerBillsScreen> createState() => _OwnerBillsScreenState();
}

class _OwnerBillsScreenState extends ConsumerState<OwnerBillsScreen> {
  late BillStatus? _status = widget.initialStatus;

  @override
  Widget build(BuildContext context) {
    final provider = ownerBillsProvider(status: _status);
    final bills = ref.watch(provider);

    return Scaffold(
      appBar: AppBar(title: const Text('All bills')),
      body: Column(
        children: [
          _StatusFilter(
            selected: _status,
            onChanged: (status) => setState(() => _status = status),
          ),
          Expanded(
            child: bills.when(
              loading: () => const SkeletonList(),
              error: (error, _) => ErrorRetryView(
                error: error,
                onRetry: () => ref.invalidate(provider),
              ),
              data: (all) {
                if (all.isEmpty) {
                  return EmptyStateView(
                    icon: Icons.receipt_long_outlined,
                    title: _status == null
                        ? 'No bills yet'
                        : 'No ${_status!.label.toLowerCase()} bills',
                    message: _status == null
                        ? 'Rent and other charges across your tenancies '
                            'appear here.'
                        : 'Nothing matches this filter right now.',
                  );
                }
                return RefreshIndicator(
                  onRefresh: () => ref.refresh(provider.future),
                  child: ListView.builder(
                    itemCount: all.length + 1,
                    itemBuilder: (context, i) => i == all.length
                        ? const SizedBox(height: 24)
                        : _OwnerBillRow(item: all[i]),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Horizontally scrollable status chips (All + the four derived statuses).
class _StatusFilter extends StatelessWidget {
  const _StatusFilter({required this.selected, required this.onChanged});

  final BillStatus? selected;
  final ValueChanged<BillStatus?> onChanged;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Row(
        children: [
          _chip(context, label: 'All', value: null),
          for (final status in BillStatus.values) ...[
            const SizedBox(width: 8),
            _chip(context, label: status.label, value: status),
          ],
        ],
      ),
    );
  }

  Widget _chip(
    BuildContext context, {
    required String label,
    required BillStatus? value,
  }) {
    return ChoiceChip(
      label: Text(label),
      selected: selected == value,
      onSelected: (_) => onChanged(value),
    );
  }
}

class _OwnerBillRow extends StatelessWidget {
  const _OwnerBillRow({required this.item});

  final OwnerBill item;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final theme = Theme.of(context);
    final bill = item.bill;
    return Column(
      children: [
        ListTile(
          onTap: () => context.push('/o/bills/bill/${bill.id}'),
          leading: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: colors.background,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: colors.divider, width: 0.5),
            ),
            child: Icon(bill.type.icon, color: colors.textSecondary),
          ),
          title: Text(
            '${formatPeso(bill.amount)} · ${item.tenantName}',
            style: theme.textTheme.titleMedium,
          ),
          subtitle: Text(
            '${bill.description} · ${item.roomName}, ${item.houseName}\n'
            'Due ${formatDate(bill.dueDate)}',
            style:
                theme.textTheme.bodySmall!.copyWith(color: colors.textSecondary),
          ),
          isThreeLine: true,
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              billStatusBadge(context, bill.status),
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
