import 'package:boarding_house/features/bills/data/bills_repository.dart';
import 'package:boarding_house/features/bills/domain/models.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_adapter.dart';

Map<String, dynamic> _billJson({
  String id = 'b1',
  String type = 'RENT',
  Object amount = '4500',
  String status = 'PARTIAL',
  Object approvedTotal = '1500.50',
  Object pendingTotal = '0',
  List<Map<String, dynamic>>? payments,
}) =>
    {
      'id': id,
      'type': type,
      'description': 'June rent',
      'amount': amount,
      'dueDate': '2026-06-05T00:00:00.000Z',
      'status': status,
      'approvedTotal': approvedTotal,
      'pendingTotal': pendingTotal,
      'payments': payments ?? [],
    };

Map<String, dynamic> _paymentJson({
  String id = 'pay1',
  Object amount = '1500.50',
  String status = 'ACCEPTED',
}) =>
    {
      'id': id,
      'amount': amount,
      'proofPath': 'proofs/$id.jpg',
      'status': status,
      'createdAt': '2026-06-02T00:00:00.000Z',
    };

void main() {
  late FakeAdapter adapter;
  late BillsRepository repo;

  setUp(() {
    adapter = FakeAdapter();
    repo = BillsRepository(dioWithAdapter(adapter));
  });

  group('money parsing (no float corruption)', () {
    test('parses Prisma decimal strings exactly', () async {
      adapter.on('GET', '/bills/b1', json: _billJson(
        amount: '4500.10',
        approvedTotal: '1500.05',
        pendingTotal: '999.99',
      ));

      final bill = await repo.billDetail('b1');

      expect(bill.amount, 4500.10);
      expect(bill.approvedTotal, 1500.05);
      expect(bill.pendingTotal, 999.99);
    });

    test('accepts numeric JSON amounts as well as strings', () async {
      adapter.on('GET', '/bills/b1', json: _billJson(
        amount: 4500,
        approvedTotal: 1500.5,
      ));

      final bill = await repo.billDetail('b1');

      expect(bill.amount, 4500.0);
      expect(bill.approvedTotal, 1500.5);
    });

    test('a textbook float case (0.1 + 0.2) stays exact when paid in parts',
        () async {
      // Two approved payments of 0.10 and 0.20 → approvedTotal 0.30 from server.
      adapter.on('GET', '/bills/b1', json: _billJson(
        amount: '0.30',
        approvedTotal: '0.30',
        status: 'PAID',
        payments: [
          _paymentJson(id: 'p1', amount: '0.10'),
          _paymentJson(id: 'p2', amount: '0.20'),
        ],
      ));

      final bill = await repo.billDetail('b1');

      expect(bill.amount, 0.30);
      expect(bill.approvedTotal, 0.30);
      // remaining = (amount - approvedTotal).clamp(0, inf) — must be exactly 0.
      expect(bill.remaining, 0.0);
      expect(bill.isSettled, isTrue);
      expect(bill.payments.map((p) => p.amount), [0.10, 0.20]);
    });

    test('remaining clamps at zero when overpaid', () async {
      adapter.on('GET', '/bills/b1', json: _billJson(
        amount: '4500',
        approvedTotal: '5000',
        status: 'PAID',
      ));

      final bill = await repo.billDetail('b1');

      expect(bill.remaining, 0.0);
    });
  });

  group('myBills', () {
    test('maps the paginated envelope to Bill domain models', () async {
      adapter.on('GET', '/bills/me', json: {
        'items': [
          _billJson(id: 'b1', type: 'RENT', status: 'UNPAID'),
          _billJson(id: 'b2', type: 'GUEST', status: 'PAID'),
        ],
        'nextCursor': 'b2',
      });

      final page = await repo.myBills();
      final bills = page.items;

      expect(bills, hasLength(2));
      expect(bills[0].id, 'b1');
      expect(bills[0].type, BillType.rent);
      expect(bills[0].status, BillStatus.unpaid);
      expect(bills[1].type, BillType.guest);
      expect(bills[1].status, BillStatus.paid);
      expect(page.nextCursor, 'b2');
      expect(page.hasMore, isTrue);
    });

    test('passes cursor and limit through as query params', () async {
      adapter.on('GET', '/bills/me',
          json: {'items': <Object>[], 'nextCursor': null});

      final page = await repo.myBills(cursor: 'b2', limit: 20);

      expect(adapter.lastRequest.queryParameters,
          {'cursor': 'b2', 'limit': 20});
      expect(page.items, isEmpty);
      expect(page.hasMore, isFalse);
    });

    test('parses nested payment submissions with their statuses', () async {
      adapter.on('GET', '/bills/me', json: {
        'items': [
          _billJson(payments: [
            _paymentJson(id: 'p1', amount: '1000', status: 'ACCEPTED'),
            _paymentJson(id: 'p2', amount: '500.50', status: 'PENDING'),
          ]),
        ],
        'nextCursor': null,
      });

      final bill = (await repo.myBills()).items.single;

      expect(bill.payments, hasLength(2));
      expect(bill.payments[0].status, PaymentStatus.accepted);
      expect(bill.payments[0].amount, 1000.0);
      expect(bill.payments[1].status, PaymentStatus.pending);
      expect(bill.payments[1].amount, 500.50);
    });
  });

  group('billDetail', () {
    test('hits /bills/<id> and maps the detail object', () async {
      adapter.on('GET', '/bills/abc', json: _billJson(id: 'abc', type: 'EXTRA'));

      final bill = await repo.billDetail('abc');

      expect(adapter.lastRequest.path, '/bills/abc');
      expect(bill.id, 'abc');
      expect(bill.type, BillType.extra);
    });
  });

  group('ownerBills', () {
    test('omits status/cursor/limit query params when not provided', () async {
      adapter.on('GET', '/bills/owner',
          json: {'items': <Object>[], 'nextCursor': null});

      await repo.ownerBills();

      expect(adapter.lastRequest.queryParameters, isEmpty);
    });

    test('sends status=OVERDUE with the cursor and maps owner context',
        () async {
      adapter.on('GET', '/bills/owner', json: {
        'items': [
          {
            ..._billJson(id: 'ob1', status: 'OVERDUE'),
            'tenancy': {
              'id': 'ten1',
              'tenantName': 'Tina Tenant',
              'room': {
                'name': 'Room 1',
                'house': {'name': 'Sunrise House'},
              },
            },
          },
        ],
        'nextCursor': null,
      });

      final page =
          await repo.ownerBills(status: BillStatus.overdue, cursor: 'ob0');
      final bills = page.items;

      expect(adapter.lastRequest.queryParameters['status'], 'OVERDUE');
      expect(adapter.lastRequest.queryParameters['cursor'], 'ob0');
      expect(bills.single.bill.id, 'ob1');
      expect(bills.single.bill.status, BillStatus.overdue);
      expect(bills.single.tenantName, 'Tina Tenant');
      expect(bills.single.roomName, 'Room 1');
      expect(bills.single.houseName, 'Sunrise House');
      expect(page.hasMore, isFalse);
    });
  });

  group('tenancyBills', () {
    test('hits /tenancies/<id>/bills and maps the list', () async {
      adapter.on('GET', '/tenancies/t1/bills', json: [
        _billJson(id: 'b1', type: 'EXTRA', status: 'UNPAID'),
      ]);

      final bills = await repo.tenancyBills('t1');

      expect(adapter.lastRequest.path, '/tenancies/t1/bills');
      expect(bills.single.id, 'b1');
      expect(bills.single.type, BillType.extra);
    });
  });

  group('createCharge', () {
    test('POSTs description, amount, and date-only dueDate', () async {
      adapter.on('POST', '/tenancies/t1/bills',
          json: _billJson(id: 'new1', type: 'EXTRA'));

      final bill = await repo.createCharge(
        't1',
        description: 'Electricity — May 2026',
        amount: 450.5,
        dueDate: DateTime(2026, 7, 5, 14, 30),
      );

      expect(adapter.lastRequest.method, 'POST');
      expect(adapter.lastRequest.body, {
        'description': 'Electricity — May 2026',
        'amount': 450.5,
        'dueDate': '2026-07-05',
      });
      expect(bill.id, 'new1');
    });
  });

  group('voidBill', () {
    test('POSTs the reason to /bills/<id>/void', () async {
      adapter.on('POST', '/bills/b9/void', json: _billJson(id: 'b9'));

      await repo.voidBill('b9', reason: 'Wrong amount');

      expect(adapter.lastRequest.path, '/bills/b9/void');
      expect(adapter.lastRequest.body, {'reason': 'Wrong amount'});
    });
  });
}
