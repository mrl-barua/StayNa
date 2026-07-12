import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/onboarding/screen_tour.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/async_states.dart';
import '../../../core/widgets/load_more_footer.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../l10n/l10n.dart';
import '../application/tickets_providers.dart';
import 'widgets/ticket_widgets.dart';

/// Tenant's ticket list: active first, resolved below.
class TicketsScreen extends ConsumerStatefulWidget {
  const TicketsScreen({super.key});

  @override
  ConsumerState<TicketsScreen> createState() => _TicketsScreenState();
}

class _TicketsScreenState extends ConsumerState<TicketsScreen> {
  final _controller = ScrollController();
  final _newTicketKey = GlobalKey();
  final _activeKey = GlobalKey();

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
      ref.read(myTicketsProvider.notifier).loadMore();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final tickets = ref.watch(myTicketsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.tabTickets),
        actions: [
          IconButton(
            key: _newTicketKey,
            tooltip: l10n.ticketsNewTicketTitle,
            icon: const Icon(Icons.add),
            onPressed: () => context.push('/t/tickets/new'),
          ),
        ],
      ),
      // skipError keeps the loaded pages on a failed loadMore (the error
      // surfaces inline in the footer instead).
      body: tickets.when(
        skipError: true,
        loading: () => const SkeletonList(),
        error: (error, _) => ErrorRetryView(
          error: error,
          onRetry: () => ref.invalidate(myTicketsProvider),
        ),
        data: (state) {
          final all = state.items;
          if (all.isEmpty) {
            return RefreshableEmpty(
              onRefresh: () => ref.refresh(myTicketsProvider.future),
              child: EmptyStateView(
                icon: Icons.support_agent_outlined,
                title: l10n.ticketsEmptyTitle,
                message: l10n.ticketsEmptyBody,
                actionLabel: l10n.ticketsNewTicketTitle,
                onAction: () => context.push('/t/tickets/new'),
              ),
            );
          }
          final active = [
            for (final t in all)
              if (!t.isResolved) t,
          ];
          final resolved = [
            for (final t in all)
              if (t.isResolved) t,
          ];
          return ScreenTour(
            screenId: 't_tickets',
            steps: [
              TourStep(
                targetKey: _newTicketKey,
                title: l10n.ticketsTourFileTitle,
                body: l10n.ticketsTourFileBody,
              ),
              TourStep(
                targetKey: _activeKey,
                title: l10n.ticketsTourTrackTitle,
                body: l10n.ticketsTourTrackBody,
              ),
            ],
            child: RefreshIndicator(
              onRefresh: () => ref.refresh(myTicketsProvider.future),
              child: ListView(
                controller: _controller,
                children: [
                  if (active.isNotEmpty) ...[
                    SectionHeader(
                      key: _activeKey,
                      title: l10n.ticketsFilterActive,
                      trailing: _CountLabel(count: active.length),
                    ),
                    for (final ticket in active)
                      TicketRow(
                        ticket: ticket,
                        onTap: () =>
                            context.push('/t/tickets/ticket/${ticket.id}'),
                      ),
                  ],
                  if (resolved.isNotEmpty) ...[
                    SectionHeader(
                      title: l10n.ticketsFilterResolved,
                      trailing: _CountLabel(count: resolved.length),
                    ),
                    for (final ticket in resolved)
                      TicketRow(
                        ticket: ticket,
                        onTap: () =>
                            context.push('/t/tickets/ticket/${ticket.id}'),
                      ),
                  ],
                  LoadMoreFooter(
                    noun: context.l10n.nounTickets,
                    hasMore: state.hasMore,
                    loading: state.loadingMore,
                    failed: tickets.hasError,
                    onLoadMore: () =>
                        ref.read(myTicketsProvider.notifier).loadMore(),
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

class _CountLabel extends StatelessWidget {
  const _CountLabel({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Text(
      '$count',
      style: Theme.of(
        context,
      ).textTheme.labelSmall!.copyWith(color: context.colors.textSecondary),
    );
  }
}
