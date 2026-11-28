import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/onboarding/screen_tour.dart';
import '../../../core/router/role_shell.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_controls.dart';
import '../../../core/widgets/async_states.dart';
import '../../../core/widgets/load_more_footer.dart';
import '../../../core/widgets/pill_nav_bar.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../l10n/l10n.dart';
import '../application/tickets_providers.dart';
import '../domain/models.dart';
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

  // The tab bar's add circle mounts one frame after this screen; the tour
  // resolves its targets on mount, so it waits for that frame.
  bool _tourScheduled = false;
  bool _tourReady = false;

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

  Widget _card(List<Ticket> rows) => Padding(
        padding: Insets.screenH,
        child: AppCard(
          padding: const EdgeInsets.symmetric(vertical: Insets.sm),
          child: Column(
            children: [
              for (final ticket in rows)
                TicketRow(
                  ticket: ticket,
                  onTap: () => context.push('/t/tickets/ticket/${ticket.id}'),
                ),
            ],
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final tickets = ref.watch(myTicketsProvider);
    if (tickets.hasValue && !_tourScheduled) {
      _tourScheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _tourReady = true);
      });
    }

    return ShellAddAction(
      label: l10n.ticketsNewTicketTitle,
      // The tour's first step points at the tab bar's add circle.
      targetKey: _newTicketKey,
      onPressed: () => context.push('/t/tickets/new'),
      child: Scaffold(
        appBar: AppTopBar(title: l10n.tabTickets, root: true),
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
              // Remounts once, when the add circle exists to point at.
              key: ValueKey(_tourReady),
              screenId: 't_tickets',
              steps: !_tourReady
                  ? const []
                  : [
                      TourStep(
                        targetKey: _newTicketKey,
                        title: l10n.ticketsTourFileTitle,
                        body: l10n.ticketsTourFileBody,
                        // The add action sits in the tab bar, so the card
                        // goes above it.
                        align: ContentAlign.top,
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
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.only(bottom: navBarInset(context)),
                  children: [
                    if (active.isNotEmpty) ...[
                      SectionHeader(
                        key: _activeKey,
                        title: l10n.ticketsFilterActive,
                        trailing: _CountLabel(count: active.length),
                      ),
                      _card(active),
                    ],
                    if (resolved.isNotEmpty) ...[
                      SectionHeader(
                        title: l10n.ticketsFilterResolved,
                        trailing: _CountLabel(count: resolved.length),
                      ),
                      _card(resolved),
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
      ),
    );
  }
}

class _CountLabel extends StatelessWidget {
  const _CountLabel({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Text('$count', style: Theme.of(context).textTheme.bodySmall);
  }
}
