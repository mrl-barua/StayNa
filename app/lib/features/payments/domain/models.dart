import '../../../core/utils/formats.dart';
import '../../bills/domain/models.dart';

/// A payment submission as the owner reviews it, with its bill and tenant.
class PaymentReview {
  const PaymentReview({
    required this.id,
    required this.amount,
    required this.status,
    required this.proofPath,
    required this.createdAt,
    required this.billId,
    required this.billDescription,
    required this.billAmount,
    required this.billDueDate,
    required this.tenantName,
    required this.roomName,
    required this.houseName,
    this.rejectReason,
    this.decidedAt,
  });

  factory PaymentReview.fromJson(Map<String, dynamic> json) {
    final bill = json['bill'] as Map<String, dynamic>;
    final tenancy = bill['tenancy'] as Map<String, dynamic>;
    final room = tenancy['room'] as Map<String, dynamic>;
    return PaymentReview(
      id: json['id'] as String,
      amount: parseDecimal(json['amount']),
      status: PaymentStatus.fromApi(json['status'] as String),
      proofPath: json['proofPath'] as String,
      createdAt: DateTime.parse(json['createdAt'] as String),
      billId: bill['id'] as String,
      billDescription: bill['description'] as String,
      billAmount: parseDecimal(bill['amount']),
      billDueDate: DateTime.parse(bill['dueDate'] as String),
      tenantName: tenancy['tenantName'] as String,
      roomName: room['name'] as String,
      houseName: (room['house'] as Map<String, dynamic>)['name'] as String,
      rejectReason: json['rejectReason'] as String?,
      decidedAt: json['decidedAt'] == null
          ? null
          : DateTime.parse(json['decidedAt'] as String),
    );
  }

  final String id;
  final double amount;
  final PaymentStatus status;
  final String proofPath;
  final DateTime createdAt;
  final String billId;
  final String billDescription;
  final double billAmount;
  final DateTime billDueDate;
  final String tenantName;
  final String roomName;
  final String houseName;
  final String? rejectReason;
  final DateTime? decidedAt;

  bool get isPending => status == PaymentStatus.pending;

  /// Written by the server at move-out when held deposit/advance is applied
  /// to the bill — there is no proof photo behind this path.
  bool get isDepositSettlement => proofPath == 'deposit-settlement';
}

/// One cursor-paginated page of payment reviews. [nextCursor] is the opaque
/// token to pass back as `?cursor=…`; a null value means this is the last page.
class PaymentPage {
  const PaymentPage({required this.items, this.nextCursor});

  factory PaymentPage.fromJson(Map<String, dynamic> json) => PaymentPage(
        items: [
          for (final payment in (json['items'] as List? ?? []))
            PaymentReview.fromJson(payment as Map<String, dynamic>),
        ],
        nextCursor: json['nextCursor'] as String?,
      );

  final List<PaymentReview> items;
  final String? nextCursor;

  bool get hasMore => nextCursor != null;
}
