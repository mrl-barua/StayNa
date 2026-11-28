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
      appBar: AppTopBar(title: l10n.catalogOrderTitle),
      bottomNavigationBar: cart.isEmpty
          ? null
          : BottomActions(
              children: [
                AppButton(
                  label: l10n.cartReviewButton(
                    cart.count,
                    formatPeso(cart.total),
                  ),
                  large: true,
                  onPressed: () => _openCart(context, ref),
                ),
              ],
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
                  title: l10n.catalogTenantEmptyTitle,
                  message: l10n.catalogTenantEmptyBody,
                ),
              )
            : RefreshIndicator(
                onRefresh: () =>
                    ref.refresh(tenantCatalogProvider(tenancyId).future),
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.fromLTRB(
                    Insets.lg,
                    Insets.sm,
                    Insets.lg,
                    navBarInset(context),
                  ),
                  children: [
                    AppCard(
                      padding: const EdgeInsets.symmetric(vertical: Insets.sm),
                      child: Column(
                        children: [
                          for (final item in items)
                            _CatalogRow(tenancyId: tenancyId, item: item),
                        ],
                      ),
                    ),
                  ],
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

/// One item: name, price in the display face, promo and stock in words, then
/// "Add" — or the quantity stepper once it is in the cart.
class _CatalogRow extends ConsumerWidget {
  const _CatalogRow({required this.tenancyId, required this.item});
  final String tenancyId;
  final CatalogItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cart = ref.watch(orderCartProvider(tenancyId));
    final qty = cart.items[item] ?? 0;
    final notifier = ref.read(orderCartProvider(tenancyId).notifier);
    final text = Theme.of(context).textTheme;
    final colors = context.colors;
    final l10n = context.l10n;
    final outOfStock = item.isOutOfStock;
    // Once stock is tracked, the stepper may never add past what's left.
    final canAddMore = !item.isTracked || qty < item.stockCount!;
    final facts = [
      if (item.hasActivePromo) ...[
        l10n.catalogPriceWasPrice(
          formatPeso(item.effectivePrice),
          formatPeso(item.price),
        ),
        l10n.catalogPromoBadge,
      ],
      if (item.isTracked && !outOfStock) l10n.catalogStockLeft(item.stockCount!),
    ];
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: Sizes.action),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: Insets.cardPad,
          vertical: Insets.md,
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(item.name, style: text.titleMedium),
                  AmountText(formatPeso(item.effectivePrice)),
                  if (facts.isNotEmpty)
                    Text(facts.join(' · '), style: text.bodySmall),
                  if (item.isTracked && outOfStock)
                    Text(
                      l10n.catalogOutOfStock,
                      style: text.bodySmall!.copyWith(color: colors.danger),
                    ),
                ],
              ),
            ),
            Gaps.w12,
            if (qty == 0)
              AppButton(
                label: l10n.catalogAddToCart,
                kind: AppButtonKind.plain,
                onPressed: (item.available && !outOfStock)
                    ? () => notifier.add(item)
                    : null,
              )
            else ...[
              CircleButton(
                icon: Icons.remove,
                tooltip: l10n.catalogRemoveOneTooltip(item.name),
                color: colors.background,
                onPressed: () => notifier.decrement(item),
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: Insets.xxl),
                child: Text(
                  '$qty',
                  textAlign: TextAlign.center,
                  style: text.titleMedium,
                ),
              ),
              CircleButton(
                icon: Icons.add,
                tooltip: l10n.catalogAddOneTooltip(item.name),
                color: colors.background,
                onPressed: canAddMore ? () => notifier.add(item) : null,
              ),
            ],
          ],
        ),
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
    final text = Theme.of(context).textTheme;

    if (cart.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.pop(context);
      });
    }

    Widget label(String value) => Padding(
          padding: const EdgeInsets.only(left: Insets.xs, bottom: Insets.sm),
          child: Text(value, style: text.titleSmall),
        );

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.only(
          left: Insets.lg,
          right: Insets.lg,
          bottom: MediaQuery.of(context).viewInsets.bottom + Insets.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.only(left: Insets.xs),
              child: Text(l10n.cartTitle, style: text.titleLarge),
            ),
            Gaps.h12,
            AppCard(
              padding: const EdgeInsets.symmetric(vertical: Insets.sm),
              child: Column(
                children: [
                  for (final e in cart.items.entries)
                    ListRow(
                      title: '${e.value}× ${e.key.name}',
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AmountText(
                            formatPeso(e.key.effectivePrice * e.value),
                          ),
                          Gaps.w8,
                          CircleButton(
                            icon: Icons.remove,
                            tooltip: l10n.catalogRemoveOneTooltip(e.key.name),
                            color: context.colors.background,
                            onPressed: () => notifier.decrement(e.key),
                          ),
                        ],
                      ),
                    ),
                  ListRow(
                    title: l10n.orderTotalWord,
                    trailing: AmountText(formatPeso(cart.total)),
                  ),
                ],
              ),
            ),
            Gaps.h16,
            label(l10n.cartNoteLabel),
            // A raw TextField: LabeledTextField has no maxLength.
            TextField(controller: _note, maxLength: 280),
            Gaps.h8,
            label(l10n.cartDeliveryTimeLabel),
            FilterPills<OrderSlot?>(
              options: {
                null: l10n.orderNoneOption,
                OrderSlot.morning: l10n.orderSlotMorning,
                OrderSlot.afternoon: l10n.orderSlotAfternoon,
                OrderSlot.evening: l10n.orderSlotEvening,
              },
              selected: _slot,
              onChanged: (v) => setState(() => _slot = v),
            ),
            Gaps.h24,
            AppButton(
              label: l10n.orderPlaceButton,
              large: true,
              busy: _busy,
              onPressed: cart.isEmpty ? null : _place,
            ),
          ],
        ),
      ),
    );
  }
}
