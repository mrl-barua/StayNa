import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../domain/update_gate.dart';

final metaRepositoryProvider = Provider<MetaRepository>(
  (ref) => MetaRepository(ref.watch(dioProvider)),
);

class MetaRepository {
  MetaRepository(this._dio);

  final Dio _dio;

  /// Fetches the app-update gate. Public endpoint — works before sign-in.
  /// Callers treat any failure as "no gate" (the check is best-effort).
  Future<AppVersionInfo> fetchAppVersion() async {
    final response = await _dio.get('/meta/app-version');
    final data = response.data;
    if (data is! Map<String, dynamic>) return const AppVersionInfo();
    return AppVersionInfo.fromJson(data);
  }
}
