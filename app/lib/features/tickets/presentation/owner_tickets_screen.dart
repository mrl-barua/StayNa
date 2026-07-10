import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/widgets/async_states.dart';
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
  ConsumerState<OwnerTicketsScreen> createState() =>
      _OwnerTicketsScreenState();
}

class _OwnerTicketsScreenState extends ConsumerState<OwnerTicketsScreen> {
  _Filter _filter = _Filter.active;
  final _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tickets = ref.watch(ownerTicketsProvider);
    // Counts surface the queue size in the filter itself; plain labels
    // while loading so the control never jumps.
    final loaded = tickets.valueOrNull;
    final activeCount = loaded?.where((t) => !t.isResolved).length;
    final resolvedCount = loaded?.where((t) => t.isResolved).length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Tickets'),
        actions: const [NotificationBell()],
      ),
      body: Column(
        children: [
          SearchField(
            controller: _search,
            hint: 'Search by title or tenant',
            onChanged: (value) => setState(() => _query = value),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: SegmentedButton<_Filter>(
              segments: [
                ButtonSegment(
                  value: _Filter.active,
                  label: Text(activeCount == null
                      ? 'Active'
                      : 'Active ($activeCount)'),
                ),
                ButtonSegment(
                  value: _Filter.resolved,
                  label: Text(resolvedCount == null
                      ? 'Resolved'
                      : 'Resolved ($resolvedCount)'),
                ),
              ],
              selected: {_filter},
              onSelectionChanged: (selection) =>
                  setState(() => _filter = selection.first),
            ),
          ),
          Expanded(
            child: tickets.when(
              loading: () => const SkeletonList(),
              error: (error, _) => ErrorRetryView(
                error: error,
                onRetry: () => ref.invalidate(ownerTicketsProvider),
              ),
              data: (all) {
                final rows = _filter == _Filter.active
                    ? [for (final t in all) if (!t.isResolved) t]
                    : [for (final t in all) if (t.isResolved) t];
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
                            title: 'No active tickets',
                            message: 'Issues your tenants report appear here.',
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
                      title: 'No matches',
                      message: 'No tickets match your search.',
                    ),
                  );
                }
                return RefreshIndicator(
                  onRefresh: () => ref.refresh(ownerTicketsProvider.future),
                  child: ListView(
                    children: [
                      for (final ticket in filtered)
                        TicketRow(
                          ticket: ticket,
                          showTenant: true,
                          onTap: () =>
                              context.push('/o/tickets/ticket/${ticket.id}'),
                        ),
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
