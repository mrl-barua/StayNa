import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../data/reports_repository.dart';
import '../domain/models.dart';

part 'reports_providers.g.dart';

@riverpod
Future<ArrearsReport> arrearsReport(Ref ref) {
  return ref.watch(reportsRepositoryProvider).arrears();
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
