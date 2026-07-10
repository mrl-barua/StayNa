import '../../../core/utils/formats.dart';

/// Derived on the server from the approved payment total (never stored).
enum BillStatus {
  unpaid,
  partial,
  paid,
  overdue;

  static BillStatus fromApi(String value) => switch (value) {
        'PAID' => BillStatus.paid,
        'PARTIAL' => BillStatus.partial,
        'OVERDUE' => BillStatus.overdue,
        _ => BillStatus.unpaid,
      };

  /// Server value for the `?status=` filter on the owner-wide bills endpoint.
  String get api => switch (this) {
        BillStatus.unpaid => 'UNPAID',
        BillStatus.partial => 'PARTIAL',
        BillStatus.paid => 'PAID',
        BillStatus.overdue => 'OVERDUE',
      };

  String get label => switch (this) {
        BillStatus.unpaid => 'Unpaid',
        BillStatus.partial => 'Partial',
        BillStatus.paid => 'Paid',
        BillStatus.overdue => 'Overdue',
      };
}

/// Bill category. GUEST bills carry the recurring per-guest fee (description
/// enumerates the guests), shown to tenants distinctly from rent/other charges.
/// ORDER bills are generated when an order is confirmed.
enum BillType {
  rent,
  guest,
  extra,
  order;

  static BillType fromApi(String value) => switch (value) {
        'RENT' => BillType.rent,
        'GUEST' => BillType.guest,
        'ORDER' => BillType.order,
        _ => BillType.extra,
      };

  /// Detail "Type" row.
  String get label => switch (this) {
        BillType.rent => 'Monthly rent',
        BillType.guest => 'Guest fee',
        BillType.extra => 'Other charge',
        BillType.order => 'Order',
      };

  /// Card / header subtitle.
  String get subtitle => switch (this) {
        BillType.rent => 'Rent bill',
        BillType.guest => 'Guest fee',
        BillType.extra => 'One-time bill',
        BillType.order => 'Order bill',
      };
}

enum PaymentStatus {
  pending,
  accepted,
  rejected;

  static PaymentStatus fromApi(String value) => switch (value) {
        'ACCEPTED' => PaymentStatus.accepted,
        'REJECTED' => PaymentStatus.rejected,
        _ => PaymentStatus.pending,
      };

  String get api => name.toUpperCase();

  String get label => switch (this) {
        PaymentStatus.pending => 'Pending',
        PaymentStatus.accepted => 'Accepted',
        PaymentStatus.rejected => 'Rejected',
      };
}

class PaymentSubmission {
  const PaymentSubmission({
    required this.id,
    required this.amount,
    required this.proofPath,
    required this.status,
    required this.createdAt,
    this.rejectReason,
    this.decidedAt,
  });

  factory PaymentSubmission.fromJson(Map<String, dynamic> json) =>
      PaymentSubmission(
        id: json['id'] as String,
        amount: parseDecimal(json['amount']),
        proofPath: json['proofPath'] as String,
        status: PaymentStatus.fromApi(json['status'] as String),
        createdAt: DateTime.parse(json['createdAt'] as String),
        rejectReason: json['rejectReason'] as String?,
        decidedAt: json['decidedAt'] == null
            ? null
            : DateTime.parse(json['decidedAt'] as String),
      );

  final String id;
  final double amount;
  final String proofPath;
  final PaymentStatus status;
  final DateTime createdAt;
  final String? rejectReason;
  final DateTime? decidedAt;

  /// Written by the server at move-out when the held deposit/advance is
  /// applied to this bill — there is no proof photo to show. Real proofs are
  /// always stored under `proofs/...`.
  bool get isDepositSettlement => proofPath == 'deposit-settlement';
}

class Bill {
  const Bill({
    required this.id,
    required this.type,
    required this.description,
    required this.amount,
    required this.dueDate,
    required this.status,
    required this.approvedTotal,
    required this.pendingTotal,
    required this.payments,
  });

  factory Bill.fromJson(Map<String, dynamic> json) => Bill(
        id: json['id'] as String,
        type: BillType.fromApi(json['type'] as String),
        description: json['description'] as String,
        amount: parseDecimal(json['amount']),
        dueDate: DateTime.parse(json['dueDate'] as String),
        status: BillStatus.fromApi(json['status'] as String),
        approvedTotal: parseDecimal(json['approvedTotal'] ?? 0),
        pendingTotal: parseDecimal(json['pendingTotal'] ?? 0),
        payments: [
          for (final payment in (json['payments'] as List? ?? []))
            PaymentSubmission.fromJson(payment as Map<String, dynamic>),
        ],
      );

  final String id;
  final BillType type;
  final String description;
  final double amount;
  final DateTime dueDate;
  final BillStatus status;
  final double approvedTotal;
  final double pendingTotal;
  final List<PaymentSubmission> payments;

  double get remaining =>
      (amount - approvedTotal).clamp(0, double.infinity).toDouble();
  bool get isSettled => status == BillStatus.paid;
}
