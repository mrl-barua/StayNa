import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/async_states.dart';
import '../../../l10n/l10n.dart';
import '../application/auth_controller.dart';

/// Cold-start gate while the stored session restores.
///
/// Loading shows the same bare spinner the router used to inline. A transient
/// restore failure (offline, 5xx) is NOT signed-out — valid tokens may still
/// sit in secure storage — so the router now holds here and this screen shows
/// the standard retry treatment instead of dumping the user on /login. A
/// genuine 401 never reaches this state: `restoreSession` resolves it to
/// `AsyncData(null)` and the router redirects to /login.
class SplashScreen extends ConsumerWidget {
  const SplashScreen({super.key});

  Future<void> _confirmLogout(BuildContext context, WidgetRef ref) async {
    final colors = context.colors;
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.commonLogOutQuestion),
        content: Text(l10n.splashLogOutConfirmBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.commonCancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child:
                Text(l10n.commonLogOut, style: TextStyle(color: colors.danger)),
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
        body: Center(child: CircularProgressIndicator()),
      );
    }
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ErrorRetryView(
                error: auth.error!,
                onRetry: () =>
                    ref.read(authControllerProvider.notifier).retryRestore(),
              ),
            ),
            // Escape hatch: give up on the stored session instead of retrying
            // (destructive while offline, hence the confirm dialog).
            TextButton(
              onPressed: () => _confirmLogout(context, ref),
              child: Text(
                context.l10n.commonLogOut,
                style: TextStyle(color: context.colors.danger),
              ),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}
