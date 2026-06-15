import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../data/rooms_repository.dart';
import '../domain/models.dart';

part 'rooms_providers.g.dart';

/// All houses with their rooms — the Rooms tab is one grouped list.
@riverpod
Future<List<HouseWithRooms>> roomsOverview(Ref ref) async {
  final repository = ref.watch(roomsRepositoryProvider);
  final houses = await repository.listHouses();
  final rooms = await Future.wait(
    [for (final house in houses) repository.listRooms(house.id)],
  );
  return [
    for (var i = 0; i < houses.length; i++)
      HouseWithRooms(house: houses[i], rooms: rooms[i]),
  ];
}

@riverpod
Future<RoomDetail> roomDetail(Ref ref, String roomId) {
  return ref.watch(roomsRepositoryProvider).roomDetail(roomId);
}

/// Full tenancy detail (contact, owner-managed address/ID, active invite).
@riverpod
Future<TenancyDetail> tenancyDetail(Ref ref, String tenancyId) {
  return ref.watch(roomsRepositoryProvider).tenancyDetail(tenancyId);
}

/// Active guests on a tenancy (owner view).
@riverpod
Future<List<Guest>> tenancyGuests(Ref ref, String tenancyId) {
  return ref.watch(roomsRepositoryProvider).listGuests(tenancyId);
}
