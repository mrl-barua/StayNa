import 'package:flutter_test/flutter_test.dart';
import 'package:boarding_house/features/subscription/domain/models.dart';
import 'package:boarding_house/features/subscription/data/subscription_repository.dart';
import '../../helpers/fake_adapter.dart';

void main() {
  group('Subscription.fromJson — rooms + occupancy', () {
    test('parses nested rooms, occupied flags, and locked state', () {
      final sub = Subscription.fromJson({
        'tier': 'FREE',
        'tierPaidThru': null,
        'caps': {'houseCap': 1, 'roomCap': 5},
        'overCap': true,
        'usage': {
          'activeHouses': 1,
          'totalHouses': 2,
          'houses': [
            {
              'id': 'h1',
              'name': 'Sunrise',
              'locked': false,
              'occupied': true,
              'activeRooms': 2,
              'rooms': [
                {'id': 'r1', 'name': '101', 'locked': false, 'occupied': true},
                {'id': 'r2', 'name': '102', 'locked': true, 'occupied': false},
              ],
            },
            {
              'id': 'h2',
              'name': 'Bayview',
              'locked': true,
              'occupied': false,
              'activeRooms': 0,
              'rooms': <Map<String, dynamic>>[],
            },
          ],
        },
      });

      final h1 = sub.usage.houses.first;
      expect(h1.occupied, true);
      expect(h1.rooms, hasLength(2));
      expect(h1.rooms[0].name, '101');
      expect(h1.rooms[0].occupied, true);
      expect(h1.rooms[1].locked, true);
      expect(sub.usage.houses[1].rooms, isEmpty);
      expect(sub.usage.houses[1].locked, true);
    });

    test('defaults occupied/rooms when fields are absent', () {
      final sub = Subscription.fromJson({
        'tier': 'FREE',
        'caps': {'houseCap': 1, 'roomCap': 5},
        'usage': {
          'houses': [
            {'id': 'h1', 'name': 'A', 'locked': false, 'activeRooms': 0},
          ],
        },
      });
      final h1 = sub.usage.houses.first;
      expect(h1.occupied, false);
      expect(h1.rooms, isEmpty);
    });
  });

  group('SubscriptionRepository lock/unlock', () {
    late FakeAdapter adapter;
    late SubscriptionRepository repo;

    // A minimal valid subscription snapshot the endpoints echo back.
    final snapshot = {
      'tier': 'FREE',
      'caps': {'houseCap': 1, 'roomCap': 5},
      'overCap': false,
      'usage': {'activeHouses': 0, 'totalHouses': 1, 'houses': []},
    };

    setUp(() {
      adapter = FakeAdapter();
      repo = SubscriptionRepository(dioWithAdapter(adapter));
    });

    test('lockHouse posts to the house lock path and parses the snapshot',
        () async {
      adapter.on('POST', '/subscription/houses/h1/lock', json: snapshot);
      final result = await repo.lockHouse('h1');
      expect(adapter.lastRequest.method, 'POST');
      expect(adapter.lastRequest.path, '/subscription/houses/h1/lock');
      expect(result.tier, Tier.free);
    });

    test('unlockHouse posts to the house unlock path', () async {
      adapter.on('POST', '/subscription/houses/h1/unlock', json: snapshot);
      await repo.unlockHouse('h1');
      expect(adapter.lastRequest.path, '/subscription/houses/h1/unlock');
    });

    test('lockRoom posts to the room lock path', () async {
      adapter.on('POST', '/subscription/rooms/r1/lock', json: snapshot);
      await repo.lockRoom('r1');
      expect(adapter.lastRequest.path, '/subscription/rooms/r1/lock');
    });

    test('unlockRoom posts to the room unlock path', () async {
      adapter.on('POST', '/subscription/rooms/r1/unlock', json: snapshot);
      await repo.unlockRoom('r1');
      expect(adapter.lastRequest.path, '/subscription/rooms/r1/unlock');
    });
  });
}
