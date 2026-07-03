import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/api/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formats.dart';
import '../../../../core/widgets/async_states.dart';
import '../../application/bills_providers.dart';
import '../../domain/models.dart';
import 'badges.dart';

/// Owner-facing bill history for one tenancy: the 5 most recent bills with an
/// in-place "Show all" expander and an Add-charge entry point. Embedded in
/// TenantDetailScreen between the Guests and Statement sections.
class TenancyBillsSection extends ConsumerStatefulWidget {
  const TenancyBillsSection({
    super.key,
    required this.tenancyId,
    required this.roomId,
    required this.canAdd,
  });

  final String tenancyId;
  final String roomId;

  /// Archived tenancies cannot receive new charges (server-enforced too).
  final bool canAdd;

  @override
  ConsumerState<TenancyBillsSection> createState() =>
      _TenancyBillsSectionState();
}

class _TenancyBillsSectionState extends ConsumerState<TenancyBillsSection> {
  static const _collapsedCount = 5;
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final bills = ref.watch(tenancyBillsProvider(widget.tenancyId));
    return Column(
      children: [
        SectionHeader(
          title: 'Bills',
          trailing: widget.canAdd
              ? TextButton(
                  onPressed: () => context.push(
                    '/o/rooms/room/${widget.roomId}'
                    '/tenancy/${widget.tenancyId}/add-charge',
                  ),
                  child: const Text('Add charge'),
                )
              : null,
        ),
        bills.when(
          loading: () => const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (error, _) => _SectionError(
            error: error,
            onRetry: () =>
                ref.invalidate(tenancyBillsProvider(widget.tenancyId)),
          ),
          data: (list) {
            if (list.isEmpty) {
              return const _Hint('No bills for this tenancy yet.');
            }
            final visible =
                _expanded ? list : list.take(_collapsedCount).toList();
            return Column(
              children: [
                for (final bill in visible) _BillRow(bill: bill),
                if (list.length > _collapsedCount)
                  TextButton(
                    onPressed: () => setState(() => _expanded = !_expanded),
                    child: Text(
                      _expanded ? 'Show less' : 'Show all (${list.length})',
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _BillRow extends StatelessWidget {
  const _BillRow({required this.bill});

  final Bill bill;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final theme = Theme.of(context);
    return Column(
      children: [
        ListTile(
          onTap: () => context.push('/o/bills/bill/${bill.id}'),
          leading: Icon(bill.type.icon, color: colors.textSecondary),
          title: Text(bill.description),
          subtitle: Text(
            '${bill.type.label} · due ${formatDate(bill.dueDate)}',
            style: theme.textTheme.bodySmall!
                .copyWith(color: colors.textSecondary),
          ),
          trailing: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                formatPeso(bill.amount),
                style: theme.textTheme.labelMedium!.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 4),
              billStatusBadge(context, bill.status),
            ],
          ),
        ),
        Divider(height: 0.5, indent: 56, color: colors.divider),
      ],
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Text(
        text,
        style: Theme.of(context)
            .textTheme
            .bodyMedium!
            .copyWith(color: context.colors.textSecondary),
      ),
    );
  }
}

class _SectionError extends StatelessWidget {
  const _SectionError({required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              apiErrorMessage(error),
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium!
                  .copyWith(color: colors.textSecondary),
            ),
          ),
          const SizedBox(width: 8),
          TextButton(onPressed: onRetry, child: const Text('Try again')),
        ],
      ),
    );
  }
}
