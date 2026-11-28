import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_client.dart';
import '../../../core/router/role_shell.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/formats.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_controls.dart';
import '../../../core/widgets/async_states.dart';
import '../../../core/widgets/list_row.dart';
import '../../../core/widgets/pill_nav_bar.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../core/widgets/swipe_actions.dart';
import '../../../l10n/l10n.dart';
import '../../rooms/application/rooms_providers.dart';
import '../application/bill_templates_providers.dart';
import '../data/bill_templates_repository.dart';
import '../domain/models.dart';

/// Confirm, then deactivate an active template or reactivate an inactive
/// one; true once it is done. Shared by the row's swipe action and the edit
/// form's Deactivate / Reactivate button.
Future<bool> toggleBillTemplateActive(
  BuildContext context,
  WidgetRef ref,
  String houseId,
  BillTemplate template,
) async {
  final l10n = context.l10n;
  // Captured up front: the edit form is gone by the time the snackbar shows.
  final messenger = ScaffoldMessenger.of(context);
  final deactivating = template.active;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(
        deactivating
            ? l10n.billTemplatesDeactivateTitle
            : l10n.billTemplatesReactivateTitle,
      ),
      content: Text(
        deactivating
            ? l10n.billTemplatesDeactivateBody(template.description)
            : l10n.billTemplatesReactivateBody(template.description),
      ),
      actions: [
        AppButton(
          label: l10n.commonCancel,
          kind: AppButtonKind.plain,
          onPressed: () => Navigator.pop(dialogContext, false),
        ),
        AppButton(
          label: deactivating
              ? l10n.billTemplatesDeactivateAction
              : l10n.billTemplatesReactivateAction,
          kind: deactivating
              ? AppButtonKind.dangerConfirm
              : AppButtonKind.primary,
          onPressed: () => Navigator.pop(dialogContext, true),
        ),
      ],
    ),
  );
  if (confirmed != true) return false;
  try {
    final repo = ref.read(billTemplatesRepositoryProvider);
    if (deactivating) {
      await repo.deactivate(template.id);
    } else {
      await repo.update(template.id, active: true);
    }
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          deactivating
              ? l10n.billTemplatesDeactivatedSnack
              : l10n.billTemplatesReactivatedSnack,
        ),
      ),
    );
    return true;
  } on DioException catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(apiErrorMessage(e, l10n))));
    return false;
  } finally {
    ref.invalidate(houseBillTemplatesProvider(houseId));
  }
}

/// Owner management of a house's recurring charge templates (IMPROVEMENTS
/// §7): list + add/edit/deactivate. On an archived house everything is
/// read-only (mutations hidden; the server 409s them anyway).
class OwnerBillTemplatesScreen extends ConsumerWidget {
  const OwnerBillTemplatesScreen({required this.houseId, super.key});

  final String houseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final templates = ref.watch(houseBillTemplatesProvider(houseId));
    // Derive the archived flag from the cached rooms overview so a cold deep
    // link stays correct; while it loads, default to editable (server-guarded).
    final archived =
        ref
            .watch(roomsOverviewProvider)
            .valueOrNull
            ?.where((g) => g.house.id == houseId)
            .firstOrNull
            ?.house
            .isArchived ??
        false;

    final l10n = context.l10n;
    return ShellAddAction(
      label: l10n.billTemplatesAddAction,
      onPressed: archived
          ? null
          : () => context.push('/o/rooms/house/$houseId/bill-templates/new'),
      child: Scaffold(
        appBar: AppTopBar(title: l10n.billTemplatesTitle),
        body: templates.when(
          loading: () => const SkeletonList(rows: 4),
          error: (e, _) => ErrorRetryView(
            error: e,
            onRetry: () => ref.invalidate(houseBillTemplatesProvider(houseId)),
          ),
          data: (items) => items.isEmpty
              ? RefreshableEmpty(
                  onRefresh: () =>
                      ref.refresh(houseBillTemplatesProvider(houseId).future),
                  child: EmptyStateView(
                    title: l10n.billTemplatesEmptyTitle,
                    message: archived
                        ? l10n.billTemplatesEmptyArchivedBody
                        : l10n.billTemplatesEmptyBody,
                  ),
                )
              : _TemplatesList(
                  houseId: houseId,
                  templates: items,
                  archived: archived,
                ),
        ),
      ),
    );
  }
}

class _TemplatesList extends ConsumerWidget {
  const _TemplatesList({
    required this.houseId,
    required this.templates,
    required this.archived,
  });

  final String houseId;
  final List<BillTemplate> templates;
  final bool archived;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final l10n = context.l10n;
    // Resolve tenancy-scoped templates to a tenant name where we can. Only
    // ACTIVE tenancies are fetchable, so a template pointing at an ended
    // tenancy falls back to the generic label.
    final tenantNames = {
      for (final t
          in ref.watch(houseActiveTenanciesProvider(houseId)).valueOrNull ??
              const <HouseTenancyOption>[])
        t.id: t.tenantName,
    };

    Widget tile(BillTemplate template) {
      void edit() => context.push(
        '/o/rooms/house/$houseId/bill-templates/${template.id}/edit',
        extra: template,
      );
      final row = ListRow(
        title: template.description,
        subtitle:
            '${formatDueDay(l10n, template.dueDay)} · '
            '${template.isHouseWide ? l10n.billTemplatesWholeHouse : tenantNames[template.tenancyId] ?? l10n.billTemplatesSingleTenant}',
        trailing: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            AmountText(formatPeso(template.amount)),
            Gaps.h4,
            StatusBadge(
              label: template.active
                  ? l10n.billTemplatesActiveStatus
                  : l10n.billTemplatesInactiveStatus,
              color: template.active ? colors.success : colors.neutral,
            ),
          ],
        ),
        // Tapping opens the edit form, which also carries Deactivate /
        // Reactivate — the non-swipe path to every action.
        onTap: archived ? null : edit,
      );
      if (archived) return row;
      return SwipeActions(
        id: template.id,
        onEdit: edit,
        // Reactivating is not destructive, so it stays off the red pane.
        onDestructive: template.active
            ? () => toggleBillTemplateActive(context, ref, houseId, template)
            : null,
        destructiveLabel: l10n.billTemplatesDeactivateAction,
        destructiveIcon: Icons.pause_circle_outline,
        child: row,
      );
    }

    return RefreshIndicator(
      onRefresh: () => ref.refresh(houseBillTemplatesProvider(houseId).future),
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
            AppCard(
              padding: const EdgeInsets.symmetric(vertical: Insets.sm),
              child: Column(children: [for (final t in templates) tile(t)]),
            ),
          ],
        ),
      ),
    );
  }
}
