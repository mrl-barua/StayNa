import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:boarding_house/features/reports/data/reports_repository.dart';
import '../../helpers/fake_adapter.dart';

void main() {
  late FakeAdapter adapter;
  late ReportsRepository repo;

  setUp(() {
    adapter = FakeAdapter();
    repo = ReportsRepository(dioWithAdapter(adapter));
  });

  test('GET /reports/arrears parses the nested shape + money + flags', () async {
    adapter.on('GET', '/reports/arrears', json: {
      'totals': {
        'byBucket': {'b1_30': '500.00', 'b31_60': '0.00', 'b61_90': '0.00', 'b90': '1500.00'},
        'total': '2000.00',
      },
      'houses': [
        {
          'houseId': 'h1', 'houseName': 'Sunrise House',
          'totals': {'byBucket': {'b1_30': '500.00', 'b31_60': '0.00', 'b61_90': '0.00', 'b90': '1500.00'}, 'total': '2000.00'},
          'tenants': [
            {
              'tenancyId': 't1', 'tenantName': 'Tina', 'movedOut': false,
              'totals': {'byBucket': {'b1_30': '500.00', 'b31_60': '0.00', 'b61_90': '0.00', 'b90': '1500.00'}, 'total': '2000.00'},
              'bills': [
                {'billId': 'b1', 'type': 'RENT', 'dueDate': '2026-05-01T00:00:00.000Z', 'daysPastDue': 100, 'bucket': 'b90', 'remaining': '1500.00'},
                {'billId': 'b2', 'type': 'RENT', 'dueDate': '2026-06-10T00:00:00.000Z', 'daysPastDue': 13, 'bucket': 'b1_30', 'remaining': '500.00'},
              ],
            },
            {
              'tenancyId': 't9', 'tenantName': null, 'movedOut': true,
              'totals': {'byBucket': {'b1_30': '0.00', 'b31_60': '0.00', 'b61_90': '0.00', 'b90': '0.00'}, 'total': '0.00'},
              'bills': [],
            },
          ],
        },
      ],
    });

    final r = await repo.arrears();
    expect(adapter.lastRequest.path, '/reports/arrears');
    // Flat accessors — totals are flattened onto each model object
    expect(r.total, 2000.0);
    expect(r.byBucket.b90, 1500.0);
    expect(r.houses.single.houseName, 'Sunrise House');
    expect(r.houses.single.total, 2000.0);
    final t = r.houses.single.tenants.first;
    expect(t.tenantName, 'Tina');
    expect(t.movedOut, false);
    expect(t.total, 2000.0);
    expect(t.bills.first.bucket, 'b90');
    expect(t.bills.first.daysPastDue, 100);
    expect(t.bills.first.remaining, 1500.0);
    expect(r.houses.single.tenants[1].tenantName, isNull);
    expect(r.houses.single.tenants[1].movedOut, true);
  });

  test('GET /reports/arrears.pdf downloads bytes', () async {
    adapter.on('GET', '/reports/arrears.pdf', body: '%PDF-1.7 fake-pdf-bytes');
    final bytes = await repo.arrearsPdf();
    expect(adapter.lastRequest.path, '/reports/arrears.pdf');
    expect(bytes, isNotEmpty);
    expect(utf8.decode(bytes), startsWith('%PDF-'));
  });

  test('GET /reports/arrears.csv downloads bytes', () async {
    adapter.on('GET', '/reports/arrears.csv', body: 'House,Tenant\nSunrise,Tina\n');
    final bytes = await repo.arrearsCsv();
    expect(adapter.lastRequest.path, '/reports/arrears.csv');
    expect(utf8.decode(bytes), startsWith('House,Tenant'));
  });
}
