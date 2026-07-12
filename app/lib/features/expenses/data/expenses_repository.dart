import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/utils/cursor_page.dart';
import '../domain/models.dart';

final expensesRepositoryProvider = Provider<ExpensesRepository>(
  (ref) => ExpensesRepository(ref.watch(dioProvider)),
);

class ExpensesRepository {
  ExpensesRepository(this._dio);
  final Dio _dio;

  /// One cursor-paginated page of a house's expense log, newest incurred
  /// first. Pass [cursor] (the previous page's `nextCursor`) for the next
  /// page; [limit] is clamped server-side to 1..100 (default 20).
  Future<CursorPage<Expense>> list(
    String houseId, {
    String? cursor,
    int? limit,
    ExpenseCategory? category,
    String? from,
    String? to,
  }) async {
    final res = await _dio.get(
      '/houses/$houseId/expenses',
      queryParameters: {
        if (cursor != null) 'cursor': cursor,
        if (limit != null) 'limit': limit,
        if (category != null) 'category': category.api,
        if (from != null) 'from': from,
        if (to != null) 'to': to,
      },
    );
    return CursorPage.fromJson(
      res.data as Map<String, dynamic>,
      Expense.fromJson,
    );
  }

  Future<Expense> create(
    String houseId, {
    required ExpenseCategory category,
    required double amount,
    required DateTime incurredOn,
    String? note,
  }) async {
    final res = await _dio.post(
      '/houses/$houseId/expenses',
      data: {
        'category': category.api,
        'amount': amount,
        // Plain YYYY-MM-DD (the visitor-pass visitDate treatment) — the
        // backend rejects datetimes so the Manila calendar date can't shift.
        'incurredOn': incurredOn.toIso8601String().split('T').first,
        if (note != null && note.isNotEmpty) 'note': note,
      },
    );
    return Expense.fromJson(res.data as Map<String, dynamic>);
  }

  Future<Expense> update(
    String expenseId, {
    ExpenseCategory? category,
    double? amount,
    DateTime? incurredOn,
    String? note,
  }) async {
    final res = await _dio.patch(
      '/expenses/$expenseId',
      data: {
        if (category != null) 'category': category.api,
        if (amount != null) 'amount': amount,
        if (incurredOn != null)
          'incurredOn': incurredOn.toIso8601String().split('T').first,
        if (note != null) 'note': note,
      },
    );
    return Expense.fromJson(res.data as Map<String, dynamic>);
  }

  /// Hard delete — no reactivate, unlike bill templates' deactivate.
  Future<void> delete(String expenseId) async {
    await _dio.delete('/expenses/$expenseId');
  }
}
