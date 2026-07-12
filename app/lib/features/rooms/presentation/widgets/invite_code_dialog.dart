import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formats.dart';
import '../../../../l10n/l10n.dart';
import '../../domain/models.dart';

/// Shows the invite code the tenant needs to register, with a copy action.
Future<void> showInviteCodeDialog(
  BuildContext context, {
  required String tenantName,
  required Invite invite,
}) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) {
      final theme = Theme.of(dialogContext);
      final l10n = dialogContext.l10n;
      return AlertDialog(
        title: Text(l10n.inviteCodeForTitle(tenantName)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(vertical: 16),
              decoration: BoxDecoration(
                color: dialogContext.colors.background,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                    color: dialogContext.colors.divider, width: 0.5),
              ),
              child: Text(
                invite.code,
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineSmall!.copyWith(
                  letterSpacing: 4,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              l10n.inviteShareText(formatDate(invite.expiresAt)),
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(l10n.inviteDoneAction),
          ),
          FilledButton.icon(
            icon: const Icon(Icons.copy, size: 18),
            label: Text(l10n.inviteCopyCodeButton),
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: invite.code));
              if (dialogContext.mounted) {
                ScaffoldMessenger.of(dialogContext).showSnackBar(
                  SnackBar(content: Text(l10n.inviteCodeCopied)),
                );
              }
            },
          ),
        ],
      );
    },
  );
}
