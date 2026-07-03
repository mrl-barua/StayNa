import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../data/bills_repository.dart';
import '../domain/models.dart';
import '../domain/owner_bill.dart';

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

/// Owner: one tenancy's bill history, newest due date first. Feeds the
/// Bills section on the tenant detail screen.
@riverpod
Future<List<Bill>> tenancyBills(Ref ref, String tenancyId) {
  return ref.watch(billsRepositoryProvider).tenancyBills(tenancyId);
}

/// Bills across all the owner's tenancies, optionally filtered by derived
/// [status]. Feeds the owner-wide bills screen.
@riverpod
Future<List<OwnerBill>> ownerBills(Ref ref, {BillStatus? status}) {
  return ref.watch(billsRepositoryProvider).ownerBills(status: status);
}
