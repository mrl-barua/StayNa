import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../bills/domain/models.dart';
import '../data/payments_repository.dart';
import '../domain/models.dart';

part 'payments_providers.g.dart';

/// Pending payment submissions across the owner's houses, newest first. The
/// queue is short-lived (owners clear it promptly), so it is fetched as a
/// single server-filtered page rather than paginated.
@riverpod
Future<List<PaymentReview>> pendingPayments(Ref ref) async {
  final page = await ref
      .watch(paymentsRepositoryProvider)
      .list(status: PaymentStatus.pending, limit: 100);
  return page.items;
}

/// Accumulated, decided payment history (accepted + rejected), oldest pages
/// first appended as the user loads more. Server-paginated via [PaymentPage]'s
/// cursor; [PaymentHistoryState.hasMore] is false once the cursor is null.
class PaymentHistoryState {
  const PaymentHistoryState({
    required this.items,
    required this.nextCursor,
    this.loadingMore = false,
  });

  final List<PaymentReview> items;
  final String? nextCursor;
  final bool loadingMore;

  bool get hasMore => nextCursor != null;

  PaymentHistoryState copyWith({
    List<PaymentReview>? items,
    String? nextCursor,
    bool clearCursor = false,
    bool? loadingMore,
  }) {
    return PaymentHistoryState(
      items: items ?? this.items,
      nextCursor: clearCursor ? null : (nextCursor ?? this.nextCursor),
      loadingMore: loadingMore ?? this.loadingMore,
    );
  }
}

/// Cursor-paginated history feed. The decided tab watches this; pull-to-refresh
/// re-runs [build], and the load-more affordance calls [loadMore].
@riverpod
class PaymentHistory extends _$PaymentHistory {
  @override
  Future<PaymentHistoryState> build() async {
    final page = await ref.watch(paymentsRepositoryProvider).list(limit: 20);
    final decided = _decidedOnly(page.items);
    return PaymentHistoryState(items: decided, nextCursor: page.nextCursor);
  }

  /// Fetch the next page (if any) and append it. No-ops while a page is in
  /// flight, when the list has not loaded yet, or when there is no next cursor.
  Future<void> loadMore() async {
    final current = state.valueOrNull;
    if (current == null || current.loadingMore || !current.hasMore) return;

    state = AsyncData(current.copyWith(loadingMore: true));
    try {
      final page = await ref
          .read(paymentsRepositoryProvider)
          .list(cursor: current.nextCursor, limit: 20);
      state = AsyncData(
        PaymentHistoryState(
          items: [...current.items, ..._decidedOnly(page.items)],
          nextCursor: page.nextCursor,
        ),
      );
    } catch (error, stack) {
      // Keep the already-loaded items; surface the failure so the tail loader
      // can offer a retry without wiping the list.
      //
      // Riverpod merges a published AsyncError with the element's CURRENT
      // state (asyncTransition → copyWithPrevious), which here still carries
      // loadingMore: true — left as-is that flag would stick and the
      // `current.loadingMore` guard above would block every retry. Publish
      // the flag reset first so the merged error retains loadingMore: false.
      state = AsyncData(current.copyWith(loadingMore: false));
      state = AsyncError<PaymentHistoryState>(error, stack)
          .copyWithPrevious(AsyncData(current.copyWith(loadingMore: false)));
    }
  }

  /// The unfiltered feed includes pending rows; the history tab shows only
  /// decided (accepted/rejected) submissions.
  List<PaymentReview> _decidedOnly(List<PaymentReview> items) =>
      [for (final p in items) if (!p.isPending) p];
}

/// A single payment for the review screen when only its id is known (a cold
/// notification/deep-link tap). Resolves null if it is no longer in the queue.
@riverpod
Future<PaymentReview?> paymentById(Ref ref, String paymentId) {
  return ref.watch(paymentsRepositoryProvider).findById(paymentId);
}
