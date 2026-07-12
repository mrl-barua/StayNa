import '../../../core/utils/formats.dart';

/// A recurring charge template (IMPROVEMENTS §7): the owner configures it once
/// ("Electricity", ₱450, due day 5) and the monthly cron issues one EXTRA bill
/// per target tenancy per period. `tenancyId` null means house-wide — it fans
/// out to every ACTIVE tenancy in the house; otherwise it bills just that one.
/// Deactivate-not-delete: `active: false` stops generation but keeps history.
class BillTemplate {
  const BillTemplate({
    required this.id,
    required this.houseId,
    required this.tenancyId,
    required this.description,
    required this.amount,
    required this.dueDay,
    required this.active,
  });

  factory BillTemplate.fromJson(Map<String, dynamic> json) => BillTemplate(
    id: json['id'] as String,
    houseId: json['houseId'] as String,
    tenancyId: json['tenancyId'] as String?,
    description: json['description'] as String,
    amount: parseDecimal(json['amount']),
    dueDay: json['dueDay'] as int,
    active: json['active'] as bool? ?? true,
  );

  final String id;
  final String houseId;
  final String? tenancyId;
  final String description;
  final double amount;
  final int dueDay;
  final bool active;

  bool get isHouseWide => tenancyId == null;
}

/// A house's ACTIVE tenancy, as offered by the create/edit form's scope
/// picker. Deliberately thin (id + display name) — the full [Tenancy] model
/// lives in the rooms feature and carries fields this screen never needs.
class HouseTenancyOption {
  const HouseTenancyOption({
    required this.id,
    required this.tenantName,
    required this.roomName,
  });

  factory HouseTenancyOption.fromJson(Map<String, dynamic> json) {
    final room = json['room'] as Map<String, dynamic>?;
    return HouseTenancyOption(
      id: json['id'] as String,
      tenantName: json['tenantName'] as String,
      roomName: room?['name'] as String? ?? '',
    );
  }

  final String id;
  final String tenantName;
  final String roomName;

  String get label => roomName.isEmpty ? tenantName : '$tenantName · $roomName';
}
