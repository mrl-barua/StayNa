import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/async_states.dart';
import '../../../core/widgets/skeleton.dart';
import '../application/tickets_providers.dart';
import 'widgets/ticket_widgets.dart';

/// Tenant's ticket list: active first, resolved below.
class TicketsScreen extends ConsumerWidget {
  const TicketsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tickets = ref.watch(myTicketsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Tickets'),
        actions: [
          IconButton(
            tooltip: 'New ticket',
            icon: const Icon(Icons.add),
            onPressed: () => context.push('/t/tickets/new'),
          ),
        ],
      ),
      body: tickets.when(
        loading: () => const SkeletonList(),
        error: (error, _) => ErrorRetryView(
          error: error,
          onRetry: () => ref.invalidate(myTicketsProvider),
        ),
        data: (all) {
          if (all.isEmpty) {
            return RefreshableEmpty(
              onRefresh: () => ref.refresh(myTicketsProvider.future),
              child: EmptyStateView(
                icon: Icons.support_agent_outlined,
                title: 'No tickets yet',
                message: 'Report maintenance issues, noise complaints or '
                    'billing questions here.',
                actionLabel: 'New ticket',
                onAction: () => context.push('/t/tickets/new'),
              ),
            );
          }
          final active = [for (final t in all) if (!t.isResolved) t];
          final resolved = [for (final t in all) if (t.isResolved) t];
          return RefreshIndicator(
            onRefresh: () => ref.refresh(myTicketsProvider.future),
            child: ListView(
              children: [
                if (active.isNotEmpty) ...[
                  SectionHeader(
                    title: 'Active',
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
                    title: 'Resolved',
                    trailing: _CountLabel(count: resolved.length),
                  ),
                  for (final ticket in resolved)
                    TicketRow(
                      ticket: ticket,
                      onTap: () =>
                          context.push('/t/tickets/ticket/${ticket.id}'),
                    ),
                ],
                const SizedBox(height: 24),
              ],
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
      style: Theme.of(context).textTheme.labelSmall!.copyWith(
            color: context.colors.textSecondary,
          ),
    );
  }
}
