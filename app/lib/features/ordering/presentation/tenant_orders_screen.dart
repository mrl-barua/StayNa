import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/formats.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_controls.dart';
import '../../../core/widgets/async_states.dart';
import '../../../core/widgets/list_row.dart';
import '../../../core/widgets/pill_nav_bar.dart';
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
      appBar: AppTopBar(title: l10n.orderMyOrdersTitle),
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
                    title: l10n.orderEmptyTitle,
                    message: l10n.orderTenantEmptyBody),
              )
            : RefreshIndicator(
                onRefresh: () =>
                    ref.refresh(tenantOrdersProvider(tenancyId).future),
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
          AppButton(
            label: l10n.orderCancelKeepAction,
            kind: AppButtonKind.plain,
            onPressed: () => Navigator.pop(ctx, false),
          ),
          AppButton(
            label: l10n.orderCancelAction,
            kind: AppButtonKind.dangerConfirm,
            onPressed: () => Navigator.pop(ctx, true),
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
    final text = Theme.of(context).textTheme;
    final colors = context.colors;
    final muted = text.bodyMedium!.copyWith(color: colors.textSecondary);
    final l10n = context.l10n;
    final canPay = o.status == OrderStatus.confirmed && o.linkedBillId != null;
    final canCancel = o.status == OrderStatus.pending;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  formatRelativeDate(l10n, o.createdAt),
                  style: text.bodySmall,
                ),
              ),
              Gaps.w12,
              orderStatusBadge(context, o.status),
            ],
          ),
          Gaps.h12,
          for (final l in o.lines)
            Text('${l.quantity}× ${l.nameSnapshot}', style: text.bodyLarge),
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
          if (o.status == OrderStatus.declined && o.declineReason != null) ...[
            Gaps.h4,
            Text(
              l10n.orderDeclinedReasonDisplay(o.declineReason!),
              style: text.bodyMedium!.copyWith(color: colors.danger),
            ),
          ],
          if (canPay || canCancel) ...[
            Gaps.h12,
            if (canPay)
              AppButton(
                label: l10n.orderPayAction,
                onPressed: () =>
                    context.push('/t/bills/bill/${o.linkedBillId}'),
              ),
            if (canCancel)
              AppButton(
                label: l10n.commonCancel,
                kind: AppButtonKind.danger,
                busy: _busy,
                onPressed: _cancel,
              ),
          ],
        ],
      ),
    );
  }
}
