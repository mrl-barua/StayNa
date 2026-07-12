import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/api/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/haptics.dart';
import '../../../../l10n/l10n.dart';
import '../../application/rooms_providers.dart';
import '../../data/rooms_repository.dart';

/// Confirm-then-archive for a room, shared by the detail screen's menu and
/// the rooms list's swipe action. The server rejects occupied rooms (409).
Future<void> confirmArchiveRoom(
  BuildContext context,
  WidgetRef ref,
  String roomId, {
  VoidCallback? onArchived,
}) async {
  final l10n = context.l10n;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(l10n.roomsArchiveConfirmTitle),
      content: Text(l10n.roomsArchiveConfirmBody),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: dialogContext.colors.danger,
          ),
          onPressed: () => Navigator.pop(dialogContext, true),
          child: Text(l10n.roomsArchiveAction),
        ),
      ],
    ),
  );
  if (confirmed != true) return;
  Haptics.warning();
  // Captured before the await: onArchived may pop the calling screen, and the
  // root messenger outlives it, so the confirmation still shows.
  final messenger = context.mounted ? ScaffoldMessenger.of(context) : null;
  try {
    await ref.read(roomsRepositoryProvider).archiveRoom(roomId);
    ref.invalidate(roomsOverviewProvider);
    ref.invalidate(roomDetailProvider(roomId));
    onArchived?.call();
    messenger?.showSnackBar(SnackBar(content: Text(l10n.roomsArchivedSnack)));
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(apiErrorMessage(e, l10n))));
    }
  }
}

/// Item deletes are permanent (no undo endpoint) — always confirm.
Future<bool> confirmRemoveItemDialog(BuildContext context, String name) async {
  final l10n = context.l10n;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(l10n.roomsRemoveItemConfirmTitle(name)),
      content: Text(l10n.roomsRemoveItemConfirmBody),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: dialogContext.colors.danger,
          ),
          onPressed: () => Navigator.pop(dialogContext, true),
          child: Text(l10n.roomsRemoveAction),
        ),
      ],
    ),
  );
  if (confirmed == true) Haptics.warning();
  return confirmed == true;
}
