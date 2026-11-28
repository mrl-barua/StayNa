import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/onboarding/screen_tour.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_controls.dart';
import '../../../core/widgets/async_states.dart';
import '../../../l10n/l10n.dart';
import '../../../core/widgets/load_more_footer.dart';
import '../../../core/widgets/pill_nav_bar.dart';
import '../../../core/widgets/search_field.dart';
import '../../../core/widgets/skeleton.dart';
import '../../notifications/presentation/widgets/notification_bell.dart';
import '../application/tickets_providers.dart';
import '../domain/models.dart';
import 'widgets/ticket_widgets.dart';

/// Client-side search over the loaded owner tickets: matches the ticket title
/// or the reporting tenant's name. Combines with the Active/Resolved segment
/// (whose counts stay unfiltered — they describe the whole queue).
List<Ticket> filterOwnerTickets(List<Ticket> tickets, String query) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return tickets;
  return [
    for (final ticket in tickets)
      if (ticket.title.toLowerCase().contains(q) ||
          (ticket.tenantName?.toLowerCase().contains(q) ?? false))
        ticket,
  ];
}

enum _Filter { active, resolved }

/// Owner's ticket queue across all houses.
class OwnerTicketsScreen extends ConsumerStatefulWidget {
  const OwnerTicketsScreen({super.key});

  @override
  ConsumerState<OwnerTicketsScreen> createState() => _OwnerTicketsScreenState();
}

class _OwnerTicketsScreenState extends ConsumerState<OwnerTicketsScreen> {
  _Filter _filter = _Filter.active;
  final _search = TextEditingController();
  final _controller = ScrollController();
  String _query = '';
  final _searchKey = GlobalKey();
  final _segmentKey = GlobalKey();
  final _visitorKey = GlobalKey();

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
      ref.read(ownerTicketsProvider.notifier).loadMore();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final tickets = ref.watch(ownerTicketsProvider);
    // Counts surface the loaded queue size in the filter itself; plain labels
    // while loading so the control never jumps.
    final loaded = tickets.valueOrNull?.items;
    final activeCount = loaded?.where((t) => !t.isResolved).length;
    final resolvedCount = loaded?.where((t) => t.isResolved).length;

    return Scaffold(
      appBar: AppTopBar(
        title: l10n.tabTickets,
        root: true,
        actions: [
          CircleButton(
            key: _visitorKey,
            icon: Icons.badge_outlined,
            tooltip: l10n.ticketsVisitorPassesTooltip,
            onPressed: () => context.push('/o/tickets/visitor-passes'),
          ),
          const NotificationBell(),
        ],
      ),
      body: ScreenTour(
        screenId: 'o_tickets',
        steps: [
          TourStep(
            targetKey: _searchKey,
            title: l10n.ticketsTourSearchTitle,
            body: l10n.ticketsTourSearchBody,
          ),
          TourStep(
            targetKey: _segmentKey,
            title: l10n.ticketsTourFilterTitle,
            body: l10n.ticketsTourFilterBody,
          ),
          TourStep(
            targetKey: _visitorKey,
            title: l10n.ticketsVisitorPassesTooltip,
            body: l10n.ticketsTourVisitorBody,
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
                  _Filter.active: activeCount == null
                      ? l10n.ticketsFilterActive
                      : l10n.ticketsFilterActiveCount(activeCount),
                  _Filter.resolved: resolvedCount == null
                      ? l10n.ticketsFilterResolved
                      : l10n.ticketsFilterResolvedCount(resolvedCount),
                },
                selected: _filter,
                onChanged: (filter) => setState(() => _filter = filter),
              ),
            ),
            SearchField(
              key: _searchKey,
              controller: _search,
              hint: l10n.ticketsSearchHint,
              onChanged: (value) => setState(() => _query = value),
            ),
            Expanded(
              // skipError keeps the loaded pages on a failed loadMore (the
              // error surfaces inline in the footer instead).
              child: tickets.when(
                skipError: true,
                loading: () => const SkeletonList(),
                error: (error, _) => ErrorRetryView(
                  error: error,
                  onRetry: () => ref.invalidate(ownerTicketsProvider),
                ),
                data: (state) {
                  final all = state.items;
                  final rows = _filter == _Filter.active
                      ? [
                          for (final t in all)
                            if (!t.isResolved) t,
                        ]
                      : [
                          for (final t in all)
                            if (t.isResolved) t,
                        ];
                  // Queue order: untouched (open) tickets first, newest first
                  // within each status, so nothing waits unseen.
                  rows.sort((a, b) {
                    final byStatus = a.status.index.compareTo(b.status.index);
                    if (byStatus != 0) return byStatus;
                    return b.createdAt.compareTo(a.createdAt);
                  });
                  if (rows.isEmpty) {
                    return RefreshableEmpty(
                      onRefresh: () => ref.refresh(ownerTicketsProvider.future),
                      child: _filter == _Filter.active
                          ? EmptyStateView(
                              title: l10n.ticketsEmptyActiveTitle,
                              message: l10n.ticketsEmptyActiveBody,
                            )
                          : EmptyStateView(
                              title: l10n.ticketsEmptyResolvedTitle,
                              message: l10n.ticketsEmptyResolvedBody,
                            ),
                    );
                  }
                  final filtered = filterOwnerTickets(rows, _query);
                  if (filtered.isEmpty) {
                    // "No results for the query" — distinct from the segment
                    // being empty, which the branch above covers.
                    return RefreshableEmpty(
                      onRefresh: () => ref.refresh(ownerTicketsProvider.future),
                      child: EmptyStateView(
                        title: l10n.searchNoMatchesTitle,
                        message: l10n.ticketsNoMatchesBody,
                      ),
                    );
                  }
                  return RefreshIndicator(
                    onRefresh: () => ref.refresh(ownerTicketsProvider.future),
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
                        AppCard(
                          padding:
                              const EdgeInsets.symmetric(vertical: Insets.sm),
                          child: Column(
                            children: [
                              for (final ticket in filtered)
                                TicketRow(
                                  ticket: ticket,
                                  showTenant: true,
                                  onTap: () => context
                                      .push('/o/tickets/ticket/${ticket.id}'),
                                ),
                            ],
                          ),
                        ),
                        LoadMoreFooter(
                          noun: context.l10n.nounTickets,
                          hasMore: state.hasMore,
                          loading: state.loadingMore,
                          failed: tickets.hasError,
                          onLoadMore: () => ref
                              .read(ownerTicketsProvider.notifier)
                              .loadMore(),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
