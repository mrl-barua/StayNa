import 'package:boarding_house/features/rooms/data/rooms_repository.dart';
import 'package:boarding_house/features/rooms/domain/models.dart';
import 'package:boarding_house/features/rooms/presentation/house_detail_screen.dart';
import 'package:boarding_house/l10n/gen/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../helpers/fake_adapter.dart';
import '../../helpers/test_theme.dart';

Map<String, dynamic> _houseJson({Object? archivedAt, bool omitKey = false}) =>
    {
      'id': 'h1',
      'name': 'Casa Uno',
      'address': '123 Mabini St',
      'roomCount': 2,
      'totalCapacity': 4,
      'occupiedSlots': 0,
      'orderingEnabled': false,
      if (!omitKey) 'archivedAt': archivedAt,
    };

Widget _wrapDetail(FakeAdapter adapter) {
  final router = GoRouter(
    initialLocation: '/house',
    routes: [
      GoRoute(
        path: '/',
        builder: (_, __) => const Scaffold(body: Text('home')),
        routes: [
          GoRoute(
            path: 'house',
            builder: (_, __) => const HouseDetailScreen(houseId: 'h1'),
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
  group('House.archivedAt parsing', () {
    test('parses an ISO timestamp when present', () {
      final house =
          House.fromJson(_houseJson(archivedAt: '2026-07-01T08:30:00.000Z'));
      expect(house.archivedAt, DateTime.utc(2026, 7, 1, 8, 30));
      expect(house.isArchived, isTrue);
    });

    test('explicit null means not archived', () {
      final house = House.fromJson(_houseJson(archivedAt: null));
      expect(house.archivedAt, isNull);
      expect(house.isArchived, isFalse);
    });

    test('absent key means not archived (backend not deployed yet)', () {
      final house = House.fromJson(_houseJson(omitKey: true));
      expect(house.archivedAt, isNull);
      expect(house.isArchived, isFalse);
    });
  });

  group('RoomsRepository.archiveHouse', () {
    test('POSTs to /houses/:id/archive and parses the updated house', () async {
      final adapter = FakeAdapter();
      adapter.on(
        'POST',
        '/houses/h1/archive',
        json: _houseJson(archivedAt: '2026-07-01T08:30:00.000Z'),
      );
      final repo = RoomsRepository(dioWithAdapter(adapter));

      final house = await repo.archiveHouse('h1');

      expect(adapter.lastRequest.method, 'POST');
      expect(adapter.lastRequest.path, '/houses/h1/archive');
      expect(house.isArchived, isTrue);
    });
  });

  group('HouseDetailScreen archive flow', () {
    testWidgets('confirm dialog then archive pops with a snackbar',
        (tester) async {
      final adapter = FakeAdapter();
      adapter.on('GET', '/houses/overview',
          json: [_houseJson(archivedAt: null)]);
      adapter.on(
        'POST',
        '/houses/h1/archive',
        json: _houseJson(archivedAt: '2026-07-01T08:30:00.000Z'),
      );
      await tester.pumpWidget(_wrapDetail(adapter));
      await tester.pumpAndSettle();

      await tester.tap(find.byType(PopupMenuButton<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Archive house'));
      await tester.pumpAndSettle();

      expect(find.text('Archive this house?'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Archive'));
      await tester.pumpAndSettle();

      // The overview refetch (from the invalidate) may land after the POST,
      // so assert on the recorded requests rather than the last one.
      expect(
        adapter.requests.any(
          (r) => r.method == 'POST' && r.path == '/houses/h1/archive',
        ),
        isTrue,
      );
      expect(find.text('home'), findsOneWidget,
          reason: 'the detail screen pops after archiving');
      expect(find.text('House archived'), findsOneWidget);
    });

    testWidgets('Cancel leaves the house untouched', (tester) async {
      final adapter = FakeAdapter();
      adapter.on('GET', '/houses/overview',
          json: [_houseJson(archivedAt: null)]);
      await tester.pumpWidget(_wrapDetail(adapter));
      await tester.pumpAndSettle();

      await tester.tap(find.byType(PopupMenuButton<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Archive house'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
      await tester.pumpAndSettle();

      expect(
        adapter.requests.where((r) => r.method == 'POST'),
        isEmpty,
        reason: 'no archive call without confirmation',
      );
      expect(find.text('home'), findsNothing);
    });

    testWidgets('409 shows the server message and stays on the screen',
        (tester) async {
      final adapter = FakeAdapter();
      adapter.on('GET', '/houses/overview',
          json: [_houseJson(archivedAt: null)]);
      adapter.on(
        'POST',
        '/houses/h1/archive',
        statusCode: 409,
        json: {'message': 'House still has active tenancies'},
      );
      await tester.pumpWidget(_wrapDetail(adapter));
      await tester.pumpAndSettle();

      await tester.tap(find.byType(PopupMenuButton<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Archive house'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Archive'));
      await tester.pumpAndSettle();

      expect(find.text('House still has active tenancies'), findsOneWidget);
      expect(find.text('home'), findsNothing,
          reason: 'a failed archive must not pop the screen');
    });

    testWidgets('archived house hides edit/archive/ordering and shows badge',
        (tester) async {
      final adapter = FakeAdapter();
      adapter.on('GET', '/houses/overview',
          json: [_houseJson(archivedAt: '2026-07-01T08:30:00.000Z')]);
      await tester.pumpWidget(_wrapDetail(adapter));
      await tester.pumpAndSettle();

      expect(find.text('Archived'), findsOneWidget);
      expect(find.byTooltip('Edit house'), findsNothing);
      expect(find.byType(PopupMenuButton<String>), findsNothing);
      expect(find.text('Enable ordering'), findsNothing);
    });
  });
}
