import '../../../core/utils/formats.dart';

class BucketTotals {
  const BucketTotals({
    required this.b1_30,
    required this.b31_60,
    required this.b61_90,
    required this.b90,
  });

  factory BucketTotals.fromJson(Map<String, dynamic> json) => BucketTotals(
        b1_30: parseDecimal(json['b1_30']),
        b31_60: parseDecimal(json['b31_60']),
        b61_90: parseDecimal(json['b61_90']),
        b90: parseDecimal(json['b90']),
      );

  final double b1_30;
  final double b31_60;
  final double b61_90;
  final double b90;
}

class _Totals {
  static ({BucketTotals byBucket, double total}) parse(Map<String, dynamic> j) =>
      (
        byBucket: BucketTotals.fromJson(j['byBucket'] as Map<String, dynamic>),
        total: parseDecimal(j['total']),
      );
}

class ArrearsBill {
  const ArrearsBill({
    required this.billId,
    required this.type,
    required this.dueDate,
    required this.daysPastDue,
    required this.bucket,
    required this.remaining,
  });

  factory ArrearsBill.fromJson(Map<String, dynamic> json) => ArrearsBill(
        billId: json['billId'] as String,
        type: json['type'] as String,
        dueDate: DateTime.parse(json['dueDate'] as String),
        daysPastDue: json['daysPastDue'] as int,
        bucket: json['bucket'] as String,
        remaining: parseDecimal(json['remaining']),
      );

  final String billId;
  final String type;
  final DateTime dueDate;
  final int daysPastDue;
  final String bucket;
  final double remaining;
}

class ArrearsTenant {
  const ArrearsTenant({
    required this.tenancyId,
    required this.movedOut,
    required this.byBucket,
    required this.total,
    required this.bills,
    this.tenantName,
  });

  factory ArrearsTenant.fromJson(Map<String, dynamic> json) {
    final t = _Totals.parse(json['totals'] as Map<String, dynamic>);
    return ArrearsTenant(
      tenancyId: json['tenancyId'] as String,
      tenantName: json['tenantName'] as String?,
      movedOut: json['movedOut'] as bool? ?? false,
      byBucket: t.byBucket,
      total: t.total,
      bills: [
        for (final b in (json['bills'] as List? ?? []))
          ArrearsBill.fromJson(b as Map<String, dynamic>),
      ],
    );
  }

  final String tenancyId;
  final String? tenantName;
  final bool movedOut;
  final BucketTotals byBucket;
  final double total;
  final List<ArrearsBill> bills;
}

class ArrearsHouse {
  const ArrearsHouse({
    required this.houseId,
    required this.houseName,
    required this.byBucket,
    required this.total,
    required this.tenants,
  });

  factory ArrearsHouse.fromJson(Map<String, dynamic> json) {
    final t = _Totals.parse(json['totals'] as Map<String, dynamic>);
    return ArrearsHouse(
      houseId: json['houseId'] as String,
      houseName: json['houseName'] as String,
      byBucket: t.byBucket,
      total: t.total,
      tenants: [
        for (final x in (json['tenants'] as List? ?? []))
          ArrearsTenant.fromJson(x as Map<String, dynamic>),
      ],
    );
  }

  final String houseId;
  final String houseName;
  final BucketTotals byBucket;
  final double total;
  final List<ArrearsTenant> tenants;
}

class ArrearsReport {
  const ArrearsReport({
    required this.byBucket,
    required this.total,
    required this.houses,
  });

  factory ArrearsReport.fromJson(Map<String, dynamic> json) {
    final t = _Totals.parse(json['totals'] as Map<String, dynamic>);
    return ArrearsReport(
      byBucket: t.byBucket,
      total: t.total,
      houses: [
        for (final h in (json['houses'] as List? ?? []))
          ArrearsHouse.fromJson(h as Map<String, dynamic>),
      ],
    );
  }

  final BucketTotals byBucket;
  final double total;
  final List<ArrearsHouse> houses;

  bool get isEmpty => houses.isEmpty;
}

/// One month of the revenue report's overall trend (all houses, or just the
/// filtered one).
class RevenueMonth {
  const RevenueMonth({
    required this.month,
    required this.revenue,
    required this.occupancyRate,
  });

  factory RevenueMonth.fromJson(Map<String, dynamic> json) => RevenueMonth(
        month: json['month'] as String,
        revenue: parseDecimal(json['revenue']),
        occupancyRate: (json['occupancyRate'] as num?)?.toDouble() ?? 0,
      );

  /// YYYY-MM.
  final String month;
  final double revenue;

  /// 0..1.
  final double occupancyRate;
}

class RevenueHouseMonth {
  const RevenueHouseMonth({required this.month, required this.revenue});

  factory RevenueHouseMonth.fromJson(Map<String, dynamic> json) =>
      RevenueHouseMonth(
        month: json['month'] as String,
        revenue: parseDecimal(json['revenue']),
      );

  /// YYYY-MM.
  final String month;
  final double revenue;
}

class RevenueHouseBreakdown {
  const RevenueHouseBreakdown({
    required this.houseId,
    required this.houseName,
    required this.months,
    required this.total,
  });

  factory RevenueHouseBreakdown.fromJson(Map<String, dynamic> json) =>
      RevenueHouseBreakdown(
        houseId: json['houseId'] as String,
        houseName: json['houseName'] as String,
        months: [
          for (final m in (json['months'] as List? ?? []))
            RevenueHouseMonth.fromJson(m as Map<String, dynamic>),
        ],
        total: parseDecimal(json['total']),
      );

  final String houseId;
  final String houseName;
  final List<RevenueHouseMonth> months;
  final double total;
}

class RevenueReport {
  const RevenueReport({
    required this.periodFrom,
    required this.periodTo,
    required this.houseId,
    required this.months,
    required this.totalRevenue,
    required this.houses,
  });

  factory RevenueReport.fromJson(Map<String, dynamic> json) {
    final period = json['period'] as Map<String, dynamic>;
    final totals = json['totals'] as Map<String, dynamic>;
    return RevenueReport(
      periodFrom: DateTime.parse(period['from'] as String),
      periodTo: DateTime.parse(period['to'] as String),
      houseId: json['houseId'] as String?,
      months: [
        for (final m in (json['months'] as List? ?? []))
          RevenueMonth.fromJson(m as Map<String, dynamic>),
      ],
      totalRevenue: parseDecimal(totals['revenue']),
      // Omitted by the server when `houseId` was requested (redundant with a
      // single house already selected).
      houses: [
        for (final h in (json['houses'] as List? ?? []))
          RevenueHouseBreakdown.fromJson(h as Map<String, dynamic>),
      ],
    );
  }

  final DateTime periodFrom;
  final DateTime periodTo;
  final String? houseId;
  final List<RevenueMonth> months;
  final double totalRevenue;
  final List<RevenueHouseBreakdown> houses;

  bool get isEmpty => months.every((m) => m.revenue == 0);
}
