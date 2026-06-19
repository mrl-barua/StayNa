import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../data/rooms_repository.dart';
import '../domain/models.dart';

part 'rooms_providers.g.dart';

/// All houses with their rooms — the Rooms tab is one grouped list, fetched in
/// a single round-trip via GET /houses/overview (one query, no per-house
/// fan-out).
@riverpod
Future<List<HouseWithRooms>> roomsOverview(Ref ref) {
  return ref.watch(roomsRepositoryProvider).housesOverview();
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
