import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../data/bill_templates_repository.dart';
import '../domain/models.dart';

part 'bill_templates_providers.g.dart';

/// A house's recurring charge templates (owner management screen).
@riverpod
Future<List<BillTemplate>> houseBillTemplates(Ref ref, String houseId) {
  return ref.watch(billTemplatesRepositoryProvider).listForHouse(houseId);
}

/// The house's ACTIVE tenancies, for the create/edit form's scope picker.
@riverpod
Future<List<HouseTenancyOption>> houseActiveTenancies(Ref ref, String houseId) {
  return ref.watch(billTemplatesRepositoryProvider).activeTenancies(houseId);
}
