import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/app_controls.dart';
import '../../../core/widgets/app_logo.dart';
import '../../../l10n/l10n.dart';
import '../application/auth_controller.dart';

/// Cold-start gate while the stored session restores.
///
/// Loading shows the logo over a spinner. A transient
/// restore failure (offline, 5xx) is NOT signed-out — valid tokens may still
/// sit in secure storage — so the router now holds here and this screen shows
/// the standard retry treatment instead of dumping the user on /login. A
/// genuine 401 never reaches this state: `restoreSession` resolves it to
/// `AsyncData(null)` and the router redirects to /login.
class SplashScreen extends ConsumerWidget {
  const SplashScreen({super.key});

  Future<void> _confirmLogout(BuildContext context, WidgetRef ref) async {
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.commonLogOutQuestion),
        content: Text(l10n.splashLogOutConfirmBody),
        actions: [
          AppButton(
            label: l10n.commonCancel,
            kind: AppButtonKind.plain,
            onPressed: () => Navigator.pop(context, false),
          ),
          AppButton(
            label: l10n.commonLogOut,
            kind: AppButtonKind.dangerConfirm,
            onPressed: () => Navigator.pop(context, true),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(authControllerProvider.notifier).logout();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authControllerProvider);
    if (!auth.hasError || auth.isLoading) {
      return const Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppLogo(size: 64),
              Gaps.h32,
              CircularProgressIndicator(),
            ],
          ),
        ),
      );
    }
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(Insets.lg),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Center(child: AppLogo(size: 64)),
                  Gaps.h24,
                  Text(
                    l10n.commonErrorTitle,
                    textAlign: TextAlign.center,
                    style: text.displaySmall,
                  ),
                  Gaps.h8,
                  Text(
                    apiErrorMessage(auth.error!, l10n),
                    textAlign: TextAlign.center,
                    style: text.bodyLarge!
                        .copyWith(color: context.colors.textSecondary),
                  ),
                  Gaps.h32,
                  AppButton(
                    label: l10n.commonRetry,
                    large: true,
                    onPressed: () => ref
                        .read(authControllerProvider.notifier)
                        .retryRestore(),
                  ),
                  Gaps.h12,
                  // Escape hatch: give up on the stored session instead of
                  // retrying (destructive while offline, hence the confirm).
                  AppButton(
                    label: l10n.commonLogOut,
                    kind: AppButtonKind.danger,
                    large: true,
                    onPressed: () => _confirmLogout(context, ref),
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
