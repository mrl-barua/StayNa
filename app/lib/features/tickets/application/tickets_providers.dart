import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/utils/cursor_page.dart';
import '../data/tickets_repository.dart';
import '../domain/models.dart';

part 'tickets_providers.g.dart';

/// Cursor-paginated feed of the logged-in tenant's tickets, newest first
/// (the payment-history pattern). Pull-to-refresh re-runs [build]; the
/// load-more affordance calls [loadMore].
@riverpod
class MyTickets extends _$MyTickets {
  @override
  Future<CursorPageState<Ticket>> build() async {
    final page =
        await ref.watch(ticketsRepositoryProvider).myTickets(limit: 20);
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
          .read(ticketsRepositoryProvider)
          .myTickets(cursor: current.nextCursor, limit: 20);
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
      state = AsyncError<CursorPageState<Ticket>>(error, stack)
          .copyWithPrevious(AsyncData(current.copyWith(loadingMore: false)));
    }
  }
}

/// Cursor-paginated feed of tickets across the owner's houses, newest first.
@riverpod
class OwnerTickets extends _$OwnerTickets {
  @override
  Future<CursorPageState<Ticket>> build() async {
    final page =
        await ref.watch(ticketsRepositoryProvider).ownerTickets(limit: 20);
    return CursorPageState.fromPage(page);
  }

  /// Fetch the next page (if any) and append it. Same contract as
  /// [MyTickets.loadMore].
  Future<void> loadMore() async {
    final current = state.valueOrNull;
    if (current == null || current.loadingMore || !current.hasMore) return;

    state = AsyncData(current.copyWith(loadingMore: true));
    try {
      final page = await ref
          .read(ticketsRepositoryProvider)
          .ownerTickets(cursor: current.nextCursor, limit: 20);
      state = AsyncData(
        CursorPageState(
          items: [...current.items, ...page.items],
          nextCursor: page.nextCursor,
        ),
      );
    } catch (error, stack) {
      state = AsyncData(current.copyWith(loadingMore: false));
      state = AsyncError<CursorPageState<Ticket>>(error, stack)
          .copyWithPrevious(AsyncData(current.copyWith(loadingMore: false)));
    }
  }
}

@riverpod
Future<Ticket> ticketDetail(Ref ref, String ticketId) {
  return ref.watch(ticketsRepositoryProvider).detail(ticketId);
}
