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

  Future<ArrearsReport> arrears() async {
    final res = await _dio.get('/reports/arrears');
    return ArrearsReport.fromJson(res.data as Map<String, dynamic>);
  }

  Future<List<int>> arrearsPdf() => _download('/reports/arrears.pdf');

  Future<List<int>> arrearsCsv() => _download('/reports/arrears.csv');

  Future<List<int>> _download(String path) async {
    final res = await _dio.get<List<int>>(
      path,
      options: Options(responseType: ResponseType.bytes),
    );
    return res.data ?? const <int>[];
  }
}
