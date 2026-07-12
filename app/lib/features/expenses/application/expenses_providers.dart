import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/utils/cursor_page.dart';
import '../data/expenses_repository.dart';
import '../domain/models.dart';

part 'expenses_providers.g.dart';

/// Cursor-paginated feed of one house's expense log, newest incurred-date
/// first, optionally filtered by [category] (server-side). Pull-to-refresh
/// re-runs [build]; the load-more affordance calls [loadMore].
@riverpod
class HouseExpenses extends _$HouseExpenses {
  @override
  Future<CursorPageState<Expense>> build(
    String houseId, {
    ExpenseCategory? category,
  }) async {
    final page = await ref
        .watch(expensesRepositoryProvider)
        .list(houseId, category: category, limit: 20);
    return CursorPageState.fromPage(page);
  }

  /// Fetch the next page (if any) and append it. No-ops while a page is in
  /// flight, when the list has not loaded yet, or when there is no next
  /// cursor. Same contract as OwnerBills.loadMore.
  Future<void> loadMore() async {
    final current = state.valueOrNull;
    if (current == null || current.loadingMore || !current.hasMore) return;

    state = AsyncData(current.copyWith(loadingMore: true));
    try {
      final page = await ref.read(expensesRepositoryProvider).list(
            houseId,
            category: category,
            cursor: current.nextCursor,
            limit: 20,
          );
      state = AsyncData(
        CursorPageState(
          items: [...current.items, ...page.items],
          nextCursor: page.nextCursor,
        ),
      );
    } catch (error, stack) {
      // Keep the already-loaded items; reset loadingMore before publishing
      // the error so the merged state can retry (the payments dance).
      state = AsyncData(current.copyWith(loadingMore: false));
      state = AsyncError<CursorPageState<Expense>>(error, stack)
          .copyWithPrevious(AsyncData(current.copyWith(loadingMore: false)));
    }
  }
}
