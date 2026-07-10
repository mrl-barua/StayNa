import 'package:boarding_house/features/notifications/application/notifications_providers.dart';
import 'package:boarding_house/features/notifications/data/notifications_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_adapter.dart';

Map<String, dynamic> _notificationJson(String id, {bool unread = true}) => {
      'id': id,
      'type': 'PAYMENT_SUBMITTED',
      'title': 'New payment proof',
      'body': 'Tina submitted 1500',
      'payload': {'paymentId': 'p1', 'billId': 'b1'},
      'createdAt': '2026-07-01T00:00:00.000Z',
      'readAt': unread ? null : '2026-07-02T00:00:00.000Z',
    };

void main() {
  test(
      'loadMore appends the next page; a failed loadMore keeps the loaded '
      'items, surfaces the error, and allows a successful retry', () async {
    var failNextPage = true;
    final adapter = FakeAdapter();
    adapter.matcher((options) {
      if (options.method != 'GET' || options.path != '/notifications/me') {
        return null;
      }
      final cursor = options.queryParameters['cursor'];
      if (cursor == null) {
        return FakeResponse(json: {
          'items': [_notificationJson('n1')],
          'nextCursor': 'c2',
        });
      }
      if (failNextPage) {
        return const FakeResponse(statusCode: 500, json: {'message': 'boom'});
      }
      return FakeResponse(json: {
        'items': [_notificationJson('n2', unread: false)],
        'nextCursor': null,
      });
    });

    final container = ProviderContainer(overrides: [
      notificationsRepositoryProvider.overrideWithValue(
          NotificationsRepository(dioWithAdapter(adapter))),
    ]);
    addTearDown(container.dispose);
    // Keep the autoDispose provider alive across the awaits below.
    final sub = container.listen(notificationsProvider, (_, __) {});
    addTearDown(sub.close);

    final first = await container.read(notificationsProvider.future);
    expect(first.items.map((n) => n.id), ['n1']);
    expect(first.items.single.isUnread, isTrue);
    expect(first.hasMore, isTrue);

    // Tail page fails: items must survive, error must surface, and the state
    // must not be stuck in loadingMore.
    await container.read(notificationsProvider.notifier).loadMore();
    final failed = sub.read();
    expect(failed.hasError, isTrue,
        reason: 'the tail failure should surface for the footer');
    expect(failed.valueOrNull, isNotNull,
        reason: 'already-loaded items must not be wiped by a tail failure');
    expect(failed.valueOrNull!.items.map((n) => n.id), ['n1']);
    expect(failed.valueOrNull!.loadingMore, isFalse);
    expect(failed.valueOrNull!.hasMore, isTrue,
        reason: 'the cursor is kept so the tail can be retried');

    // Retry succeeds and appends the next page.
    failNextPage = false;
    await container.read(notificationsProvider.notifier).loadMore();
    final retried = sub.read();
    expect(retried.hasError, isFalse);
    expect(retried.valueOrNull!.items.map((n) => n.id), ['n1', 'n2']);
    expect(retried.valueOrNull!.hasMore, isFalse);
  });
}
