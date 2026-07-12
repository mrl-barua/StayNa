import 'package:boarding_house/features/bills/data/bills_repository.dart';
import 'package:boarding_house/features/bills/domain/models.dart';
import 'package:boarding_house/features/bills/presentation/bill_detail_screen.dart';
import 'package:boarding_house/l10n/gen/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../helpers/fake_bills_repository.dart';
import '../../helpers/test_theme.dart';

Widget _wrap(FakeBillsRepository fake, {required bool canVoid}) {
  final router = GoRouter(
    initialLocation: '/bill',
    routes: [
      GoRoute(
        path: '/',
        builder: (_, __) => const Scaffold(body: Text('home')),
        routes: [
          GoRoute(
            path: 'bill',
            builder: (_, __) => BillDetailScreen(
              billId: 'b1',
              canSubmitPayment: false,
              canVoid: canVoid,
            ),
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
  testWidgets('void action hidden when canVoid is false', (tester) async {
    await tester.pumpWidget(_wrap(FakeBillsRepository(), canVoid: false));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Void bill'), findsNothing);
  });

  testWidgets('void requires a reason, then calls the API and pops',
      (tester) async {
    final fake = FakeBillsRepository();
    await tester.pumpWidget(_wrap(fake, canVoid: true));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Void bill'));
    await tester.pumpAndSettle();

    // Confirm is disabled until a reason is typed.
    final voidButton = find.widgetWithText(FilledButton, 'Void bill');
    expect(tester.widget<FilledButton>(voidButton).onPressed, isNull);

    await tester.enterText(
        find.byType(TextField).last, 'Wrong amount — re-issuing');
    await tester.pumpAndSettle();
    await tester.tap(voidButton);
    await tester.pumpAndSettle();

    expect(fake.voidBillCall, isNotNull);
    expect(fake.voidBillCall!.billId, 'b1');
    expect(fake.voidBillCall!.reason, 'Wrong amount — re-issuing');
    expect(find.text('home'), findsOneWidget);
  });

  testWidgets('warns about accepted and pending payments', (tester) async {
    final fake = FakeBillsRepository()
      ..billDetailResult = makeBill(
        approvedTotal: 200,
        pendingTotal: 100,
        status: BillStatus.partial,
      );
    await tester.pumpWidget(_wrap(fake, canVoid: true));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Void bill'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('removes a paid bill'),
      findsOneWidget,
    );
    expect(
      find.textContaining('auto-rejected'),
      findsOneWidget,
    );
  });
}
