import 'package:boarding_house/features/rooms/data/rooms_repository.dart';
import 'package:boarding_house/features/rooms/domain/models.dart';
import 'package:boarding_house/features/rooms/presentation/tenant_form_screen.dart';
import 'package:boarding_house/l10n/gen/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../helpers/fake_adapter.dart';
import '../../helpers/test_theme.dart';

Tenancy _tenancy({double depositHeld = 500, double advanceHeld = 0}) =>
    Tenancy(
      id: 't1',
      roomId: 'r1',
      tenantName: 'Tina Tenant',
      monthlyRent: 4500,
      dueDay: 5,
      moveIn: DateTime(2026, 1, 15),
      depositHeld: depositHeld,
      advanceHeld: advanceHeld,
      status: TenancyStatus.active,
    );

Widget _wrap(FakeAdapter adapter, Tenancy existing) {
  final router = GoRouter(
    initialLocation: '/edit',
    routes: [
      GoRoute(
        path: '/',
        builder: (_, __) => const Scaffold(body: Text('home')),
        routes: [
          GoRoute(
            path: 'edit',
            builder: (_, __) =>
                TenantFormScreen(roomId: 'r1', existing: existing),
          ),
        ],
      ),
    ],
  );
  return ProviderScope(
    overrides: [
      roomsRepositoryProvider
          .overrideWithValue(RoomsRepository(dioWithAdapter(adapter))),
    ],
    child: MaterialApp.router(
      theme: testLightTheme(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      routerConfig: router,
    ),
  );
}

void main() {
  // Edit-mode field order: name (0), rent (1), due day (2), grace period (3),
  // accepted methods (4), late rules (5), deposit (6), advance (7). The
  // move-in picker only exists in create mode (and isn't a TextFormField).
  final depositField = find.byType(TextFormField).at(6);
  final rentField = find.byType(TextFormField).at(1);

  testWidgets('clearing a previously held deposit PATCHes an explicit 0',
      (tester) async {
    final adapter = FakeAdapter();
    adapter.on('PATCH', '/tenancies/t1', statusCode: 204, body: '');
    await tester.pumpWidget(_wrap(adapter, _tenancy(depositHeld: 500)));
    await tester.pumpAndSettle();

    await tester.enterText(depositField, '');
    await tester.ensureVisible(
        find.widgetWithText(FilledButton, 'Save changes'));
    await tester.tap(find.widgetWithText(FilledButton, 'Save changes'));
    await tester.pumpAndSettle();

    final body = adapter.lastRequest.body as Map;
    expect(body['depositHeld'], 0,
        reason: 'an omitted key would silently keep the old value');
    expect(find.text('home'), findsOneWidget);
  });

  testWidgets(
      'an empty deposit stays omitted when the tenancy never held one',
      (tester) async {
    final adapter = FakeAdapter();
    adapter.on('PATCH', '/tenancies/t1', statusCode: 204, body: '');
    await tester
        .pumpWidget(_wrap(adapter, _tenancy(depositHeld: 0, advanceHeld: 0)));
    await tester.pumpAndSettle();

    await tester.enterText(depositField, '');
    await tester.ensureVisible(
        find.widgetWithText(FilledButton, 'Save changes'));
    await tester.tap(find.widgetWithText(FilledButton, 'Save changes'));
    await tester.pumpAndSettle();

    final body = adapter.lastRequest.body as Map;
    expect(body.containsKey('depositHeld'), isFalse);
  });

  testWidgets('amounts typed with commas are accepted and parsed',
      (tester) async {
    final adapter = FakeAdapter();
    adapter.on('PATCH', '/tenancies/t1', statusCode: 204, body: '');
    await tester.pumpWidget(_wrap(adapter, _tenancy()));
    await tester.pumpAndSettle();

    await tester.enterText(rentField, '12,500.50');
    await tester.ensureVisible(
        find.widgetWithText(FilledButton, 'Save changes'));
    await tester.tap(find.widgetWithText(FilledButton, 'Save changes'));
    await tester.pumpAndSettle();

    final body = adapter.lastRequest.body as Map;
    expect(body['monthlyRent'], 12500.50);
    expect(find.text('Enter a valid amount'), findsNothing);
  });
}
