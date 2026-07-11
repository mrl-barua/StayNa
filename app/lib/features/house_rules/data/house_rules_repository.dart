import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../domain/models.dart';

final houseRulesRepositoryProvider = Provider<HouseRulesRepository>(
  (ref) => HouseRulesRepository(ref.watch(dioProvider)),
);

class HouseRulesRepository {
  HouseRulesRepository(this._dio);
  final Dio _dio;

  // --- Owner ---

  Future<List<HouseRule>> ownerRules(String houseId) async {
    final res = await _dio.get('/houses/$houseId/rules');
    return [
      for (final r in res.data as List)
        HouseRule.fromJson(r as Map<String, dynamic>),
    ];
  }

  Future<HouseRule> create(
    String houseId, {
    required String title,
    required String body,
  }) async {
    final res = await _dio.post('/houses/$houseId/rules', data: {
      'title': title,
      'body': body,
    });
    return HouseRule.fromJson(res.data as Map<String, dynamic>);
  }

  Future<HouseRule> update(
    String houseId,
    String ruleId, {
    String? title,
    String? body,
  }) async {
    final res = await _dio.patch('/houses/$houseId/rules/$ruleId', data: {
      if (title != null) 'title': title,
      if (body != null) 'body': body,
    });
    return HouseRule.fromJson(res.data as Map<String, dynamic>);
  }

  Future<void> delete(String houseId, String ruleId) async {
    await _dio.delete('/houses/$houseId/rules/$ruleId');
  }

  /// [ruleIds] must be exactly the house's rule ids in the desired order.
  Future<List<HouseRule>> reorder(String houseId, List<String> ruleIds) async {
    final res = await _dio.put('/houses/$houseId/rules/reorder', data: {
      'ruleIds': ruleIds,
    });
    return [
      for (final r in res.data as List)
        HouseRule.fromJson(r as Map<String, dynamic>),
    ];
  }

  // --- Tenant ---

  Future<TenantHouseRules> myRules() async {
    final res = await _dio.get('/tenancies/me/house-rules');
    return TenantHouseRules.fromJson(res.data as Map<String, dynamic>);
  }

  /// Idempotent server-side; returns the (possibly pre-existing) timestamp.
  Future<DateTime> acknowledge() async {
    final res = await _dio.post('/tenancies/me/house-rules/acknowledge');
    return DateTime.parse(
      (res.data as Map<String, dynamic>)['acknowledgedAt'] as String,
    );
  }
}
