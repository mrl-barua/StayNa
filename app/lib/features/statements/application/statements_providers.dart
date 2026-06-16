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
  String? from,
  String? to,
}) {
  final range = StatementRange(
    from: from == null ? null : DateTime.parse(from),
    to: to == null ? null : DateTime.parse(to),
  );
  return ref.watch(statementsRepositoryProvider).statement(tenancyId, range);
}
