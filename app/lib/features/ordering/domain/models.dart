import '../../../core/utils/formats.dart';

/// Order lifecycle. Mirrors the backend `OrderStatus` enum.
enum OrderStatus {
  pending,
  confirmed,
  fulfilled,
  declined,
  cancelled;

  static OrderStatus fromApi(String value) => switch (value) {
        'CONFIRMED' => OrderStatus.confirmed,
        'FULFILLED' => OrderStatus.fulfilled,
        'DECLINED' => OrderStatus.declined,
        'CANCELLED' => OrderStatus.cancelled,
        _ => OrderStatus.pending,
      };

  String get api => switch (this) {
        OrderStatus.pending => 'PENDING',
        OrderStatus.confirmed => 'CONFIRMED',
        OrderStatus.fulfilled => 'FULFILLED',
        OrderStatus.declined => 'DECLINED',
        OrderStatus.cancelled => 'CANCELLED',
      };

  String get label => switch (this) {
        OrderStatus.pending => 'Pending',
        OrderStatus.confirmed => 'Confirmed',
        OrderStatus.fulfilled => 'Delivered',
        OrderStatus.declined => 'Declined',
        OrderStatus.cancelled => 'Cancelled',
      };

  /// Terminal states cannot be acted on further.
  bool get isTerminal =>
      this == OrderStatus.fulfilled ||
      this == OrderStatus.declined ||
      this == OrderStatus.cancelled;
}

/// A sellable item in a house's ordering catalog.
class CatalogItem {
  const CatalogItem({
    required this.id,
    required this.houseId,
    required this.name,
    required this.price,
    required this.available,
    this.category,
  });

  factory CatalogItem.fromJson(Map<String, dynamic> json) => CatalogItem(
        id: json['id'] as String,
        houseId: json['houseId'] as String,
        name: json['name'] as String,
        price: parseDecimal(json['price']),
        category: json['category'] as String?,
        available: json['available'] as bool? ?? true,
      );

  final String id;
  final String houseId;
  final String name;
  final double price;
  final String? category;
  final bool available;

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is CatalogItem && other.id == id);

  @override
  int get hashCode => id.hashCode;
}

/// One line of an order — name + unit price are snapshots taken at order time.
class OrderLine {
  const OrderLine({
    required this.id,
    required this.nameSnapshot,
    required this.unitPriceSnapshot,
    required this.quantity,
    required this.lineTotal,
    this.catalogItemId,
  });

  factory OrderLine.fromJson(Map<String, dynamic> json) => OrderLine(
        id: json['id'] as String,
        catalogItemId: json['catalogItemId'] as String?,
        nameSnapshot: json['nameSnapshot'] as String,
        unitPriceSnapshot: parseDecimal(json['unitPriceSnapshot']),
        quantity: json['quantity'] as int,
        lineTotal: parseDecimal(json['lineTotal']),
      );

  final String id;
  final String? catalogItemId;
  final String nameSnapshot;
  final double unitPriceSnapshot;
  final int quantity;
  final double lineTotal;
}

/// A tenant's order, with its line snapshots and (once confirmed) linked bill.
class Order {
  const Order({
    required this.id,
    required this.tenancyId,
    required this.status,
    required this.createdAt,
    required this.lines,
    this.note,
    this.declineReason,
    this.linkedBillId,
  });

  factory Order.fromJson(Map<String, dynamic> json) {
    final bill = json['bill'] as Map<String, dynamic>?;
    return Order(
      id: json['id'] as String,
      tenancyId: json['tenancyId'] as String,
      status: OrderStatus.fromApi(json['status'] as String),
      note: json['note'] as String?,
      declineReason: json['declineReason'] as String?,
      // Prefer the included relation id; fall back to the scalar billId.
      linkedBillId: bill?['id'] as String? ?? json['billId'] as String?,
      createdAt: DateTime.parse(json['createdAt'] as String),
      lines: [
        for (final l in (json['lines'] as List? ?? []))
          OrderLine.fromJson(l as Map<String, dynamic>),
      ],
    );
  }

  final String id;
  final String tenancyId;
  final OrderStatus status;
  final String? note;
  final String? declineReason;
  final String? linkedBillId;
  final DateTime createdAt;
  final List<OrderLine> lines;

  double get total =>
      lines.fold(0, (sum, l) => sum + l.lineTotal);
  int get itemCount => lines.fold(0, (sum, l) => sum + l.quantity);
}
