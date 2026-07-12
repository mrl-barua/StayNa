import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../domain/models.dart';

final statementsRepositoryProvider = Provider<StatementsRepository>(
  (ref) => StatementsRepository(ref.watch(dioProvider)),
);

/// Inclusive [from, to] date range for a Statement of Account request. When
/// both are null the backend defaults to move-in → today (Manila).
class StatementRange {
  const StatementRange({this.from, this.to});

  final DateTime? from;
  final DateTime? to;

  /// Render a date as the backend's YYYY-MM-DD query format.
  static String ymd(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  Map<String, String> toQuery() => {
        if (from != null) 'from': ymd(from!),
        if (to != null) 'to': ymd(to!),
      };
}

class StatementsRepository {
  StatementsRepository(this._dio);

  final Dio _dio;

  /// The tenancy's ledger JSON for the period. Throws a DioException on a
  /// non-Pro 403 — surface via [apiErrorMessage].
  Future<Statement> statement(String tenancyId, StatementRange range) async {
    final response = await _dio.get(
      '/tenancies/$tenancyId/soa',
      queryParameters: range.toQuery(),
    );
    return Statement.fromJson(response.data as Map<String, dynamic>);
  }

  /// The same statement rendered as PDF bytes (attachment), for share/preview.
  Future<Uint8List> statementPdf(String tenancyId, StatementRange range) async {
    final response = await _dio.get<List<int>>(
      '/tenancies/$tenancyId/soa.pdf',
      queryParameters: range.toQuery(),
      options: Options(responseType: ResponseType.bytes),
    );
    return Uint8List.fromList(response.data!);
  }

  /// A tenant's own statement PDF — free (not Pro-gated), unlike [statementPdf]
  /// above. Only reachable for the caller's own tenancy; mirrors how the
  /// payment receipt stays free of the owner's plan.
  Future<Uint8List> myStatementPdf(String tenancyId, [StatementRange range = const StatementRange()]) async {
    final response = await _dio.get<List<int>>(
      '/tenancies/$tenancyId/statement.pdf',
      queryParameters: range.toQuery(),
      options: Options(responseType: ResponseType.bytes),
    );
    return Uint8List.fromList(response.data!);
  }
}
