import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_client.dart';
import '../../../core/onboarding/screen_tour.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/file_share.dart';
import '../../../core/utils/formats.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/widgets/async_states.dart';
import '../../../core/widgets/load_more_footer.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../l10n/l10n.dart';
import '../../my_room/application/my_room_providers.dart';
import '../../statements/data/statements_repository.dart';
import '../application/bills_providers.dart';
import '../domain/models.dart';
import 'widgets/badges.dart';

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

  @override
  Widget build(BuildContext context) {
    final bills = ref.watch(myBillsProvider);
    // Tenancy id for the Statement of Account. The SOA screen surfaces a 403
    // gracefully when the owner isn't on Pro, so we always offer the action
    // when there's an active tenancy.
    final tenancyId = ref.watch(myRoomProvider).valueOrNull?.id;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Bills'),
        actions: [
          if (tenancyId != null) ...[
            IconButton(
              key: _statementKey,
              tooltip: 'Statement of account',
              icon: const Icon(Icons.description_outlined),
              onPressed: () => context.push('/statement/$tenancyId'),
            ),
            _downloadingStatement
                ? const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16),
                    child: Center(
                      child: SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    ),
                  )
                : IconButton(
                    tooltip: 'Download statement (PDF)',
                    icon: const Icon(Icons.ios_share_outlined),
                    onPressed: () => _downloadStatement(tenancyId),
                  ),
          ],
        ],
      ),
      // A failed loadMore keeps the already-loaded items (AsyncError
      // .copyWithPrevious): without skipError the whole screen would flip to
      // the error view and lose scroll position. The tail failure surfaces
      // inline in the footer instead.
      body: bills.when(
        skipError: true,
        loading: () => const SkeletonList(),
        error: (error, _) => ErrorRetryView(
          error: error,
          onRetry: () => ref.invalidate(myBillsProvider),
        ),
        data: (state) {
          final all = state.items;
          if (all.isEmpty) {
            return RefreshableEmpty(
              onRefresh: () => ref.refresh(myBillsProvider.future),
              child: const EmptyStateView(
                icon: Icons.receipt_long_outlined,
                title: 'No bills yet',
                message:
                    'Your rent bill appears here about a week before it is due.',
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
          return ScreenTour(
            screenId: 't_bills',
            steps: [
              TourStep(
                targetKey: _outstandingKey,
                title: 'Outstanding bills',
                body:
                    'Bills you still owe show up here, soonest due date '
                    'first. Tap one to see the breakdown and submit a '
                    'payment.',
              ),
              TourStep(
                targetKey: _statementKey,
                title: 'Statement of account',
                body:
                    'Tap here anytime for a full, dated statement of your '
                    'charges and payments.',
              ),
              TourStep(
                targetKey: _settledKey,
                title: 'Settled bills',
                body:
                    "Bills you've fully paid move down here — open one to "
                    'share a PDF receipt for any accepted payment.',
              ),
            ],
            child: RefreshIndicator(
              onRefresh: () => ref.refresh(myBillsProvider.future),
              child: ListView(
                controller: _controller,
                children: [
                  if (outstanding.isNotEmpty) ...[
                    SectionHeader(key: _outstandingKey, title: 'Outstanding'),
                    for (final bill in outstanding) _BillRow(bill: bill),
                  ],
                  if (settled.isNotEmpty) ...[
                    SectionHeader(key: _settledKey, title: 'Settled'),
                    for (final bill in settled) _BillRow(bill: bill),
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
    final colors = context.colors;
    return Column(
      children: [
        ListTile(
          onTap: () => context.push('/t/bills/bill/${bill.id}'),
          leading: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: colors.background,
              borderRadius: AppRadius.controlAll,
              border: Border.all(color: colors.divider, width: 0.5),
            ),
            child: Icon(bill.type.icon, color: colors.textSecondary),
          ),
          title: Text(
            bill.description,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          subtitle: Text(
            '${formatPeso(bill.amount)} · due ${formatDate(bill.dueDate)}',
            style: Theme.of(
              context,
            ).textTheme.bodySmall!.copyWith(color: colors.textSecondary),
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              billStatusBadge(context, bill.status),
              Gaps.w4,
              Icon(Icons.chevron_right, color: colors.textSecondary),
            ],
          ),
        ),
        Divider(height: 0.5, indent: 72, color: colors.divider),
      ],
    );
  }
}
