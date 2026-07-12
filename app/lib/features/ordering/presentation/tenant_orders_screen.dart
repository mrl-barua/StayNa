import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formats.dart';
import '../../../core/widgets/async_states.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../l10n/l10n.dart';
import '../application/ordering_providers.dart';
import '../data/ordering_repository.dart';
import '../domain/models.dart';
import 'widgets/order_badges.dart';
import 'widgets/resolve_my_tenancy.dart';

/// [tenancyId] is the fast path (pushed with the id as `extra`); when null —
/// a cold deep link — the tenant's own tenancy is resolved first.
class TenantOrdersScreen extends StatelessWidget {
  const TenantOrdersScreen({this.tenancyId, super.key});
  final String? tenancyId;

  @override
  Widget build(BuildContext context) {
    final passed = tenancyId;
    if (passed != null) return _TenantOrdersBody(tenancyId: passed);
    return ResolveMyTenancy(
      title: context.l10n.orderMyOrdersTitle,
      builder: (resolved) => _TenantOrdersBody(tenancyId: resolved),
    );
  }
}

class _TenantOrdersBody extends ConsumerWidget {
  const _TenantOrdersBody({required this.tenancyId});
  final String tenancyId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final orders = ref.watch(tenantOrdersProvider(tenancyId));
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.orderMyOrdersTitle)),
      body: orders.when(
        loading: () => const SkeletonList(rows: 4),
        error: (e, _) => ErrorRetryView(
          error: e,
          onRetry: () => ref.invalidate(tenantOrdersProvider(tenancyId)),
        ),
        data: (list) => list.isEmpty
            ? RefreshableEmpty(
                onRefresh: () =>
                    ref.refresh(tenantOrdersProvider(tenancyId).future),
                child: EmptyStateView(
                    icon: Icons.shopping_bag_outlined,
                    title: l10n.orderEmptyTitle,
                    message: l10n.orderTenantEmptyBody),
              )
            : RefreshIndicator(
                onRefresh: () =>
                    ref.refresh(tenantOrdersProvider(tenancyId).future),
                child: ListView.separated(
                  itemCount: list.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (_, i) =>
                      _TenantOrderCard(tenancyId: tenancyId, order: list[i]),
                ),
              ),
      ),
    );
  }
}

class _TenantOrderCard extends ConsumerStatefulWidget {
  const _TenantOrderCard({required this.tenancyId, required this.order});
  final String tenancyId;
  final Order order;

  @override
  ConsumerState<_TenantOrderCard> createState() => _TenantOrderCardState();
}

class _TenantOrderCardState extends ConsumerState<_TenantOrderCard> {
  bool _busy = false;

  Future<void> _cancel() async {
    final l10n = context.l10n;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.orderCancelTitle),
        content: Text(l10n.orderCancelWithdrawBody),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(l10n.orderCancelKeepAction)),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: ctx.colors.danger),
            child: Text(l10n.orderCancelAction),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (ok != true) return;
    setState(() => _busy = true);
    try {
      await ref.read(orderingRepositoryProvider).cancel(widget.order.id);
      if (!mounted) return;
      ref.invalidate(tenantOrdersProvider(widget.tenancyId));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(apiErrorMessage(e))));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final o = widget.order;
    final theme = Theme.of(context);
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              orderStatusBadge(context, o.status),
              Text(formatRelativeDate(context.l10n, o.createdAt),
                  style: theme.textTheme.bodySmall),
            ],
          ),
          const SizedBox(height: 8),
          for (final l in o.lines)
            Text('${l.quantity}× ${l.nameSnapshot}'),
          if (o.requestedSlot != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                  l10n.orderRequestedLabel(
                      orderSlotLabel(context, o.requestedSlot!)),
                  style: theme.textTheme.bodyMedium!
                      .copyWith(color: context.colors.textSecondary)),
            ),
          const SizedBox(height: 4),
          Text(l10n.orderTotalLabel(formatPeso(o.total)),
              style: theme.textTheme.titleMedium),
          if (o.status == OrderStatus.declined && o.declineReason != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(l10n.orderDeclinedReasonDisplay(o.declineReason!),
                  style: theme.textTheme.bodyMedium!
                      .copyWith(color: context.colors.danger)),
            ),
          const SizedBox(height: 8),
          if (_busy)
            const SizedBox(
                height: 18,
                width: 18,
                child: CircularProgressIndicator(strokeWidth: 2))
          else
            Wrap(
              spacing: 8,
              children: [
                if (o.status == OrderStatus.confirmed && o.linkedBillId != null)
                  FilledButton(
                    onPressed: () =>
                        context.push('/t/bills/bill/${o.linkedBillId}'),
                    child: Text(l10n.orderPayAction),
                  ),
                if (o.status == OrderStatus.pending)
                  OutlinedButton(
                      onPressed: _cancel, child: Text(l10n.commonCancel)),
              ],
            ),
        ],
      ),
    );
  }
}
