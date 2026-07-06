import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formats.dart';
import '../../../core/widgets/async_states.dart';
import '../../../core/widgets/auth_image.dart';
import '../../../core/widgets/skeleton.dart';
import '../../bills/presentation/widgets/badges.dart';
import '../../notifications/presentation/widgets/notification_bell.dart';
import '../application/payments_providers.dart';
import '../domain/models.dart';

enum _Filter { pending, history }

class PaymentsScreen extends ConsumerStatefulWidget {
  const PaymentsScreen({super.key});

  @override
  ConsumerState<PaymentsScreen> createState() => _PaymentsScreenState();
}

class _PaymentsScreenState extends ConsumerState<PaymentsScreen> {
  _Filter _filter = _Filter.pending;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Payments'),
        actions: const [NotificationBell()],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: SegmentedButton<_Filter>(
              segments: const [
                ButtonSegment(value: _Filter.pending, label: Text('Pending')),
                ButtonSegment(value: _Filter.history, label: Text('History')),
              ],
              selected: {_filter},
              onSelectionChanged: (selection) =>
                  setState(() => _filter = selection.first),
            ),
          ),
          Expanded(
            child: _filter == _Filter.pending
                ? const _PendingList()
                : const _HistoryList(),
          ),
        ],
      ),
    );
  }
}

/// Pending tab: a single server-filtered page (`status=PENDING`).
class _PendingList extends ConsumerWidget {
  const _PendingList();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
            child: const EmptyStateView(
              icon: Icons.payments_outlined,
              title: 'No pending payments',
              message: 'Payment proofs submitted by tenants appear '
                  'here for your review.',
            ),
          );
        }
        return RefreshIndicator(
          onRefresh: () => ref.refresh(pendingPaymentsProvider.future),
          child: ListView(
            children: [
              for (final payment in rows) _PaymentRow(payment: payment),
              const SizedBox(height: 24),
            ],
          ),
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
            child: const EmptyStateView(
              icon: Icons.history,
              title: 'No decided payments yet',
              message: 'Accepted and rejected payments appear here.',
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
                      'Couldn\'t load more payments',
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall!
                          .copyWith(color: colors.danger),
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
                label: Text(failed ? 'Retry' : 'Load more'),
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
          'No more payments',
          style: Theme.of(context)
              .textTheme
              .labelSmall!
              .copyWith(color: colors.textSecondary),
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
              child: AuthImage(path: payment.proofPath, cacheWidth: 44),
            ),
          ),
          title: Text(
            '${formatPeso(payment.amount)} · ${payment.tenantName}',
            style: theme.textTheme.titleMedium,
          ),
          subtitle: Text(
            '${payment.billDescription} · ${payment.roomName}, '
            '${payment.houseName}\n'
            'Submitted ${formatDate(payment.createdAt)}',
            style:
                theme.textTheme.bodySmall!.copyWith(color: colors.textSecondary),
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
