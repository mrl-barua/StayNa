import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/onboarding/screen_tour.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/formats.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_controls.dart';
import '../../../core/widgets/async_states.dart';
import '../../../core/widgets/list_row.dart';
import '../../../core/widgets/load_more_footer.dart';
import '../../../core/widgets/pill_nav_bar.dart';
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
      appBar: AppTopBar(
        title: l10n.tabPayments,
        root: true,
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
              padding: const EdgeInsets.fromLTRB(
                Insets.lg,
                Insets.sm,
                Insets.lg,
                Insets.xs,
              ),
              child: SegmentedControl<_Filter>(
                key: _segmentKey,
                segments: {
                  _Filter.pending: l10n.paymentsStatusPending,
                  _Filter.history: l10n.paymentsFilterHistory,
                },
                selected: _filter,
                onChanged: (filter) => setState(() => _filter = filter),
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
                        title: l10n.searchNoMatchesTitle,
                        message: l10n.paymentsSearchNoMatchesMessage,
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: () =>
                          ref.refresh(pendingPaymentsProvider.future),
                      child: ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: EdgeInsets.fromLTRB(
                          Insets.lg,
                          Insets.md,
                          Insets.lg,
                          navBarInset(context),
                        ),
                        children: [_PaymentsCard(payments: filtered)],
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
              title: context.l10n.paymentsHistoryEmptyTitle,
              message: context.l10n.paymentsHistoryEmptyMessage,
            ),
          );
        }
        return RefreshIndicator(
          onRefresh: () => ref.refresh(paymentHistoryProvider.future),
          child: ListView(
            controller: _controller,
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              Insets.lg,
              Insets.md,
              Insets.lg,
              navBarInset(context),
            ),
            children: [
              _PaymentsCard(payments: state.items),
              LoadMoreFooter(
                noun: context.l10n.nounPayments,
                hasMore: state.hasMore,
                loading: state.loadingMore,
                failed: history.hasError,
                onLoadMore: () =>
                    ref.read(paymentHistoryProvider.notifier).loadMore(),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// The rows of either tab, in one card.
class _PaymentsCard extends StatelessWidget {
  const _PaymentsCard({required this.payments});

  final List<PaymentReview> payments;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.symmetric(vertical: Insets.sm),
      child: Column(
        children: [
          for (final payment in payments) _PaymentRow(payment: payment),
        ],
      ),
    );
  }
}

class _PaymentRow extends StatelessWidget {
  const _PaymentRow({required this.payment});

  final PaymentReview payment;

  @override
  Widget build(BuildContext context) {
    return ListRow(
      onTap: () =>
          context.push('/o/payments/review/${payment.id}', extra: payment),
      leading: AppAvatar(name: payment.tenantName),
      title: payment.tenantName,
      subtitle: '${payment.billDescription} · ${payment.roomName}, '
          '${payment.houseName} · '
          '${context.l10n.paymentsSubmittedOn(formatDate(payment.createdAt))}',
      // Amount over status, so the name keeps its width.
      trailing: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          AmountText(formatPeso(payment.amount)),
          Gaps.h4,
          paymentStatusBadge(context, payment.status),
        ],
      ),
    );
  }
}
