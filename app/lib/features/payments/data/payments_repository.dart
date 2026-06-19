import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../bills/domain/models.dart';
import '../domain/models.dart';

final paymentsRepositoryProvider = Provider<PaymentsRepository>(
  (ref) => PaymentsRepository(ref.watch(dioProvider)),
);

class PaymentsRepository {
  PaymentsRepository(this._dio);

  final Dio _dio;

  /// One cursor-paginated page of payment reviews. Pass [cursor] (from the
  /// previous page's `nextCursor`) to fetch the next page; [limit] is clamped
  /// server-side to 1..100 (default 20). Filter by [status] to scope the page.
  Future<PaymentPage> list({
    PaymentStatus? status,
    String? cursor,
    int? limit,
  }) async {
    final response = await _dio.get('/payments', queryParameters: {
      if (status != null) 'status': status.api,
      if (cursor != null) 'cursor': cursor,
      if (limit != null) 'limit': limit,
    });
    return PaymentPage.fromJson(response.data as Map<String, dynamic>);
  }

  /// One payment by id, or null if it is not in the owner's queue. The API has
  /// no single-payment endpoint, so this walks the owner's paginated
  /// submissions — used when a notification/deep-link cold-starts the review
  /// screen without the object in hand.
  Future<PaymentReview?> findById(String paymentId) async {
    String? cursor;
    do {
      final page = await list(cursor: cursor, limit: 100);
      for (final payment in page.items) {
        if (payment.id == paymentId) return payment;
      }
      cursor = page.nextCursor;
    } while (cursor != null);
    return null;
  }

  Future<void> accept(String paymentId) =>
      _dio.post('/payments/$paymentId/accept');

  Future<void> reject(String paymentId, {required String reason}) =>
      _dio.post('/payments/$paymentId/reject', data: {'reason': reason});
}
