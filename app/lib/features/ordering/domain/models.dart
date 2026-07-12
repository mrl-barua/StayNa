import '../../../core/utils/formats.dart';

/// Order lifecycle. Mirrors the backend `OrderStatus` enum.
enum OrderStatus {
  pending,
  confirmed,
  fulfilled,
  declined,
  cancelled,
  refunded;

  static OrderStatus fromApi(String value) => switch (value) {
        'CONFIRMED' => OrderStatus.confirmed,
        'FULFILLED' => OrderStatus.fulfilled,
        'DECLINED' => OrderStatus.declined,
        'CANCELLED' => OrderStatus.cancelled,
        'REFUNDED' => OrderStatus.refunded,
        _ => OrderStatus.pending,
      };

  String get api => switch (this) {
        OrderStatus.pending => 'PENDING',
        OrderStatus.confirmed => 'CONFIRMED',
        OrderStatus.fulfilled => 'FULFILLED',
        OrderStatus.declined => 'DECLINED',
        OrderStatus.cancelled => 'CANCELLED',
        OrderStatus.refunded => 'REFUNDED',
      };

  /// English fallback label, kept for non-widget contexts (e.g. tests). UI
  /// code should use `orderStatusLabel(context, status)` in
  /// `presentation/widgets/order_badges.dart` instead, which is localized via
  /// `context.l10n` — this domain enum has no BuildContext of its own.
  String get label => switch (this) {
        OrderStatus.pending => 'Pending',
        OrderStatus.confirmed => 'Confirmed',
        OrderStatus.fulfilled => 'Delivered',
        OrderStatus.declined => 'Declined',
        OrderStatus.cancelled => 'Cancelled',
        OrderStatus.refunded => 'Refunded',
      };

  /// Terminal states cannot be acted on further.
  bool get isTerminal =>
      this == OrderStatus.fulfilled ||
      this == OrderStatus.declined ||
      this == OrderStatus.cancelled ||
      this == OrderStatus.refunded;
}

/// Tenant-requested delivery window for an order (IMPROVEMENTS §6). Display
/// and storage only — no scheduling logic is modeled. Mirrors the backend
/// `OrderSlot` enum.
enum OrderSlot {
  morning,
  afternoon,
  evening;

  static OrderSlot? fromApi(String? value) => switch (value) {
        'MORNING' => OrderSlot.morning,
        'AFTERNOON' => OrderSlot.afternoon,
        'EVENING' => OrderSlot.evening,
        _ => null,
      };

  String get api => switch (this) {
        OrderSlot.morning => 'MORNING',
        OrderSlot.afternoon => 'AFTERNOON',
        OrderSlot.evening => 'EVENING',
      };

  /// English fallback label, kept for non-widget contexts (e.g. tests). UI
  /// code should use `orderSlotLabel(context, slot)` in
  /// `presentation/widgets/order_badges.dart` instead, which is localized via
  /// `context.l10n` — this domain enum has no BuildContext of its own.
  String get label => switch (this) {
        OrderSlot.morning => 'Morning',
        OrderSlot.afternoon => 'Afternoon',
        OrderSlot.evening => 'Evening',
      };
}

/// A sellable item in a house's ordering catalog.
class CatalogItem {
  const CatalogItem({
    required this.id,
    required this.houseId,
    required this.name,
    required this.price,
    required this.available,
    required this.effectivePrice,
    this.category,
    this.stockCount,
    this.promoPrice,
    this.promoStartsAt,
    this.promoEndsAt,
  });

  factory CatalogItem.fromJson(Map<String, dynamic> json) => CatalogItem(
        id: json['id'] as String,
        houseId: json['houseId'] as String,
        name: json['name'] as String,
        price: parseDecimal(json['price']),
        category: json['category'] as String?,
        available: json['available'] as bool? ?? true,
        stockCount: json['stockCount'] as int?,
        promoPrice: json['promoPrice'] == null
            ? null
            : parseDecimal(json['promoPrice']),
        promoStartsAt: json['promoStartsAt'] == null
            ? null
            : DateTime.parse(json['promoStartsAt'] as String),
        promoEndsAt: json['promoEndsAt'] == null
            ? null
            : DateTime.parse(json['promoEndsAt'] as String),
        // Servers that omit the computed field (shouldn't happen) fall back
        // to the regular price rather than crashing the parse.
        effectivePrice: json['effectivePrice'] == null
            ? parseDecimal(json['price'])
            : parseDecimal(json['effectivePrice']),
      );

  final String id;
  final String houseId;
  final String name;
  final double price;
  final String? category;
  final bool available;

  /// Remaining units. Null = untracked/unlimited — never checked or shown.
  final int? stockCount;

  /// Promotions — optional discounted price with an optional active window.
  final double? promoPrice;
  final DateTime? promoStartsAt;
  final DateTime? promoEndsAt;

  /// The price in effect right now (server-computed): the promo price when
  /// one is active, otherwise [price]. Compare against [price] to know
  /// whether a promo is currently active — no window math needed client-side.
  final double effectivePrice;

  bool get hasActivePromo => promoPrice != null && effectivePrice < price;

  /// Whether this item tracks stock at all (regardless of remaining count).
  bool get isTracked => stockCount != null;

  /// True only for tracked items with nothing left.
  bool get isOutOfStock => stockCount != null && stockCount! <= 0;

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
    this.requestedSlot,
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
      requestedSlot: OrderSlot.fromApi(json['requestedSlot'] as String?),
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
  final OrderSlot? requestedSlot;
  final DateTime createdAt;
  final List<OrderLine> lines;

  double get total =>
      lines.fold(0, (sum, l) => sum + l.lineTotal);
  int get itemCount => lines.fold(0, (sum, l) => sum + l.quantity);
}
