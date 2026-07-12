import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../domain/models.dart';

final reportsRepositoryProvider = Provider<ReportsRepository>(
  (ref) => ReportsRepository(ref.watch(dioProvider)),
);

class ReportsRepository {
  ReportsRepository(this._dio);
  final Dio _dio;

  /// Whether this owner is opted into the monthly emailed report exports.
  Future<EmailSubscriptionState> getEmailSubscription() async {
    final res = await _dio.get('/reports/email-subscription');
    return EmailSubscriptionState.fromJson(res.data as Map<String, dynamic>);
  }

  /// Opt in/out of the monthly emailed report exports; returns the new state.
  Future<EmailSubscriptionState> setEmailSubscription(bool enabled) async {
    final res = await _dio.patch(
      '/reports/email-subscription',
      data: {'enabled': enabled},
    );
    return EmailSubscriptionState.fromJson(res.data as Map<String, dynamic>);
  }

  Future<ArrearsReport> arrears({String? houseId}) async {
    final res = await _dio.get(
      '/reports/arrears',
      queryParameters: _query({'houseId': houseId}),
    );
    return ArrearsReport.fromJson(res.data as Map<String, dynamic>);
  }

  Future<List<int>> arrearsPdf({String? houseId}) =>
      _download('/reports/arrears.pdf', _query({'houseId': houseId}));

  Future<List<int>> arrearsCsv({String? houseId}) =>
      _download('/reports/arrears.csv', _query({'houseId': houseId}));

  Future<List<int>> arrearsXlsx({String? houseId}) =>
      _download('/reports/arrears.xlsx', _query({'houseId': houseId}));

  /// Revenue + occupancy trend for [from]/[to] (YYYY-MM-DD, null for the
  /// backend's trailing-12-month default), optionally scoped to [houseId].
  Future<RevenueReport> revenue({String? from, String? to, String? houseId}) async {
    final res = await _dio.get(
      '/reports/revenue',
      queryParameters: _query({'from': from, 'to': to, 'houseId': houseId}),
    );
    return RevenueReport.fromJson(res.data as Map<String, dynamic>);
  }

  Future<List<int>> revenueCsv({String? from, String? to, String? houseId}) =>
      _download(
        '/reports/revenue.csv',
        _query({'from': from, 'to': to, 'houseId': houseId}),
      );

  Future<List<int>> revenueXlsx({String? from, String? to, String? houseId}) =>
      _download(
        '/reports/revenue.xlsx',
        _query({'from': from, 'to': to, 'houseId': houseId}),
      );

  /// P&L (revenue - expenses = net) trend for [from]/[to] (YYYY-MM-DD, null
  /// for the backend's trailing-12-month default), optionally scoped to
  /// [houseId].
  Future<PnlReport> pnl({String? from, String? to, String? houseId}) async {
    final res = await _dio.get(
      '/reports/pnl',
      queryParameters: _query({'from': from, 'to': to, 'houseId': houseId}),
    );
    return PnlReport.fromJson(res.data as Map<String, dynamic>);
  }

  Future<List<int>> pnlCsv({String? from, String? to, String? houseId}) =>
      _download(
        '/reports/pnl.csv',
        _query({'from': from, 'to': to, 'houseId': houseId}),
      );

  Future<List<int>> pnlXlsx({String? from, String? to, String? houseId}) =>
      _download(
        '/reports/pnl.xlsx',
        _query({'from': from, 'to': to, 'houseId': houseId}),
      );

  Map<String, dynamic> _query(Map<String, String?> params) {
    final out = <String, dynamic>{};
    for (final entry in params.entries) {
      if (entry.value != null) out[entry.key] = entry.value;
    }
    return out;
  }

  Future<List<int>> _download(String path, [Map<String, dynamic>? query]) async {
    final res = await _dio.get<List<int>>(
      path,
      queryParameters: query,
      options: Options(responseType: ResponseType.bytes),
    );
    return res.data ?? const <int>[];
  }
}
