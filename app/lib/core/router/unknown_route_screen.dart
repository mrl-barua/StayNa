import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/application/auth_controller.dart';
import '../../features/auth/domain/auth_user.dart';
import '../../l10n/l10n.dart';
import '../widgets/async_states.dart';

/// Branded unknown-route screen for GoRouter's `errorBuilder` — shown for a
/// stale deep link / notification pointing at a path that no longer exists.
/// "Go home" routes per role (falling back to /login when signed out).
class UnknownRouteScreen extends ConsumerWidget {
  const UnknownRouteScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final role = ref.watch(authControllerProvider).valueOrNull?.role;
    final home = switch (role) {
      UserRole.owner => '/o/dashboard',
      UserRole.tenant => '/t/home',
      null => '/login',
    };
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.appTitle)),
      body: EmptyStateView(
        icon: Icons.explore_off_outlined,
        title: l10n.unknownRouteTitle,
        message: l10n.unknownRouteMessage,
        actionLabel: l10n.unknownRouteGoHome,
        onAction: () => context.go(home),
      ),
    );
  }
}
