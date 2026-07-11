import 'package:boarding_house/core/api/api_client.dart';
import 'package:boarding_house/features/rooms/data/rooms_repository.dart';
import 'package:boarding_house/features/rooms/domain/models.dart';
import 'package:boarding_house/features/rooms/presentation/room_detail_screen.dart';
import 'package:boarding_house/l10n/gen/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_adapter.dart';
import '../../helpers/test_theme.dart';

Map<String, dynamic> _tenancyJson({num deposit = 5000, num advance = 0}) => {
      'id': 't1',
      'roomId': 'r1',
      'tenantName': 'Juan Dela Cruz',
      'monthlyRent': '4500',
      'dueDay': 5,
      'moveIn': '2026-01-05',
      'depositHeld': '$deposit',
      'advanceHeld': '$advance',
      'status': 'ACTIVE',
    };

Map<String, dynamic> _roomJson({num deposit = 5000, num advance = 0}) => {
      'id': 'r1',
      'houseId': 'h1',
      'name': 'Room 1',
      'capacity': 2,
      'monthlyRate': '4500',
      'occupied': 1,
      'house': {'name': 'Casa Uno'},
      'items': [],
      'tenancies': [_tenancyJson(deposit: deposit, advance: advance)],
    };

const _settlementJson = {
  'id': 't1',
  'status': 'ARCHIVED',
  'settlement': {
    'depositApplied': '4000.00',
    'advanceApplied': '0.00',
    'appliedTotal': '4000.00',
    'refundDue': '1000.00',
    'applications': [
      {'billId': 'b1', 'description': 'Monthly rent', 'amount': '4000.00'},
    ],
  },
};

Widget _wrap(FakeAdapter adapter) => ProviderScope(
      overrides: [dioProvider.overrideWithValue(dioWithAdapter(adapter))],
      child: MaterialApp(
        theme: testLightTheme(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const RoomDetailScreen(roomId: 'r1'),
      ),
    );

/// Opens the tenancy actions sheet and taps "Move out" to reach the dialog.
Future<void> _openMoveOutDialog(WidgetTester tester) async {
  await tester.pumpAndSettle();
  await tester.tap(find.text('Juan Dela Cruz'));
  await tester.pumpAndSettle();
  // The actions sheet scrolls; make sure the row is on-screen before tapping.
  final moveOut = find.text('Move out').last;
  await tester.ensureVisible(moveOut);
  await tester.pumpAndSettle();
  await tester.tap(moveOut);
  await tester.pumpAndSettle();
}

void main() {
  group('RoomsRepository.archiveTenancy settlement', () {
    test('applyHeldFunds sends both flags and parses the settlement', () async {
      final adapter = FakeAdapter();
      adapter.on('POST', '/tenancies/t1/archive', json: _settlementJson);
      final repo = RoomsRepository(dioWithAdapter(adapter));

      final settlement = await repo.archiveTenancy(
        't1',
        moveOutNote: 'Applied to unpaid rent',
        applyHeldFunds: true,
      );

      expect(adapter.lastRequest.body, {
        'moveOutNote': 'Applied to unpaid rent',
        'applyDeposit': true,
        'applyAdvance': true,
      });
      expect(settlement, isNotNull);
      expect(settlement!.appliedTotal, 4000.0);
      expect(settlement.refundDue, 1000.0);
    });

    test('default archive sends no flags and returns null', () async {
      final adapter = FakeAdapter();
      adapter.on('POST', '/tenancies/t1/archive',
          json: {'id': 't1', 'status': 'ARCHIVED'});
      final repo = RoomsRepository(dioWithAdapter(adapter));

      final settlement = await repo.archiveTenancy('t1');

      expect(adapter.lastRequest.body, isEmpty);
      expect(settlement, isNull);
    });
  });

  group('MoveOutSettlement parsing', () {
    test('reads fixed-decimal strings', () {
      final s = MoveOutSettlement.fromJson(
          _settlementJson['settlement'] as Map<String, dynamic>);
      expect(s.appliedTotal, 4000.0);
      expect(s.refundDue, 1000.0);
    });
  });

  group('Move-out dialog held-funds option', () {
    testWidgets(
        'checkbox shows held total and outstanding, and sends the flags',
        (tester) async {
      final adapter = FakeAdapter();
      adapter.on('GET', '/rooms/r1', json: _roomJson());
      adapter.on('GET', '/tenancies/t1/bills', json: [
        {
          'id': 'b1',
          'type': 'RENT',
          'description': 'Monthly rent',
          'amount': '4500',
          'dueDate': '2026-06-05',
          'status': 'OVERDUE',
          'approvedTotal': '500',
          'pendingTotal': '0',
          'payments': [],
        },
      ]);
      adapter.on('POST', '/tenancies/t1/archive', json: _settlementJson);

      await tester.pumpWidget(_wrap(adapter));
      await _openMoveOutDialog(tester);

      expect(find.text('Move out Juan Dela Cruz?'), findsOneWidget);
      expect(
        find.textContaining('Apply held funds (₱5,000)'),
        findsOneWidget,
      );
      // 4500 - 500 accepted = 4000 outstanding.
      expect(find.textContaining('Outstanding: ₱4,000'), findsOneWidget);

      await tester.tap(find.byType(CheckboxListTile));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Move out'));
      await tester.pumpAndSettle();

      final archive = adapter.requests.singleWhere(
        (r) => r.method == 'POST' && r.path == '/tenancies/t1/archive',
      );
      expect(archive.body, {'applyDeposit': true, 'applyAdvance': true});
      expect(
        find.textContaining('₱4,000 applied to bills, ₱1,000 refund due'),
        findsOneWidget,
      );
    });

    testWidgets('unchecked confirm archives without flags', (tester) async {
      final adapter = FakeAdapter();
      adapter.on('GET', '/rooms/r1', json: _roomJson());
      adapter.on('GET', '/tenancies/t1/bills', json: []);
      adapter.on('POST', '/tenancies/t1/archive',
          json: {'id': 't1', 'status': 'ARCHIVED'});

      await tester.pumpWidget(_wrap(adapter));
      await _openMoveOutDialog(tester);
      await tester.tap(find.widgetWithText(FilledButton, 'Move out'));
      await tester.pumpAndSettle();

      final archive = adapter.requests.singleWhere(
        (r) => r.method == 'POST' && r.path == '/tenancies/t1/archive',
      );
      expect(archive.body, isEmpty);
      expect(find.text('Juan Dela Cruz moved out'), findsOneWidget);
    });

    testWidgets('no checkbox when nothing is held', (tester) async {
      final adapter = FakeAdapter();
      adapter.on('GET', '/rooms/r1', json: _roomJson(deposit: 0, advance: 0));
      adapter.on('GET', '/tenancies/t1/bills', json: []);

      await tester.pumpWidget(_wrap(adapter));
      await _openMoveOutDialog(tester);

      expect(find.text('Move out Juan Dela Cruz?'), findsOneWidget);
      expect(find.byType(CheckboxListTile), findsNothing);
    });
  });
}
