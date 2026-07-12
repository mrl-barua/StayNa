import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/api/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/haptics.dart';
import '../../../../l10n/l10n.dart';
import '../../../dashboard/application/dashboard_providers.dart';
import '../../application/rooms_providers.dart';
import '../../data/rooms_repository.dart';

/// Confirm-then-archive for a house, mirroring [confirmArchiveRoom]. The
/// server rejects houses that still have active tenancies/guests (409) — the
/// message it returns is surfaced verbatim.
Future<void> confirmArchiveHouse(
  BuildContext context,
  WidgetRef ref,
  String houseId, {
  VoidCallback? onArchived,
}) async {
  final l10n = context.l10n;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(l10n.houseArchiveConfirmTitle),
      content: Text(l10n.houseArchiveConfirmBody),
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
    await ref.read(roomsRepositoryProvider).archiveHouse(houseId);
    ref.invalidate(roomsOverviewProvider);
    // Archiving a house moves the occupancy KPI on the dashboard.
    ref.invalidate(dashboardSummaryProvider);
    onArchived?.call();
    messenger?.showSnackBar(SnackBar(content: Text(l10n.houseArchivedSnack)));
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(apiErrorMessage(e, l10n))));
    }
  }
}
