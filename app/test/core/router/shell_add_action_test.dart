import 'package:boarding_house/core/router/role_shell.dart';
import 'package:boarding_house/features/notifications/application/notifications_providers.dart';
import 'package:boarding_house/l10n/gen/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../helpers/test_theme.dart';

String _a(AppLocalizations l10n) => 'A';
String _b(AppLocalizations l10n) => 'B';

const _tabs = [
  ShellTab(label: _a, icon: Icons.home_outlined, selectedIcon: Icons.home),
  ShellTab(label: _b, icon: Icons.person_outline, selectedIcon: Icons.person),
];

Widget _screen(String name, {String? add}) {
  final body = Scaffold(body: Center(child: Text(name)));
  return add == null
      ? body
      : ShellAddAction(label: add, onPressed: () {}, child: body);
}

GoRouter _router() => GoRouter(
      initialLocation: '/a',
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (context, state, shell) =>
              RoleShell(navigationShell: shell, tabs: _tabs),
          branches: [
            StatefulShellBranch(routes: [
              GoRoute(
                path: '/a',
                builder: (_, __) => _screen('list', add: 'Add room'),
                routes: [
                  GoRoute(
                    path: 'plain',
                    builder: (_, __) => _screen('plain detail'),
                  ),
                  GoRoute(
                    path: 'rules',
                    builder: (_, __) => _screen('rules', add: 'Add rule'),
                  ),
                ],
              ),
            ]),
            StatefulShellBranch(routes: [
              GoRoute(path: '/b', builder: (_, __) => _screen('profile')),
            ]),
          ],
        ),
      ],
    );

void main() {
  Future<GoRouter> pump(WidgetTester tester) async {
    final router = _router();
    await tester.pumpWidget(ProviderScope(
      overrides: [unreadCountProvider.overrideWith((ref) async => 0)],
      child: MaterialApp.router(
        theme: testLightTheme(),
        routerConfig: router,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
      ),
    ));
    await tester.pumpAndSettle();
    return router;
  }

  testWidgets('shows the action of the screen on top, for go and for push',
      (tester) async {
    final router = await pump(tester);
    expect(find.byTooltip('Add room'), findsOneWidget);

    // Pushed detail with its own action replaces the list's.
    router.push('/a/rules');
    await tester.pumpAndSettle();
    expect(find.byTooltip('Add rule'), findsOneWidget);
    expect(find.byTooltip('Add room'), findsNothing);

    // Back: the list's action returns.
    router.pop();
    await tester.pumpAndSettle();
    expect(find.byTooltip('Add room'), findsOneWidget);
    expect(find.byTooltip('Add rule'), findsNothing);

    // A pushed screen with no action shows no circle, even though the list
    // underneath (which has one) is still mounted.
    router.push('/a/plain');
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.add), findsNothing);

    router.pop();
    await tester.pumpAndSettle();
    router.go('/a/rules');
    await tester.pumpAndSettle();
    expect(find.byTooltip('Add rule'), findsOneWidget);
  });

  testWidgets('a tab with no add action shows no circle', (tester) async {
    final router = await pump(tester);
    router.go('/b');
    await tester.pumpAndSettle();
    // Branch A is still alive in the stack with its action registered.
    expect(find.byIcon(Icons.add), findsNothing);

    router.go('/a');
    await tester.pumpAndSettle();
    expect(find.byTooltip('Add room'), findsOneWidget);
  });
}
