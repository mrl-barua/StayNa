import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../data/reports_repository.dart';
import '../domain/models.dart';

part 'reports_providers.g.dart';

@riverpod
Future<ArrearsReport> arrearsReport(Ref ref) {
  return ref.watch(reportsRepositoryProvider).arrears();
}
