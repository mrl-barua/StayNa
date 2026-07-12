import 'package:boarding_house/features/bills/data/bills_repository.dart';
import 'package:boarding_house/features/bills/presentation/widgets/tenancy_bills_section.dart';
import 'package:boarding_house/l10n/gen/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_bills_repository.dart';
import '../../helpers/test_theme.dart';

Widget _wrap(FakeBillsRepository fake, {bool canAdd = true}) {
  return ProviderScope(
    overrides: [billsRepositoryProvider.overrideWithValue(fake)],
    child: MaterialApp(
      theme: testLightTheme(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: SingleChildScrollView(
          child: TenancyBillsSection(
            tenancyId: 't1',
            roomId: 'r1',
            canAdd: canAdd,
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('shows empty hint when the tenancy has no bills', (tester) async {
    await tester.pumpWidget(_wrap(FakeBillsRepository()));
    await tester.pumpAndSettle();
    expect(find.text('No bills for this tenancy yet.'), findsOneWidget);
  });

  testWidgets('collapses to 5 rows and expands in place', (tester) async {
    final fake = FakeBillsRepository()
      ..tenancyBillsResult = [
        for (var i = 0; i < 7; i++)
          makeBill(id: 'b$i', description: 'Charge $i'),
      ];
    await tester.pumpWidget(_wrap(fake));
    await tester.pumpAndSettle();

    expect(find.textContaining('Charge '), findsNWidgets(5));
    expect(find.text('Show all (7)'), findsOneWidget);

    await tester.tap(find.text('Show all (7)'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Charge '), findsNWidgets(7));
    expect(find.text('Show less'), findsOneWidget);
  });

  testWidgets('hides Add charge when canAdd is false', (tester) async {
    await tester.pumpWidget(_wrap(FakeBillsRepository(), canAdd: false));
    await tester.pumpAndSettle();
    expect(find.text('Add charge'), findsNothing);
  });

  testWidgets('shows Add charge when canAdd is true', (tester) async {
    await tester.pumpWidget(_wrap(FakeBillsRepository()));
    await tester.pumpAndSettle();
    expect(find.text('Add charge'), findsOneWidget);
  });
}
