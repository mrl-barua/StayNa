import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/onboarding/screen_tour.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formats.dart';
import '../../../core/widgets/app_illustrations.dart';
import '../../../core/widgets/async_states.dart';
import '../../../core/widgets/auth_image.dart';
import '../../../core/widgets/search_field.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../l10n/l10n.dart';
import '../../bills/presentation/widgets/badges.dart';
import '../../notifications/presentation/widgets/notification_bell.dart';
import '../application/payments_providers.dart';
import '../domain/models.dart';

/// Client-side search over the pending review queue: matches the paying
/// tenant's name or the submitted amount. The amount match is typed-text
/// tolerant (commas and the peso sign are ignored, e.g. "₱1,500" finds
/// 1500.00). History is server-paginated, so search stays pending-only.
List<PaymentReview> filterPendingPayments(
  List<PaymentReview> payments,
  String query,
) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return payments;
  final amountQuery = q.replaceAll(',', '').replaceAll('₱', '');
  return [
    for (final payment in payments)
      if (payment.tenantName.toLowerCase().contains(q) ||
          (amountQuery.isNotEmpty &&
              payment.amount.toStringAsFixed(2).contains(amountQuery)))
        payment,
  ];
}

enum _Filter { pending, history }

class PaymentsScreen extends ConsumerStatefulWidget {
  const PaymentsScreen({super.key});

  @override
  ConsumerState<PaymentsScreen> createState() => _PaymentsScreenState();
}

class _PaymentsScreenState extends ConsumerState<PaymentsScreen> {
  _Filter _filter = _Filter.pending;
  final _segmentKey = GlobalKey();
  final _bellKey = GlobalKey();
  final _searchKey = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.tabPayments),
        actions: [NotificationBell(key: _bellKey)],
      ),
      body: ScreenTour(
        screenId: 'o_payments',
        steps: [
          TourStep(
            targetKey: _segmentKey,
            title: l10n.paymentsTourSegmentTitle,
            body: l10n.paymentsTourSegmentBody,
          ),
          TourStep(
            targetKey: _searchKey,
            title: l10n.paymentsTourSearchTitle,
            body: l10n.paymentsTourSearchBody,
          ),
          TourStep(
            targetKey: _bellKey,
            title: l10n.paymentsTourBellTitle,
            body: l10n.paymentsTourBellBody,
          ),
        ],
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: SegmentedButton<_Filter>(
                key: _segmentKey,
                segments: [
                  ButtonSegment(
                      value: _Filter.pending,
                      label: Text(l10n.paymentsStatusPending)),
                  ButtonSegment(
                      value: _Filter.history,
                      label: Text(l10n.paymentsFilterHistory)),
                ],
                selected: {_filter},
                onSelectionChanged: (selection) =>
                    setState(() => _filter = selection.first),
              ),
            ),
            Expanded(
              child: _filter == _Filter.pending
                  ? _PendingList(searchFieldKey: _searchKey)
                  : const _HistoryList(),
            ),
          ],
        ),
      ),
    );
  }
}

/// Pending tab: a single server-filtered page (`status=PENDING`).
class _PendingList extends ConsumerStatefulWidget {
  const _PendingList({this.searchFieldKey});

  /// Tour anchor for the search field below (owned by [PaymentsScreen]).
  final GlobalKey? searchFieldKey;

  @override
  ConsumerState<_PendingList> createState() => _PendingListState();
}

class _PendingListState extends ConsumerState<_PendingList> {
  final _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final payments = ref.watch(pendingPaymentsProvider);
    return payments.when(
      loading: () => const SkeletonList(),
      error: (error, _) => ErrorRetryView(
        error: error,
        onRetry: () => ref.invalidate(pendingPaymentsProvider),
      ),
      data: (rows) {
        if (rows.isEmpty) {
          return RefreshableEmpty(
            onRefresh: () => ref.refresh(pendingPaymentsProvider.future),
            child: EmptyStateView(
              icon: Icons.payments_outlined,
              illustration: AppIllustrationKind.allCaughtUp,
              title: l10n.paymentsEmptyPendingTitle,
              message: l10n.paymentsEmptyPendingMessage,
            ),
          );
        }
        final filtered = filterPendingPayments(rows, _query);
        return Column(
          children: [
            SearchField(
              key: widget.searchFieldKey,
              controller: _search,
              hint: l10n.paymentsSearchHint,
              onChanged: (value) => setState(() => _query = value),
            ),
            Expanded(
              child: filtered.isEmpty
                  ? RefreshableEmpty(
                      onRefresh: () =>
                          ref.refresh(pendingPaymentsProvider.future),
                      child: EmptyStateView(
                        icon: Icons.search_off_outlined,
                        illustration: AppIllustrationKind.searchNoResults,
                        title: l10n.searchNoMatchesTitle,
                        message: l10n.paymentsSearchNoMatchesMessage,
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: () =>
                          ref.refresh(pendingPaymentsProvider.future),
                      child: ListView(
                        children: [
                          for (final payment in filtered)
                            _PaymentRow(payment: payment),
                          const SizedBox(height: 24),
                        ],
                      ),
                    ),
            ),
          ],
        );
      },
    );
  }
}

/// History tab: cursor-paginated, decided submissions, with load-more on
/// scroll-to-end plus an explicit tail button as a fallback affordance.
class _HistoryList extends ConsumerStatefulWidget {
  const _HistoryList();

  @override
  ConsumerState<_HistoryList> createState() => _HistoryListState();
}

class _HistoryListState extends ConsumerState<_HistoryList> {
  final _controller = ScrollController();

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onScroll);
  }

  @override
  void dispose() {
    _controller
      ..removeListener(_onScroll)
      ..dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_controller.hasClients) return;
    final position = _controller.position;
    // Pre-fetch the next page slightly before the very end for a seamless feel.
    if (position.pixels >= position.maxScrollExtent - 240) {
      ref.read(paymentHistoryProvider.notifier).loadMore();
    }
  }

  @override
  Widget build(BuildContext context) {
    final history = ref.watch(paymentHistoryProvider);
    return history.when(
      // A failed loadMore keeps the already-loaded items (AsyncError
      // .copyWithPrevious): without skipError the whole tab would flip to the
      // error view and lose scroll position. The tail failure surfaces inline
      // in the footer instead.
      skipError: true,
      loading: () => const SkeletonList(),
      error: (error, _) => ErrorRetryView(
        error: error,
        onRetry: () => ref.invalidate(paymentHistoryProvider),
      ),
      data: (state) {
        if (state.items.isEmpty) {
          return RefreshableEmpty(
            onRefresh: () => ref.refresh(paymentHistoryProvider.future),
            child: EmptyStateView(
              icon: Icons.history,
              title: context.l10n.paymentsHistoryEmptyTitle,
              message: context.l10n.paymentsHistoryEmptyMessage,
            ),
          );
        }
        return RefreshIndicator(
          onRefresh: () => ref.refresh(paymentHistoryProvider.future),
          child: ListView.builder(
            controller: _controller,
            itemCount: state.items.length + 1,
            itemBuilder: (context, index) {
              if (index < state.items.length) {
                return _PaymentRow(payment: state.items[index]);
              }
              return _LoadMoreFooter(
                hasMore: state.hasMore,
                loading: state.loadingMore,
                failed: history.hasError,
                onLoadMore: () =>
                    ref.read(paymentHistoryProvider.notifier).loadMore(),
              );
            },
          ),
        );
      },
    );
  }
}

/// Tail of the history list: a spinner while a page is in flight, an explicit
/// "Load more" button while pages remain (a retry treatment when the last
/// page fetch failed), or a subtle end-of-list marker.
class _LoadMoreFooter extends StatelessWidget {
  const _LoadMoreFooter({
    required this.hasMore,
    required this.loading,
    required this.failed,
    required this.onLoadMore,
  });

  final bool hasMore;
  final bool loading;
  final bool failed;
  final VoidCallback onLoadMore;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final l10n = context.l10n;
    if (loading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 20),
        child: Center(
          child: SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2.5),
          ),
        ),
      );
    }
    if (hasMore) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        child: Column(
          children: [
            if (failed) ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.error_outline, size: 16, color: colors.danger),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      l10n.commonLoadMoreFailed(l10n.nounPayments),
                      style: Theme.of(
                        context,
                      ).textTheme.bodySmall!.copyWith(color: colors.danger),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
            ],
            Center(
              child: TextButton.icon(
                onPressed: onLoadMore,
                icon: Icon(failed ? Icons.refresh : Icons.expand_more),
                label: Text(
                    failed ? l10n.commonRetryShort : l10n.commonLoadMore),
              ),
            ),
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      child: Center(
        child: Text(
          l10n.commonNoMore(l10n.nounPayments),
          style: Theme.of(
            context,
          ).textTheme.labelSmall!.copyWith(color: colors.textSecondary),
        ),
      ),
    );
  }
}

class _PaymentRow extends StatelessWidget {
  const _PaymentRow({required this.payment});

  final PaymentReview payment;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final theme = Theme.of(context);
    return Column(
      children: [
        ListTile(
          onTap: () =>
              context.push('/o/payments/review/${payment.id}', extra: payment),
          leading: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              width: 44,
              height: 44,
              // Settlement rows have no proof photo behind their path.
              child: payment.isDepositSettlement
                  ? ColoredBox(
                      color: colors.background,
                      child: Icon(
                        Icons.savings_outlined,
                        color: colors.textSecondary,
                      ),
                    )
                  : AuthImage(path: payment.proofPath, cacheWidth: 44),
            ),
          ),
          title: Text(
            '${formatPeso(payment.amount)} · ${payment.tenantName}',
            style: theme.textTheme.titleMedium,
          ),
          subtitle: Text(
            '${payment.billDescription} · ${payment.roomName}, '
            '${payment.houseName}\n'
            '${context.l10n.paymentsSubmittedOn(formatDate(payment.createdAt))}',
            style: theme.textTheme.bodySmall!.copyWith(
              color: colors.textSecondary,
            ),
          ),
          isThreeLine: true,
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              paymentStatusBadge(context, payment.status),
              const SizedBox(width: 4),
              Icon(Icons.chevron_right, color: colors.textSecondary),
            ],
          ),
        ),
        Divider(height: 0.5, indent: 72, color: colors.divider),
      ],
    );
  }
}
