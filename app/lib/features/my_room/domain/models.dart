import '../../../core/utils/formats.dart';
import '../../branding/domain/brand.dart';
import '../../rooms/domain/models.dart' show RoomItem;

/// The tenant's own tenancy + room, from GET /tenancies/me.
class MyRoom {
  const MyRoom({
    required this.id,
    required this.monthlyRent,
    required this.dueDay,
    required this.moveIn,
    required this.depositHeld,
    required this.advanceHeld,
    required this.roomName,
    required this.houseName,
    required this.houseAddress,
    required this.capacity,
    required this.occupied,
    required this.items,
    required this.orderingEnabled,
    this.graceDays = 0,
    this.acceptedMethods,
    this.lateRules,
    this.notes,
    this.brand,
  });

  factory MyRoom.fromJson(Map<String, dynamic> json) {
    final room = json['room'] as Map<String, dynamic>;
    return MyRoom(
      id: json['id'] as String,
      monthlyRent: parseDecimal(json['monthlyRent']),
      dueDay: json['dueDay'] as int,
      moveIn: DateTime.parse(json['moveIn'] as String),
      depositHeld: parseDecimal(json['depositHeld'] ?? 0),
      advanceHeld: parseDecimal(json['advanceHeld'] ?? 0),
      roomName: room['name'] as String,
      houseName: room['houseName'] as String? ?? '',
      houseAddress: room['houseAddress'] as String? ?? '',
      capacity: room['capacity'] as int,
      occupied: (room['occupied'] ?? 0) as int,
      notes: room['notes'] as String?,
      items: [
        for (final item in (room['items'] as List? ?? []))
          RoomItem.fromJson(item as Map<String, dynamic>),
      ],
      orderingEnabled: room['orderingEnabled'] as bool? ?? false,
      graceDays: json['graceDays'] as int? ?? 0,
      acceptedMethods: json['acceptedMethods'] as String?,
      lateRules: json['lateRules'] as String?,
      brand: json['branding'] == null
          ? null
          : Brand.fromJson(json['branding'] as Map<String, dynamic>),
    );
  }

  final String id;
  final double monthlyRent;
  final int dueDay;
  final DateTime moveIn;
  final double depositHeld;
  final double advanceHeld;
  final String roomName;
  final String houseName;
  final String houseAddress;
  final int capacity;
  final int occupied;
  final String? notes;
  final List<RoomItem> items;

  /// Payment terms (IMPROVEMENTS §7): days after the due date before an
  /// unpaid bill counts as overdue. 0 = no grace.
  final int graceDays;

  /// Free-text accepted payment methods agreed with the owner, if set.
  final String? acceptedMethods;

  /// Free-text late-payment rules agreed with the owner, if set.
  final String? lateRules;

  /// Whether the house has ordering (food & supplies) enabled for tenants.
  final bool orderingEnabled;

  /// The landlord's app brand, propagated via tenancies/me. Null if absent.
  final Brand? brand;
}

/// A room with free slots, as shown to tenants (availability + price only).
class Vacancy {
  const Vacancy({
    required this.name,
    required this.houseName,
    required this.capacity,
    required this.freeSlots,
    required this.monthlyRate,
  });

  factory Vacancy.fromJson(Map<String, dynamic> json) => Vacancy(
        name: json['name'] as String,
        houseName: json['houseName'] as String? ?? '',
        capacity: json['capacity'] as int,
        freeSlots: json['freeSlots'] as int,
        monthlyRate: parseDecimal(json['monthlyRate']),
      );

  final String name;
  final String houseName;
  final int capacity;
  final int freeSlots;
  final double monthlyRate;
}
