import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/utils/cursor_page.dart';
import '../data/bills_repository.dart';
import '../domain/models.dart';
import '../domain/owner_bill.dart';

part 'bills_providers.g.dart';

/// Cursor-paginated feed of the logged-in tenant's bills, newest due date
/// first (the payment-history pattern). Pull-to-refresh re-runs [build];
/// the load-more affordance calls [loadMore].
@riverpod
class MyBills extends _$MyBills {
  @override
  Future<CursorPageState<Bill>> build() async {
    final page = await ref.watch(billsRepositoryProvider).myBills(limit: 20);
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
          .read(billsRepositoryProvider)
          .myBills(cursor: current.nextCursor, limit: 20);
      state = AsyncData(
        CursorPageState(
          items: [...current.items, ...page.items],
          nextCursor: page.nextCursor,
        ),
      );
    } catch (error, stack) {
      // Keep the already-loaded items; surface the failure so the tail loader
      // can offer a retry without wiping the list. Publish the loadingMore
      // reset first so the merged AsyncError (copyWithPrevious) retains
      // loadingMore: false — otherwise the guard above blocks every retry.
      state = AsyncData(current.copyWith(loadingMore: false));
      state = AsyncError<CursorPageState<Bill>>(error, stack)
          .copyWithPrevious(AsyncData(current.copyWith(loadingMore: false)));
    }
  }
}

@riverpod
Future<Bill> billDetail(Ref ref, String billId) {
  return ref.watch(billsRepositoryProvider).billDetail(billId);
}

/// Owner: one tenancy's bill history, newest due date first. Feeds the
/// Bills section on the tenant detail screen.
@riverpod
Future<List<Bill>> tenancyBills(Ref ref, String tenancyId) {
  return ref.watch(billsRepositoryProvider).tenancyBills(tenancyId);
}

/// Cursor-paginated feed of bills across all the owner's tenancies, keyed by
/// the optional derived [status] filter (server-side; the client-side name
/// search on the screen composes over the loaded pages).
@riverpod
class OwnerBills extends _$OwnerBills {
  @override
  Future<CursorPageState<OwnerBill>> build({BillStatus? status}) async {
    final page = await ref
        .watch(billsRepositoryProvider)
        .ownerBills(status: status, limit: 20);
    return CursorPageState.fromPage(page);
  }

  /// Fetch the next page (if any) and append it. Same contract as
  /// [MyBills.loadMore].
  Future<void> loadMore() async {
    final current = state.valueOrNull;
    if (current == null || current.loadingMore || !current.hasMore) return;

    state = AsyncData(current.copyWith(loadingMore: true));
    try {
      final page = await ref
          .read(billsRepositoryProvider)
          .ownerBills(status: status, cursor: current.nextCursor, limit: 20);
      state = AsyncData(
        CursorPageState(
          items: [...current.items, ...page.items],
          nextCursor: page.nextCursor,
        ),
      );
    } catch (error, stack) {
      state = AsyncData(current.copyWith(loadingMore: false));
      state = AsyncError<CursorPageState<OwnerBill>>(error, stack)
          .copyWithPrevious(AsyncData(current.copyWith(loadingMore: false)));
    }
  }
}
