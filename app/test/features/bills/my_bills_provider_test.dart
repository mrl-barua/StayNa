import 'package:boarding_house/features/bills/application/bills_providers.dart';
import 'package:boarding_house/features/bills/data/bills_repository.dart';
import 'package:boarding_house/features/bills/domain/models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_adapter.dart';

Map<String, dynamic> _billJson(String id) => {
      'id': id,
      'type': 'RENT',
      'description': 'Rent',
      'amount': '4500',
      'dueDate': '2026-06-05T00:00:00.000Z',
      'status': 'UNPAID',
      'approvedTotal': '0',
      'pendingTotal': '0',
      'payments': <Object>[],
    };

void main() {
  test(
      'loadMore appends the next page; a failed loadMore keeps the loaded '
      'items, surfaces the error, and allows a successful retry', () async {
    var failNextPage = true;
    final adapter = FakeAdapter();
    adapter.matcher((options) {
      if (options.method != 'GET' || options.path != '/bills/me') return null;
      final cursor = options.queryParameters['cursor'];
      if (cursor == null) {
        return FakeResponse(json: {
          'items': [_billJson('b1')],
          'nextCursor': 'c2',
        });
      }
      if (failNextPage) {
        return const FakeResponse(statusCode: 500, json: {'message': 'boom'});
      }
      return FakeResponse(json: {
        'items': [_billJson('b2')],
        'nextCursor': null,
      });
    });

    final container = ProviderContainer(overrides: [
      billsRepositoryProvider
          .overrideWithValue(BillsRepository(dioWithAdapter(adapter))),
    ]);
    addTearDown(container.dispose);
    // Keep the autoDispose provider alive across the awaits below.
    final sub = container.listen(myBillsProvider, (_, __) {});
    addTearDown(sub.close);

    final first = await container.read(myBillsProvider.future);
    expect(first.items.map((b) => b.id), ['b1']);
    expect(first.hasMore, isTrue);

    // Tail page fails: items must survive, error must surface, and the state
    // must not be stuck in loadingMore.
    await container.read(myBillsProvider.notifier).loadMore();
    final failed = sub.read();
    expect(failed.hasError, isTrue,
        reason: 'the tail failure should surface for the footer');
    expect(failed.valueOrNull, isNotNull,
        reason: 'already-loaded items must not be wiped by a tail failure');
    expect(failed.valueOrNull!.items.map((b) => b.id), ['b1']);
    expect(failed.valueOrNull!.loadingMore, isFalse);
    expect(failed.valueOrNull!.hasMore, isTrue,
        reason: 'the cursor is kept so the tail can be retried');

    // Retry succeeds and appends the next page.
    failNextPage = false;
    await container.read(myBillsProvider.notifier).loadMore();
    final retried = sub.read();
    expect(retried.hasError, isFalse);
    expect(retried.valueOrNull!.items.map((b) => b.id), ['b1', 'b2']);
    expect(retried.valueOrNull!.hasMore, isFalse);
  });

  test('ownerBills notifier pages with the status filter on every fetch',
      () async {
    final adapter = FakeAdapter();
    final seenStatuses = <String?>[];
    adapter.matcher((options) {
      if (options.method != 'GET' || options.path != '/bills/owner') {
        return null;
      }
      seenStatuses.add(options.queryParameters['status'] as String?);
      final cursor = options.queryParameters['cursor'];
      if (cursor == null) {
        return FakeResponse(json: {
          'items': [
            {
              ..._billJson('ob1'),
              'status': 'OVERDUE',
              'tenancy': {
                'id': 't1',
                'tenantName': 'Tina',
                'room': {
                  'name': 'Room 1',
                  'house': {'name': 'Sunrise'},
                },
              },
            },
          ],
          'nextCursor': 'ob1',
        });
      }
      return FakeResponse(json: {'items': <Object>[], 'nextCursor': null});
    });

    final container = ProviderContainer(overrides: [
      billsRepositoryProvider
          .overrideWithValue(BillsRepository(dioWithAdapter(adapter))),
    ]);
    addTearDown(container.dispose);
    final provider = ownerBillsProvider(status: BillStatus.overdue);
    final sub = container.listen(provider, (_, __) {});
    addTearDown(sub.close);

    final first = await container.read(provider.future);
    expect(first.items.single.bill.id, 'ob1');
    expect(first.hasMore, isTrue);

    await container.read(provider.notifier).loadMore();
    final loaded = sub.read().valueOrNull!;
    expect(loaded.items, hasLength(1));
    expect(loaded.hasMore, isFalse);
    // The server-side status filter rides along on the first page AND the tail.
    expect(seenStatuses, ['OVERDUE', 'OVERDUE']);
  });
}
