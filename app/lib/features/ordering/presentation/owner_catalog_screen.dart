import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_client.dart';
import '../../../core/router/role_shell.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/formats.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_controls.dart';
import '../../../core/widgets/async_states.dart';
import '../../../core/widgets/list_row.dart';
import '../../../core/widgets/pill_nav_bar.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/swipe_actions.dart';
import '../../../l10n/l10n.dart';
import '../application/ordering_providers.dart';
import '../data/ordering_repository.dart';
import '../domain/models.dart';

/// Confirm-then-archive for a catalog item; true once it is archived. Shared
/// by the row's swipe action and the edit form's Archive button.
Future<bool> archiveCatalogItem(
  BuildContext context,
  WidgetRef ref,
  CatalogItem item,
) async {
  final l10n = context.l10n;
  final messenger = ScaffoldMessenger.of(context);
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(l10n.catalogArchiveConfirmTitle),
      content: Text(l10n.catalogArchiveConfirmBody(item.name)),
      actions: [
        AppButton(
          label: l10n.commonCancel,
          kind: AppButtonKind.plain,
          onPressed: () => Navigator.pop(ctx, false),
        ),
        AppButton(
          label: l10n.catalogArchiveAction,
          kind: AppButtonKind.dangerConfirm,
          onPressed: () => Navigator.pop(ctx, true),
        ),
      ],
    ),
  );
  if (confirmed != true) return false;
  try {
    await ref.read(orderingRepositoryProvider).archiveItem(item.id);
    ref.invalidate(ownerCatalogProvider(item.houseId));
    return true;
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(apiErrorMessage(e, l10n))));
    return false;
  }
}

class OwnerCatalogScreen extends ConsumerWidget {
  const OwnerCatalogScreen({required this.houseId, super.key});

  final String houseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalog = ref.watch(ownerCatalogProvider(houseId));
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    return ShellAddAction(
      label: l10n.catalogAddItem,
      onPressed: () => context.push('/o/rooms/house/$houseId/catalog/new'),
      child: Scaffold(
        appBar: AppTopBar(title: l10n.catalogTitle),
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
                    title: l10n.catalogOwnerEmptyTitle,
                    message: l10n.catalogOwnerEmptyBody,
                  ),
                )
              : RefreshIndicator(
                  onRefresh: () =>
                      ref.refresh(ownerCatalogProvider(houseId).future),
                  child: SwipeActionsGroup(
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: EdgeInsets.fromLTRB(
                        Insets.lg,
                        Insets.sm,
                        Insets.lg,
                        navBarInset(context),
                      ),
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: Insets.xs,
                          ),
                          child: Text(l10n.catalogIntro, style: text.bodyLarge),
                        ),
                        Gaps.h12,
                        AppCard(
                          padding:
                              const EdgeInsets.symmetric(vertical: Insets.sm),
                          child: Column(
                            children: [
                              for (final item in items)
                                _CatalogTile(houseId: houseId, item: item),
                            ],
                          ),
                        ),
                        Gaps.h12,
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: Insets.xs,
                          ),
                          child: Text(
                            l10n.catalogSwipeHint,
                            style: text.bodySmall,
                          ),
                        ),
                      ],
                    ),
                  ),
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
    final l10n = context.l10n;
    final onPromo = item.hasActivePromo;
    // The effective price is the trailing amount; the row's words carry the
    // promo and stock status.
    final facts = [
      if (onPromo)
        l10n.catalogPriceWasPrice(
          formatPeso(item.effectivePrice),
          formatPeso(item.price),
        ),
      if (item.promoPrice != null)
        onPromo ? l10n.catalogPromoBadge : l10n.catalogPromoScheduledBadge,
      if (item.category != null) item.category!,
      if (item.isTracked)
        item.isOutOfStock
            ? l10n.catalogOutOfStock
            : l10n.catalogStockCount(item.stockCount!),
    ];
    void edit() => context.push(
          '/o/rooms/house/$houseId/catalog/${item.id}/edit',
          extra: item,
        );
    return SwipeActions(
      id: item.id,
      onEdit: edit,
      onDestructive: () => archiveCatalogItem(context, ref, item),
      destructiveLabel: l10n.catalogArchiveAction,
      destructiveIcon: Icons.archive_outlined,
      child: ListRow(
        title: item.name,
        subtitle: facts.isEmpty ? null : facts.join(' · '),
        // Tapping opens the edit form, which also carries Archive — the
        // non-swipe path to both actions.
        onTap: edit,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AmountText(formatPeso(item.effectivePrice)),
            Gaps.w8,
            Switch(
              value: item.available,
              onChanged: (v) => _toggleAvailable(context, ref, v),
            ),
          ],
        ),
      ),
    );
  }
}
