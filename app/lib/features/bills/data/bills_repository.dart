import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/api/api_client.dart';
import '../domain/models.dart';

final billsRepositoryProvider = Provider<BillsRepository>(
  (ref) => BillsRepository(ref.watch(dioProvider)),
);

class BillsRepository {
  BillsRepository(this._dio);

  final Dio _dio;

  Future<List<Bill>> myBills() async {
    final response = await _dio.get('/bills/me');
    return [
      for (final bill in response.data as List)
        Bill.fromJson(bill as Map<String, dynamic>),
    ];
  }

  Future<Bill> billDetail(String billId) async {
    final response = await _dio.get('/bills/$billId');
    return Bill.fromJson(response.data as Map<String, dynamic>);
  }

  Future<void> submitPayment(
    String billId, {
    required double amount,
    required XFile proof,
  }) async {
    final form = FormData.fromMap({
      'amount': amount,
      'proof': await MultipartFile.fromFile(proof.path, filename: proof.name),
    });
    await _dio.post('/bills/$billId/payments', data: form);
  }
}
