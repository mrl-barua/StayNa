import 'package:boarding_house/features/tickets/application/tickets_providers.dart';
import 'package:boarding_house/features/tickets/data/tickets_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_adapter.dart';

Map<String, dynamic> _ticketJson(String id) => {
      'id': id,
      'category': 'MAINTENANCE',
      'title': 'Leaky faucet',
      'description': 'Kitchen tap drips',
      'status': 'OPEN',
      'createdAt': '2026-07-01T00:00:00.000Z',
      'tenancy': {
        'id': 't1',
        'tenantName': 'Tina',
        'room': {
          'name': 'Room 1',
          'house': {'name': 'Sunrise'},
        },
      },
      '_count': {'comments': 0, 'photos': 0},
    };

void main() {
  test(
      'owner tickets: loadMore appends the next page; a failed loadMore keeps '
      'the loaded items and allows a retry', () async {
    var failNextPage = true;
    final adapter = FakeAdapter();
    adapter.matcher((options) {
      if (options.method != 'GET' || options.path != '/tickets') return null;
      final cursor = options.queryParameters['cursor'];
      if (cursor == null) {
        return FakeResponse(json: {
          'items': [_ticketJson('tk1')],
          'nextCursor': 'c2',
        });
      }
      if (failNextPage) {
        return const FakeResponse(statusCode: 500, json: {'message': 'boom'});
      }
      return FakeResponse(json: {
        'items': [_ticketJson('tk2')],
        'nextCursor': null,
      });
    });

    final container = ProviderContainer(overrides: [
      ticketsRepositoryProvider
          .overrideWithValue(TicketsRepository(dioWithAdapter(adapter))),
    ]);
    addTearDown(container.dispose);
    final sub = container.listen(ownerTicketsProvider, (_, __) {});
    addTearDown(sub.close);

    final first = await container.read(ownerTicketsProvider.future);
    expect(first.items.map((t) => t.id), ['tk1']);
    expect(first.hasMore, isTrue);

    await container.read(ownerTicketsProvider.notifier).loadMore();
    final failed = sub.read();
    expect(failed.hasError, isTrue);
    expect(failed.valueOrNull!.items.map((t) => t.id), ['tk1']);
    expect(failed.valueOrNull!.loadingMore, isFalse);
    expect(failed.valueOrNull!.hasMore, isTrue);

    failNextPage = false;
    await container.read(ownerTicketsProvider.notifier).loadMore();
    final retried = sub.read();
    expect(retried.hasError, isFalse);
    expect(retried.valueOrNull!.items.map((t) => t.id), ['tk1', 'tk2']);
    expect(retried.valueOrNull!.hasMore, isFalse);
  });

  test('tenant tickets: first page maps items and passes limit', () async {
    final adapter = FakeAdapter();
    adapter.on('GET', '/tickets/me', json: {
      'items': [_ticketJson('tk1')],
      'nextCursor': null,
    });

    final container = ProviderContainer(overrides: [
      ticketsRepositoryProvider
          .overrideWithValue(TicketsRepository(dioWithAdapter(adapter))),
    ]);
    addTearDown(container.dispose);
    final sub = container.listen(myTicketsProvider, (_, __) {});
    addTearDown(sub.close);

    final state = await container.read(myTicketsProvider.future);
    expect(adapter.lastRequest.queryParameters['limit'], 20);
    expect(state.items.single.title, 'Leaky faucet');
    expect(state.hasMore, isFalse);
  });
}
