import '../../../core/utils/formats.dart';

/// One month of collected revenue for the trend chart.
class RevenuePoint {
  const RevenuePoint({required this.month, required this.collected});

  factory RevenuePoint.fromJson(Map<String, dynamic> json) => RevenuePoint(
        month: json['month'] as String,
        collected: parseDecimal(json['collected']),
      );

  /// `YYYY-MM`.
  final String month;
  final double collected;
}

/// A count paired with a peso total (pending payments, overdue bills).
class MoneyCount {
  const MoneyCount({required this.count, required this.total});

  factory MoneyCount.fromJson(Map<String, dynamic> json) => MoneyCount(
        count: (json['count'] ?? 0) as int,
        total: parseDecimal(json['total']),
      );

  final int count;
  final double total;
}

class Occupancy {
  const Occupancy({
    required this.occupied,
    required this.capacity,
    required this.rate,
  });

  factory Occupancy.fromJson(Map<String, dynamic> json) => Occupancy(
        occupied: (json['occupied'] ?? 0) as int,
        capacity: (json['capacity'] ?? 0) as int,
        rate: (json['rate'] as num?)?.toDouble() ?? 0,
      );

  final int occupied;
  final int capacity;

  /// 0..1.
  final double rate;
}

/// Owner-wide at-a-glance metrics powering the Pro dashboard.
class DashboardSummary {
  const DashboardSummary({
    required this.collectedThisMonth,
    required this.outstanding,
    required this.revenueSeries,
    required this.pendingPayments,
    required this.overdueBills,
    required this.occupancy,
    required this.activeTenants,
    required this.openTickets,
  });

  factory DashboardSummary.fromJson(Map<String, dynamic> json) {
    final revenue = json['revenue'] as Map<String, dynamic>;
    return DashboardSummary(
      collectedThisMonth: parseDecimal(revenue['collectedThisMonth']),
      outstanding: parseDecimal(revenue['outstanding']),
      revenueSeries: [
        for (final p in (revenue['series'] as List? ?? []))
          RevenuePoint.fromJson(p as Map<String, dynamic>),
      ],
      pendingPayments:
          MoneyCount.fromJson(json['pendingPayments'] as Map<String, dynamic>),
      overdueBills:
          MoneyCount.fromJson(json['overdueBills'] as Map<String, dynamic>),
      occupancy: Occupancy.fromJson(json['occupancy'] as Map<String, dynamic>),
      activeTenants:
          ((json['tenants'] as Map<String, dynamic>?)?['active'] ?? 0) as int,
      openTickets:
          ((json['tickets'] as Map<String, dynamic>?)?['open'] ?? 0) as int,
    );
  }

  final double collectedThisMonth;
  final double outstanding;
  final List<RevenuePoint> revenueSeries;
  final MoneyCount pendingPayments;
  final MoneyCount overdueBills;
  final Occupancy occupancy;
  final int activeTenants;
  final int openTickets;

  /// Whether anything needs the owner's attention right now.
  bool get hasAttentionItems =>
      pendingPayments.count > 0 || overdueBills.count > 0 || openTickets > 0;
}
