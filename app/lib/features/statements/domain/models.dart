import 'package:intl/intl.dart';

/// One ledger row in a Statement of Account. Money fields are kept as the
/// fixed 2-dp strings the backend sends; format with ₱ only at display time.
class StatementEntry {
  const StatementEntry({
    required this.date,
    required this.description,
    required this.charge,
    required this.payment,
    required this.balance,
  });

  factory StatementEntry.fromJson(Map<String, dynamic> json) => StatementEntry(
        date: DateTime.parse(json['date'] as String),
        description: json['description'] as String,
        charge: json['charge'] as String?,
        payment: json['payment'] as String?,
        balance: json['balance'] as String,
      );

  /// Calendar date of the row (charge dueDate or payment decidedAt).
  final DateTime date;
  final String description;

  /// 2-dp string, or null when this row isn't a charge.
  final String? charge;

  /// 2-dp string, or null when this row isn't a payment.
  final String? payment;

  /// Running balance owed after this row, 2-dp string.
  final String balance;
}

/// Informational memos — never part of the running balance.
class StatementMemos {
  const StatementMemos({
    required this.depositHeld,
    required this.advanceHeld,
    required this.pendingCount,
    required this.pendingTotal,
  });

  factory StatementMemos.fromJson(Map<String, dynamic> json) {
    final pending = json['pending'] as Map<String, dynamic>;
    return StatementMemos(
      depositHeld: json['depositHeld'] as String,
      advanceHeld: json['advanceHeld'] as String,
      pendingCount: (pending['count'] ?? 0) as int,
      pendingTotal: pending['total'] as String,
    );
  }

  final String depositHeld;
  final String advanceHeld;
  final int pendingCount;
  final String pendingTotal;
}

/// A tenancy's Statement of Account for a [from, to] period, mirroring the
/// backend `StatementData`. All money stays string; format with ₱ for display.
class Statement {
  const Statement({
    required this.houseName,
    required this.houseAddress,
    required this.ownerName,
    required this.tenantName,
    required this.roomName,
    required this.from,
    required this.to,
    required this.openingBalance,
    required this.entries,
    required this.totalCharges,
    required this.totalPayments,
    required this.closingBalance,
    required this.memos,
    required this.generatedAt,
  });

  factory Statement.fromJson(Map<String, dynamic> json) {
    final house = json['house'] as Map<String, dynamic>;
    final period = json['period'] as Map<String, dynamic>;
    final totals = json['totals'] as Map<String, dynamic>;
    return Statement(
      houseName: house['name'] as String,
      houseAddress: house['address'] as String,
      ownerName: json['ownerName'] as String,
      tenantName: json['tenantName'] as String,
      roomName: json['roomName'] as String,
      from: DateTime.parse(period['from'] as String),
      to: DateTime.parse(period['to'] as String),
      openingBalance: json['openingBalance'] as String,
      entries: [
        for (final e in (json['entries'] as List? ?? []))
          StatementEntry.fromJson(e as Map<String, dynamic>),
      ],
      totalCharges: totals['charges'] as String,
      totalPayments: totals['payments'] as String,
      closingBalance: json['closingBalance'] as String,
      memos: StatementMemos.fromJson(json['memos'] as Map<String, dynamic>),
      generatedAt: DateTime.parse(json['generatedAt'] as String),
    );
  }

  final String houseName;
  final String houseAddress;
  final String ownerName;
  final String tenantName;
  final String roomName;
  final DateTime from;
  final DateTime to;
  final String openingBalance;
  final List<StatementEntry> entries;
  final String totalCharges;
  final String totalPayments;
  final String closingBalance;
  final StatementMemos memos;
  final DateTime generatedAt;
}

/// A formal ledger shows consistent centavos, unlike the app-wide loose
/// peso format — so 8000.50 reads "₱8,000.50", not "₱8,000.5".
final _money2dp = NumberFormat('#,##0.00');

/// Format a 2-dp money string ("8000.00") for display as "₱8,000.00".
String formatMoneyString(String value) => '₱${_money2dp.format(double.parse(value))}';
