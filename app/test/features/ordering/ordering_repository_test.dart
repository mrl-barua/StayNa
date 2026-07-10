import 'package:boarding_house/features/ordering/data/ordering_repository.dart';
import 'package:boarding_house/features/ordering/domain/models.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_adapter.dart';

void main() {
  late FakeAdapter adapter;
  late OrderingRepository repo;

  setUp(() {
    adapter = FakeAdapter();
    repo = OrderingRepository(dioWithAdapter(adapter));
  });

  Map<String, dynamic> orderJson({String status = 'PENDING', Object? bill}) => {
        'id': 'o1', 'tenancyId': 't1', 'status': status,
        'createdAt': '2026-06-23T01:00:00.000Z',
        'lines': [
          {'id': 'l1', 'catalogItemId': 'c1', 'nameSnapshot': 'Water',
           'unitPriceSnapshot': '25.00', 'quantity': 2, 'lineTotal': '50.00'},
        ],
        'bill': bill,
      };

  test('ownerCatalog GETs a full page of the house catalog', () async {
    adapter.on('GET', '/houses/h1/catalog', json: {
      'items': [
        {'id': 'c1', 'houseId': 'h1', 'name': 'Water', 'price': '25.00',
         'category': 'Drinks', 'available': true},
      ],
      'nextCursor': null,
    });
    final items = await repo.ownerCatalog('h1');
    expect(adapter.lastRequest.path, '/houses/h1/catalog');
    // Single max-size page keeps the short list complete without load-more.
    expect(adapter.lastRequest.queryParameters['limit'], 100);
    expect(items.single.price, 25.0);
  });

  test('createItem POSTs name/price/category and parses result', () async {
    adapter.on('POST', '/houses/h1/catalog', json: {
      'id': 'c9', 'houseId': 'h1', 'name': 'Rice', 'price': '40.00',
      'category': 'Food', 'available': true,
    });
    final item = await repo.createItem('h1',
        name: 'Rice', price: '40.00', category: 'Food');
    expect(adapter.lastRequest.body, {
      'name': 'Rice', 'price': '40.00', 'category': 'Food',
    });
    expect(item.id, 'c9');
  });

  test('updateItem PATCHes only provided fields', () async {
    adapter.on('PATCH', '/catalog/c1', json: {
      'id': 'c1', 'houseId': 'h1', 'name': 'Water', 'price': '25.00',
      'category': null, 'available': false,
    });
    await repo.updateItem('c1', available: false);
    expect(adapter.lastRequest.body, {'available': false});
  });

  test('archiveItem DELETEs the item', () async {
    adapter.on('DELETE', '/catalog/c1', json: {'id': 'c1'});
    await repo.archiveItem('c1');
    expect(adapter.lastRequest.method, 'DELETE');
    expect(adapter.lastRequest.path, '/catalog/c1');
  });

  test('ownerOrders GETs house orders and maps linked bill id', () async {
    adapter.on('GET', '/houses/h1/orders', json: {
      'items': [orderJson(status: 'CONFIRMED', bill: {'id': 'b1'})],
      'nextCursor': null,
    });
    final orders = await repo.ownerOrders('h1');
    expect(orders.single.status, OrderStatus.confirmed);
    expect(orders.single.linkedBillId, 'b1');
  });

  test('confirm/decline/fulfill POST to the right action paths', () async {
    adapter.on('POST', '/orders/o1/confirm', json: orderJson(status: 'CONFIRMED'));
    adapter.on('POST', '/orders/o1/decline', json: orderJson(status: 'DECLINED'));
    adapter.on('POST', '/orders/o1/fulfill', json: orderJson(status: 'FULFILLED'));

    expect((await repo.confirm('o1')).status, OrderStatus.confirmed);
    final declined = await repo.decline('o1', reason: 'out of stock');
    expect(adapter.lastRequest.body, {'reason': 'out of stock'});
    expect(declined.status, OrderStatus.declined);
    expect((await repo.fulfill('o1')).status, OrderStatus.fulfilled);
  });

  test('decline with no reason sends an empty body', () async {
    adapter.on('POST', '/orders/o1/decline', json: orderJson(status: 'DECLINED'));
    await repo.decline('o1');
    expect(adapter.lastRequest.body, <String, dynamic>{});
  });

  test('tenantCatalog GETs the tenancy catalog', () async {
    adapter.on('GET', '/tenancies/t1/catalog',
        json: {'items': <Object>[], 'nextCursor': null});
    await repo.tenantCatalog('t1');
    expect(adapter.lastRequest.path, '/tenancies/t1/catalog');
  });

  test('placeOrder POSTs lines + note', () async {
    adapter.on('POST', '/tenancies/t1/orders', json: orderJson());
    await repo.placeOrder('t1', lines: [
      (catalogItemId: 'c1', quantity: 2),
      (catalogItemId: 'c2', quantity: 1),
    ], note: 'no onions');
    expect(adapter.lastRequest.body, {
      'lines': [
        {'catalogItemId': 'c1', 'quantity': 2},
        {'catalogItemId': 'c2', 'quantity': 1},
      ],
      'note': 'no onions',
    });
  });

  test('placeOrder omits note when null', () async {
    adapter.on('POST', '/tenancies/t1/orders', json: orderJson());
    await repo.placeOrder('t1', lines: [(catalogItemId: 'c1', quantity: 1)]);
    expect((adapter.lastRequest.body as Map).containsKey('note'), false);
  });

  test('cancel POSTs to the shared cancel path', () async {
    adapter.on('POST', '/orders/o1/cancel', json: orderJson(status: 'CANCELLED'));
    expect((await repo.cancel('o1')).status, OrderStatus.cancelled);
  });
}
