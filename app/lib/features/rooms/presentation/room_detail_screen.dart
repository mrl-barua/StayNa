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

    return Scaffold(
      appBar: AppBar(
        title: Text(detail.valueOrNull?.room.name ?? 'Room'),
        actions: [
          if (detail.valueOrNull != null) ...[
            IconButton(
              tooltip: 'Edit room',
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
                const PopupMenuItem(
                  value: 'archive',
                  child: Text('Archive room'),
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
                  title:
                      'Tenants (${data.room.occupied}/${data.room.capacity})',
                  trailing: data.room.isFull
                      ? null
                      : TextButton(
                          onPressed: () => context.push(
                            '/o/rooms/room/$roomId/add-tenant',
                            extra: data.room,
                          ),
                          child: const Text('Add'),
                        ),
                ),
                if (data.tenancies.isEmpty)
                  const _SectionEmptyText('No tenants in this room yet.'),
                for (final tenancy in data.tenancies)
                  _TenancyRow(roomId: roomId, tenancy: tenancy),
                SectionHeader(
                  title: 'Inventory',
                  trailing: TextButton(
                    onPressed: () => _showItemSheet(context, ref),
                    child: const Text('Add'),
                  ),
                ),
                if (data.items.isEmpty)
                  const _SectionEmptyText(
                    'Nothing listed yet. Add beds, fans, lockers…',
                  ),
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
                      '${formatPeso(room.monthlyRate)} / month',
                      style: theme.textTheme.titleLarge,
                    ),
                  ),
                  room.isFull
                      ? StatusBadge(
                          label: 'Full',
                          color: context.colors.textSecondary,
                        )
                      : StatusBadge(
                          label: '${room.freeSlots} free',
                          color: context.colors.success,
                        ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Capacity ${room.capacity} · ${room.occupied} occupied',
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
                '${formatPeso(tenancy.monthlyRent)} · due '
                '${formatDueDay(sheetContext.l10n, tenancy.dueDay)}\n'
                'Moved in ${formatDate(tenancy.moveIn)}'
                '${tenancy.userEmail != null ? '\n${tenancy.userEmail}' : ''}',
              ),
              isThreeLine: true,
            ),
            const Divider(height: 0.5),
            ListTile(
              leading: const Icon(Icons.badge_outlined),
              title: const Text('View tenant, address & guests'),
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
                      ? 'No active invite code'
                      : 'Copy invite code (${tenancy.activeInvite!.code})',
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
                            const SnackBar(content: Text('Invite code copied')),
                          );
                        }
                      },
              ),
              ListTile(
                leading: const Icon(Icons.refresh),
                title: const Text('Generate new invite code'),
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
                        SnackBar(content: Text(apiErrorMessage(e))),
                      );
                    }
                  }
                },
              ),
            ],
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('Edit details'),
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
                title: const Text('Transfer room'),
                subtitle: const Text(
                  'Move to another room; rent is prorated by the date',
                ),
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
                    ? 'Cancel invitation'
                    : 'Move out',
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
                ? 'Cancel invitation for ${tenancy.tenantName}?'
                : 'Move out ${tenancy.tenantName}?',
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isInvite
                    ? 'The invite code stops working and the slot is freed.'
                    : 'The tenancy is archived: the slot is freed and history '
                          'is kept. Settle the deposit offline and note it '
                          'here.',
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
                    'Apply held funds (${formatPeso(heldTotal)}) to '
                    'outstanding bills',
                  ),
                  subtitle: _OutstandingHint(tenancyId: tenancy.id),
                ),
              ],
              const SizedBox(height: 8),
              LabeledTextField(
                label: 'Note (optional)',
                controller: noteController,
                hint: isInvite ? null : 'e.g. Deposit returned in cash',
                textCapitalization: TextCapitalization.sentences,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Keep'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: dialogContext.colors.danger,
              ),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(isInvite ? 'Cancel invitation' : 'Move out'),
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
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isInvite
                  ? 'Invitation cancelled'
                  : settlement == null
                      ? '${tenancy.tenantName} moved out'
                      : '${tenancy.tenantName} moved out · '
                          '${formatPeso(settlement.appliedTotal)} applied to '
                          'bills'
                          '${settlement.refundDue > 0 ? ', ${formatPeso(settlement.refundDue)} refund due' : ''}',
            ),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(apiErrorMessage(e))));
      }
    } finally {
      noteController.dispose();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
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
          destructiveLabel: isInvite ? 'Cancel' : 'Move out',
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
              '${formatPeso(tenancy.monthlyRent)} · due day ${tenancy.dueDay}',
              style: Theme.of(
                context,
              ).textTheme.bodySmall!.copyWith(color: colors.textSecondary),
            ),
            trailing: isInvite
                ? StatusBadge(label: 'Invited', color: colors.warning)
                : StatusBadge(label: 'Active', color: colors.success),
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
    return Text(
      bills.when(
        loading: () => 'Checking outstanding bills…',
        error: (_, __) => 'Applied to unpaid bills, oldest first.',
        data: (list) {
          final outstanding = list.fold<double>(
            0,
            (sum, bill) => sum + bill.remaining,
          );
          return outstanding > 0
              ? 'Outstanding: ${formatPeso(outstanding)} — oldest bills are '
                  'covered first; any remainder is refund due.'
              : 'No outstanding bills — the full amount becomes refund due.';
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
        ).showSnackBar(SnackBar(content: Text(apiErrorMessage(e))));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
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
            title: Text('${item.name} ×${item.quantity}'),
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
          _error = apiErrorMessage(e);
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
              isEdit ? 'Edit item' : 'Add item',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 16),
            LabeledTextField(
              label: 'Item',
              controller: _name,
              hint: 'e.g. Electric fan',
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.next,
              validator: (v) => v == null || v.trim().isEmpty
                  ? 'Item name is required'
                  : null,
            ),
            const SizedBox(height: 16),
            LabeledTextField(
              label: 'Quantity',
              controller: _quantity,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.next,
              validator: (v) {
                final n = int.tryParse(v?.trim() ?? '');
                return n == null || n < 1 ? 'Enter a quantity of 1+' : null;
              },
            ),
            const SizedBox(height: 16),
            LabeledTextField(
              label: 'Condition note (optional)',
              controller: _condition,
              hint: 'e.g. Slight scratch on side',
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
              child: Text(isEdit ? 'Save changes' : 'Add item'),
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
                child: const Text('Remove item'),
              ),
          ],
        ),
      ),
    );
  }
}
