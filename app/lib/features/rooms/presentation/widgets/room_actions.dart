import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/api/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/haptics.dart';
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
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Archive this room?'),
      content: const Text(
        'The room is hidden from lists but its history is kept. '
        'Only empty rooms can be archived.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: dialogContext.colors.danger,
          ),
          onPressed: () => Navigator.pop(dialogContext, true),
          child: const Text('Archive'),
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
    messenger?.showSnackBar(const SnackBar(content: Text('Room archived')));
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(apiErrorMessage(e))));
    }
  }
}

/// Item deletes are permanent (no undo endpoint) — always confirm.
Future<bool> confirmRemoveItemDialog(BuildContext context, String name) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text('Remove $name?'),
      content: const Text(
        "The item is removed from the room's inventory list.",
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: dialogContext.colors.danger,
          ),
          onPressed: () => Navigator.pop(dialogContext, true),
          child: const Text('Remove'),
        ),
      ],
    ),
  );
  if (confirmed == true) Haptics.warning();
  return confirmed == true;
}
