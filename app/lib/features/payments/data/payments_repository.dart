import 'dart:typed_data';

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

  /// One payment by id, or null if it is not in the owner's queue — used when
  /// a notification/deep-link cold-starts the review screen without the
  /// object in hand.
  ///
  /// Prefers the direct `GET /payments/:id` endpoint (owner-scoped, same item
  /// shape as the list). A 404 can also mean an older backend without the
  /// route, so it falls back to walking the owner's paginated submissions —
  /// which likewise resolves a genuinely missing id to null.
  Future<PaymentReview?> findById(String paymentId) async {
    try {
      final response = await _dio.get('/payments/$paymentId');
      return PaymentReview.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      if (e.response?.statusCode != 404) rethrow;
    }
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

  /// The payment's receipt rendered as PDF bytes — only available once the
  /// payment is accepted (409 otherwise, surfaced via [apiErrorMessage]).
  Future<Uint8List> receiptPdf(String paymentId) async {
    final response = await _dio.get<List<int>>(
      '/payments/$paymentId/receipt.pdf',
      options: Options(responseType: ResponseType.bytes),
    );
    return Uint8List.fromList(response.data!);
  }
}
