import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/utils/formats.dart';
import '../domain/models.dart';

final orderingRepositoryProvider = Provider<OrderingRepository>(
  (ref) => OrderingRepository(ref.watch(dioProvider)),
);

class OrderingRepository {
  OrderingRepository(this._dio);
  final Dio _dio;

  // These list endpoints are cursor-paginated server-side (`{ items,
  // nextCursor }`). The catalog and per-house/per-tenancy order lists are
  // short, so a single max-size page keeps them complete without a
  // load-more UI.
  static const _fullPage = 100;

  static List<T> _items<T>(
    Response<dynamic> res,
    T Function(Map<String, dynamic>) parse,
  ) =>
      [
        for (final j in (res.data as Map<String, dynamic>)['items'] as List)
          parse(j as Map<String, dynamic>),
      ];

  // --- Owner: catalog ---
  Future<List<CatalogItem>> ownerCatalog(String houseId) async {
    final res = await _dio.get(
      '/houses/$houseId/catalog',
      queryParameters: {'limit': _fullPage},
    );
    return _items(res, CatalogItem.fromJson);
  }

  Future<CatalogItem> createItem(
    String houseId, {
    required String name,
    required String price,
    String? category,
    int? stockCount,
    String? promoPrice,
    DateTime? promoStartsAt,
    DateTime? promoEndsAt,
  }) async {
    final res = await _dio.post('/houses/$houseId/catalog', data: {
      'name': name,
      'price': price,
      if (category != null && category.isNotEmpty) 'category': category,
      if (stockCount != null) 'stockCount': stockCount,
      if (promoPrice != null) 'promoPrice': promoPrice,
      if (promoStartsAt != null)
        'promoStartsAt': promoStartsAt.toUtc().toIso8601String(),
      if (promoEndsAt != null)
        'promoEndsAt': promoEndsAt.toUtc().toIso8601String(),
    });
    return CatalogItem.fromJson(res.data as Map<String, dynamic>);
  }

  /// [stockCount] omitted leaves stock tracking unchanged; pass a value to
  /// set it. [clearStockCount] sends an explicit `null` to revert a
  /// previously tracked item back to untracked/unlimited — a plain nullable
  /// default can't distinguish "omit" from "explicit null" on the wire.
  ///
  /// The promo trio is bundled: passing [promoPrice] (re)asserts the promo
  /// and always sends the window bounds too — explicit `null` for any bound
  /// the caller left unset, since a kept-but-narrowed window must still
  /// overwrite the previous bound rather than leave it unchanged. Leaving
  /// [promoPrice] null (with [clearPromo] false) omits the whole trio, i.e.
  /// no change. [clearPromo] sends explicit nulls for all three to remove an
  /// existing promo.
  Future<CatalogItem> updateItem(
    String itemId, {
    String? name,
    String? price,
    String? category,
    bool? available,
    int? stockCount,
    bool clearStockCount = false,
    String? promoPrice,
    DateTime? promoStartsAt,
    DateTime? promoEndsAt,
    bool clearPromo = false,
  }) async {
    final res = await _dio.patch('/catalog/$itemId', data: {
      if (name != null) 'name': name,
      if (price != null) 'price': price,
      if (category != null) 'category': category,
      if (available != null) 'available': available,
      if (clearStockCount)
        'stockCount': null
      else if (stockCount != null)
        'stockCount': stockCount,
      if (clearPromo) ...{
        'promoPrice': null,
        'promoStartsAt': null,
        'promoEndsAt': null,
      } else if (promoPrice != null) ...{
        'promoPrice': promoPrice,
        'promoStartsAt': promoStartsAt?.toUtc().toIso8601String(),
        'promoEndsAt': promoEndsAt?.toUtc().toIso8601String(),
      },
    });
    return CatalogItem.fromJson(res.data as Map<String, dynamic>);
  }

  Future<void> archiveItem(String itemId) async {
    await _dio.delete('/catalog/$itemId');
  }

  // --- Owner: orders ---
  Future<List<Order>> ownerOrders(String houseId) async {
    final res = await _dio.get(
      '/houses/$houseId/orders',
      queryParameters: {'limit': _fullPage},
    );
    return _items(res, Order.fromJson);
  }

  Future<Order> confirm(String orderId) async {
    final res = await _dio.post('/orders/$orderId/confirm');
    return Order.fromJson(res.data as Map<String, dynamic>);
  }

  Future<Order> decline(String orderId, {String? reason}) async {
    final res = await _dio.post('/orders/$orderId/decline', data: {
      if (reason != null && reason.isNotEmpty) 'reason': reason,
    });
    return Order.fromJson(res.data as Map<String, dynamic>);
  }

  Future<Order> fulfill(String orderId) async {
    final res = await _dio.post('/orders/$orderId/fulfill');
    return Order.fromJson(res.data as Map<String, dynamic>);
  }

  /// Refunds a CONFIRMED order. Returns the updated order plus `refundDue` —
  /// the accepted-payments total on its (possibly now-voided) bill that the
  /// owner still owes the tenant back.
  Future<({Order order, double refundDue})> refund(String orderId) async {
    final res = await _dio.post('/orders/$orderId/refund');
    final data = res.data as Map<String, dynamic>;
    return (
      order: Order.fromJson(data),
      refundDue: parseDecimal(data['refundDue'] ?? 0),
    );
  }

  // --- Tenant ---
  Future<List<CatalogItem>> tenantCatalog(String tenancyId) async {
    final res = await _dio.get(
      '/tenancies/$tenancyId/catalog',
      queryParameters: {'limit': _fullPage},
    );
    return _items(res, CatalogItem.fromJson);
  }

  Future<Order> placeOrder(
    String tenancyId, {
    required List<({String catalogItemId, int quantity})> lines,
    String? note,
    OrderSlot? requestedSlot,
  }) async {
    final res = await _dio.post('/tenancies/$tenancyId/orders', data: {
      'lines': [
        for (final l in lines)
          {'catalogItemId': l.catalogItemId, 'quantity': l.quantity},
      ],
      if (note != null && note.isNotEmpty) 'note': note,
      if (requestedSlot != null) 'requestedSlot': requestedSlot.api,
    });
    return Order.fromJson(res.data as Map<String, dynamic>);
  }

  Future<List<Order>> tenantOrders(String tenancyId) async {
    final res = await _dio.get(
      '/tenancies/$tenancyId/orders',
      queryParameters: {'limit': _fullPage},
    );
    return _items(res, Order.fromJson);
  }

  // --- Shared ---
  Future<Order> cancel(String orderId) async {
    final res = await _dio.post('/orders/$orderId/cancel');
    return Order.fromJson(res.data as Map<String, dynamic>);
  }
}
