import 'package:flutter_test/flutter_test.dart';
import 'package:boarding_house/features/ordering/domain/models.dart';

void main() {
  group('CatalogItem.fromJson', () {
    test('parses decimal price string exactly and optional category', () {
      final item = CatalogItem.fromJson({
        'id': 'c1',
        'houseId': 'h1',
        'name': 'Bottled water',
        'price': '25.50',
        'category': 'Drinks',
        'available': true,
        'archivedAt': null,
      });
      expect(item.id, 'c1');
      expect(item.name, 'Bottled water');
      expect(item.price, 25.50);
      expect(item.category, 'Drinks');
      expect(item.available, true);
    });

    test('tolerates missing/null category', () {
      final item = CatalogItem.fromJson({
        'id': 'c2', 'houseId': 'h1', 'name': 'Load',
        'price': '50', 'category': null, 'available': false,
      });
      expect(item.category, isNull);
      expect(item.available, false);
      expect(item.price, 50);
    });
  });

  group('Order.fromJson', () {
    test('parses status, lines, note and bill id; computes total exactly', () {
      final order = Order.fromJson({
        'id': 'o1',
        'tenancyId': 't1',
        'status': 'CONFIRMED',
        'note': 'no onions',
        'declineReason': null,
        'billId': 'b1',
        'createdAt': '2026-06-23T01:00:00.000Z',
        'lines': [
          {'id': 'l1', 'catalogItemId': 'c1', 'nameSnapshot': 'Water',
           'unitPriceSnapshot': '25.50', 'quantity': 2, 'lineTotal': '51.00'},
          {'id': 'l2', 'catalogItemId': null, 'nameSnapshot': 'Rice',
           'unitPriceSnapshot': '0.10', 'quantity': 2, 'lineTotal': '0.20'},
        ],
        'bill': {'id': 'b1'},
      });
      expect(order.status, OrderStatus.confirmed);
      expect(order.note, 'no onions');
      expect(order.lines.length, 2);
      expect(order.itemCount, 4);
      expect(order.total, 51.20); // 51.00 + 0.20, no float drift
      expect(order.linkedBillId, 'b1');
    });

    test('unknown status falls back to pending; null bill → no linkedBillId', () {
      final order = Order.fromJson({
        'id': 'o2', 'tenancyId': 't1', 'status': 'WAT',
        'createdAt': '2026-06-23T01:00:00.000Z', 'lines': [], 'bill': null,
      });
      expect(order.status, OrderStatus.pending);
      expect(order.linkedBillId, isNull);
      expect(order.total, 0);
    });
  });

  group('CatalogItem value equality', () {
    test('two instances with the same id compare equal', () {
      const a = CatalogItem(
          id: 'c1', houseId: 'h1', name: 'Water', price: 25.50,
          effectivePrice: 25.50, available: true);
      const b = CatalogItem(
          id: 'c1', houseId: 'h1', name: 'Water', price: 30.00,
          effectivePrice: 30.00, available: false);
      expect(a == b, isTrue);
      expect(a.hashCode, b.hashCode);
    });

    test('instances with different ids do not compare equal', () {
      const a = CatalogItem(
          id: 'c1', houseId: 'h1', name: 'Water', price: 25.50,
          effectivePrice: 25.50, available: true);
      const b = CatalogItem(
          id: 'c2', houseId: 'h1', name: 'Water', price: 25.50,
          effectivePrice: 25.50, available: true);
      expect(a == b, isFalse);
    });

    test('Map keyed by CatalogItem survives instance replacement', () {
      const original = CatalogItem(
          id: 'c1', houseId: 'h1', name: 'Water', price: 25.50,
          effectivePrice: 25.50, available: true);
      final cart = <CatalogItem, int>{original: 3};
      const refreshed = CatalogItem(
          id: 'c1', houseId: 'h1', name: 'Water', price: 30.00,
          effectivePrice: 30.00, available: true);
      expect(cart[refreshed], 3);
      cart[refreshed] = 4;
      expect(cart.length, 1); // no duplicate key
      expect(cart[original], 4);
    });
  });

  group('OrderStatus mapping', () {
    test('roundtrips api values and exposes labels', () {
      expect(OrderStatus.fromApi('FULFILLED'), OrderStatus.fulfilled);
      expect(OrderStatus.fulfilled.api, 'FULFILLED');
      expect(OrderStatus.declined.label, 'Declined');
    });
  });
}
