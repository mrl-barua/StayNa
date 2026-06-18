import 'models.dart';

/// A bill as the owner sees it across all their tenancies: the bill itself plus
/// the tenancy/room/house context the owner needs to recognise it. Returned by
/// `GET /bills/owner` (the per-tenant list omits this context — the owner is
/// already inside one tenancy there).
class OwnerBill {
  const OwnerBill({
    required this.bill,
    required this.tenancyId,
    required this.tenantName,
    required this.roomName,
    required this.houseName,
  });

  factory OwnerBill.fromJson(Map<String, dynamic> json) {
    final tenancy = json['tenancy'] as Map<String, dynamic>;
    final room = tenancy['room'] as Map<String, dynamic>;
    return OwnerBill(
      bill: Bill.fromJson(json),
      tenancyId: tenancy['id'] as String,
      tenantName: tenancy['tenantName'] as String,
      roomName: room['name'] as String,
      houseName: (room['house'] as Map<String, dynamic>)['name'] as String,
    );
  }

  final Bill bill;
  final String tenancyId;
  final String tenantName;
  final String roomName;
  final String houseName;
}
