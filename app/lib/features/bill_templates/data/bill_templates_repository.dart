import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../domain/models.dart';

final billTemplatesRepositoryProvider = Provider<BillTemplatesRepository>(
  (ref) => BillTemplatesRepository(ref.watch(dioProvider)),
);

class BillTemplatesRepository {
  BillTemplatesRepository(this._dio);
  final Dio _dio;

  /// A house's templates, inactive included (flagged via `active`).
  Future<List<BillTemplate>> listForHouse(String houseId) async {
    final res = await _dio.get('/houses/$houseId/bill-templates');
    return [
      for (final t in res.data as List)
        BillTemplate.fromJson(t as Map<String, dynamic>),
    ];
  }

  Future<BillTemplate> create(
    String houseId, {
    required String description,
    required double amount,
    required int dueDay,
    String? tenancyId,
  }) async {
    final res = await _dio.post(
      '/houses/$houseId/bill-templates',
      data: {
        'description': description,
        'amount': amount,
        'dueDay': dueDay,
        if (tenancyId != null) 'tenancyId': tenancyId,
      },
    );
    return BillTemplate.fromJson(res.data as Map<String, dynamic>);
  }

  Future<BillTemplate> update(
    String templateId, {
    String? description,
    double? amount,
    int? dueDay,
    bool? active,
  }) async {
    final res = await _dio.patch(
      '/bill-templates/$templateId',
      data: {
        if (description != null) 'description': description,
        if (amount != null) 'amount': amount,
        if (dueDay != null) 'dueDay': dueDay,
        if (active != null) 'active': active,
      },
    );
    return BillTemplate.fromJson(res.data as Map<String, dynamic>);
  }

  /// Stops monthly generation; already-issued bills are untouched. Idempotent
  /// server-side. There is no reactivate route — pass `active: true` to
  /// [update] instead (the server treats it the same as any other field patch).
  Future<BillTemplate> deactivate(String templateId) async {
    final res = await _dio.delete('/bill-templates/$templateId');
    return BillTemplate.fromJson(res.data as Map<String, dynamic>);
  }

  /// The house's ACTIVE tenancies, for the create/edit form's scope picker.
  /// `GET /tenancies` has no houseId filter, so this fetches one page of the
  /// owner's ACTIVE tenancies (server-capped at 100) and filters client-side —
  /// acceptable for a boarding-house-scale portfolio.
  Future<List<HouseTenancyOption>> activeTenancies(String houseId) async {
    final res = await _dio.get(
      '/tenancies',
      queryParameters: {'status': 'ACTIVE', 'limit': 100},
    );
    final items = (res.data as Map<String, dynamic>)['items'] as List;
    return [
      for (final t in items.cast<Map<String, dynamic>>())
        if (((t['room'] as Map<String, dynamic>?)?['house']
                as Map<String, dynamic>?)?['id'] ==
            houseId)
          HouseTenancyOption.fromJson(t),
    ];
  }
}
