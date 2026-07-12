import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formats.dart';
import '../../../core/widgets/async_states.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../l10n/l10n.dart';
import '../application/ordering_providers.dart';
import '../data/ordering_repository.dart';
import '../domain/models.dart';
import 'widgets/resolve_my_tenancy.dart';

/// [tenancyId] is the fast path (pushed with the id as `extra`); when null —
/// a cold deep link — the tenant's own tenancy is resolved first.
class TenantCatalogScreen extends StatelessWidget {
  const TenantCatalogScreen({this.tenancyId, super.key});
  final String? tenancyId;

  @override
  Widget build(BuildContext context) {
    final passed = tenancyId;
    if (passed != null) return _TenantCatalogBody(tenancyId: passed);
    return ResolveMyTenancy(
      title: context.l10n.catalogOrderTitle,
      builder: (resolved) => _TenantCatalogBody(tenancyId: resolved),
    );
  }
}

class _TenantCatalogBody extends ConsumerWidget {
  const _TenantCatalogBody({required this.tenancyId});
  final String tenancyId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalog = ref.watch(tenantCatalogProvider(tenancyId));
    final cart = ref.watch(orderCartProvider(tenancyId));
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.catalogOrderTitle)),
      bottomNavigationBar: cart.isEmpty
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: FilledButton(
                  onPressed: () => _openCart(context, ref),
                  child: Text(l10n.cartReviewButton(
                      cart.count, formatPeso(cart.total))),
                ),
              ),
            ),
      body: catalog.when(
        loading: () => const SkeletonList(rows: 5),
        error: (e, _) => ErrorRetryView(
          error: e,
          onRetry: () => ref.invalidate(tenantCatalogProvider(tenancyId)),
        ),
        data: (items) => items.isEmpty
            ? RefreshableEmpty(
                onRefresh: () =>
                    ref.refresh(tenantCatalogProvider(tenancyId).future),
                child: EmptyStateView(
                    icon: Icons.shopping_bag_outlined,
                    title: l10n.catalogTenantEmptyTitle,
                    message: l10n.catalogTenantEmptyBody),
              )
            : RefreshIndicator(
                onRefresh: () =>
                    ref.refresh(tenantCatalogProvider(tenancyId).future),
                child: ListView.separated(
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (_, i) =>
                      _CatalogRow(tenancyId: tenancyId, item: items[i]),
                ),
              ),
      ),
    );
  }

  void _openCart(BuildContext context, WidgetRef ref) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _CartSheet(tenancyId: tenancyId),
    );
  }
}

class _CatalogRow extends ConsumerWidget {
  const _CatalogRow({required this.tenancyId, required this.item});
  final String tenancyId;
  final CatalogItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cart = ref.watch(orderCartProvider(tenancyId));
    final qty = cart.items[item] ?? 0;
    final notifier = ref.read(orderCartProvider(tenancyId).notifier);
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final priceStyle =
        theme.textTheme.bodyMedium!.copyWith(color: context.colors.textSecondary);
    final outOfStock = item.isOutOfStock;
    // Once stock is tracked, the stepper may never add past what's left.
    final canAddMore = !item.isTracked || qty < item.stockCount!;
    final priceRow = item.hasActivePromo
        ? Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                formatPeso(item.price),
                style: priceStyle.copyWith(
                  decoration: TextDecoration.lineThrough,
                  color: context.colors.textSecondary,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                formatPeso(item.effectivePrice),
                style: priceStyle.copyWith(
                  color: context.colors.success,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          )
        : Text(formatPeso(item.price), style: priceStyle);
    return ListTile(
      title: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(child: Text(item.name)),
          if (item.hasActivePromo) ...[
            const SizedBox(width: 8),
            StatusBadge(
              label: l10n.catalogPromoBadge,
              color: context.colors.success,
              icon: Icons.local_offer_outlined,
            ),
          ],
        ],
      ),
      subtitle: item.isTracked
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                priceRow,
                Text(
                  outOfStock
                      ? l10n.catalogOutOfStock
                      : l10n.catalogStockLeft(item.stockCount!),
                  style: theme.textTheme.bodySmall!.copyWith(
                    color: outOfStock
                        ? context.colors.danger
                        : context.colors.textSecondary,
                  ),
                ),
              ],
            )
          : priceRow,
      trailing: qty == 0
          ? OutlinedButton(
              onPressed: (item.available && !outOfStock)
                  ? () => notifier.add(item)
                  : null,
              child: Text(l10n.catalogAddToCart),
            )
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  onPressed: () => notifier.decrement(item),
                  icon: const Icon(Icons.remove),
                ),
                Text('$qty'),
                IconButton(
                  onPressed: canAddMore ? () => notifier.add(item) : null,
                  icon: const Icon(Icons.add),
                ),
              ],
            ),
    );
  }
}

class _CartSheet extends ConsumerStatefulWidget {
  const _CartSheet({required this.tenancyId});
  final String tenancyId;

  @override
  ConsumerState<_CartSheet> createState() => _CartSheetState();
}

class _CartSheetState extends ConsumerState<_CartSheet> {
  final _note = TextEditingController();
  OrderSlot? _slot;
  bool _busy = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _place() async {
    final notifier = ref.read(orderCartProvider(widget.tenancyId).notifier);
    final cart = ref.read(orderCartProvider(widget.tenancyId));
    setState(() => _busy = true);
    try {
      await ref.read(orderingRepositoryProvider).placeOrder(
            widget.tenancyId,
            lines: cart.lines,
            note: _note.text.trim().isEmpty ? null : _note.text.trim(),
            requestedSlot: _slot,
          );
      if (!mounted) return;
      notifier.clear();
      ref.invalidate(tenantOrdersProvider(widget.tenancyId));
      Navigator.pop(context);
      context.push('/t/home/orders', extra: widget.tenancyId);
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
    final cart = ref.watch(orderCartProvider(widget.tenancyId));
    final notifier = ref.read(orderCartProvider(widget.tenancyId).notifier);
    final l10n = context.l10n;

    if (cart.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.pop(context);
      });
    }

    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.cartTitle,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          for (final e in cart.items.entries)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(child: Text('${e.value}× ${e.key.name}')),
                Text(formatPeso(e.key.effectivePrice * e.value)),
                IconButton(
                  icon: const Icon(Icons.close, size: 18),
                  onPressed: () => notifier.decrement(e.key),
                ),
              ],
            ),
          const Divider(),
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              l10n.orderTotalLabel(formatPeso(cart.total)),
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          TextField(
            controller: _note,
            maxLength: 280,
            decoration: InputDecoration(labelText: l10n.cartNoteLabel),
          ),
          DropdownButtonFormField<OrderSlot?>(
            initialValue: _slot,
            decoration:
                InputDecoration(labelText: l10n.cartDeliveryTimeLabel),
            items: [
              DropdownMenuItem(value: null, child: Text(l10n.orderNoneOption)),
              DropdownMenuItem(
                  value: OrderSlot.morning, child: Text(l10n.orderSlotMorning)),
              DropdownMenuItem(
                  value: OrderSlot.afternoon,
                  child: Text(l10n.orderSlotAfternoon)),
              DropdownMenuItem(
                  value: OrderSlot.evening, child: Text(l10n.orderSlotEvening)),
            ],
            onChanged: (v) => setState(() => _slot = v),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: (_busy || cart.isEmpty) ? null : _place,
              child: _busy
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(l10n.orderPlaceButton),
            ),
          ),
        ],
      ),
    );
  }
}
