import 'package:boarding_house/features/payments/data/payments_repository.dart';
import 'package:boarding_house/features/payments/domain/models.dart';
import 'package:boarding_house/features/bills/domain/models.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_adapter.dart';

/// A minimal payment-review JSON object the [PaymentReview.fromJson] factory
/// accepts (it dereferences bill → tenancy → room → house).
Map<String, dynamic> _paymentJson(String id) => {
      'id': id,
      'amount': '1500.50',
      'status': 'PENDING',
      'proofPath': 'proofs/$id.jpg',
      'createdAt': '2026-06-01T00:00:00.000Z',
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
  late FakeAdapter adapter;
  late PaymentsRepository repo;

  setUp(() {
    adapter = FakeAdapter();
    repo = PaymentsRepository(dioWithAdapter(adapter));
  });

  group('list', () {
    test('omits all optional query params when none provided', () async {
      adapter.on('GET', '/payments', json: {'items': [], 'nextCursor': null});

      final page = await repo.list();

      expect(page, isA<PaymentPage>());
      expect(page.items, isEmpty);
      expect(page.nextCursor, isNull);
      expect(page.hasMore, isFalse);
      expect(adapter.lastRequest.queryParameters, isEmpty);
    });

    test('builds query params for status, cursor and limit', () async {
      adapter.on('GET', '/payments', json: {
        'items': [_paymentJson('p1')],
        'nextCursor': 'c2',
      });

      final page = await repo.list(
        status: PaymentStatus.accepted,
        cursor: 'c1',
        limit: 50,
      );

      final q = adapter.lastRequest.queryParameters;
      expect(q['status'], 'ACCEPTED');
      expect(q['cursor'], 'c1');
      expect(q['limit'], 50);
      // Parsed the page correctly.
      expect(page.items.single.id, 'p1');
      expect(page.items.single.amount, 1500.50);
      expect(page.nextCursor, 'c2');
      expect(page.hasMore, isTrue);
    });
  });

  group('findById', () {
    test('uses GET /payments/:id when the backend has it', () async {
      adapter.on('GET', '/payments/p9', json: _paymentJson('p9'));

      final found = await repo.findById('p9');

      expect(found, isNotNull);
      expect(found!.id, 'p9');
      // One direct hit — no page walking.
      expect(adapter.callCount, 1);
      expect(adapter.lastRequest.path, '/payments/p9');
    });

    test('non-404 errors from GET /payments/:id propagate (no silent walk)',
        () async {
      adapter.on('GET', '/payments/p9', statusCode: 500,
          json: {'message': 'boom'});

      await expectLater(repo.findById('p9'), throwsA(isA<Exception>()));
      expect(adapter.callCount, 1);
    });

    test(
        'falls back to walking pages by cursor when the endpoint 404s '
        '(older backend) and returns a match on a later page', () async {
      adapter.on('GET', '/payments/target',
          statusCode: 404, json: {'message': 'Not found'});
      // Page 1 (no cursor) → has nextCursor 'c2'; page 2 (cursor=c2) holds the
      // target and is the last page.
      adapter.matcher((options) {
        if (options.method != 'GET' || options.path != '/payments') return null;
        final cursor = options.queryParameters['cursor'];
        if (cursor == null) {
          return FakeResponse(json: {
            'items': [_paymentJson('other')],
            'nextCursor': 'c2',
          });
        }
        if (cursor == 'c2') {
          return FakeResponse(json: {
            'items': [_paymentJson('target')],
            'nextCursor': null,
          });
        }
        return null;
      });

      final found = await repo.findById('target');

      expect(found, isNotNull);
      expect(found!.id, 'target');
      // Direct attempt (404) plus two page fetches: cursor=null then c2.
      expect(adapter.callCount, 3);
      final pageRequests =
          adapter.requests.where((r) => r.path == '/payments').toList();
      expect(pageRequests.first.queryParameters['cursor'], isNull);
      expect(pageRequests.first.queryParameters['limit'], 100);
      expect(pageRequests.last.queryParameters['cursor'], 'c2');
    });

    test('returns null and stops when nextCursor becomes null', () async {
      adapter.on('GET', '/payments/missing',
          statusCode: 404, json: {'message': 'Not found'});
      var calls = 0;
      adapter.matcher((options) {
        if (options.method != 'GET' || options.path != '/payments') return null;
        calls++;
        final cursor = options.queryParameters['cursor'];
        if (cursor == null) {
          return FakeResponse(json: {
            'items': [_paymentJson('a')],
            'nextCursor': 'c2',
          });
        }
        // Second (last) page — no nextCursor, target not present.
        return FakeResponse(json: {
          'items': [_paymentJson('b')],
          'nextCursor': null,
        });
      });

      final found = await repo.findById('missing');

      expect(found, isNull);
      // Exactly two pages then stop — must not loop past nextCursor==null.
      expect(calls, 2);
    });
  });

  group('accept / reject', () {
    test('accept POSTs to /payments/<id>/accept', () async {
      adapter.on('POST', '/payments/p1/accept', statusCode: 204, body: '');

      await repo.accept('p1');

      expect(adapter.lastRequest.method, 'POST');
      expect(adapter.lastRequest.path, '/payments/p1/accept');
    });

    test('reject POSTs to /payments/<id>/reject with {reason}', () async {
      adapter.on('POST', '/payments/p1/reject', statusCode: 204, body: '');

      await repo.reject('p1', reason: 'Blurry proof');

      expect(adapter.lastRequest.path, '/payments/p1/reject');
      expect((adapter.lastRequest.body as Map)['reason'], 'Blurry proof');
    });
  });
}
