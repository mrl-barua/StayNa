import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/widgets/async_states.dart';
import '../../../core/widgets/skeleton.dart';
import '../application/tickets_providers.dart';
import 'widgets/ticket_widgets.dart';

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

  @override
  Widget build(BuildContext context) {
    final tickets = ref.watch(ownerTicketsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Tickets')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: SegmentedButton<_Filter>(
              segments: const [
                ButtonSegment(value: _Filter.active, label: Text('Active')),
                ButtonSegment(
                    value: _Filter.resolved, label: Text('Resolved')),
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
                if (rows.isEmpty) {
                  return _filter == _Filter.active
                      ? const EmptyStateView(
                          icon: Icons.support_agent_outlined,
                          title: 'No active tickets',
                          message: 'Issues your tenants report appear here.',
                        )
                      : const EmptyStateView(
                          icon: Icons.task_alt,
                          title: 'No resolved tickets yet',
                          message: 'Tickets you resolve appear here.',
                        );
                }
                return RefreshIndicator(
                  onRefresh: () => ref.refresh(ownerTicketsProvider.future),
                  child: ListView(
                    children: [
                      for (final ticket in rows)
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
