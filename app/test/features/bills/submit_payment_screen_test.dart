import 'package:boarding_house/features/bills/data/bills_repository.dart';
import 'package:boarding_house/features/bills/domain/models.dart';
import 'package:boarding_house/features/bills/presentation/submit_payment_screen.dart';
import 'package:boarding_house/l10n/gen/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_bills_repository.dart';
import '../../helpers/test_theme.dart';

/// Validation-flow coverage for the payment form: the comma-tolerant amount
/// validator, the required proof photo, and the non-blocking overpay warning.
/// (The happy submit path needs a picked image, which the picker plugin owns —
/// out of scope for a widget test.)
Widget _wrap(FakeBillsRepository fake, {Bill? bill}) {
  return ProviderScope(
    overrides: [billsRepositoryProvider.overrideWithValue(fake)],
    child: MaterialApp(
      theme: testLightTheme(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: SubmitPaymentScreen(billId: 'b1', bill: bill),
    ),
  );
}

void main() {
  // makeBill: amount 500, nothing approved -> remaining is 500.
  final bill = makeBill();

  Finder amountField() => find.byType(TextFormField).first;

  // The proof picker (4:3 of the width) pushes the submit button below the
  // default 800x600 test surface where taps land on nothing — use a
  // phone-shaped surface so the whole form is hittable.
  void useTallSurface(WidgetTester tester) {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
  }

  Future<void> tapSubmit(WidgetTester tester) async {
    await tester.tap(find.widgetWithText(FilledButton, 'Submit for review'));
    await tester.pumpAndSettle();
  }

  testWidgets('prefills the bill\'s remaining balance, zeros trimmed',
      (tester) async {
    await tester.pumpWidget(_wrap(FakeBillsRepository(), bill: bill));
    await tester.pumpAndSettle();

    final field = tester.widget<TextFormField>(amountField());
    expect(field.controller!.text, '500');
    expect(
      find.textContaining('Remaining balance:'),
      findsOneWidget,
    );
  });

  testWidgets('rejects junk amounts and requires a proof photo — no API call',
      (tester) async {
    useTallSurface(tester);
    final fake = FakeBillsRepository();
    await tester.pumpWidget(_wrap(fake, bill: bill));
    await tester.pumpAndSettle();

    await tester.enterText(amountField(), 'abc');
    await tapSubmit(tester);

    expect(find.text('Enter a valid amount'), findsOneWidget);
    expect(find.text('A proof photo is required'), findsOneWidget);
    expect(fake.submitPaymentCall, isNull);
  });

  testWidgets('rejects a zero amount', (tester) async {
    useTallSurface(tester);
    final fake = FakeBillsRepository();
    await tester.pumpWidget(_wrap(fake, bill: bill));
    await tester.pumpAndSettle();

    await tester.enterText(amountField(), '0');
    await tapSubmit(tester);

    expect(find.text('Enter a valid amount'), findsOneWidget);
    expect(fake.submitPaymentCall, isNull);
  });

  testWidgets('accepts comma-formatted amounts ("1,500.50" parses fine)',
      (tester) async {
    useTallSurface(tester);
    final fake = FakeBillsRepository();
    await tester.pumpWidget(_wrap(fake, bill: bill));
    await tester.pumpAndSettle();

    await tester.enterText(amountField(), '1,500.50');
    await tapSubmit(tester);

    // Only the missing photo blocks the submit — the amount is valid.
    expect(find.text('Enter a valid amount'), findsNothing);
    expect(find.text('A proof photo is required'), findsOneWidget);
    expect(fake.submitPaymentCall, isNull);
  });

  testWidgets(
      'overpay warning appears above the remaining balance and clears below',
      (tester) async {
    await tester.pumpWidget(_wrap(FakeBillsRepository(), bill: bill));
    await tester.pumpAndSettle();

    // Comma-tolerant too: 1,000 > 500 remaining.
    await tester.enterText(amountField(), '1,000');
    await tester.pump();
    expect(find.textContaining('More than the remaining'), findsOneWidget);

    await tester.enterText(amountField(), '400');
    await tester.pump();
    expect(find.textContaining('More than the remaining'), findsNothing);

    // Exactly the remaining amount is not an overpay.
    await tester.enterText(amountField(), '500');
    await tester.pump();
    expect(find.textContaining('More than the remaining'), findsNothing);
  });

  testWidgets('no overpay warning without a bill in hand (cold deep link)',
      (tester) async {
    await tester.pumpWidget(_wrap(FakeBillsRepository()));
    await tester.pumpAndSettle();

    expect(find.text('Partial payments are allowed'), findsOneWidget);
    await tester.enterText(amountField(), '999999');
    await tester.pump();
    expect(find.textContaining('More than the remaining'), findsNothing);
  });
}
