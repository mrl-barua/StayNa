import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/formats.dart';
import '../../../core/widgets/async_states.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/status_badge.dart';
import '../application/dashboard_providers.dart';
import 'widgets/dashboard_analytics_section.dart';
import '../../notifications/presentation/widgets/notification_bell.dart';
import '../../../core/api/api_client.dart';
import '../../subscription/application/subscription_providers.dart';
import '../../subscription/data/subscription_repository.dart';
import '../../subscription/domain/models.dart';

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
        skipLoadingOnReload: true,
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
                _HouseUsageRow(
                  key: ValueKey(house.id),
                  house: house,
                  caps: data.caps,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlanCard extends ConsumerWidget {
  const _PlanCard({required this.subscription});

  final Subscription subscription;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = context.colors;
    final tier = subscription.tier;
    final cancelled = subscription.cancelAtPeriodEnd;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text('CURRENT PLAN',
                        style: theme.textTheme.labelSmall!.copyWith(
                          color: colors.textSecondary,
                          letterSpacing: 0.8,
                        )),
                  ),
                  if (tier != Tier.free)
                    _ManagePlanButton(subscription: subscription),
                ],
              ),
              Gaps.h8,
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
              Gaps.h4,
              Text(tier.allowanceLabel,
                  style: theme.textTheme.bodyMedium!
                      .copyWith(color: colors.textSecondary)),
              if (cancelled) ...[
                Gaps.h8,
                Text(
                  subscription.cancelsAt != null
                      ? 'Cancels on ${formatDate(subscription.cancelsAt!)} — '
                          'drops to Free'
                      : 'Cancels at your next billing check — drops to Free',
                  style: theme.textTheme.bodySmall!
                      .copyWith(color: colors.warning),
                ),
              ] else if (subscription.tierPaidThru != null) ...[
                Gaps.h8,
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

/// Opens the manage-plan bottom sheet (request upgrade / downgrade / cancel
/// or resume) for a paid-tier owner.
class _ManagePlanButton extends ConsumerWidget {
  const _ManagePlanButton({required this.subscription});

  final Subscription subscription;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return TextButton(
      onPressed: () => _showManagePlanSheet(context, ref, subscription),
      child: const Text('Manage plan'),
    );
  }
}

void _showManagePlanSheet(
  BuildContext context,
  WidgetRef ref,
  Subscription subscription,
) {
  showModalBottomSheet<void>(
    context: context,
    builder: (sheetContext) => SafeArea(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (subscription.upgradeOptions.isNotEmpty)
              ListTile(
                leading: const Icon(Icons.workspace_premium_outlined),
                title: const Text('Request upgrade'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  context.push('/o/dashboard/upgrade', extra: subscription);
                },
              ),
            if (subscription.downgradeOptions.isNotEmpty)
              ListTile(
                leading: const Icon(Icons.trending_down),
                title: const Text('Downgrade plan'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  context.push('/o/dashboard/downgrade', extra: subscription);
                },
              ),
            if (subscription.cancelAtPeriodEnd)
              ListTile(
                leading: const Icon(Icons.replay_outlined),
                title: const Text('Resume subscription'),
                onTap: () async {
                  Navigator.pop(sheetContext);
                  await _resumeSubscription(context, ref);
                },
              )
            else
              ListTile(
                leading: Icon(Icons.cancel_outlined,
                    color: sheetContext.colors.danger),
                title: Text(
                  'Cancel subscription',
                  style: TextStyle(color: sheetContext.colors.danger),
                ),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _confirmCancelSubscription(context, ref, subscription);
                },
              ),
          ],
        ),
      ),
    ),
  );
}

Future<void> _resumeSubscription(BuildContext context, WidgetRef ref) async {
  try {
    await ref.read(subscriptionRepositoryProvider).resumeSubscription();
    ref.invalidate(subscriptionProvider);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Subscription resumed')),
      );
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(apiErrorMessage(e))),
      );
    }
  }
}

Future<void> _confirmCancelSubscription(
  BuildContext context,
  WidgetRef ref,
  Subscription subscription,
) async {
  final cancelsAt = subscription.cancelsAt;
  final whenLabel =
      cancelsAt != null ? formatDate(cancelsAt) : 'your next billing check';
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Cancel subscription?'),
      content: Text(
        "You'll drop to the Free plan on $whenLabel. Free allows up to 1 "
        'house and 5 rooms — vacant houses/rooms over that limit will be '
        "locked automatically. Occupied ones stay, but you won't be able to "
        'add more until you upgrade again.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('Keep subscription'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: dialogContext.colors.danger,
          ),
          onPressed: () => Navigator.pop(dialogContext, true),
          child: const Text('Cancel subscription'),
        ),
      ],
    ),
  );
  if (confirmed != true) return;
  try {
    await ref.read(subscriptionRepositoryProvider).cancelSubscription();
    ref.invalidate(subscriptionProvider);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Subscription set to cancel on $whenLabel')),
      );
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(apiErrorMessage(e))),
      );
    }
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
            Gaps.h8,
            Text(
              overCap
                  ? "You're over your ${subscription.tier.label} limit. Lock "
                      'unused houses or rooms below to fit your plan, or '
                      'upgrade for more.'
                  : 'Upgrade for more boarding houses and rooms as you grow.',
              style: theme.textTheme.bodyMedium!
                  .copyWith(color: colors.textSecondary),
            ),
            if (subscription.tier == Tier.free) ...[
              Gaps.h16,
              FilledButton(
                onPressed: () => _openPricing(context),
                child: const Text('See plans & pricing'),
              ),
            ] else if (subscription.upgradeOptions.isNotEmpty) ...[
              Gaps.h16,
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

  /// Free-tier owners are pointed to the marketing site's pricing page
  /// instead of an in-app upgrade request — keeps payment steering off-app,
  /// per Play Store policy. Mirrors ProfileScreen._openExternal.
  Future<void> _openPricing(BuildContext context) async {
    var ok = false;
    try {
      ok = await launchUrl(
        Uri.parse('https://stayna.app/#pricing'),
        mode: LaunchMode.externalApplication,
      );
    } on Exception {
      ok = false;
    }
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open the link')),
      );
    }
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

/// One house in the USAGE list: name + lock/unlock toggle, expandable to its
/// rooms (each individually lock/unlock-able). Locking is vacant-only; the
/// server enforces the rules and returns the refreshed snapshot.
class _HouseUsageRow extends ConsumerStatefulWidget {
  const _HouseUsageRow({super.key, required this.house, required this.caps});

  final HouseUsage house;
  final TierCaps caps;

  @override
  ConsumerState<_HouseUsageRow> createState() => _HouseUsageRowState();
}

class _HouseUsageRowState extends ConsumerState<_HouseUsageRow> {
  bool _expanded = false;
  bool _busy = false;

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
      ref.invalidate(subscriptionProvider);
    } catch (e) {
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
    final house = widget.house;
    final repo = ref.read(subscriptionRepositoryProvider);
    final hasRooms = house.rooms.isNotEmpty;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: hasRooms ? () => setState(() => _expanded = !_expanded) : null,
            // Rounded ripple so the expandable row reads as tappable.
            borderRadius: AppRadius.controlAll,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: Insets.xs),
              child: Row(
                children: [
                  if (hasRooms)
                    Icon(
                      _expanded ? Icons.expand_less : Icons.expand_more,
                      size: IconSizes.md,
                      color: colors.textSecondary,
                    ),
                  Expanded(
                    child: Text(house.name,
                        style: Theme.of(context).textTheme.titleSmall),
                  ),
                  if (house.locked)
                    StatusBadge(label: 'Locked', color: colors.textSecondary),
                  _LockToggle(
                    locked: house.locked,
                    occupied: house.occupied,
                    busy: _busy,
                    onLock: () => _run(() => repo.lockHouse(house.id)),
                    onUnlock: () => _run(() => repo.unlockHouse(house.id)),
                  ),
                ],
              ),
            ),
          ),
          Gaps.h4,
          _MeterRow(
            label: 'Rooms',
            used: house.activeRooms,
            cap: widget.caps.roomCap,
          ),
          if (_expanded)
            for (final room in house.rooms)
              Padding(
                padding: const EdgeInsets.only(left: 20, top: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text('Room ${room.name}',
                          style: Theme.of(context).textTheme.bodyMedium),
                    ),
                    if (room.locked)
                      StatusBadge(
                          label: 'Locked', color: colors.textSecondary),
                    // A room under a locked house is governed by the house lock.
                    _LockToggle(
                      locked: room.locked,
                      occupied: room.occupied,
                      busy: _busy,
                      disabled: house.locked,
                      onLock: () => _run(() => repo.lockRoom(room.id)),
                      onUnlock: () => _run(() => repo.unlockRoom(room.id)),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}

/// Lock/unlock affordance for a house or room. Shows an "Occupied" marker with
/// a disabled lock when the unit has a live tenant (vacant-only locking).
class _LockToggle extends StatelessWidget {
  const _LockToggle({
    required this.locked,
    required this.occupied,
    required this.busy,
    required this.onLock,
    required this.onUnlock,
    this.disabled = false,
  });

  final bool locked;
  final bool occupied;
  final bool busy;
  final bool disabled;
  final VoidCallback onLock;
  final VoidCallback onUnlock;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    // Occupied units can't be locked; an unlocked-but-occupied unit shows why.
    if (!locked && occupied) {
      return Padding(
        padding: const EdgeInsets.only(left: 8),
        child: Text('Occupied',
            style: Theme.of(context)
                .textTheme
                .labelSmall!
                .copyWith(color: colors.textSecondary)),
      );
    }
    final enabled = !busy && !disabled;
    return IconButton(
      visualDensity: VisualDensity.compact,
      tooltip: locked ? 'Unlock' : 'Lock',
      icon: Icon(
        locked ? Icons.lock_open_outlined : Icons.lock_outline,
        size: 20,
        color: enabled ? colors.accent : colors.textSecondary,
      ),
      onPressed: enabled ? (locked ? onUnlock : onLock) : null,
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
