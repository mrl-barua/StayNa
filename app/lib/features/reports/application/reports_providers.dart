import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../data/reports_repository.dart';
import '../domain/models.dart';

part 'reports_providers.g.dart';

@riverpod
Future<ArrearsReport> arrearsReport(Ref ref) {
  return ref.watch(reportsRepositoryProvider).arrears();
}

/// Whether this owner is opted into the monthly emailed report exports
/// (revenue + arrears XLSX, sent on the 1st of each month).
@riverpod
Future<EmailSubscriptionState> emailSubscription(Ref ref) {
  return ref.watch(reportsRepositoryProvider).getEmailSubscription();
}

/// A Pro owner's revenue + occupancy trend for [fromDate]/[toDate] (YYYY-MM-DD,
/// null for the backend's trailing-12-month default), optionally scoped to
/// one [houseId] (drops the per-house breakdown — see RevenueReport.houses).
@riverpod
Future<RevenueReport> revenueReport(
  Ref ref, {
  String? fromDate,
  String? toDate,
  String? houseId,
}) {
  return ref
      .watch(reportsRepositoryProvider)
      .revenue(from: fromDate, to: toDate, houseId: houseId);
}

/// A Pro owner's P&L (revenue - expenses = net) trend for [fromDate]/[toDate]
/// (YYYY-MM-DD, null for the backend's trailing-12-month default), optionally
/// scoped to one [houseId] (drops the per-house breakdown — see PnlReport.houses).
@riverpod
Future<PnlReport> pnlReport(
  Ref ref, {
  String? fromDate,
  String? toDate,
  String? houseId,
}) {
  return ref
      .watch(reportsRepositoryProvider)
      .pnl(from: fromDate, to: toDate, houseId: houseId);
}
