import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/formats.dart';
import '../../../core/widgets/async_states.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../l10n/l10n.dart';
import '../../rooms/application/rooms_providers.dart';
import '../application/bill_templates_providers.dart';
import '../data/bill_templates_repository.dart';
import '../domain/models.dart';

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

    return Scaffold(
      appBar: AppBar(title: const Text('Recurring charges')),
      floatingActionButton: archived
          ? null
          : FloatingActionButton.extended(
              onPressed: () =>
                  context.push('/o/rooms/house/$houseId/bill-templates/new'),
              icon: const Icon(Icons.add),
              label: const Text('Add template'),
            ),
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
                  icon: Icons.receipt_long_outlined,
                  title: 'No recurring charges yet',
                  message: archived
                      ? 'This house has no recurring charges on record.'
                      : 'Set up electricity, water or wifi once and StayNa '
                            'bills it automatically every month.',
                ),
              )
            : _TemplatesList(
                houseId: houseId,
                templates: items,
                archived: archived,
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

  Future<void> _toggleActive(
    BuildContext context,
    WidgetRef ref,
    BillTemplate template,
  ) async {
    final deactivating = template.active;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          deactivating ? 'Deactivate template?' : 'Reactivate template?',
        ),
        content: Text(
          deactivating
              ? '"${template.description}" will stop generating bills. '
                    'Already-issued bills are untouched.'
              : '"${template.description}" will resume generating bills '
                    'every month.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: deactivating
                ? TextButton.styleFrom(
                    foregroundColor: dialogContext.colors.danger,
                  )
                : null,
            child: Text(deactivating ? 'Deactivate' : 'Reactivate'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final messenger = context.mounted ? ScaffoldMessenger.of(context) : null;
    try {
      final repo = ref.read(billTemplatesRepositoryProvider);
      if (deactivating) {
        await repo.deactivate(template.id);
      } else {
        await repo.update(template.id, active: true);
      }
      messenger?.showSnackBar(
        SnackBar(
          content: Text(
            deactivating ? 'Template deactivated' : 'Template reactivated',
          ),
        ),
      );
    } on DioException catch (e) {
      messenger?.showSnackBar(SnackBar(content: Text(apiErrorMessage(e))));
    } finally {
      ref.invalidate(houseBillTemplatesProvider(houseId));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    // Resolve tenancy-scoped templates to a tenant name where we can. Only
    // ACTIVE tenancies are fetchable, so a template pointing at an ended
    // tenancy falls back to the generic label.
    final tenantNames = {
      for (final t
          in ref.watch(houseActiveTenanciesProvider(houseId)).valueOrNull ??
              const <HouseTenancyOption>[])
        t.id: t.tenantName,
    };
    return RefreshIndicator(
      onRefresh: () => ref.refresh(houseBillTemplatesProvider(houseId).future),
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 96),
        itemCount: templates.length,
        separatorBuilder: (_, __) =>
            Divider(height: 0.5, indent: 16, color: colors.divider),
        itemBuilder: (context, index) {
          final template = templates[index];
          return ListTile(
            title: Text(template.description),
            subtitle: Text(
              '${formatPeso(template.amount)} · '
              '${formatDueDay(context.l10n, template.dueDay)} · '
              '${template.isHouseWide ? 'Whole house' : tenantNames[template.tenancyId] ?? 'Single tenant'}',
              style: TextStyle(color: colors.textSecondary),
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                StatusBadge(
                  label: template.active ? 'Active' : 'Inactive',
                  color: template.active
                      ? colors.success
                      : colors.textSecondary,
                ),
                if (!archived) ...[
                  Gaps.w8,
                  IconButton(
                    icon: Icon(
                      template.active
                          ? Icons.pause_circle_outline
                          : Icons.play_circle_outline,
                    ),
                    tooltip: template.active ? 'Deactivate' : 'Reactivate',
                    onPressed: () => _toggleActive(context, ref, template),
                  ),
                ],
              ],
            ),
            onTap: archived
                ? null
                : () => context.push(
                    '/o/rooms/house/$houseId/bill-templates/${template.id}/edit',
                    extra: template,
                  ),
          );
        },
      ),
    );
  }
}
