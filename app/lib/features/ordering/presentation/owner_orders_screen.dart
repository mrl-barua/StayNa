import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formats.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/widgets/async_states.dart';
import '../../../core/widgets/skeleton.dart';
import '../../bills/application/bills_providers.dart';
import '../../dashboard/application/dashboard_providers.dart';
import '../../../l10n/l10n.dart';
import '../application/ordering_providers.dart';
import '../data/ordering_repository.dart';
import '../domain/models.dart';
import 'widgets/order_badges.dart';

class OwnerOrdersScreen extends ConsumerWidget {
  const OwnerOrdersScreen({required this.houseId, super.key});
  final String houseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final orders = ref.watch(ownerOrdersProvider(houseId));
    return Scaffold(
      appBar: AppBar(
        title: const Text('Orders'),
        bottom: orders.maybeWhen(
          data: (list) {
            final pending =
                list.where((o) => o.status == OrderStatus.pending).length;
            if (pending == 0) return null;
            return PreferredSize(
              preferredSize: const Size.fromHeight(28),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 0, 8),
                  child: Text('$pending awaiting confirmation',
                      style: TextStyle(color: context.colors.warning)),
                ),
              ),
            );
          },
          orElse: () => null,
        ),
      ),
      body: orders.when(
        loading: () => const SkeletonList(rows: 4),
        error: (e, _) => ErrorRetryView(
          error: e,
          onRetry: () => ref.invalidate(ownerOrdersProvider(houseId)),
        ),
        data: (list) => list.isEmpty
            ? RefreshableEmpty(
                onRefresh: () =>
                    ref.refresh(ownerOrdersProvider(houseId).future),
                child: const EmptyStateView(
                    icon: Icons.receipt_long_outlined,
                    title: 'No orders yet',
                    message: 'Orders from your tenants will appear here.'),
              )
            : RefreshIndicator(
                onRefresh: () =>
                    ref.refresh(ownerOrdersProvider(houseId).future),
                child: ListView.separated(
                  itemCount: list.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (_, i) =>
                      _OwnerOrderCard(houseId: houseId, order: list[i]),
                ),
              ),
      ),
    );
  }
}

class _OwnerOrderCard extends ConsumerStatefulWidget {
  const _OwnerOrderCard({required this.houseId, required this.order});
  final String houseId;
  final Order order;

  @override
  ConsumerState<_OwnerOrderCard> createState() => _OwnerOrderCardState();
}

class _OwnerOrderCardState extends ConsumerState<_OwnerOrderCard> {
  bool _busy = false;
  final _declineController = TextEditingController();

  @override
  void dispose() {
    _declineController.dispose();
    super.dispose();
  }

  Future<void> _run(Future<Order> Function(OrderingRepository) action) async {
    setState(() => _busy = true);
    try {
      await action(ref.read(orderingRepositoryProvider));
      ref.invalidate(ownerOrdersProvider(widget.houseId));
      // Confirm creates a bill and cancel voids one — refresh the bill lists,
      // any open bill detail, and the dashboard KPIs alongside the orders.
      ref.invalidate(ownerBillsProvider);
      ref.invalidate(tenancyBillsProvider);
      ref.invalidate(billDetailProvider);
      ref.invalidate(dashboardSummaryProvider);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(apiErrorMessage(e))));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<bool> _confirmDialog(String title, String body, String action,
      {bool danger = false}) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: danger
                ? TextButton.styleFrom(foregroundColor: ctx.colors.danger)
                : null,
            child: Text(action),
          ),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _decline() async {
    _declineController.clear();
    final reason = await showDialog<String?>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Decline order?'),
        content: TextField(
          controller: _declineController,
          maxLength: 280,
          decoration:
              const InputDecoration(labelText: 'Reason (optional)'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, _declineController.text.trim()),
            style: TextButton.styleFrom(foregroundColor: ctx.colors.danger),
            child: const Text('Decline'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (reason == null) return; // dismissed
    await _run((r) => r.decline(widget.order.id,
        reason: reason.isEmpty ? null : reason));
  }

  Future<void> _refund(Order o) async {
    final ok = await _confirmDialog(
      'Refund order?',
      'The order will be marked refunded and its unpaid bill voided. '
          'If the tenant already paid, you still owe them that amount back.',
      'Refund order',
      danger: true,
    );
    if (!mounted || !ok) return;
    Haptics.warning();
    setState(() => _busy = true);
    try {
      final result = await ref.read(orderingRepositoryProvider).refund(o.id);
      if (!mounted) return;
      ref.invalidate(ownerOrdersProvider(widget.houseId));
      // Refund may void the linked bill and always restocks tracked items —
      // refresh the same set confirm/cancel do, alongside the orders list.
      ref.invalidate(ownerBillsProvider);
      ref.invalidate(tenancyBillsProvider);
      ref.invalidate(billDetailProvider);
      ref.invalidate(dashboardSummaryProvider);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(result.refundDue > 0
            ? 'Order refunded — ${formatPeso(result.refundDue)} due back to tenant'
            : 'Order refunded'),
      ));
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
            Text('${l.quantity}× ${l.nameSnapshot}'
                '  ·  ${formatPeso(l.lineTotal)}'),
          if (o.note != null && o.note!.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text('Note: ${o.note}',
                style: theme.textTheme.bodyMedium!.copyWith(
                    color: context.colors.textSecondary,
                    fontStyle: FontStyle.italic)),
          ],
          if (o.requestedSlot != null) ...[
            const SizedBox(height: 4),
            Text('Requested: ${o.requestedSlot!.label}',
                style: theme.textTheme.bodyMedium!
                    .copyWith(color: context.colors.textSecondary)),
          ],
          const SizedBox(height: 8),
          Text('Total ${formatPeso(o.total)}',
              style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          _actions(o),
        ],
      ),
    );
  }

  Widget _actions(Order o) {
    if (_busy) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: SizedBox(
            height: 18,
            width: 18,
            child: CircularProgressIndicator(strokeWidth: 2)),
      );
    }
    return Wrap(
      spacing: 8,
      children: switch (o.status) {
        OrderStatus.pending => [
            FilledButton(
              onPressed: () async {
                final ok = await _confirmDialog(
                    'Confirm order?',
                    'A bill for ${formatPeso(o.total)} will be created for the tenant.',
                    'Confirm');
                if (!mounted) return;
                if (ok) await _run((r) => r.confirm(o.id));
              },
              child: const Text('Confirm'),
            ),
            OutlinedButton(onPressed: _decline, child: const Text('Decline')),
          ],
        OrderStatus.confirmed => [
            FilledButton(
                onPressed: () => _run((r) => r.fulfill(o.id)),
                child: const Text('Mark delivered')),
            OutlinedButton(
              onPressed: () async {
                final ok = await _confirmDialog(
                    'Cancel order?',
                    'This voids the linked bill (${formatPeso(o.total)}). This cannot be undone.',
                    'Cancel order',
                    danger: true);
                if (!mounted) return;
                if (ok) await _run((r) => r.cancel(o.id));
              },
              child: const Text('Cancel order'),
            ),
            OutlinedButton(
              onPressed: () => _refund(o),
              child: const Text('Refund'),
            ),
          ],
        _ => [
            if (o.declineReason != null)
              Text('Reason: ${o.declineReason}',
                  style: Theme.of(context)
                      .textTheme
                      .bodyMedium!
                      .copyWith(color: context.colors.textSecondary)),
          ],
      },
    );
  }
}
