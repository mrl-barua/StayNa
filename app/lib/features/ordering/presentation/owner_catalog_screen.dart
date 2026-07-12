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

class OwnerCatalogScreen extends ConsumerWidget {
  const OwnerCatalogScreen({required this.houseId, super.key});

  final String houseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalog = ref.watch(ownerCatalogProvider(houseId));
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.catalogTitle)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push(
          '/o/rooms/house/$houseId/catalog/new',
        ),
        icon: const Icon(Icons.add),
        label: Text(l10n.catalogAddItem),
      ),
      body: catalog.when(
        loading: () => const SkeletonList(rows: 4),
        error: (e, _) => ErrorRetryView(
          error: e,
          onRetry: () => ref.invalidate(ownerCatalogProvider(houseId)),
        ),
        data: (items) => items.isEmpty
            ? RefreshableEmpty(
                onRefresh: () =>
                    ref.refresh(ownerCatalogProvider(houseId).future),
                child: EmptyStateView(
                  icon: Icons.menu_book_outlined,
                  title: l10n.catalogOwnerEmptyTitle,
                  message: l10n.catalogOwnerEmptyBody,
                ),
              )
            : RefreshIndicator(
                onRefresh: () =>
                    ref.refresh(ownerCatalogProvider(houseId).future),
                child: ListView.separated(
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (_, i) =>
                      _CatalogTile(houseId: houseId, item: items[i]),
                ),
              ),
      ),
    );
  }
}

class _CatalogTile extends ConsumerWidget {
  const _CatalogTile({required this.houseId, required this.item});

  final String houseId;
  final CatalogItem item;

  Future<void> _archive(BuildContext context, WidgetRef ref) async {
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.catalogArchiveConfirmTitle),
        content: Text(l10n.catalogArchiveConfirmBody(item.name)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.commonCancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(
              foregroundColor: ctx.colors.danger,
            ),
            child: Text(l10n.catalogArchiveAction),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(orderingRepositoryProvider).archiveItem(item.id);
      ref.invalidate(ownerCatalogProvider(houseId));
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(apiErrorMessage(e))),
        );
      }
    }
  }

  Future<void> _toggleAvailable(
      BuildContext context, WidgetRef ref, bool value) async {
    try {
      await ref
          .read(orderingRepositoryProvider)
          .updateItem(item.id, available: value);
      ref.invalidate(ownerCatalogProvider(houseId));
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(apiErrorMessage(e))),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final l10n = context.l10n;
    final onPromo = item.hasActivePromo;
    return ListTile(
      title: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(child: Text(item.name)),
          if (item.promoPrice != null) ...[
            const SizedBox(width: 8),
            StatusBadge(
              label: onPromo
                  ? l10n.catalogPromoBadge
                  : l10n.catalogPromoScheduledBadge,
              color: onPromo ? colors.success : colors.textSecondary,
              icon: Icons.local_offer_outlined,
            ),
          ],
        ],
      ),
      subtitle: Text(
        [
          onPromo
              ? l10n.catalogPriceWasPrice(
                  formatPeso(item.effectivePrice), formatPeso(item.price))
              : formatPeso(item.price),
          if (item.category != null) item.category!,
          if (item.isTracked)
            item.isOutOfStock
                ? l10n.catalogOutOfStock
                : l10n.catalogStockCount(item.stockCount!),
        ].join('  ·  '),
        style: TextStyle(
          color: item.isOutOfStock ? colors.danger : colors.textSecondary,
        ),
      ),
      onTap: () => context.push(
        '/o/rooms/house/$houseId/catalog/${item.id}/edit',
        extra: item,
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Switch(
            value: item.available,
            onChanged: (v) => _toggleAvailable(context, ref, v),
          ),
          IconButton(
            icon: const Icon(Icons.archive_outlined),
            tooltip: l10n.catalogArchiveAction,
            onPressed: () => _archive(context, ref),
          ),
        ],
      ),
    );
  }
}
