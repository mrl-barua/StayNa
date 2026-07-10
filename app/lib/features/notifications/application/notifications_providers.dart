import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/utils/cursor_page.dart';
import '../data/notifications_repository.dart';
import '../domain/models.dart';

part 'notifications_providers.g.dart';

/// Cursor-paginated feed of the logged-in user's notifications, newest first
/// (the payment-history pattern). Pull-to-refresh re-runs [build]; the
/// load-more affordance calls [loadMore].
@riverpod
class Notifications extends _$Notifications {
  @override
  Future<CursorPageState<AppNotification>> build() async {
    final page =
        await ref.watch(notificationsRepositoryProvider).list(limit: 20);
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
          .read(notificationsRepositoryProvider)
          .list(cursor: current.nextCursor, limit: 20);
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
      state = AsyncError<CursorPageState<AppNotification>>(error, stack)
          .copyWithPrevious(AsyncData(current.copyWith(loadingMore: false)));
    }
  }
}

/// Unread count feeding the nav-tab badge (tenant) and bell (owner).
@riverpod
Future<int> unreadCount(Ref ref) {
  return ref.watch(notificationsRepositoryProvider).unreadCount();
}
