import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/formats.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_controls.dart';
import '../../../core/widgets/async_states.dart';
import '../../../core/widgets/list_row.dart';
import '../../../core/widgets/pill_nav_bar.dart';
import '../../../core/widgets/skeleton.dart';
import '../../bill_templates/application/bill_templates_providers.dart';
import '../../bill_templates/domain/models.dart';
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
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppTopBar(
        title: l10n.orderOwnerListTitle,
        bottom: orders.maybeWhen(
          data: (list) {
            final pending =
                list.where((o) => o.status == OrderStatus.pending).length;
            if (pending == 0) return null;
            return PreferredSize(
              preferredSize: const Size.fromHeight(Insets.xxl),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    Insets.cardPad,
                    0,
                    Insets.lg,
                    Insets.sm,
                  ),
                  child: Text(
                    l10n.orderPendingBanner(pending),
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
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
                child: EmptyStateView(
                    title: l10n.orderEmptyTitle,
                    message: l10n.orderOwnerEmptyBody),
              )
            : RefreshIndicator(
                onRefresh: () =>
                    ref.refresh(ownerOrdersProvider(houseId).future),
                child: ListView.separated(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.fromLTRB(
                    Insets.lg,
                    Insets.sm,
                    Insets.lg,
                    navBarInset(context),
                  ),
                  itemCount: list.length,
                  separatorBuilder: (_, __) => Gaps.h12,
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
          AppButton(
            label: ctx.l10n.commonCancel,
            kind: AppButtonKind.plain,
            onPressed: () => Navigator.pop(ctx, false),
          ),
          AppButton(
            label: action,
            kind: danger ? AppButtonKind.dangerConfirm : AppButtonKind.primary,
            onPressed: () => Navigator.pop(ctx, true),
          ),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _decline() async {
    final l10n = context.l10n;
    _declineController.clear();
    final reason = await showDialog<String?>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.orderDeclineTitle),
        // A raw TextField: LabeledTextField has no maxLength.
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.orderDeclineReasonLabel,
              style: Theme.of(ctx).textTheme.titleSmall,
            ),
            Gaps.h8,
            TextField(controller: _declineController, maxLength: 280),
          ],
        ),
        actions: [
          AppButton(
            label: l10n.commonCancel,
            kind: AppButtonKind.plain,
            onPressed: () => Navigator.pop(ctx),
          ),
          AppButton(
            label: l10n.orderDeclineAction,
            kind: AppButtonKind.dangerConfirm,
            onPressed: () =>
                Navigator.pop(ctx, _declineController.text.trim()),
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
    final l10n = context.l10n;
    final ok = await _confirmDialog(
      l10n.orderRefundConfirmTitle,
      l10n.orderRefundConfirmBody,
      l10n.orderRefundConfirmAction,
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
            ? l10n.orderRefundedWithDueSnack(formatPeso(result.refundDue))
            : l10n.orderRefundedSnack),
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
    final text = Theme.of(context).textTheme;
    final muted = text.bodyMedium!.copyWith(color: context.colors.textSecondary);
    final l10n = context.l10n;
    // An order only carries its tenancy id. Only ACTIVE tenancies are
    // fetchable, so an order from an ended tenancy shows no name.
    final tenant = (ref
                .watch(houseActiveTenanciesProvider(widget.houseId))
                .valueOrNull ??
            const <HouseTenancyOption>[])
        .where((t) => t.id == o.tenancyId)
        .firstOrNull;
    final placed = formatRelativeDate(l10n, o.createdAt);
    final actions = _actions(o);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (tenant != null) ...[
                AppAvatar(name: tenant.tenantName),
                Gaps.w12,
              ],
              Expanded(
                child: tenant == null
                    ? Text(placed, style: text.bodySmall)
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(tenant.label, style: text.titleMedium),
                          Text(placed, style: text.bodySmall),
                        ],
                      ),
              ),
              Gaps.w12,
              orderStatusBadge(context, o.status),
            ],
          ),
          Gaps.h12,
          for (final l in o.lines)
            Text(
              '${l.quantity}× ${l.nameSnapshot} · ${formatPeso(l.lineTotal)}',
              style: text.bodyLarge,
            ),
          if (o.note != null && o.note!.isNotEmpty) ...[
            Gaps.h4,
            Text(l10n.orderNoteLabel(o.note!), style: muted),
          ],
          if (o.requestedSlot != null) ...[
            Gaps.h4,
            Text(
              l10n.orderRequestedLabel(
                orderSlotLabel(context, o.requestedSlot!),
              ),
              style: muted,
            ),
          ],
          Gaps.h12,
          Row(
            children: [
              Expanded(child: Text(l10n.orderTotalWord, style: muted)),
              AmountText(formatPeso(o.total)),
            ],
          ),
          if (actions != null) ...[Gaps.h12, actions],
        ],
      ),
    );
  }

  Widget? _actions(Order o) {
    final l10n = context.l10n;
    if (_busy) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: Insets.sm),
        child: SizedBox.square(
          dimension: IconSizes.md,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }
    switch (o.status) {
      case OrderStatus.pending:
        return Wrap(
          spacing: Insets.sm,
          runSpacing: Insets.sm,
          children: [
            AppButton(
              label: l10n.orderConfirmAction,
              onPressed: () async {
                final ok = await _confirmDialog(
                    l10n.orderConfirmTitle,
                    l10n.orderConfirmBody(formatPeso(o.total)),
                    l10n.orderConfirmAction);
                if (!mounted) return;
                if (ok) await _run((r) => r.confirm(o.id));
              },
            ),
            AppButton(
              label: l10n.orderDeclineAction,
              kind: AppButtonKind.danger,
              onPressed: _decline,
            ),
          ],
        );
      case OrderStatus.confirmed:
        return Wrap(
          spacing: Insets.sm,
          runSpacing: Insets.sm,
          children: [
            AppButton(
              label: l10n.orderMarkDeliveredAction,
              kind: AppButtonKind.ink,
              onPressed: () => _run((r) => r.fulfill(o.id)),
            ),
            AppButton(
              label: l10n.orderCancelAction,
              kind: AppButtonKind.danger,
              onPressed: () async {
                final ok = await _confirmDialog(
                    l10n.orderCancelTitle,
                    l10n.orderCancelBody(formatPeso(o.total)),
                    l10n.orderCancelAction,
                    danger: true);
                if (!mounted) return;
                if (ok) await _run((r) => r.cancel(o.id));
              },
            ),
            AppButton(
              label: l10n.orderRefundAction,
              kind: AppButtonKind.danger,
              onPressed: () => _refund(o),
            ),
          ],
        );
      default:
        if (o.declineReason == null) return null;
        return Text(
          l10n.orderDeclineReasonDisplay(o.declineReason!),
          style: Theme.of(context)
              .textTheme
              .bodyMedium!
              .copyWith(color: context.colors.textSecondary),
        );
    }
  }
}
