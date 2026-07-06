import 'package:boarding_house/features/payments/application/payments_providers.dart';
import 'package:boarding_house/features/payments/data/payments_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_adapter.dart';

/// A decided (ACCEPTED) payment-review JSON object — the history feed filters
/// out pending rows, so fixtures must be decided to survive `_decidedOnly`.
Map<String, dynamic> _decidedPaymentJson(String id) => {
      'id': id,
      'amount': '1500.50',
      'status': 'ACCEPTED',
      'proofPath': 'proofs/$id.jpg',
      'createdAt': '2026-06-01T00:00:00.000Z',
      'decidedAt': '2026-06-02T00:00:00.000Z',
      'bill': {
        'id': 'bill-$id',
        'description': 'Rent',
        'amount': '4500',
        'dueDate': '2026-06-05T00:00:00.000Z',
        'tenancy': {
          'tenantName': 'Tina Tenant',
          'room': {
            'name': 'Room A',
            'house': {'name': 'Sunrise House'},
          },
        },
      },
    };

void main() {
  test(
      'loadMore failure keeps the loaded items, surfaces the error, and '
      'allows a successful retry', () async {
    var failNextPage = true;
    final adapter = FakeAdapter();
    adapter.matcher((options) {
      if (options.method != 'GET' || options.path != '/payments') return null;
      final cursor = options.queryParameters['cursor'];
      if (cursor == null) {
        // First page: one decided item, more available.
        return FakeResponse(json: {
          'items': [_decidedPaymentJson('p1')],
          'nextCursor': 'c2',
        });
      }
      if (failNextPage) {
        return const FakeResponse(
          statusCode: 500,
          json: {'message': 'boom'},
        );
      }
      return FakeResponse(json: {
        'items': [_decidedPaymentJson('p2')],
        'nextCursor': null,
      });
    });

    final container = ProviderContainer(overrides: [
      paymentsRepositoryProvider
          .overrideWithValue(PaymentsRepository(dioWithAdapter(adapter))),
    ]);
    addTearDown(container.dispose);
    // Keep the autoDispose provider alive across the awaits below.
    final sub = container.listen(paymentHistoryProvider, (_, __) {});
    addTearDown(sub.close);

    final first = await container.read(paymentHistoryProvider.future);
    expect(first.items.map((p) => p.id), ['p1']);
    expect(first.hasMore, isTrue);

    // Tail page fails: items must survive, error must surface, and the state
    // must not be stuck in loadingMore.
    await container.read(paymentHistoryProvider.notifier).loadMore();
    final failed = sub.read();
    expect(failed.hasError, isTrue,
        reason: 'the tail failure should surface for the footer');
    expect(failed.valueOrNull, isNotNull,
        reason: 'already-loaded items must not be wiped by a tail failure');
    expect(failed.valueOrNull!.items.map((p) => p.id), ['p1']);
    expect(failed.valueOrNull!.loadingMore, isFalse);
    expect(failed.valueOrNull!.hasMore, isTrue,
        reason: 'the cursor is kept so the tail can be retried');

    // Retry succeeds and appends the next page.
    failNextPage = false;
    await container.read(paymentHistoryProvider.notifier).loadMore();
    final retried = sub.read();
    expect(retried.hasError, isFalse);
    expect(retried.valueOrNull!.items.map((p) => p.id), ['p1', 'p2']);
    expect(retried.valueOrNull!.hasMore, isFalse);
  });
}
