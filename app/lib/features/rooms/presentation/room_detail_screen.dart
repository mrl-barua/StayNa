import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
import '../../../core/widgets/error_banner.dart';
import '../../../core/widgets/labeled_text_field.dart';
import '../../../core/widgets/list_row.dart';
import '../../../core/widgets/pill_nav_bar.dart';
import '../../../core/widgets/section_widgets.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../core/widgets/swipe_actions.dart';
import '../../../l10n/l10n.dart';
import '../application/rooms_providers.dart';
import '../data/rooms_repository.dart';
import '../domain/models.dart';
import 'widgets/invite_code_dialog.dart';
import 'widgets/menu_circle.dart';
import 'widgets/room_actions.dart';
import 'widgets/tenancy_move_out.dart';

class RoomDetailScreen extends ConsumerWidget {
  const RoomDetailScreen({super.key, required this.roomId});

  final String roomId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(roomDetailProvider(roomId));
    final l10n = context.l10n;
    final room = detail.valueOrNull?.room;

    return ShellAddAction(
      label: l10n.tenancyFormAddTitle,
      // A full room takes no more tenants, so the circle disappears.
      onPressed: room == null || room.isFull
          ? null
          // Read at tap time: the shell keeps the first closure it was
          // given, and the room's rate may have been edited since.
          : () => context.push(
                '/o/rooms/room/$roomId/add-tenant',
                extra: ref.read(roomDetailProvider(roomId)).valueOrNull?.room,
              ),
      child: Scaffold(
        appBar: AppTopBar(
          title: room?.name ?? l10n.roomsDefaultTitle,
          actions: [
            if (room != null) ...[
              CircleButton(
                icon: Icons.edit_outlined,
                tooltip: l10n.roomsEditTooltip,
                onPressed: () =>
                    context.push('/o/rooms/room/$roomId/edit', extra: room),
              ),
              MenuCircle(
                items: {'archive': l10n.roomsArchiveRoomMenuItem},
                onSelected: (_) => confirmArchiveRoom(
                  context,
                  ref,
                  roomId,
                  onArchived: () {
                    if (context.mounted) context.pop();
                  },
                ),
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
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.only(
                  top: Insets.sm,
                  bottom: navBarInset(context),
                ),
                children: [
                  Padding(
                    padding: Insets.screenH,
                    child: _RoomHero(detail: data),
                  ),
                  SectionHeader(
                    title: l10n.tenancySectionTitle(
                      data.room.occupied,
                      data.room.capacity,
                    ),
                  ),
                  _Group(
                    children: [
                      if (data.tenancies.isEmpty)
                        SectionHint(l10n.tenancyNoneYet),
                      for (final tenancy in data.tenancies)
                        _TenancyRow(roomId: roomId, tenancy: tenancy),
                    ],
                  ),
                  SectionHeader(
                    title: l10n.roomsInventorySectionTitle,
                    trailing: AppButton(
                      kind: AppButtonKind.plain,
                      label: l10n.roomsAddItemTitle,
                      onPressed: () => _showItemSheet(context, roomId),
                    ),
                  ),
                  _Group(
                    children: [
                      if (data.items.isEmpty)
                        SectionHint(l10n.roomsInventoryEmpty),
                      for (final item in data.items)
                        _ItemRow(roomId: roomId, item: item),
                    ],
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

void _showItemSheet(BuildContext context, String roomId, {RoomItem? existing}) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _ItemFormSheet(roomId: roomId, existing: existing),
  );
}

/// One card of rows at the screen margin.
class _Group extends StatelessWidget {
  const _Group({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: Insets.screenH,
      child: AppCard(
        padding: const EdgeInsets.symmetric(vertical: Insets.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    );
  }
}

/// The room's monthly rate on ink, with its house, occupancy and notes.
class _RoomHero extends StatelessWidget {
  const _RoomHero({required this.detail});

  final RoomDetail detail;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final room = detail.room;
    final l10n = context.l10n;
    final hasNotes = room.notes != null && room.notes!.isNotEmpty;
    return HeroCard(
      label: detail.houseName,
      amount: formatPeso(room.monthlyRate),
      note: l10n.roomsHeroNote(
        l10n.roomsCapacityOccupied(room.capacity, room.occupied),
      ),
      footer: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          room.isFull
              ? StatusBadge(label: l10n.roomsFullBadge, color: colors.neutral)
              : StatusBadge(
                  label: l10n.roomsFreeSlots(room.freeSlots),
                  color: colors.success,
                ),
          if (hasNotes) ...[
            Gaps.h12,
            Text(
              room.notes!,
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium!
                  .copyWith(color: colors.onInk),
            ),
          ],
        ],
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
    final isInvite = tenancy.status == TenancyStatus.invited;
    final invite = tenancy.activeInvite;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) {
        final text = Theme.of(sheetContext).textTheme;
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              Insets.lg,
              0,
              Insets.lg,
              Insets.lg,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Insets.xs),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(tenancy.tenantName, style: text.titleLarge),
                      Gaps.h4,
                      Text(
                        '${l10n.tenancyRentDue(
                          formatPeso(tenancy.monthlyRent),
                          formatDueDay(l10n, tenancy.dueDay),
                        )}\n'
                        '${l10n.tenancyMovedInSentence(formatDate(tenancy.moveIn))}'
                        '${tenancy.userEmail != null ? '\n${tenancy.userEmail}' : ''}',
                        style: text.bodySmall,
                      ),
                    ],
                  ),
                ),
                Gaps.h16,
                AppCard(
                  padding: const EdgeInsets.symmetric(vertical: Insets.sm),
                  child: Column(
                    children: [
                      ListRow(
                        title: l10n.tenancyViewDetailsTitle,
                        chevron: true,
                        onTap: () {
                          Navigator.pop(sheetContext);
                          context.push(
                            '/o/rooms/room/$roomId/tenancy/${tenancy.id}',
                          );
                        },
                      ),
                      if (isInvite) ...[
                        ListRow(
                          title: invite == null
                              ? l10n.inviteNoActiveCode
                              : l10n.inviteCopyCodeTitle(invite.code),
                          onTap: invite == null
                              ? null
                              : () async {
                                  await Clipboard.setData(
                                    ClipboardData(text: invite.code),
                                  );
                                  if (sheetContext.mounted) {
                                    Navigator.pop(sheetContext);
                                  }
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(l10n.inviteCodeCopied),
                                      ),
                                    );
                                  }
                                },
                        ),
                        ListRow(
                          title: l10n.inviteGenerateNewTitle,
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
                                  SnackBar(
                                    content: Text(apiErrorMessage(e, l10n)),
                                  ),
                                );
                              }
                            }
                          },
                        ),
                      ],
                      ListRow(
                        title: l10n.tenancyEditDetailsTitle,
                        chevron: true,
                        onTap: () {
                          Navigator.pop(sheetContext);
                          context.push(
                            '/o/rooms/room/$roomId/tenancy/${tenancy.id}/edit',
                            extra: tenancy,
                          );
                        },
                      ),
                      if (tenancy.status == TenancyStatus.active)
                        ListRow(
                          title: l10n.transferRoomTitle,
                          subtitle: l10n.transferRoomSubtitle,
                          chevron: true,
                          onTap: () {
                            Navigator.pop(sheetContext);
                            context.push(
                              '/o/rooms/room/$roomId/tenancy/${tenancy.id}'
                              '/transfer',
                            );
                          },
                        ),
                    ],
                  ),
                ),
                Gaps.h12,
                AppButton(
                  kind: AppButtonKind.danger,
                  label: isInvite
                      ? l10n.inviteCancelAction
                      : l10n.tenancyMoveOutAction,
                  onPressed: () {
                    Navigator.pop(sheetContext);
                    confirmMoveOut(
                      context,
                      ref,
                      roomId: roomId,
                      tenancy: tenancy,
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final l10n = context.l10n;
    final isInvite = tenancy.status == TenancyStatus.invited;
    return SwipeActions(
      id: tenancy.id,
      onEdit: () => context.push(
        '/o/rooms/room/$roomId/tenancy/${tenancy.id}/edit',
        extra: tenancy,
      ),
      onDestructive: () =>
          confirmMoveOut(context, ref, roomId: roomId, tenancy: tenancy),
      destructiveLabel:
          isInvite ? l10n.commonCancel : l10n.tenancyMoveOutAction,
      destructiveIcon: Icons.logout,
      child: ListRow(
        onTap: () => _showActions(context, ref),
        leading: AppAvatar(name: tenancy.tenantName),
        title: tenancy.tenantName,
        subtitle: l10n.tenancyRentDueDay(
          formatPeso(tenancy.monthlyRent),
          tenancy.dueDay,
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
    );
  }
}

class _ItemRow extends ConsumerWidget {
  const _ItemRow({required this.roomId, required this.item});

  final String roomId;
  final RoomItem item;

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
    final l10n = context.l10n;
    final hasNote =
        item.conditionNote != null && item.conditionNote!.isNotEmpty;
    void edit() => _showItemSheet(context, roomId, existing: item);
    return SwipeActions(
      id: item.id,
      onEdit: edit,
      onDestructive: () => _removeItem(context, ref),
      // Tapping opens the edit sheet, which also carries Remove — the
      // non-swipe path to both actions.
      child: ListRow(
        onTap: edit,
        title: l10n.roomsItemNameQuantity(item.name, item.quantity),
        subtitle: hasNote ? item.conditionNote : null,
        chevron: true,
      ),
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
    return SingleChildScrollView(
      padding: EdgeInsets.only(
        left: Insets.lg,
        right: Insets.lg,
        bottom: MediaQuery.viewInsetsOf(context).bottom + Insets.xl,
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
              style: Theme.of(context).textTheme.titleLarge,
            ),
            Gaps.h16,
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
            Gaps.h16,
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
            Gaps.h16,
            LabeledTextField(
              label: l10n.roomsConditionNoteLabel,
              controller: _condition,
              hint: l10n.roomsConditionNoteHint,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _submit(),
            ),
            if (_error != null) ...[
              Gaps.h12,
              ErrorBanner(message: _error!),
            ],
            Gaps.h24,
            AppButton(
              large: true,
              busy: _saving,
              label: isEdit ? l10n.profileSaveChanges : l10n.roomsAddItemTitle,
              onPressed: _submit,
            ),
            if (isEdit) ...[
              Gaps.h12,
              AppButton(
                kind: AppButtonKind.danger,
                label: l10n.roomsRemoveItemButton,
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
              ),
            ],
          ],
        ),
      ),
    );
  }
}
