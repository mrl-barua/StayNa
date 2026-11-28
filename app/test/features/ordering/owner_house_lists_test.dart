import 'package:boarding_house/features/bill_templates/application/bill_templates_providers.dart';
import 'package:boarding_house/features/bill_templates/domain/models.dart';
import 'package:boarding_house/features/bill_templates/presentation/bill_template_form_screen.dart';
import 'package:boarding_house/features/bill_templates/presentation/owner_bill_templates_screen.dart';
import 'package:boarding_house/features/expenses/domain/models.dart';
import 'package:boarding_house/features/expenses/presentation/expense_form_screen.dart';
import 'package:boarding_house/features/house_rules/application/house_rules_providers.dart';
import 'package:boarding_house/features/house_rules/domain/models.dart';
import 'package:boarding_house/features/house_rules/presentation/owner_house_rules_screen.dart';
import 'package:boarding_house/features/ordering/application/ordering_providers.dart';
import 'package:boarding_house/features/ordering/domain/models.dart';
import 'package:boarding_house/features/ordering/presentation/owner_catalog_screen.dart';
import 'package:boarding_house/features/ordering/presentation/owner_orders_screen.dart';
import 'package:boarding_house/features/rooms/application/rooms_providers.dart';
import 'package:boarding_house/l10n/gen/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/test_theme.dart';

/// The owner's per-house list screens (catalog, orders, rules, recurring
/// charges) render their rows at phone width with no per-row trash/archive
/// buttons and no floating button.
Future<void> _pump(WidgetTester tester, Widget screen) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        roomsOverviewProvider.overrideWith((ref) async => []),
        houseActiveTenanciesProvider('h1').overrideWith(
          (ref) async => const [
            HouseTenancyOption(id: 't1', tenantName: 'Paolo Ramos', roomName: 'Room 2'),
          ],
        ),
        ownerCatalogProvider('h1').overrideWith(
          (ref) async => const [
            CatalogItem(
              id: 'i1',
              houseId: 'h1',
              name: 'Purified water (5 gal)',
              price: 50,
              available: true,
              effectivePrice: 50,
              category: 'Drinks',
              stockCount: 0,
            ),
          ],
        ),
        ownerOrdersProvider('h1').overrideWith(
          (ref) async => [
            Order(
              id: 'o1',
              tenancyId: 't1',
              status: OrderStatus.pending,
              createdAt: DateTime.now(),
              lines: const [
                OrderLine(
                  id: 'l1',
                  nameSnapshot: 'Pancit canton',
                  unitPriceSnapshot: 120,
                  quantity: 2,
                  lineTotal: 240,
                ),
              ],
            ),
          ],
        ),
        houseRulesProvider('h1').overrideWith(
          (ref) async => const [
            HouseRule(
              id: 'r1',
              houseId: 'h1',
              title: 'Quiet hours',
              body: 'No loud music or noise from 10 PM to 6 AM.',
              sortOrder: 0,
            ),
          ],
        ),
        houseBillTemplatesProvider('h1').overrideWith(
          (ref) async => const [
            BillTemplate(
              id: 'b1',
              houseId: 'h1',
              tenancyId: null,
              description: 'Electricity',
              amount: 1500,
              dueDay: 5,
              active: true,
            ),
          ],
        ),
      ],
      child: MaterialApp(
        theme: testLightTheme(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: screen,
      ),
    ),
  );
  await tester.pumpAndSettle();
  expect(find.byType(FloatingActionButton), findsNothing);
  expect(find.byIcon(Icons.delete_outline), findsNothing);
  expect(find.byIcon(Icons.archive_outlined), findsNothing);
}

void main() {
  testWidgets('catalog', (tester) async {
    await _pump(tester, const OwnerCatalogScreen(houseId: 'h1'));
    expect(find.text('Purified water (5 gal)'), findsOneWidget);
    expect(find.text('Drinks · Out of stock'), findsOneWidget);
    expect(find.byType(Switch), findsOneWidget);
  });

  testWidgets('orders', (tester) async {
    await _pump(tester, const OwnerOrdersScreen(houseId: 'h1'));
    expect(find.text('Paolo Ramos · Room 2'), findsOneWidget);
    expect(find.text('Pending'), findsOneWidget);
    expect(find.text('Confirm'), findsOneWidget);
    expect(find.text('Decline'), findsOneWidget);
  });

  testWidgets('house rules: tapping a rule opens the sheet with Delete',
      (tester) async {
    await _pump(tester, const OwnerHouseRulesScreen(houseId: 'h1'));
    await tester.tap(find.text('Quiet hours'));
    await tester.pumpAndSettle();
    expect(find.text('Edit rule'), findsOneWidget);
    expect(find.text('Delete'), findsOneWidget);
    expect(find.text('Save changes'), findsOneWidget);
  });

  testWidgets('recurring charges', (tester) async {
    await _pump(tester, const OwnerBillTemplatesScreen(houseId: 'h1'));
    expect(find.text('Electricity'), findsOneWidget);
    expect(find.text('5th of each month · Whole house'), findsOneWidget);
    expect(find.text('Active'), findsOneWidget);
  });

  testWidgets('recurring charge edit form carries Deactivate', (tester) async {
    await _pump(
      tester,
      const BillTemplateFormScreen(
        houseId: 'h1',
        existing: BillTemplate(
          id: 'b1',
          houseId: 'h1',
          tenancyId: null,
          description: 'Electricity',
          amount: 1500,
          dueDay: 5,
          active: true,
        ),
      ),
    );
    expect(find.text('Edit recurring charge'), findsOneWidget);
    expect(find.text('Deactivate'), findsOneWidget);
    expect(find.text('Save changes'), findsOneWidget);
  });

  testWidgets('expense edit form carries Delete behind a confirm',
      (tester) async {
    await _pump(
      tester,
      ExpenseFormScreen(
        houseId: 'h1',
        existing: Expense(
          id: 'e1',
          houseId: 'h1',
          category: ExpenseCategory.repairs,
          amount: 680,
          incurredOn: DateTime(2026, 11, 26),
          note: 'Plumber',
          createdAt: DateTime(2026, 11, 26),
          updatedAt: DateTime(2026, 11, 26),
        ),
      ),
    );
    expect(find.text('Edit expense'), findsOneWidget);
    expect(find.text('Save changes'), findsOneWidget);
    expect(find.text('Nov 26, 2026'), findsOneWidget);
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Delete expense?'), findsOneWidget);
  });
}
