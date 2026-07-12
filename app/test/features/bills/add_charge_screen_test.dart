import 'dart:async';

import 'package:boarding_house/features/bills/data/bills_repository.dart';
import 'package:boarding_house/features/bills/presentation/add_charge_screen.dart';
import 'package:boarding_house/l10n/gen/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../helpers/fake_bills_repository.dart';
import '../../helpers/test_theme.dart';

Widget _wrap(FakeBillsRepository fake) {
  final router = GoRouter(
    initialLocation: '/charge',
    routes: [
      GoRoute(
        path: '/',
        builder: (_, __) => const Scaffold(body: Text('home')),
        routes: [
          GoRoute(
            path: 'charge',
            builder: (_, __) => const AddChargeScreen(tenancyId: 't1'),
          ),
        ],
      ),
    ],
  );
  return ProviderScope(
    overrides: [billsRepositoryProvider.overrideWithValue(fake)],
    child: MaterialApp.router(
      theme: testLightTheme(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      routerConfig: router,
    ),
  );
}

void main() {
  testWidgets('validates required fields and does not call the API',
      (tester) async {
    final fake = FakeBillsRepository();
    await tester.pumpWidget(_wrap(fake));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilledButton, 'Add charge'));
    await tester.pumpAndSettle();

    expect(find.text('Description is required'), findsOneWidget);
    expect(find.text('Enter a valid amount'), findsOneWidget);
    expect(fake.createChargeCall, isNull);
  });

  testWidgets('rejects a non-positive or >2-decimal amount', (tester) async {
    final fake = FakeBillsRepository();
    await tester.pumpWidget(_wrap(fake));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField).first, 'Electricity');
    await tester.enterText(find.byType(TextFormField).at(1), '10.999');
    await tester.tap(find.widgetWithText(FilledButton, 'Add charge'));
    await tester.pumpAndSettle();

    expect(find.text('Enter a valid amount'), findsOneWidget);
    expect(fake.createChargeCall, isNull);
  });

  testWidgets('submits and pops on success', (tester) async {
    final fake = FakeBillsRepository();
    await tester.pumpWidget(_wrap(fake));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField).first, 'Electricity');
    await tester.enterText(find.byType(TextFormField).at(1), '450.50');
    await tester.tap(find.widgetWithText(FilledButton, 'Add charge'));
    await tester.pumpAndSettle();

    expect(fake.createChargeCall, isNotNull);
    expect(fake.createChargeCall!.tenancyId, 't1');
    expect(fake.createChargeCall!.description, 'Electricity');
    expect(fake.createChargeCall!.amount, 450.50);
    expect(
      fake.createChargeCall!.dueDate,
      DateUtils.dateOnly(DateTime.now()),
    );
    expect(find.text('home'), findsOneWidget);
  });

  testWidgets(
      'ignores a second submit from the keyboard while a save is in flight',
      (tester) async {
    final fake = FakeBillsRepository();
    final completer = Completer<void>();
    fake.createChargeGate = completer.future;
    await tester.pumpWidget(_wrap(fake));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField).first, 'Electricity');
    await tester.enterText(find.byType(TextFormField).at(1), '450.50');

    await tester.tap(find.widgetWithText(FilledButton, 'Add charge'));
    await tester.pump();

    // Simulate the keyboard's Done action firing again while the first
    // save is still in flight (button is disabled, but onFieldSubmitted
    // is not gated by the same disabled state).
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();

    expect(fake.createChargeCallCount, 1);

    completer.complete();
    await tester.pumpAndSettle();

    expect(find.text('home'), findsOneWidget);
  });
}
