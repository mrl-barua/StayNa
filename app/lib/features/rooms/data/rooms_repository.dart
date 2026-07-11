import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/api/api_client.dart';
import '../domain/models.dart';

final roomsRepositoryProvider = Provider<RoomsRepository>(
  (ref) => RoomsRepository(ref.watch(dioProvider)),
);

class RoomsRepository {
  RoomsRepository(this._dio);

  final Dio _dio;

  /// All houses with their active rooms nested, in one round-trip — the Rooms
  /// tab's single source. Each element carries the same house fields as
  /// GET /houses plus a `rooms` array shaped exactly like GET /houses/:id/rooms.
  Future<List<HouseWithRooms>> housesOverview() async {
    final response = await _dio.get('/houses/overview');
    return [
      for (final entry in response.data as List)
        HouseWithRooms(
          house: House.fromJson(entry as Map<String, dynamic>),
          rooms: [
            for (final room in (entry['rooms'] as List? ?? []))
              RoomSummary.fromJson(room as Map<String, dynamic>),
          ],
        ),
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

  /// Archives a house. The server answers 409 (with a message) when the house
  /// still has active tenancies/guests or is already archived; success returns
  /// the updated house JSON (archivedAt set).
  Future<House> archiveHouse(String houseId) async {
    final response = await _dio.post('/houses/$houseId/archive');
    return House.fromJson(response.data as Map<String, dynamic>);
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
    int? graceDays,
    String? acceptedMethods,
    String? lateRules,
  }) async {
    final response = await _dio.post('/rooms/$roomId/tenancies', data: {
      'tenantName': tenantName,
      'monthlyRent': monthlyRent,
      'dueDay': dueDay,
      'moveIn': moveIn.toIso8601String().substring(0, 10),
      if (depositHeld != null) 'depositHeld': depositHeld,
      if (advanceHeld != null) 'advanceHeld': advanceHeld,
      if (graceDays != null) 'graceDays': graceDays,
      if (acceptedMethods != null) 'acceptedMethods': acceptedMethods,
      if (lateRules != null) 'lateRules': lateRules,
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
    int? graceDays,
    String? acceptedMethods,
    String? lateRules,
  }) {
    return _dio.patch('/tenancies/$tenancyId', data: {
      if (tenantName != null) 'tenantName': tenantName,
      if (monthlyRent != null) 'monthlyRent': monthlyRent,
      if (dueDay != null) 'dueDay': dueDay,
      if (depositHeld != null) 'depositHeld': depositHeld,
      if (advanceHeld != null) 'advanceHeld': advanceHeld,
      if (graceDays != null) 'graceDays': graceDays,
      if (acceptedMethods != null) 'acceptedMethods': acceptedMethods,
      if (lateRules != null) 'lateRules': lateRules,
    });
  }

  Future<Invite> regenerateInvite(String tenancyId) async {
    final response = await _dio.post('/tenancies/$tenancyId/invite');
    return Invite.fromJson(response.data as Map<String, dynamic>);
  }

  /// Move out (archive) a tenancy. When [applyHeldFunds] is set, the server
  /// consumes the held deposit and advance against outstanding bills
  /// (oldest first) and returns the settlement summary; otherwise null.
  Future<MoveOutSettlement?> archiveTenancy(
    String tenancyId, {
    String? moveOutNote,
    bool applyHeldFunds = false,
  }) async {
    final response = await _dio.post('/tenancies/$tenancyId/archive', data: {
      if (moveOutNote != null && moveOutNote.isNotEmpty)
        'moveOutNote': moveOutNote,
      if (applyHeldFunds) ...{
        'applyDeposit': true,
        'applyAdvance': true,
      },
    });
    final settlement =
        (response.data as Map<String, dynamic>?)?['settlement'];
    return settlement == null
        ? null
        : MoveOutSettlement.fromJson(settlement as Map<String, dynamic>);
  }

  /// Transfer a tenancy to another room. The server voids/reissues the
  /// affected rent bills prorated by the transfer date and returns a summary
  /// of what was adjusted.
  Future<RoomTransferSummary> transferTenancy(
    String tenancyId, {
    required String roomId,
    required DateTime effectiveDate,
    double? newRent,
  }) async {
    final response = await _dio.post('/tenancies/$tenancyId/transfer', data: {
      'roomId': roomId,
      'effectiveDate': effectiveDate.toIso8601String().substring(0, 10),
      if (newRent != null) 'newRent': newRent,
    });
    return RoomTransferSummary.fromJson(response.data as Map<String, dynamic>);
  }

  Future<TenancyDetail> tenancyDetail(String tenancyId) async {
    final response = await _dio.get('/tenancies/$tenancyId');
    return TenancyDetail.fromJson(response.data as Map<String, dynamic>);
  }

  /// Owner-managed private fields (collected on paper) for a registered tenant.
  Future<void> updateTenantProfile(
    String tenancyId, {
    String? permanentAddress,
    String? idType,
    String? idNumber,
  }) {
    return _dio.patch('/profiles/tenants/$tenancyId', data: {
      'permanentAddress': permanentAddress ?? '',
      'idType': idType ?? '',
      'idNumber': idNumber ?? '',
    });
  }

  Future<List<Guest>> listGuests(String tenancyId) async {
    final response = await _dio.get('/tenancies/$tenancyId/guests');
    return [
      for (final guest in response.data as List)
        Guest.fromJson(guest as Map<String, dynamic>),
    ];
  }

  Future<void> addGuest(
    String tenancyId, {
    required String name,
    double? feeAmount,
    XFile? photo,
  }) async {
    final form = FormData.fromMap({
      'name': name,
      if (feeAmount != null) 'feeAmount': feeAmount,
      if (photo != null)
        'photo': await MultipartFile.fromFile(photo.path, filename: photo.name),
    });
    await _dio.post('/tenancies/$tenancyId/guests', data: form);
  }

  Future<void> updateGuest(
    String guestId, {
    String? name,
    double? feeAmount,
  }) {
    return _dio.patch('/guests/$guestId', data: {
      if (name != null) 'name': name,
      if (feeAmount != null) 'feeAmount': feeAmount,
    });
  }

  Future<void> removeGuest(String guestId) => _dio.delete('/guests/$guestId');
}
