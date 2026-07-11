import '../../../core/utils/formats.dart';

class House {
  const House({
    required this.id,
    required this.name,
    required this.address,
    required this.roomCount,
    required this.totalCapacity,
    required this.occupiedSlots,
    this.orderingEnabled = false,
    this.archivedAt,
  });

  factory House.fromJson(Map<String, dynamic> json) => House(
        id: json['id'] as String,
        name: json['name'] as String,
        address: json['address'] as String,
        roomCount: (json['roomCount'] ?? 0) as int,
        totalCapacity: (json['totalCapacity'] ?? 0) as int,
        occupiedSlots: (json['occupiedSlots'] ?? 0) as int,
        orderingEnabled: (json['orderingEnabled'] ?? false) as bool,
        // Tolerant read: older backends omit the key entirely; absent or
        // explicit null both mean "not archived" (same convention as
        // AuthUser.mustChangePassword).
        archivedAt: json['archivedAt'] == null
            ? null
            : DateTime.parse(json['archivedAt'] as String),
      );

  final String id;
  final String name;
  final String address;
  final int roomCount;
  final int totalCapacity;
  final int occupiedSlots;
  final bool orderingEnabled;
  final DateTime? archivedAt;

  bool get isArchived => archivedAt != null;
}

class RoomSummary {
  const RoomSummary({
    required this.id,
    required this.houseId,
    required this.name,
    required this.capacity,
    required this.monthlyRate,
    required this.occupied,
    this.notes,
  });

  factory RoomSummary.fromJson(Map<String, dynamic> json) => RoomSummary(
        id: json['id'] as String,
        houseId: json['houseId'] as String,
        name: json['name'] as String,
        capacity: json['capacity'] as int,
        monthlyRate: parseDecimal(json['monthlyRate']),
        occupied: (json['occupied'] ?? 0) as int,
        notes: json['notes'] as String?,
      );

  final String id;
  final String houseId;
  final String name;
  final int capacity;
  final double monthlyRate;
  final int occupied;
  final String? notes;

  int get freeSlots => capacity - occupied;
  bool get isFull => freeSlots <= 0;
}

class RoomItem {
  const RoomItem({
    required this.id,
    required this.name,
    required this.quantity,
    this.conditionNote,
  });

  factory RoomItem.fromJson(Map<String, dynamic> json) => RoomItem(
        id: json['id'] as String,
        name: json['name'] as String,
        quantity: json['quantity'] as int,
        conditionNote: json['conditionNote'] as String?,
      );

  final String id;
  final String name;
  final int quantity;
  final String? conditionNote;
}

class Invite {
  const Invite({required this.code, required this.expiresAt});

  factory Invite.fromJson(Map<String, dynamic> json) => Invite(
        code: json['code'] as String,
        expiresAt: DateTime.parse(json['expiresAt'] as String),
      );

  final String code;
  final DateTime expiresAt;

  bool get isExpired => expiresAt.isBefore(DateTime.now());
}

enum TenancyStatus {
  invited,
  active,
  archived;

  static TenancyStatus fromApi(String value) => switch (value) {
        'INVITED' => TenancyStatus.invited,
        'ACTIVE' => TenancyStatus.active,
        _ => TenancyStatus.archived,
      };
}

class Tenancy {
  const Tenancy({
    required this.id,
    required this.roomId,
    required this.tenantName,
    required this.monthlyRent,
    required this.dueDay,
    required this.moveIn,
    required this.depositHeld,
    required this.advanceHeld,
    required this.status,
    this.graceDays = 0,
    this.acceptedMethods,
    this.lateRules,
    this.userEmail,
    this.activeInvite,
  });

  factory Tenancy.fromJson(Map<String, dynamic> json) => Tenancy(
        id: json['id'] as String,
        roomId: json['roomId'] as String,
        tenantName: json['tenantName'] as String,
        monthlyRent: parseDecimal(json['monthlyRent']),
        dueDay: json['dueDay'] as int,
        moveIn: DateTime.parse(json['moveIn'] as String),
        depositHeld: parseDecimal(json['depositHeld'] ?? 0),
        advanceHeld: parseDecimal(json['advanceHeld'] ?? 0),
        status: TenancyStatus.fromApi(json['status'] as String),
        graceDays: json['graceDays'] as int? ?? 0,
        acceptedMethods: json['acceptedMethods'] as String?,
        lateRules: json['lateRules'] as String?,
        userEmail: (json['user'] as Map<String, dynamic>?)?['email'] as String?,
        activeInvite: json['activeInvite'] == null
            ? null
            : Invite.fromJson(json['activeInvite'] as Map<String, dynamic>),
      );

  final String id;
  final String roomId;
  final String tenantName;
  final double monthlyRent;
  final int dueDay;
  final DateTime moveIn;
  final double depositHeld;
  final double advanceHeld;
  final TenancyStatus status;

  /// Payment terms (IMPROVEMENTS §7): days after the due date before an
  /// unpaid bill counts as overdue. 0 = no grace.
  final int graceDays;

  /// Free-text accepted payment methods agreed with the tenant, if set.
  final String? acceptedMethods;

  /// Free-text late-payment rules agreed with the tenant, if set.
  final String? lateRules;
  final String? userEmail;
  final Invite? activeInvite;
}

/// Result of applying held deposit/advance at move-out: what landed on bills
/// and what the owner still owes the tenant back. Amounts arrive as fixed
/// two-decimal strings from the server.
class MoveOutSettlement {
  const MoveOutSettlement({
    required this.appliedTotal,
    required this.refundDue,
  });

  factory MoveOutSettlement.fromJson(Map<String, dynamic> json) =>
      MoveOutSettlement(
        appliedTotal: parseDecimal(json['appliedTotal'] ?? 0),
        refundDue: parseDecimal(json['refundDue'] ?? 0),
      );

  final double appliedTotal;
  final double refundDue;
}

class RoomDetail {
  const RoomDetail({
    required this.room,
    required this.houseName,
    required this.items,
    required this.tenancies,
  });

  factory RoomDetail.fromJson(Map<String, dynamic> json) => RoomDetail(
        room: RoomSummary.fromJson(json),
        houseName:
            (json['house'] as Map<String, dynamic>?)?['name'] as String? ?? '',
        items: [
          for (final item in (json['items'] as List? ?? []))
            RoomItem.fromJson(item as Map<String, dynamic>),
        ],
        tenancies: [
          for (final t in (json['tenancies'] as List? ?? []))
            Tenancy.fromJson(t as Map<String, dynamic>),
        ],
      );

  final RoomSummary room;
  final String houseName;
  final List<RoomItem> items;
  final List<Tenancy> tenancies;
}

/// A house together with its rooms, for the grouped Rooms tab.
class HouseWithRooms {
  const HouseWithRooms({required this.house, required this.rooms});

  final House house;
  final List<RoomSummary> rooms;
}

/// A guest sharing a tenant's room. The fee is snapshotted at add-time.
class Guest {
  const Guest({
    required this.id,
    required this.name,
    required this.feeAmount,
    this.photoPath,
  });

  factory Guest.fromJson(Map<String, dynamic> json) => Guest(
        id: json['id'] as String,
        name: json['name'] as String,
        feeAmount: parseDecimal(json['feeAmount'] ?? 0),
        photoPath: json['photoPath'] as String?,
      );

  final String id;
  final String name;
  final double feeAmount;
  final String? photoPath;
}

/// One bill issued by a room transfer (close-out / prorated / adjustment).
class TransferBill {
  const TransferBill({required this.description, required this.amount});

  factory TransferBill.fromJson(Map<String, dynamic> json) => TransferBill(
        description: json['description'] as String? ?? '',
        amount: parseDecimal(json['amount'] ?? 0),
      );

  final String description;
  final double amount;
}

/// Result of POST /tenancies/:id/transfer — what moved and how billing was
/// adjusted (voided + created bills, plus human-readable notes for edge cases
/// like an already-paid period).
class RoomTransferSummary {
  const RoomTransferSummary({
    required this.fromRoomName,
    required this.toRoomName,
    required this.voidedCount,
    required this.createdBills,
    required this.notes,
  });

  factory RoomTransferSummary.fromJson(Map<String, dynamic> json) =>
      RoomTransferSummary(
        fromRoomName:
            (json['fromRoom'] as Map<String, dynamic>?)?['name'] as String? ??
                '',
        toRoomName:
            (json['toRoom'] as Map<String, dynamic>?)?['name'] as String? ??
                '',
        voidedCount: (json['voidedBills'] as List? ?? []).length,
        createdBills: [
          for (final bill in (json['createdBills'] as List? ?? []))
            TransferBill.fromJson(bill as Map<String, dynamic>),
        ],
        notes: [
          for (final note in (json['notes'] as List? ?? [])) note as String,
        ],
      );

  final String fromRoomName;
  final String toRoomName;
  final int voidedCount;
  final List<TransferBill> createdBills;
  final List<String> notes;
}

/// Full tenancy detail from GET /tenancies/:id — adds the registered user's
/// contact info and the owner-managed private fields (address, ID).
class TenancyDetail {
  const TenancyDetail({
    required this.tenancy,
    required this.roomName,
    required this.houseName,
    this.userId,
    this.userPhone,
    this.avatarPath,
    this.permanentAddress,
    this.idType,
    this.idNumber,
  });

  factory TenancyDetail.fromJson(Map<String, dynamic> json) {
    final user = json['user'] as Map<String, dynamic>?;
    final room = json['room'] as Map<String, dynamic>?;
    return TenancyDetail(
      tenancy: Tenancy.fromJson(json),
      roomName: room?['name'] as String? ?? '',
      houseName: (room?['house'] as Map<String, dynamic>?)?['name'] as String? ??
          '',
      userId: user?['id'] as String?,
      userPhone: user?['phone'] as String?,
      avatarPath: user?['avatarPath'] as String?,
      permanentAddress: user?['permanentAddress'] as String?,
      idType: user?['idType'] as String?,
      idNumber: user?['idNumber'] as String?,
    );
  }

  final Tenancy tenancy;
  final String roomName;
  final String houseName;
  final String? userId;
  final String? userPhone;
  final String? avatarPath;
  final String? permanentAddress;
  final String? idType;
  final String? idNumber;

  bool get isRegistered => userId != null;
}
