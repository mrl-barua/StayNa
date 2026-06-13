import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formats.dart';
import '../../../core/widgets/async_states.dart';
import '../../../core/widgets/auth_image.dart';
import '../../../core/widgets/skeleton.dart';
import '../../bills/domain/models.dart';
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
    final provider = _filter == _Filter.pending
        ? ownerPaymentsProvider(status: PaymentStatus.pending)
        : ownerPaymentsProvider();
    final payments = ref.watch(provider);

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
            child: payments.when(
              loading: () => const SkeletonList(),
              error: (error, _) => ErrorRetryView(
                error: error,
                onRetry: () => ref.invalidate(provider),
              ),
              data: (all) {
                // History shows decided submissions only.
                final rows = _filter == _Filter.pending
                    ? all
                    : [for (final p in all) if (!p.isPending) p];
                if (rows.isEmpty) {
                  return _filter == _Filter.pending
                      ? const EmptyStateView(
                          icon: Icons.payments_outlined,
                          title: 'No pending payments',
                          message:
                              'Payment proofs submitted by tenants appear '
                              'here for your review.',
                        )
                      : const EmptyStateView(
                          icon: Icons.history,
                          title: 'No decided payments yet',
                          message:
                              'Accepted and rejected payments appear here.',
                        );
                }
                return RefreshIndicator(
                  onRefresh: () => ref.refresh(provider.future),
                  child: ListView(
                    children: [
                      for (final payment in rows) _PaymentRow(payment: payment),
                      const SizedBox(height: 24),
                    ],
                  ),
                );
              },
            ),
          ),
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
              child: AuthImage(path: payment.proofPath),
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
