import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/formats.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_controls.dart';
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
            AppCard(
              nested: true,
              color: dialogContext.colors.sunk,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  invite.code,
                  maxLines: 1,
                  style: theme.textTheme.displaySmall,
                ),
              ),
            ),
            Gaps.h12,
            Text(
              l10n.inviteShareText(formatDate(invite.expiresAt)),
              style: theme.textTheme.bodySmall,
            ),
            Gaps.h16,
            Row(
              children: [
                Expanded(
                  child: AppButton(
                    kind: AppButtonKind.ink,
                    label: l10n.inviteDoneAction,
                    onPressed: () => Navigator.pop(dialogContext),
                  ),
                ),
                Gaps.w12,
                Expanded(
                  child: AppButton(
                    icon: Icons.copy,
                    label: l10n.inviteCopyCodeButton,
                    onPressed: () async {
                      await Clipboard.setData(
                        ClipboardData(text: invite.code),
                      );
                      if (dialogContext.mounted) {
                        ScaffoldMessenger.of(dialogContext).showSnackBar(
                          SnackBar(content: Text(l10n.inviteCodeCopied)),
                        );
                      }
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    },
  );
}
