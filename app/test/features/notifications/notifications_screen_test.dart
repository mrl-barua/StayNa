import 'package:boarding_house/core/widgets/app_controls.dart';
import 'package:boarding_house/features/notifications/data/notifications_repository.dart';
import 'package:boarding_house/features/notifications/presentation/notifications_screen.dart';
import 'package:boarding_house/l10n/gen/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../helpers/fake_adapter.dart';
import '../../helpers/test_theme.dart';

Future<void> _pumpAt(WidgetTester tester, String location) async {
  final adapter = FakeAdapter()
    ..matcher((options) => FakeResponse(json: {
          'items': [
            {
              'id': 'n1',
              'type': 'PAYMENT_SUBMITTED',
              'title': 'New payment proof',
              'body': 'Tina submitted 1500',
              'payload': {'paymentId': 'p1', 'billId': 'b1'},
              'createdAt': '2026-07-01T00:00:00.000Z',
              'readAt': null,
            },
          ],
          'nextCursor': null,
        }));
  final router = GoRouter(
    initialLocation: location,
    routes: [
      for (final path in ['/t/alerts', '/notifications'])
        GoRoute(
          path: path,
          builder: (context, state) => const NotificationsScreen(),
        ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        notificationsRepositoryProvider.overrideWithValue(
          NotificationsRepository(dioWithAdapter(adapter)),
        ),
      ],
      child: MaterialApp.router(
        theme: testLightTheme(),
        routerConfig: router,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('the tenant Alerts tab is a root: no back circle',
      (tester) async {
    await _pumpAt(tester, '/t/alerts');
    expect(find.byType(BackCircle), findsNothing);
    expect(find.text('New payment proof'), findsOneWidget);
  });

  testWidgets('the pushed /notifications screen has a back circle; an unread '
      'row says so in its semantics', (tester) async {
    await _pumpAt(tester, '/notifications');
    expect(find.byType(BackCircle), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Unread')), findsWidgets);
    expect(find.text('Mark all read'), findsOneWidget);
  });
}
