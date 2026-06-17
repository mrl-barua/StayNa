import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../domain/brand.dart';

final brandingRepositoryProvider = Provider<BrandingRepository>(
  (ref) => BrandingRepository(ref.watch(dioProvider)),
);

/// Owner-only brand read/write. Tenants receive the brand via tenancies/me, so
/// they never call these endpoints (they are OWNER-gated server-side).
class BrandingRepository {
  BrandingRepository(this._dio);

  final Dio _dio;

  Future<Brand> fetchMine() async {
    final response = await _dio.get('/branding/me');
    return Brand.fromJson(response.data as Map<String, dynamic>);
  }

  Future<Brand> save(Brand brand) async {
    final response = await _dio.put('/branding/me', data: brand.toUpdateJson());
    return Brand.fromJson(response.data as Map<String, dynamic>);
  }
}
