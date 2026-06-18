import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formats.dart';
import '../../../core/widgets/async_states.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/status_badge.dart';
import '../../dashboard/application/dashboard_providers.dart';
import '../../dashboard/presentation/widgets/dashboard_analytics_section.dart';
import '../../notifications/presentation/widgets/notification_bell.dart';
import '../application/subscription_providers.dart';
import '../domain/models.dart';

/// Owner Dashboard. Pro owners get an analytics overview (revenue, occupancy,
/// what needs attention) above their plan; everyone sees their current plan,
/// usage vs caps, and an upsell to upgrade.
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final subscription = ref.watch(subscriptionProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Dashboard'),
        actions: const [NotificationBell()],
      ),
      body: subscription.when(
        loading: () => const SkeletonList(),
        error: (error, _) => ErrorRetryView(
          error: error,
          onRetry: () => ref.invalidate(subscriptionProvider),
        ),
        data: (data) => RefreshIndicator(
          onRefresh: () {
            if (data.tier == Tier.pro) {
              ref.invalidate(dashboardSummaryProvider);
            }
            return ref.refresh(subscriptionProvider.future);
          },
          child: ListView(
            padding: const EdgeInsets.only(bottom: 32),
            children: [
              if (data.tier == Tier.pro) ...[
                const DashboardAnalyticsSection(),
                const SectionHeader(title: 'Your plan'),
              ],
              _PlanCard(subscription: data),
              if (data.overCap || data.tier != Tier.pro)
                _UpsellCard(subscription: data),
              const SectionHeader(title: 'Usage'),
              _UsageHeaderRow(subscription: data),
              if (data.usage.houses.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Text('Add your first boarding house from the Rooms '
                      'tab to get started.'),
                ),
              for (final house in data.usage.houses)
                _HouseUsageRow(house: house, caps: data.caps),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({required this.subscription});

  final Subscription subscription;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.colors;
    final tier = subscription.tier;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('CURRENT PLAN',
                  style: theme.textTheme.labelSmall!.copyWith(
                    color: colors.textSecondary,
                    letterSpacing: 0.8,
                  )),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text('${tier.label} · ${tier.priceLabel}',
                        style: theme.textTheme.titleLarge),
                  ),
                  if (tier == Tier.pro)
                    StatusBadge(label: 'Top tier', color: colors.success),
                ],
              ),
              const SizedBox(height: 4),
              Text(tier.allowanceLabel,
                  style: theme.textTheme.bodyMedium!
                      .copyWith(color: colors.textSecondary)),
              if (subscription.tierPaidThru != null) ...[
                const SizedBox(height: 8),
                Text('Paid through ${formatDate(subscription.tierPaidThru!)}',
                    style: theme.textTheme.bodySmall!
                        .copyWith(color: colors.textSecondary)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _UpsellCard extends StatelessWidget {
  const _UpsellCard({required this.subscription});

  final Subscription subscription;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.colors;
    final overCap = subscription.overCap;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: (overCap ? colors.warning : colors.accent).withValues(
            alpha: 0.08,
          ),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: (overCap ? colors.warning : colors.accent).withValues(
              alpha: 0.4,
            ),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  overCap
                      ? Icons.lock_outline
                      : Icons.workspace_premium_outlined,
                  color: overCap ? colors.warning : colors.accent,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    overCap ? "You're over your plan limit" : 'Need more room?',
                    style: theme.textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              overCap
                  ? 'Some houses or rooms are locked because they exceed your '
                      '${subscription.tier.label} limits. Upgrade to unlock them.'
                  : 'Upgrade for more boarding houses and rooms as you grow.',
              style: theme.textTheme.bodyMedium!
                  .copyWith(color: colors.textSecondary),
            ),
            if (subscription.upgradeOptions.isNotEmpty) ...[
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => context.push(
                  '/o/dashboard/upgrade',
                  extra: subscription,
                ),
                child: const Text('Request upgrade'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _UsageHeaderRow extends StatelessWidget {
  const _UsageHeaderRow({required this.subscription});

  final Subscription subscription;

  @override
  Widget build(BuildContext context) {
    final caps = subscription.caps;
    final cap = caps.houseCap;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: _MeterRow(
        label: 'Active houses',
        used: subscription.usage.activeHouses,
        cap: cap,
      ),
    );
  }
}

class _HouseUsageRow extends StatelessWidget {
  const _HouseUsageRow({required this.house, required this.caps});

  final HouseUsage house;
  final TierCaps caps;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(house.name,
                    style: Theme.of(context).textTheme.titleSmall),
              ),
              if (house.locked)
                StatusBadge(label: 'Locked', color: colors.textSecondary),
            ],
          ),
          const SizedBox(height: 4),
          _MeterRow(
            label: 'Rooms',
            used: house.activeRooms,
            cap: caps.roomCap,
          ),
        ],
      ),
    );
  }
}

/// A "used / cap" meter; a null cap renders as "Unlimited" with no bar.
class _MeterRow extends StatelessWidget {
  const _MeterRow({required this.label, required this.used, required this.cap});

  final String label;
  final int used;
  final int? cap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.colors;
    final over = cap != null && used > cap!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(label,
                  style: theme.textTheme.bodyMedium!
                      .copyWith(color: colors.textSecondary)),
            ),
            Text(
              cap == null ? '$used · Unlimited' : '$used / $cap',
              style: theme.textTheme.bodyMedium!.copyWith(
                color: over ? colors.warning : colors.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        if (cap != null) ...[
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: cap! == 0 ? 1 : (used / cap!).clamp(0.0, 1.0),
              minHeight: 6,
              backgroundColor: colors.divider,
              color: over ? colors.warning : colors.accent,
            ),
          ),
        ],
      ],
    );
  }
}
