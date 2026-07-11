import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../data/house_rules_repository.dart';
import '../domain/models.dart';

part 'house_rules_providers.g.dart';

/// A house's rules in display order (owner management screen).
@riverpod
Future<List<HouseRule>> houseRules(Ref ref, String houseId) {
  return ref.watch(houseRulesRepositoryProvider).ownerRules(houseId);
}

/// The rules behind the tenant's active tenancy + acknowledgement state.
@riverpod
Future<TenantHouseRules> tenantHouseRules(Ref ref) {
  return ref.watch(houseRulesRepositoryProvider).myRules();
}
