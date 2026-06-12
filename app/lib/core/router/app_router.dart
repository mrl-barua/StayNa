import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/application/auth_controller.dart';
import '../../features/auth/domain/auth_user.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/register_screen.dart';
import '../../features/profile/presentation/profile_screen.dart';
import '../widgets/placeholder_screen.dart';
import 'role_shell.dart';

const _tenantTabs = [
  ShellTab(label: 'Home', icon: Icons.home_outlined, selectedIcon: Icons.home),
  ShellTab(
      label: 'Bills',
      icon: Icons.receipt_long_outlined,
      selectedIcon: Icons.receipt_long),
  ShellTab(
      label: 'Tickets',
      icon: Icons.support_agent_outlined,
      selectedIcon: Icons.support_agent),
  ShellTab(
      label: 'Alerts',
      icon: Icons.notifications_outlined,
      selectedIcon: Icons.notifications),
  ShellTab(
      label: 'Profile',
      icon: Icons.person_outline,
      selectedIcon: Icons.person),
];

const _ownerTabs = [
  ShellTab(
      label: 'Dashboard',
      icon: Icons.space_dashboard_outlined,
      selectedIcon: Icons.space_dashboard),
  ShellTab(
      label: 'Rooms',
      icon: Icons.meeting_room_outlined,
      selectedIcon: Icons.meeting_room),
  ShellTab(
      label: 'Payments',
      icon: Icons.payments_outlined,
      selectedIcon: Icons.payments),
  ShellTab(
      label: 'Tickets',
      icon: Icons.support_agent_outlined,
      selectedIcon: Icons.support_agent),
  ShellTab(
      label: 'Profile',
      icon: Icons.person_outline,
      selectedIcon: Icons.person),
];

GoRoute _placeholderRoute(String path, String title, IconData icon) {
  return GoRoute(
    path: path,
    pageBuilder: (context, state) => NoTransitionPage(
      child: PlaceholderScreen(title: title, icon: icon),
    ),
  );
}

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier(0);
  ref.listen(authControllerProvider, (_, __) => refresh.value++);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: refresh,
    redirect: (context, state) {
      final auth = ref.read(authControllerProvider);
      final location = state.matchedLocation;
      final onAuthScreen = location == '/login' || location == '/register';

      if (auth.isLoading) return location == '/splash' ? null : '/splash';

      final user = auth.valueOrNull;
      if (user == null) return onAuthScreen ? null : '/login';

      final home =
          user.role == UserRole.owner ? '/o/dashboard' : '/t/home';
      if (onAuthScreen || location == '/splash') return home;
      if (user.role == UserRole.owner && location.startsWith('/t/')) {
        return home;
      }
      if (user.role == UserRole.tenant && location.startsWith('/o/')) {
        return home;
      }
      return null;
    },
    routes: [
      GoRoute(
        path: '/splash',
        builder: (context, state) =>
            const Scaffold(body: Center(child: CircularProgressIndicator())),
      ),
      GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
      GoRoute(
          path: '/register',
          builder: (context, state) => const RegisterScreen()),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            RoleShell(navigationShell: navigationShell, tabs: _tenantTabs),
        branches: [
          StatefulShellBranch(routes: [
            _placeholderRoute('/t/home', 'My Room', Icons.home_outlined),
          ]),
          StatefulShellBranch(routes: [
            _placeholderRoute(
                '/t/bills', 'Bills', Icons.receipt_long_outlined),
          ]),
          StatefulShellBranch(routes: [
            _placeholderRoute(
                '/t/tickets', 'Tickets', Icons.support_agent_outlined),
          ]),
          StatefulShellBranch(routes: [
            _placeholderRoute(
                '/t/alerts', 'Notifications', Icons.notifications_outlined),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/t/profile',
              pageBuilder: (context, state) =>
                  const NoTransitionPage(child: ProfileScreen()),
            ),
          ]),
        ],
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            RoleShell(navigationShell: navigationShell, tabs: _ownerTabs),
        branches: [
          StatefulShellBranch(routes: [
            _placeholderRoute(
                '/o/dashboard', 'Dashboard', Icons.space_dashboard_outlined),
          ]),
          StatefulShellBranch(routes: [
            _placeholderRoute(
                '/o/rooms', 'Rooms', Icons.meeting_room_outlined),
          ]),
          StatefulShellBranch(routes: [
            _placeholderRoute(
                '/o/payments', 'Payments', Icons.payments_outlined),
          ]),
          StatefulShellBranch(routes: [
            _placeholderRoute(
                '/o/tickets', 'Tickets', Icons.support_agent_outlined),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/o/profile',
              pageBuilder: (context, state) =>
                  const NoTransitionPage(child: ProfileScreen()),
            ),
          ]),
        ],
      ),
    ],
  );
});
