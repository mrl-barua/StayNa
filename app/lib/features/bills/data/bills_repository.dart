import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/api/api_client.dart';
import '../../../core/utils/cursor_page.dart';
import '../domain/models.dart';
import '../domain/owner_bill.dart';

final billsRepositoryProvider = Provider<BillsRepository>(
  (ref) => BillsRepository(ref.watch(dioProvider)),
);

class BillsRepository {
  BillsRepository(this._dio);

  final Dio _dio;

  /// One cursor-paginated page of the tenant's bills (newest due date first).
  /// Pass [cursor] (the previous page's `nextCursor`) for the next page;
  /// [limit] is clamped server-side to 1..100 (default 20).
  Future<CursorPage<Bill>> myBills({String? cursor, int? limit}) async {
    final response = await _dio.get('/bills/me', queryParameters: {
      if (cursor != null) 'cursor': cursor,
      if (limit != null) 'limit': limit,
    });
    return CursorPage.fromJson(
      response.data as Map<String, dynamic>,
      Bill.fromJson,
    );
  }

  Future<Bill> billDetail(String billId) async {
    final response = await _dio.get('/bills/$billId');
    return Bill.fromJson(response.data as Map<String, dynamic>);
  }

  /// One cursor-paginated page of bills across the owner's tenancies, newest
  /// due date first, optionally filtered to one derived [status] (the server
  /// computes status; it is never stored). Powers the owner-wide bills screen
  /// and the dashboard drill-down.
  Future<CursorPage<OwnerBill>> ownerBills({
    BillStatus? status,
    String? cursor,
    int? limit,
  }) async {
    final response = await _dio.get('/bills/owner', queryParameters: {
      if (status != null) 'status': status.api,
      if (cursor != null) 'cursor': cursor,
      if (limit != null) 'limit': limit,
    });
    return CursorPage.fromJson(
      response.data as Map<String, dynamic>,
      OwnerBill.fromJson,
    );
  }

  /// Owner: a tenancy's bill history (excludes voided), newest due date first.
  /// Same JSON shape as /bills/me, so [Bill.fromJson] parses it unchanged.
  Future<List<Bill>> tenancyBills(String tenancyId) async {
    final response = await _dio.get('/tenancies/$tenancyId/bills');
    return [
      for (final bill in response.data as List)
        Bill.fromJson(bill as Map<String, dynamic>),
    ];
  }

  /// Owner: add a one-off EXTRA charge (electricity, penalty, ...) to a
  /// tenancy. The server rejects archived tenancies and locked rooms.
  Future<Bill> createCharge(
    String tenancyId, {
    required String description,
    required double amount,
    required DateTime dueDate,
  }) async {
    final response = await _dio.post(
      '/tenancies/$tenancyId/bills',
      data: {
        'description': description,
        'amount': amount,
        'dueDate': dueDate.toIso8601String().split('T').first,
      },
    );
    return Bill.fromJson(response.data as Map<String, dynamic>);
  }

  /// Owner: void (cancel) a bill. The reason is shown to the tenant; the
  /// server auto-rejects pending submissions and 409s on re-void.
  Future<void> voidBill(String billId, {required String reason}) async {
    await _dio.post('/bills/$billId/void', data: {'reason': reason});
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
