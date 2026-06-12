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

  Future<void> accept(String paymentId) =>
      _dio.post('/payments/$paymentId/accept');

  Future<void> reject(String paymentId, {required String reason}) =>
      _dio.post('/payments/$paymentId/reject', data: {'reason': reason});
}
