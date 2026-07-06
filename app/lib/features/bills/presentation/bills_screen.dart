import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formats.dart';
import '../../../core/widgets/async_states.dart';
import '../../../core/widgets/skeleton.dart';
import '../../my_room/application/my_room_providers.dart';
import '../application/bills_providers.dart';
import '../domain/models.dart';
import 'widgets/badges.dart';

class BillsScreen extends ConsumerWidget {
  const BillsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bills = ref.watch(myBillsProvider);
    // Tenancy id for the Statement of Account. The SOA screen surfaces a 403
    // gracefully when the owner isn't on Pro, so we always offer the action
    // when there's an active tenancy.
    final tenancyId = ref.watch(myRoomProvider).valueOrNull?.id;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Bills'),
        actions: [
          if (tenancyId != null)
            IconButton(
              tooltip: 'Statement of account',
              icon: const Icon(Icons.description_outlined),
              onPressed: () => context.push('/statement/$tenancyId'),
            ),
        ],
      ),
      body: bills.when(
        loading: () => const SkeletonList(),
        error: (error, _) => ErrorRetryView(
          error: error,
          onRetry: () => ref.invalidate(myBillsProvider),
        ),
        data: (all) {
          if (all.isEmpty) {
            return RefreshableEmpty(
              onRefresh: () => ref.refresh(myBillsProvider.future),
              child: const EmptyStateView(
                icon: Icons.receipt_long_outlined,
                title: 'No bills yet',
                message:
                    'Your rent bill appears here about a week before it is due.',
              ),
            );
          }
          final outstanding = [for (final b in all) if (!b.isSettled) b];
          final settled = [for (final b in all) if (b.isSettled) b];
          return RefreshIndicator(
            onRefresh: () => ref.refresh(myBillsProvider.future),
            child: ListView(
              children: [
                if (outstanding.isNotEmpty) ...[
                  const SectionHeader(title: 'Outstanding'),
                  for (final bill in outstanding) _BillRow(bill: bill),
                ],
                if (settled.isNotEmpty) ...[
                  const SectionHeader(title: 'Settled'),
                  for (final bill in settled) _BillRow(bill: bill),
                ],
                const SizedBox(height: 24),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _BillRow extends StatelessWidget {
  const _BillRow({required this.bill});

  final Bill bill;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Column(
      children: [
        ListTile(
          onTap: () => context.push('/t/bills/bill/${bill.id}'),
          leading: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: colors.background,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: colors.divider, width: 0.5),
            ),
            child: Icon(
              bill.type.icon,
              color: colors.textSecondary,
            ),
          ),
          title:
              Text(bill.description, style: Theme.of(context).textTheme.titleMedium),
          subtitle: Text(
            '${formatPeso(bill.amount)} · due ${formatDate(bill.dueDate)}',
            style: Theme.of(context)
                .textTheme
                .bodySmall!
                .copyWith(color: colors.textSecondary),
          ),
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
