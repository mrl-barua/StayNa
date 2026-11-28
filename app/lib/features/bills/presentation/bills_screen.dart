import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_client.dart';
import '../../../core/onboarding/screen_tour.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/file_share.dart';
import '../../../core/utils/formats.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_controls.dart';
import '../../../core/widgets/async_states.dart';
import '../../../core/widgets/list_row.dart';
import '../../../core/widgets/load_more_footer.dart';
import '../../../core/widgets/pill_nav_bar.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../l10n/l10n.dart';
import '../../my_room/application/my_room_providers.dart';
import '../../statements/data/statements_repository.dart';
import '../application/bills_providers.dart';
import '../domain/models.dart';
import 'widgets/badges.dart';

/// Vertical-only padding for a card that holds rows.
const _rows = EdgeInsets.symmetric(vertical: Insets.sm);

class BillsScreen extends ConsumerStatefulWidget {
  const BillsScreen({super.key});

  @override
  ConsumerState<BillsScreen> createState() => _BillsScreenState();
}

class _BillsScreenState extends ConsumerState<BillsScreen> {
  final _controller = ScrollController();
  final _outstandingKey = GlobalKey();
  final _statementKey = GlobalKey();
  final _settledKey = GlobalKey();
  bool _downloadingStatement = false;

  /// Free (not Pro-gated) statement PDF — unlike the "Statement of account"
  /// action above, which opens the full ledger view and can 403 on a
  /// non-Pro owner. This always works for the tenant's own tenancy.
  Future<void> _downloadStatement(String tenancyId) async {
    setState(() => _downloadingStatement = true);
    try {
      final bytes =
          await ref.read(statementsRepositoryProvider).myStatementPdf(tenancyId);
      await shareBytes(
        bytes: bytes,
        filename: 'statement.pdf',
        mimeType: 'application/pdf',
      );
    } catch (e) {
      if (!mounted) return;
      Haptics.warning();
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(apiErrorMessage(e))));
    } finally {
      if (mounted) setState(() => _downloadingStatement = false);
    }
  }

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
      ref.read(myBillsProvider.notifier).loadMore();
    }
  }

  /// The two statement actions, offered whenever there is an active tenancy
  /// (also while the bills load, fail or come back empty).
  Widget _statementCard(String tenancyId) {
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.sm, Insets.lg, 0),
      child: AppCard(
        padding: _rows,
        child: Column(
          children: [
            ListRow(
              key: _statementKey,
              title: l10n.billsStatementOfAccountAction,
              chevron: true,
              onTap: () => context.push('/statement/$tenancyId'),
            ),
            ListRow(
              title: l10n.billsDownloadStatementTooltip,
              onTap: _downloadingStatement
                  ? null
                  : () => _downloadStatement(tenancyId),
              trailing: _downloadingStatement
                  ? const SizedBox.square(
                      dimension: IconSizes.md,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.ios_share_outlined, size: IconSizes.md),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final bills = ref.watch(myBillsProvider);
    // Tenancy id for the Statement of Account. The SOA screen surfaces a 403
    // gracefully when the owner isn't on Pro, so we always offer the action
    // when there's an active tenancy.
    final tenancyId = ref.watch(myRoomProvider).valueOrNull?.id;

    // Loading, error and empty states keep the statement actions above them.
    Widget withStatement(Widget child) => tenancyId == null
        ? child
        : Column(children: [_statementCard(tenancyId), Expanded(child: child)]);

    return Scaffold(
      appBar: AppTopBar(title: l10n.tabBills, root: true),
      // A failed loadMore keeps the already-loaded items (AsyncError
      // .copyWithPrevious): without skipError the whole screen would flip to
      // the error view and lose scroll position. The tail failure surfaces
      // inline in the footer instead.
      body: bills.when(
        skipError: true,
        loading: () => withStatement(const SkeletonList()),
        error: (error, _) => withStatement(
          ErrorRetryView(
            error: error,
            onRetry: () => ref.invalidate(myBillsProvider),
          ),
        ),
        data: (state) {
          final all = state.items;
          if (all.isEmpty) {
            return withStatement(
              RefreshableEmpty(
                onRefresh: () => ref.refresh(myBillsProvider.future),
                child: EmptyStateView(
                  title: l10n.billsEmptyTitle,
                  message: l10n.billsEmptyMessage,
                ),
              ),
            );
          }
          // The Outstanding/Settled sectioning applies to the pages loaded so
          // far; older settled bills stream in as the user loads more.
          final outstanding = [
            for (final b in all)
              if (!b.isSettled) b,
          ];
          final settled = [
            for (final b in all)
              if (b.isSettled) b,
          ];
          Widget card(List<Bill> rows) => Padding(
                padding: Insets.screenH,
                child: AppCard(
                  padding: _rows,
                  child: Column(
                    children: [for (final bill in rows) _BillRow(bill: bill)],
                  ),
                ),
              );
          return ScreenTour(
            screenId: 't_bills',
            steps: [
              TourStep(
                targetKey: _outstandingKey,
                title: l10n.billsTourOutstandingTitle,
                body: l10n.billsTourOutstandingBody,
              ),
              TourStep(
                targetKey: _statementKey,
                title: l10n.billsStatementOfAccountAction,
                body: l10n.billsTourStatementBody,
              ),
              TourStep(
                targetKey: _settledKey,
                title: l10n.billsTourSettledTitle,
                body: l10n.billsTourSettledBody,
              ),
            ],
            child: RefreshIndicator(
              onRefresh: () => ref.refresh(myBillsProvider.future),
              child: ListView(
                controller: _controller,
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.only(bottom: navBarInset(context)),
                children: [
                  if (tenancyId != null) _statementCard(tenancyId),
                  if (outstanding.isNotEmpty) ...[
                    SectionHeader(
                      key: _outstandingKey,
                      title: l10n.billsSectionOutstanding,
                    ),
                    card(outstanding),
                  ],
                  if (settled.isNotEmpty) ...[
                    SectionHeader(
                      key: _settledKey,
                      title: l10n.billsSectionSettled,
                    ),
                    card(settled),
                  ],
                  LoadMoreFooter(
                    noun: context.l10n.nounBills,
                    hasMore: state.hasMore,
                    loading: state.loadingMore,
                    failed: bills.hasError,
                    onLoadMore: () =>
                        ref.read(myBillsProvider.notifier).loadMore(),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _BillRow extends StatelessWidget {
  const _BillRow({required this.bill});

  final Bill bill;

  @override
  Widget build(BuildContext context) {
    return ListRow(
      onTap: () => context.push('/t/bills/bill/${bill.id}'),
      title: bill.description,
      subtitle: context.l10n.billsTypeAndDue(
        billTypeLabel(context, bill.type),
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
