import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formats.dart';
import '../../../core/widgets/async_states.dart';
import '../../../core/widgets/skeleton.dart';
import '../application/house_rules_providers.dart';
import '../data/house_rules_repository.dart';
import '../domain/models.dart';

/// Read-only tenant view of their house's rules, with a one-time
/// "Acknowledge" action (confirm-gated). Once acknowledged the button gives
/// way to `Acknowledged on <date>`.
class TenantHouseRulesScreen extends ConsumerWidget {
  const TenantHouseRulesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rules = ref.watch(tenantHouseRulesProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('House rules')),
      body: rules.when(
        loading: () => const SkeletonList(rows: 4),
        error: (e, _) => ErrorRetryView(
          error: e,
          onRetry: () => ref.invalidate(tenantHouseRulesProvider),
        ),
        data: (data) => data.rules.isEmpty
            ? RefreshableEmpty(
                onRefresh: () => ref.refresh(tenantHouseRulesProvider.future),
                child: const EmptyStateView(
                  icon: Icons.gavel_outlined,
                  title: 'No house rules',
                  message:
                      'Your boarding house has not published any rules yet.',
                ),
              )
            : RefreshIndicator(
                onRefresh: () => ref.refresh(tenantHouseRulesProvider.future),
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: [
                    for (final (index, rule) in data.rules.indexed)
                      _RuleCard(index: index, rule: rule),
                    _AcknowledgeSection(data: data),
                    const SizedBox(height: 32),
                  ],
                ),
              ),
      ),
    );
  }
}

class _RuleCard extends StatelessWidget {
  const _RuleCard({required this.index, required this.rule});

  final int index;
  final HouseRule rule;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 14,
                backgroundColor: colors.accent.withValues(alpha: 0.15),
                child: Text(
                  '${index + 1}',
                  style: theme.textTheme.labelMedium!
                      .copyWith(color: colors.accent),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(rule.title, style: theme.textTheme.titleMedium),
                    const SizedBox(height: 4),
                    Text(rule.body, style: theme.textTheme.bodyMedium),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AcknowledgeSection extends ConsumerStatefulWidget {
  const _AcknowledgeSection({required this.data});

  final TenantHouseRules data;

  @override
  ConsumerState<_AcknowledgeSection> createState() =>
      _AcknowledgeSectionState();
}

class _AcknowledgeSectionState extends ConsumerState<_AcknowledgeSection> {
  bool _busy = false;

  Future<void> _acknowledge() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Acknowledge house rules?'),
        content: const Text(
          'You confirm that you have read and understood the house rules '
          'above. Your owner will be notified.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Acknowledge'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => _busy = true);
    try {
      await ref.read(houseRulesRepositoryProvider).acknowledge();
      ref.invalidate(tenantHouseRulesProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('House rules acknowledged')),
        );
      }
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(apiErrorMessage(e))),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    if (widget.data.isAcknowledged) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.check_circle_outline, size: 20, color: colors.success),
            const SizedBox(width: 8),
            Text(
              'Acknowledged on ${formatDate(widget.data.acknowledgedAt!)}',
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium!
                  .copyWith(color: colors.textSecondary),
            ),
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilledButton.icon(
            onPressed: _busy ? null : _acknowledge,
            icon: const Icon(Icons.check),
            label: const Text('Acknowledge'),
          ),
          const SizedBox(height: 8),
          Text(
            'Confirm that you have read and understood these rules.',
            textAlign: TextAlign.center,
            style: Theme.of(context)
                .textTheme
                .bodySmall!
                .copyWith(color: colors.textSecondary),
          ),
        ],
      ),
    );
  }
}
