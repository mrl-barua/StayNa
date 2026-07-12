import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/onboarding/screen_tour.dart';
import '../../../core/widgets/app_illustrations.dart';
import '../../../core/widgets/async_states.dart';
import '../../../l10n/l10n.dart';
import '../../../core/widgets/load_more_footer.dart';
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
    final tickets = ref.watch(ownerTicketsProvider);
    // Counts surface the loaded queue size in the filter itself; plain labels
    // while loading so the control never jumps.
    final loaded = tickets.valueOrNull?.items;
    final activeCount = loaded?.where((t) => !t.isResolved).length;
    final resolvedCount = loaded?.where((t) => t.isResolved).length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Tickets'),
        actions: [
          IconButton(
            key: _visitorKey,
            tooltip: 'Visitor passes',
            icon: const Icon(Icons.badge_outlined),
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
            title: 'Search the queue',
            body: 'Find a ticket by its title or the tenant who filed it.',
          ),
          TourStep(
            targetKey: _segmentKey,
            title: 'Active vs. resolved',
            body:
                'Switch between tickets that still need attention and '
                "ones you've closed out.",
          ),
          TourStep(
            targetKey: _visitorKey,
            title: 'Visitor passes',
            body:
                'Review visitor pass requests your tenants send in, right '
                'from here.',
          ),
        ],
        child: Column(
          children: [
            SearchField(
              key: _searchKey,
              controller: _search,
              hint: 'Search by title or tenant',
              onChanged: (value) => setState(() => _query = value),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: SegmentedButton<_Filter>(
                key: _segmentKey,
                segments: [
                  ButtonSegment(
                    value: _Filter.active,
                    label: Text(
                      activeCount == null ? 'Active' : 'Active ($activeCount)',
                    ),
                  ),
                  ButtonSegment(
                    value: _Filter.resolved,
                    label: Text(
                      resolvedCount == null
                          ? 'Resolved'
                          : 'Resolved ($resolvedCount)',
                    ),
                  ),
                ],
                selected: {_filter},
                onSelectionChanged: (selection) =>
                    setState(() => _filter = selection.first),
              ),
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
                          ? const EmptyStateView(
                              icon: Icons.support_agent_outlined,
                              illustration: AppIllustrationKind.allCaughtUp,
                              title: 'No active tickets',
                              message:
                                  'Issues your tenants report appear here.',
                            )
                          : const EmptyStateView(
                              icon: Icons.task_alt,
                              title: 'No resolved tickets yet',
                              message: 'Tickets you resolve appear here.',
                            ),
                    );
                  }
                  final filtered = filterOwnerTickets(rows, _query);
                  if (filtered.isEmpty) {
                    // "No results for the query" — distinct from the segment
                    // being empty, which the branch above covers.
                    return RefreshableEmpty(
                      onRefresh: () => ref.refresh(ownerTicketsProvider.future),
                      child: const EmptyStateView(
                        icon: Icons.search_off_outlined,
                        illustration: AppIllustrationKind.searchNoResults,
                        title: 'No matches',
                        message: 'No tickets match your search.',
                      ),
                    );
                  }
                  return RefreshIndicator(
                    onRefresh: () => ref.refresh(ownerTicketsProvider.future),
                    child: ListView(
                      controller: _controller,
                      children: [
                        for (final ticket in filtered)
                          TicketRow(
                            ticket: ticket,
                            showTenant: true,
                            onTap: () =>
                                context.push('/o/tickets/ticket/${ticket.id}'),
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
