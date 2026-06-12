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

  String get label => switch (this) {
        BillStatus.unpaid => 'Unpaid',
        BillStatus.partial => 'Partial',
        BillStatus.paid => 'Paid',
        BillStatus.overdue => 'Overdue',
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
}

class Bill {
  const Bill({
    required this.id,
    required this.isRent,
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
        isRent: json['type'] == 'RENT',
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
  final bool isRent;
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
