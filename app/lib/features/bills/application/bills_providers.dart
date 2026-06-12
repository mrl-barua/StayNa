import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../data/bills_repository.dart';
import '../domain/models.dart';

part 'bills_providers.g.dart';

/// All of the logged-in tenant's bills, newest due date first.
@riverpod
Future<List<Bill>> myBills(Ref ref) {
  return ref.watch(billsRepositoryProvider).myBills();
}

@riverpod
Future<Bill> billDetail(Ref ref, String billId) {
  return ref.watch(billsRepositoryProvider).billDetail(billId);
}
