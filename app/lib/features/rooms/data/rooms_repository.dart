import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../domain/models.dart';

final roomsRepositoryProvider = Provider<RoomsRepository>(
  (ref) => RoomsRepository(ref.watch(dioProvider)),
);

class RoomsRepository {
  RoomsRepository(this._dio);

  final Dio _dio;

  Future<List<House>> listHouses() async {
    final response = await _dio.get('/houses');
    return [
      for (final house in response.data as List)
        House.fromJson(house as Map<String, dynamic>),
    ];
  }

  Future<House> createHouse({
    required String name,
    required String address,
  }) async {
    final response = await _dio.post(
      '/houses',
      data: {'name': name, 'address': address},
    );
    return House.fromJson(response.data as Map<String, dynamic>);
  }

  Future<void> updateHouse(
    String houseId, {
    required String name,
    required String address,
  }) {
    return _dio.patch(
      '/houses/$houseId',
      data: {'name': name, 'address': address},
    );
  }

  Future<List<RoomSummary>> listRooms(String houseId) async {
    final response = await _dio.get('/houses/$houseId/rooms');
    return [
      for (final room in response.data as List)
        RoomSummary.fromJson(room as Map<String, dynamic>),
    ];
  }

  Future<void> createRoom(
    String houseId, {
    required String name,
    required int capacity,
    required double monthlyRate,
    String? notes,
  }) {
    return _dio.post('/houses/$houseId/rooms', data: {
      'name': name,
      'capacity': capacity,
      'monthlyRate': monthlyRate,
      if (notes != null && notes.isNotEmpty) 'notes': notes,
    });
  }

  Future<void> updateRoom(
    String roomId, {
    required String name,
    required int capacity,
    required double monthlyRate,
    String? notes,
  }) {
    return _dio.patch('/rooms/$roomId', data: {
      'name': name,
      'capacity': capacity,
      'monthlyRate': monthlyRate,
      'notes': notes ?? '',
    });
  }

  Future<RoomDetail> roomDetail(String roomId) async {
    final response = await _dio.get('/rooms/$roomId');
    return RoomDetail.fromJson(response.data as Map<String, dynamic>);
  }

  Future<void> archiveRoom(String roomId) => _dio.post('/rooms/$roomId/archive');

  Future<void> addItem(
    String roomId, {
    required String name,
    required int quantity,
    String? conditionNote,
  }) {
    return _dio.post('/rooms/$roomId/items', data: {
      'name': name,
      'quantity': quantity,
      if (conditionNote != null && conditionNote.isNotEmpty)
        'conditionNote': conditionNote,
    });
  }

  Future<void> updateItem(
    String itemId, {
    required String name,
    required int quantity,
    String? conditionNote,
  }) {
    return _dio.patch('/room-items/$itemId', data: {
      'name': name,
      'quantity': quantity,
      'conditionNote': conditionNote ?? '',
    });
  }

  Future<void> removeItem(String itemId) => _dio.delete('/room-items/$itemId');

  Future<Tenancy> createTenancy(
    String roomId, {
    required String tenantName,
    required double monthlyRent,
    required int dueDay,
    required DateTime moveIn,
    double? depositHeld,
    double? advanceHeld,
  }) async {
    final response = await _dio.post('/rooms/$roomId/tenancies', data: {
      'tenantName': tenantName,
      'monthlyRent': monthlyRent,
      'dueDay': dueDay,
      'moveIn': moveIn.toIso8601String().substring(0, 10),
      if (depositHeld != null) 'depositHeld': depositHeld,
      if (advanceHeld != null) 'advanceHeld': advanceHeld,
    });
    return Tenancy.fromJson(response.data as Map<String, dynamic>);
  }

  Future<void> updateTenancy(
    String tenancyId, {
    String? tenantName,
    double? monthlyRent,
    int? dueDay,
    double? depositHeld,
    double? advanceHeld,
  }) {
    return _dio.patch('/tenancies/$tenancyId', data: {
      if (tenantName != null) 'tenantName': tenantName,
      if (monthlyRent != null) 'monthlyRent': monthlyRent,
      if (dueDay != null) 'dueDay': dueDay,
      if (depositHeld != null) 'depositHeld': depositHeld,
      if (advanceHeld != null) 'advanceHeld': advanceHeld,
    });
  }

  Future<Invite> regenerateInvite(String tenancyId) async {
    final response = await _dio.post('/tenancies/$tenancyId/invite');
    return Invite.fromJson(response.data as Map<String, dynamic>);
  }

  Future<void> archiveTenancy(String tenancyId, {String? moveOutNote}) {
    return _dio.post('/tenancies/$tenancyId/archive', data: {
      if (moveOutNote != null && moveOutNote.isNotEmpty)
        'moveOutNote': moveOutNote,
    });
  }
}
