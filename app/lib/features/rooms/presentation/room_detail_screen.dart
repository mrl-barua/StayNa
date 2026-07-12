import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formats.dart';
import '../../../core/widgets/async_states.dart';
import '../../../core/widgets/error_banner.dart';
import '../../../core/widgets/labeled_text_field.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../core/widgets/swipe_actions.dart';
import '../../../l10n/l10n.dart';
import '../../bills/application/bills_providers.dart';
import '../../dashboard/application/dashboard_providers.dart';
import '../../subscription/application/subscription_providers.dart';
import '../application/rooms_providers.dart';
import '../data/rooms_repository.dart';
import '../domain/models.dart';
import 'widgets/invite_code_dialog.dart';
import 'widgets/room_actions.dart';

class RoomDetailScreen extends ConsumerWidget {
  const RoomDetailScreen({super.key, required this.roomId});

  final String roomId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(roomDetailProvider(roomId));
    final l10n = context.l10n;

    return Scaffold(
      appBar: AppBar(
        title: Text(detail.valueOrNull?.room.name ?? l10n.roomsDefaultTitle),
        actions: [
          if (detail.valueOrNull != null) ...[
            IconButton(
              tooltip: l10n.roomsEditTooltip,
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => context.push(
                '/o/rooms/room/$roomId/edit',
                extra: detail.value!.room,
              ),
            ),
            PopupMenuButton<String>(
              onSelected: (value) {
                if (value == 'archive') {
                  confirmArchiveRoom(
                    context,
                    ref,
                    roomId,
                    onArchived: () {
                      if (context.mounted) context.pop();
                    },
                  );
                }
              },
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: 'archive',
                  child: Text(l10n.roomsArchiveRoomMenuItem),
                ),
              ],
            ),
          ],
        ],
      ),
      body: detail.when(
        loading: () => const SkeletonList(),
        error: (error, _) => ErrorRetryView(
          error: error,
          onRetry: () => ref.invalidate(roomDetailProvider(roomId)),
        ),
        data: (data) => RefreshIndicator(
          onRefresh: () => ref.refresh(roomDetailProvider(roomId).future),
          child: SwipeActionsGroup(
            child: ListView(
              children: [
                _RoomInfoCard(detail: data),
                SectionHeader(
                  title: l10n.tenancySectionTitle(
                    data.room.occupied,
                    data.room.capacity,
                  ),
                  trailing: data.room.isFull
                      ? null
                      : TextButton(
                          onPressed: () => context.push(
                            '/o/rooms/room/$roomId/add-tenant',
                            extra: data.room,
                          ),
                          child: Text(l10n.roomsAddButton),
                        ),
                ),
                if (data.tenancies.isEmpty)
                  _SectionEmptyText(l10n.tenancyNoneYet),
                for (final tenancy in data.tenancies)
                  _TenancyRow(roomId: roomId, tenancy: tenancy),
                SectionHeader(
                  title: l10n.roomsInventorySectionTitle,
                  trailing: TextButton(
                    onPressed: () => _showItemSheet(context, ref),
                    child: Text(l10n.roomsAddButton),
                  ),
                ),
                if (data.items.isEmpty)
                  _SectionEmptyText(l10n.roomsInventoryEmpty),
                for (final item in data.items)
                  _ItemRow(roomId: roomId, item: item),
                const SizedBox(height: 32),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showItemSheet(
    BuildContext context,
    WidgetRef ref, {
    RoomItem? existing,
  }) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _ItemFormSheet(roomId: roomId, existing: existing),
    );
  }
}

class _RoomInfoCard extends StatelessWidget {
  const _RoomInfoCard({required this.detail});

  final RoomDetail detail;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final room = detail.room;
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(detail.houseName, style: theme.textTheme.bodySmall),
              const SizedBox(height: 4),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.roomsRatePerMonth(formatPeso(room.monthlyRate)),
                      style: theme.textTheme.titleLarge,
                    ),
                  ),
                  room.isFull
                      ? StatusBadge(
                          label: l10n.roomsFullBadge,
                          color: context.colors.textSecondary,
                        )
                      : StatusBadge(
                          label: l10n.roomsFreeSlots(room.freeSlots),
                          color: context.colors.success,
                        ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                l10n.roomsCapacityOccupied(room.capacity, room.occupied),
                style: theme.textTheme.bodyMedium!.copyWith(
                  color: context.colors.textSecondary,
                ),
              ),
              if (room.notes != null && room.notes!.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(room.notes!, style: theme.textTheme.bodyMedium),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionEmptyText extends StatelessWidget {
  const _SectionEmptyText(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Text(
        text,
        style: Theme.of(
          context,
        ).textTheme.bodyMedium!.copyWith(color: context.colors.textSecondary),
      ),
    );
  }
}

class _TenancyRow extends ConsumerWidget {
  const _TenancyRow({required this.roomId, required this.tenancy});

  final String roomId;
  final Tenancy tenancy;

  void _showActions(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
            ListTile(
              title: Text(
                tenancy.tenantName,
                style: Theme.of(sheetContext).textTheme.titleMedium,
              ),
              subtitle: Text(
                '${l10n.tenancyRentDue(
                  formatPeso(tenancy.monthlyRent),
                  formatDueDay(sheetContext.l10n, tenancy.dueDay),
                )}\n'
                '${l10n.tenancyMovedInSentence(formatDate(tenancy.moveIn))}'
                '${tenancy.userEmail != null ? '\n${tenancy.userEmail}' : ''}',
              ),
              isThreeLine: true,
            ),
            const Divider(height: 0.5),
            ListTile(
              leading: const Icon(Icons.badge_outlined),
              title: Text(l10n.tenancyViewDetailsTitle),
              onTap: () {
                Navigator.pop(sheetContext);
                context.push(
                  '/o/rooms/room/$roomId/tenancy/${tenancy.id}',
                );
              },
            ),
            if (tenancy.status == TenancyStatus.invited) ...[
              ListTile(
                leading: const Icon(Icons.copy_outlined),
                title: Text(
                  tenancy.activeInvite == null
                      ? l10n.inviteNoActiveCode
                      : l10n.inviteCopyCodeTitle(tenancy.activeInvite!.code),
                ),
                enabled: tenancy.activeInvite != null,
                onTap: tenancy.activeInvite == null
                    ? null
                    : () async {
                        await Clipboard.setData(
                          ClipboardData(text: tenancy.activeInvite!.code),
                        );
                        if (sheetContext.mounted) {
                          Navigator.pop(sheetContext);
                        }
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(l10n.inviteCodeCopied)),
                          );
                        }
                      },
              ),
              ListTile(
                leading: const Icon(Icons.refresh),
                title: Text(l10n.inviteGenerateNewTitle),
                onTap: () async {
                  Navigator.pop(sheetContext);
                  try {
                    final invite = await ref
                        .read(roomsRepositoryProvider)
                        .regenerateInvite(tenancy.id);
                    ref.invalidate(roomDetailProvider(roomId));
                    if (context.mounted) {
                      await showInviteCodeDialog(
                        context,
                        tenantName: tenancy.tenantName,
                        invite: invite,
                      );
                    }
                  } catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(apiErrorMessage(e, l10n))),
                      );
                    }
                  }
                },
              ),
            ],
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: Text(l10n.tenancyEditDetailsTitle),
              onTap: () {
                Navigator.pop(sheetContext);
                context.push(
                  '/o/rooms/room/$roomId/tenancy/${tenancy.id}/edit',
                  extra: tenancy,
                );
              },
            ),
            if (tenancy.status == TenancyStatus.active)
              ListTile(
                leading: const Icon(Icons.swap_horiz_outlined),
                title: Text(l10n.transferRoomTitle),
                subtitle: Text(l10n.transferRoomSubtitle),
                onTap: () {
                  Navigator.pop(sheetContext);
                  context.push(
                    '/o/rooms/room/$roomId/tenancy/${tenancy.id}/transfer',
                  );
                },
              ),
            ListTile(
              leading: Icon(Icons.logout, color: context.colors.danger),
              title: Text(
                tenancy.status == TenancyStatus.invited
                    ? l10n.inviteCancelAction
                    : l10n.tenancyMoveOutAction,
                style: TextStyle(color: context.colors.danger),
              ),
              onTap: () {
                Navigator.pop(sheetContext);
                _confirmMoveOut(context, ref);
              },
            ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _confirmMoveOut(BuildContext context, WidgetRef ref) async {
    final l10n = context.l10n;
    final noteController = TextEditingController();
    final isInvite = tenancy.status == TenancyStatus.invited;
    final heldTotal = tenancy.depositHeld + tenancy.advanceHeld;
    final canApplyHeld = !isInvite && heldTotal > 0;
    // Captured by the checkbox inside the dialog; read after it confirms.
    var applyHeld = false;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text(
            isInvite
                ? l10n.inviteCancelConfirmTitle(tenancy.tenantName)
                : l10n.tenancyMoveOutConfirmTitle(tenancy.tenantName),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isInvite
                    ? l10n.inviteCancelConfirmBody
                    : l10n.tenancyMoveOutConfirmBody,
              ),
              if (canApplyHeld) ...[
                const SizedBox(height: 8),
                CheckboxListTile(
                  value: applyHeld,
                  onChanged: (value) =>
                      setDialogState(() => applyHeld = value ?? false),
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: Text(
                    l10n.tenancyApplyHeldFundsTitle(formatPeso(heldTotal)),
                  ),
                  subtitle: _OutstandingHint(tenancyId: tenancy.id),
                ),
              ],
              const SizedBox(height: 8),
              LabeledTextField(
                label: l10n.tenancyMoveOutNoteLabel,
                controller: noteController,
                hint: isInvite ? null : l10n.tenancyMoveOutNoteHint,
                textCapitalization: TextCapitalization.sentences,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(l10n.tenancyKeepAction),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: dialogContext.colors.danger,
              ),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(
                isInvite ? l10n.inviteCancelAction : l10n.tenancyMoveOutAction,
              ),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true) {
      noteController.dispose();
      return;
    }
    try {
      final settlement = await ref.read(roomsRepositoryProvider).archiveTenancy(
            tenancy.id,
            moveOutNote: noteController.text.trim(),
            applyHeldFunds: applyHeld,
          );
      ref.invalidate(roomDetailProvider(roomId));
      ref.invalidate(roomsOverviewProvider);
      // Freeing a slot moves the occupancy KPI and the plan's tenant count.
      ref.invalidate(dashboardSummaryProvider);
      ref.invalidate(subscriptionProvider);
      // Ghost bills are voided and settlement payments may have landed.
      ref.invalidate(tenancyBillsProvider(tenancy.id));
      if (context.mounted) {
        final message = isInvite
            ? l10n.inviteCancelledSnack
            : settlement == null
                ? l10n.tenancyMovedOutSnack(tenancy.tenantName)
                : l10n.tenancyMovedOutWithSettlementSnack(
                      tenancy.tenantName,
                      formatPeso(settlement.appliedTotal),
                    ) +
                    (settlement.refundDue > 0
                        ? l10n.tenancyRefundDueSuffix(
                            formatPeso(settlement.refundDue),
                          )
                        : '');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(message)),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(apiErrorMessage(e, l10n))));
      }
    } finally {
      noteController.dispose();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final l10n = context.l10n;
    final initials = tenancy.tenantName
        .trim()
        .split(RegExp(r'\s+'))
        .take(2)
        .map((word) => word[0].toUpperCase())
        .join();
    final isInvite = tenancy.status == TenancyStatus.invited;
    return Column(
      children: [
        SwipeActions(
          id: tenancy.id,
          onEdit: () => context.push(
            '/o/rooms/room/$roomId/tenancy/${tenancy.id}/edit',
            extra: tenancy,
          ),
          onDestructive: () => _confirmMoveOut(context, ref),
          destructiveLabel:
              isInvite ? l10n.commonCancel : l10n.tenancyMoveOutAction,
          destructiveIcon: Icons.logout,
          child: ListTile(
            onTap: () => _showActions(context, ref),
            leading: CircleAvatar(
              backgroundColor: colors.background,
              foregroundColor: colors.textSecondary,
              child: Text(
                initials,
                style: Theme.of(context).textTheme.labelMedium,
              ),
            ),
            title: Text(tenancy.tenantName),
            subtitle: Text(
              l10n.tenancyRentDueDay(
                formatPeso(tenancy.monthlyRent),
                tenancy.dueDay,
              ),
              style: Theme.of(
                context,
              ).textTheme.bodySmall!.copyWith(color: colors.textSecondary),
            ),
            trailing: isInvite
                ? StatusBadge(
                    label: l10n.tenancyInvitedBadge,
                    color: colors.warning,
                  )
                : StatusBadge(
                    label: l10n.tenancyActiveBadge,
                    color: colors.success,
                  ),
          ),
        ),
        Divider(height: 0.5, indent: 72, color: colors.divider),
      ],
    );
  }
}

/// Live "Outstanding: ₱X" line under the apply-held-funds checkbox, so the
/// owner sees what the deposit would cover before confirming. Non-blocking:
/// while loading or on error the choice is still available.
class _OutstandingHint extends ConsumerWidget {
  const _OutstandingHint({required this.tenancyId});

  final String tenancyId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bills = ref.watch(tenancyBillsProvider(tenancyId));
    final l10n = context.l10n;
    return Text(
      bills.when(
        loading: () => l10n.tenancyCheckingOutstanding,
        error: (_, __) => l10n.tenancyAppliedOldestFirst,
        data: (list) {
          final outstanding = list.fold<double>(
            0,
            (sum, bill) => sum + bill.remaining,
          );
          return outstanding > 0
              ? l10n.tenancyOutstandingAmount(formatPeso(outstanding))
              : l10n.tenancyNoOutstanding;
        },
      ),
    );
  }
}

class _ItemRow extends ConsumerWidget {
  const _ItemRow({required this.roomId, required this.item});

  final String roomId;
  final RoomItem item;

  void _openEditSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _ItemFormSheet(roomId: roomId, existing: item),
    );
  }

  Future<void> _removeItem(BuildContext context, WidgetRef ref) async {
    if (!await confirmRemoveItemDialog(context, item.name)) return;
    try {
      await ref.read(roomsRepositoryProvider).removeItem(item.id);
      ref.invalidate(roomDetailProvider(roomId));
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(apiErrorMessage(e, context.l10n))));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final l10n = context.l10n;
    return Column(
      children: [
        SwipeActions(
          id: item.id,
          onEdit: () => _openEditSheet(context),
          onDestructive: () => _removeItem(context, ref),
          child: ListTile(
            onTap: () => _openEditSheet(context),
            leading: Icon(
              Icons.inventory_2_outlined,
              color: colors.textSecondary,
            ),
            title: Text(l10n.roomsItemNameQuantity(item.name, item.quantity)),
            subtitle: item.conditionNote == null || item.conditionNote!.isEmpty
                ? null
                : Text(
                    item.conditionNote!,
                    style: Theme.of(context).textTheme.bodySmall!.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
            trailing: Icon(Icons.chevron_right, color: colors.textSecondary),
          ),
        ),
        Divider(height: 0.5, indent: 72, color: colors.divider),
      ],
    );
  }
}

/// Bottom-sheet form: add or edit an inventory item, with delete on edit.
class _ItemFormSheet extends ConsumerStatefulWidget {
  const _ItemFormSheet({required this.roomId, this.existing});

  final String roomId;
  final RoomItem? existing;

  @override
  ConsumerState<_ItemFormSheet> createState() => _ItemFormSheetState();
}

class _ItemFormSheetState extends ConsumerState<_ItemFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.existing?.name);
  late final _quantity = TextEditingController(
    text: widget.existing?.quantity.toString() ?? '1',
  );
  late final _condition = TextEditingController(
    text: widget.existing?.conditionNote,
  );
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _quantity.dispose();
    _condition.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await action();
      ref.invalidate(roomDetailProvider(widget.roomId));
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = apiErrorMessage(e, context.l10n);
        });
      }
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final repository = ref.read(roomsRepositoryProvider);
    final name = _name.text.trim();
    final quantity = int.parse(_quantity.text.trim());
    final condition = _condition.text.trim();
    await _run(
      () => widget.existing == null
          ? repository.addItem(
              widget.roomId,
              name: name,
              quantity: quantity,
              conditionNote: condition,
            )
          : repository.updateItem(
              widget.existing!.id,
              name: name,
              quantity: quantity,
              conditionNote: condition,
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;
    final l10n = context.l10n;
    return Padding(
      padding: EdgeInsets.only(
        left: 24,
        right: 24,
        top: 8,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Form(
        key: _formKey,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              isEdit ? l10n.roomsEditItemTitle : l10n.roomsAddItemTitle,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 16),
            LabeledTextField(
              label: l10n.roomsItemFieldLabel,
              controller: _name,
              hint: l10n.roomsItemFieldHint,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.next,
              validator: (v) => v == null || v.trim().isEmpty
                  ? l10n.roomsItemNameRequired
                  : null,
            ),
            const SizedBox(height: 16),
            LabeledTextField(
              label: l10n.roomsQuantityLabel,
              controller: _quantity,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.next,
              validator: (v) {
                final n = int.tryParse(v?.trim() ?? '');
                return n == null || n < 1 ? l10n.roomsQuantityValidator : null;
              },
            ),
            const SizedBox(height: 16),
            LabeledTextField(
              label: l10n.roomsConditionNoteLabel,
              controller: _condition,
              hint: l10n.roomsConditionNoteHint,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _submit(),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              ErrorBanner(message: _error!),
            ],
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _saving ? null : _submit,
              child: Text(isEdit ? l10n.profileSaveChanges : l10n.roomsAddItemTitle),
            ),
            if (isEdit)
              TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: context.colors.danger,
                ),
                onPressed: _saving
                    ? null
                    : () async {
                        // Same confirm as the swipe path (DESIGN.md:
                        // destructive actions always confirm).
                        final confirmed = await confirmRemoveItemDialog(
                          context,
                          widget.existing!.name,
                        );
                        if (!confirmed) return;
                        await _run(
                          () => ref
                              .read(roomsRepositoryProvider)
                              .removeItem(widget.existing!.id),
                        );
                      },
                child: Text(l10n.roomsRemoveItemButton),
              ),
          ],
        ),
      ),
    );
  }
}
