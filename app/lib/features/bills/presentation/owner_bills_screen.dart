import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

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
import '../application/bills_providers.dart';
import '../domain/models.dart';
import '../domain/owner_bill.dart';
import 'widgets/badges.dart';

/// Client-side tenant-name filter over the loaded owner bills. Combines with
/// the status chips (which filter server-side via the provider parameter).
List<OwnerBill> filterOwnerBills(List<OwnerBill> bills, String query) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return bills;
  return [
    for (final item in bills)
      if (item.tenantName.toLowerCase().contains(q)) item,
  ];
}

/// Owner-wide bills: every bill across the owner's tenancies, filterable by
/// derived status. Reached from the dashboard's "Overdue bills" attention row
/// (pre-filtered to overdue). Each row carries its tenant/room/house context
/// and opens the shared bill detail.
class OwnerBillsScreen extends ConsumerStatefulWidget {
  const OwnerBillsScreen({super.key, this.initialStatus});

  /// Pre-selected status filter; null means "All".
  final BillStatus? initialStatus;

  @override
  ConsumerState<OwnerBillsScreen> createState() => _OwnerBillsScreenState();
}

class _OwnerBillsScreenState extends ConsumerState<OwnerBillsScreen> {
  late BillStatus? _status = widget.initialStatus;
  final _search = TextEditingController();
  final _controller = ScrollController();
  String _query = '';

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onScroll);
  }

  @override
  void dispose() {
    _search.dispose();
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
      ref.read(ownerBillsProvider(status: _status).notifier).loadMore();
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = ownerBillsProvider(status: _status);
    final bills = ref.watch(provider);
    final l10n = context.l10n;

    return Scaffold(
      appBar: AppTopBar(title: l10n.billsAllBillsTitle),
      body: Column(
        children: [
          SearchField(
            controller: _search,
            hint: l10n.billsSearchByTenantHint,
            onChanged: (value) => setState(() => _query = value),
          ),
          _StatusFilter(
            selected: _status,
            onChanged: (status) => setState(() => _status = status),
          ),
          Expanded(
            // skipError keeps the loaded pages on a failed loadMore (the
            // error surfaces inline in the footer instead).
            child: bills.when(
              skipError: true,
              loading: () => const SkeletonList(),
              error: (error, _) => ErrorRetryView(
                error: error,
                onRetry: () => ref.invalidate(provider),
              ),
              data: (state) {
                final all = state.items;
                if (all.isEmpty) {
                  return RefreshableEmpty(
                    onRefresh: () => ref.refresh(provider.future),
                    child: EmptyStateView(
                      title: _status == null
                          ? l10n.billsEmptyTitle
                          : l10n.billsNoStatusBills(
                              billStatusLabel(context, _status!).toLowerCase()),
                      message: _status == null
                          ? l10n.billsAllBillsEmptyMessage
                          : l10n.billsFilterEmptyMessage,
                    ),
                  );
                }
                final filtered = filterOwnerBills(all, _query);
                if (filtered.isEmpty) {
                  return RefreshableEmpty(
                    onRefresh: () => ref.refresh(provider.future),
                    child: EmptyStateView(
                      title: l10n.searchNoMatchesTitle,
                      message: l10n.billsSearchNoMatchesMessage,
                    ),
                  );
                }
                return RefreshIndicator(
                  onRefresh: () => ref.refresh(provider.future),
                  child: ListView(
                    controller: _controller,
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.only(bottom: navBarInset(context)),
                    children: [
                      Padding(
                        padding: Insets.screenH,
                        child: AppCard(
                          padding:
                              const EdgeInsets.symmetric(vertical: Insets.sm),
                          child: Column(
                            children: [
                              for (final item in filtered)
                                _OwnerBillRow(item: item),
                            ],
                          ),
                        ),
                      ),
                      LoadMoreFooter(
                        noun: l10n.nounBills,
                        hasMore: state.hasMore,
                        loading: state.loadingMore,
                        failed: bills.hasError,
                        onLoadMore: () =>
                            ref.read(provider.notifier).loadMore(),
                      ),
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

/// Status filter pills (All + the four derived statuses).
class _StatusFilter extends StatelessWidget {
  const _StatusFilter({required this.selected, required this.onChanged});

  final BillStatus? selected;
  final ValueChanged<BillStatus?> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        Insets.lg,
        Insets.md,
        Insets.lg,
        Insets.md,
      ),
      child: Align(
        alignment: Alignment.centerLeft,
        child: FilterPills<BillStatus?>(
          options: {
            null: context.l10n.billsStatusAll,
            for (final status in BillStatus.values)
              status: billStatusLabel(context, status),
          },
          selected: selected,
          onChanged: onChanged,
        ),
      ),
    );
  }
}

class _OwnerBillRow extends StatelessWidget {
  const _OwnerBillRow({required this.item});

  final OwnerBill item;

  @override
  Widget build(BuildContext context) {
    final bill = item.bill;
    return ListRow(
      onTap: () => context.push('/o/bills/bill/${bill.id}'),
      title: item.tenantName,
      subtitle: context.l10n.billsTypeAndDue(
        '${bill.description} · ${item.roomName}, ${item.houseName}',
        formatDate(bill.dueDate),
      ),
      trailing: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          AmountText(formatPeso(bill.amount)),
          Gaps.h4,
          billStatusBadge(context, bill.status),
        ],
      ),
    );
  }
}
