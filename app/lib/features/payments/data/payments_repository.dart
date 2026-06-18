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

  Future<List<PaymentReview>> list({PaymentStatus? status}) async {
    final response = await _dio.get('/payments', queryParameters: {
      if (status != null) 'status': status.api,
    });
    return [
      for (final payment in response.data as List)
        PaymentReview.fromJson(payment as Map<String, dynamic>),
    ];
  }

  /// One payment by id, or null if it is not in the owner's queue. The API has
  /// no single-payment endpoint, so this scans the owner's submissions — used
  /// when a notification/deep-link cold-starts the review screen without the
  /// object in hand.
  Future<PaymentReview?> findById(String paymentId) async {
    final all = await list();
    for (final payment in all) {
      if (payment.id == paymentId) return payment;
    }
    return null;
  }

  Future<void> accept(String paymentId) =>
      _dio.post('/payments/$paymentId/accept');

  Future<void> reject(String paymentId, {required String reason}) =>
      _dio.post('/payments/$paymentId/reject', data: {'reason': reason});
}
