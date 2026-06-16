import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../data/statements_repository.dart';
import '../domain/models.dart';

part 'statements_providers.g.dart';

/// A tenancy's Statement of Account for [from]/[to] (YYYY-MM-DD or null for the
/// backend default: move-in → today). Null dates seed the picker from the
/// response's period on first load.
@riverpod
Future<Statement> statement(
  Ref ref,
  String tenancyId, {
  String? fromDate,
  String? toDate,
}) {
  final range = StatementRange(
    from: fromDate == null ? null : DateTime.parse(fromDate),
    to: toDate == null ? null : DateTime.parse(toDate),
  );
  return ref.watch(statementsRepositoryProvider).statement(tenancyId, range);
}
