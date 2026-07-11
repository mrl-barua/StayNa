import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/utils/cursor_page.dart';
import '../data/visitor_passes_repository.dart';
import '../domain/models.dart';

part 'visitor_passes_providers.g.dart';

/// Cursor-paginated feed of the logged-in tenant's visitor passes, newest
/// first (the payment-history pattern). Pull-to-refresh re-runs [build]; the
/// load-more affordance calls [loadMore].
@riverpod
class MyVisitorPasses extends _$MyVisitorPasses {
  @override
  Future<CursorPageState<VisitorPass>> build() async {
    final page =
        await ref.watch(visitorPassesRepositoryProvider).myPasses(limit: 20);
    return CursorPageState.fromPage(page);
  }

  /// Fetch the next page (if any) and append it. No-ops while a page is in
  /// flight, when the list has not loaded yet, or when there is no next cursor.
  Future<void> loadMore() async {
    final current = state.valueOrNull;
    if (current == null || current.loadingMore || !current.hasMore) return;

    state = AsyncData(current.copyWith(loadingMore: true));
    try {
      final page = await ref
          .read(visitorPassesRepositoryProvider)
          .myPasses(cursor: current.nextCursor, limit: 20);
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
      state = AsyncError<CursorPageState<VisitorPass>>(error, stack)
          .copyWithPrevious(AsyncData(current.copyWith(loadingMore: false)));
    }
  }
}

/// Cursor-paginated feed of visitor passes across the owner's houses,
/// newest first.
@riverpod
class OwnerVisitorPasses extends _$OwnerVisitorPasses {
  @override
  Future<CursorPageState<VisitorPass>> build() async {
    final page =
        await ref.watch(visitorPassesRepositoryProvider).ownerPasses(limit: 20);
    return CursorPageState.fromPage(page);
  }

  /// Fetch the next page (if any) and append it. Same contract as
  /// [MyVisitorPasses.loadMore].
  Future<void> loadMore() async {
    final current = state.valueOrNull;
    if (current == null || current.loadingMore || !current.hasMore) return;

    state = AsyncData(current.copyWith(loadingMore: true));
    try {
      final page = await ref
          .read(visitorPassesRepositoryProvider)
          .ownerPasses(cursor: current.nextCursor, limit: 20);
      state = AsyncData(
        CursorPageState(
          items: [...current.items, ...page.items],
          nextCursor: page.nextCursor,
        ),
      );
    } catch (error, stack) {
      state = AsyncData(current.copyWith(loadingMore: false));
      state = AsyncError<CursorPageState<VisitorPass>>(error, stack)
          .copyWithPrevious(AsyncData(current.copyWith(loadingMore: false)));
    }
  }
}
