import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../data/dashboard_repository.dart';
import '../domain/dashboard_summary.dart';

part 'dashboard_providers.g.dart';

/// The Pro owner's at-a-glance metrics for the Dashboard tab.
@riverpod
Future<DashboardSummary> dashboardSummary(Ref ref) {
  return ref.watch(dashboardRepositoryProvider).summary();
}
