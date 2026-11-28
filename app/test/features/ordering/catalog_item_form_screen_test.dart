import 'package:boarding_house/features/ordering/application/ordering_providers.dart';
import 'package:boarding_house/features/ordering/domain/models.dart';
import 'package:boarding_house/features/ordering/presentation/catalog_item_form_screen.dart';
import 'package:boarding_house/l10n/gen/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../helpers/test_theme.dart';

const _item = CatalogItem(
  id: 'i1',
  houseId: 'h1',
  name: 'Pancit canton',
  price: 120,
  available: true,
  effectivePrice: 120,
);

Future<void> _open(WidgetTester tester, String location) async {
  final router = GoRouter(
    initialLocation: location,
    routes: [
      // Like the app's router, but with no `extra` — the edit route opened
      // by URL.
      for (final path in ['/catalog/new', '/catalog/:itemId/edit'])
        GoRoute(
          path: path,
          builder: (_, __) => const CatalogItemFormScreen(houseId: 'h1'),
        ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        ownerCatalogProvider('h1').overrideWith((ref) async => [_item]),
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
  testWidgets('edit route opened by URL edits the item, not a new one',
      (tester) async {
    await _open(tester, '/catalog/i1/edit');
    expect(find.text('Edit item'), findsOneWidget);
    expect(find.text('Save changes'), findsOneWidget);
    expect(find.text('Archive'), findsOneWidget);
    expect(find.text('Pancit canton'), findsOneWidget);
    expect(find.text('Add item'), findsNothing);
  });

  testWidgets('an unknown item id never falls back to the create form',
      (tester) async {
    await _open(tester, '/catalog/missing/edit');
    expect(find.text('Item not found'), findsOneWidget);
    expect(find.text('Add item'), findsNothing);
  });

  testWidgets('the new route is the create form', (tester) async {
    await _open(tester, '/catalog/new');
    expect(find.text('Add item'), findsNWidgets(2)); // title + button
    expect(find.text('Archive'), findsNothing);
  });
}
