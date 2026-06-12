import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formats.dart';
import '../../../core/widgets/async_states.dart';
import '../../../core/widgets/auth_image.dart';
import '../../../core/widgets/skeleton.dart';
import '../application/bills_providers.dart';
import '../domain/models.dart';
import 'widgets/badges.dart';

class BillDetailScreen extends ConsumerWidget {
  const BillDetailScreen({super.key, required this.billId});

  final String billId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bill = ref.watch(billDetailProvider(billId));

    return Scaffold(
      appBar: AppBar(title: const Text('Bill')),
      body: bill.when(
        loading: () => const SkeletonList(rows: 4),
        error: (error, _) => ErrorRetryView(
          error: error,
          onRetry: () => ref.invalidate(billDetailProvider(billId)),
        ),
        data: (bill) => RefreshIndicator(
          onRefresh: () => ref.refresh(billDetailProvider(billId).future),
          child: ListView(
            children: [
              _BillHeader(bill: bill),
              const SectionHeader(title: 'Payment history'),
              if (bill.payments.isEmpty)
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Text(
                    'No payments submitted yet.',
                    style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                          color: context.colors.textSecondary,
                        ),
                  ),
                )
              else
                for (final payment in bill.payments)
                  _PaymentRow(payment: payment),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
      bottomNavigationBar: bill.valueOrNull?.isSettled == false
          ? SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: FilledButton(
                  onPressed: () => context.push(
                    '/t/bills/bill/$billId/pay',
                    extra: bill.valueOrNull,
                  ),
                  child: const Text('Submit payment'),
                ),
              ),
            )
          : null,
    );
  }
}

class _BillHeader extends StatelessWidget {
  const _BillHeader({required this.bill});

  final Bill bill;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(bill.description, style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(formatPeso(bill.amount),
                  style: theme.textTheme.headlineMedium),
              const SizedBox(width: 12),
              billStatusBadge(context, bill.status),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Due ${formatDate(bill.dueDate)}',
            style: theme.textTheme.bodyMedium!
                .copyWith(color: colors.textSecondary),
          ),
          if (!bill.isSettled && bill.approvedTotal > 0) ...[
            const SizedBox(height: 4),
            Text(
              '${formatPeso(bill.approvedTotal)} paid · '
              '${formatPeso(bill.remaining)} remaining',
              style: theme.textTheme.bodyMedium!
                  .copyWith(color: colors.textSecondary),
            ),
          ],
          if (bill.pendingTotal > 0) ...[
            const SizedBox(height: 4),
            Text(
              '${formatPeso(bill.pendingTotal)} awaiting owner review',
              style:
                  theme.textTheme.bodyMedium!.copyWith(color: colors.warning),
            ),
          ],
        ],
      ),
    );
  }
}

class _PaymentRow extends StatelessWidget {
  const _PaymentRow({required this.payment});

  final PaymentSubmission payment;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final theme = Theme.of(context);
    return Column(
      children: [
        ListTile(
          onTap: () => showAuthImageViewer(context, payment.proofPath),
          leading: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              width: 44,
              height: 44,
              child: AuthImage(path: payment.proofPath),
            ),
          ),
          title: Text(formatPeso(payment.amount),
              style: theme.textTheme.titleMedium),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Submitted ${formatDate(payment.createdAt)}',
                style: theme.textTheme.bodySmall!
                    .copyWith(color: colors.textSecondary),
              ),
              if (payment.status == PaymentStatus.rejected &&
                  payment.rejectReason != null)
                Text(
                  payment.rejectReason!,
                  style:
                      theme.textTheme.bodySmall!.copyWith(color: colors.danger),
                ),
            ],
          ),
          trailing: paymentStatusBadge(context, payment.status),
        ),
        Divider(height: 0.5, indent: 72, color: colors.divider),
      ],
    );
  }
}
