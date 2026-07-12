import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/async_states.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../l10n/l10n.dart';
import '../application/rooms_providers.dart';
import '../domain/models.dart';
import 'widgets/house_actions.dart';

class HouseDetailScreen extends ConsumerWidget {
  const HouseDetailScreen({required this.houseId, super.key});

  final String houseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final overview = ref.watch(roomsOverviewProvider);
    final l10n = context.l10n;

    return overview.when(
      loading: () => Scaffold(
        appBar: AppBar(title: Text(l10n.houseDefaultTitle)),
        body: const SkeletonList(rows: 3),
      ),
      error: (error, _) => Scaffold(
        appBar: AppBar(title: Text(l10n.houseDefaultTitle)),
        body: ErrorRetryView(
          error: error,
          onRetry: () => ref.invalidate(roomsOverviewProvider),
        ),
      ),
      data: (groups) {
        final group = groups.where((g) => g.house.id == houseId).firstOrNull;
        if (group == null) {
          return Scaffold(
            appBar: AppBar(title: Text(l10n.houseDefaultTitle)),
            body: Center(child: Text(l10n.houseNotFound)),
          );
        }
        final house = group.house;
        return Scaffold(
          appBar: AppBar(
            title: Text(house.name),
            // Editing/archiving an archived house makes no sense (the server
            // 409s a second archive anyway), so both actions disappear.
            actions: [
              if (!house.isArchived) ...[
                IconButton(
                  tooltip: l10n.houseEditTooltip,
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () => context.push(
                    '/o/rooms/house/${house.id}/edit',
                    extra: house,
                  ),
                ),
                PopupMenuButton<String>(
                  onSelected: (value) {
                    if (value == 'archive') {
                      confirmArchiveHouse(
                        context,
                        ref,
                        house.id,
                        onArchived: () {
                          if (context.mounted) context.pop();
                        },
                      );
                    }
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      value: 'archive',
                      child: Text(l10n.houseArchiveMenuItem),
                    ),
                  ],
                ),
              ],
            ],
          ),
          body: RefreshIndicator(
            onRefresh: () => ref.refresh(roomsOverviewProvider.future),
            child: ListView(
              children: [
                _DetailsSection(house: house),
                // Reachable on archived houses too — the rules screen itself
                // goes read-only there.
                _PoliciesSection(houseId: house.id),
                // Reachable on archived houses too — the templates screen
                // itself goes read-only there (IMPROVEMENTS §7).
                _BillingSection(houseId: house.id),
                if (!house.isArchived)
                  _OrderingSection(
                    houseId: house.id,
                    enabled: house.orderingEnabled,
                  ),
                const SizedBox(height: 32),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Name/address card mirroring the tenant-detail info card, so the values
/// being edited via the app-bar action are visible on the screen itself.
class _DetailsSection extends StatelessWidget {
  const _DetailsSection({required this.house});

  final House house;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: l10n.houseDetailsSectionTitle,
          trailing: house.isArchived
              ? StatusBadge(
                  label: l10n.roomsArchivedBadge,
                  color: context.colors.textSecondary,
                  icon: Icons.archive_outlined,
                )
              : null,
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Card(
            child: Column(
              children: [
                _InfoTile(label: l10n.fieldNameLabel, value: house.name),
                _InfoTile(
                  label: l10n.houseAddressLabel,
                  value: house.address,
                  last: true,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _InfoTile extends StatelessWidget {
  const _InfoTile({
    required this.label,
    required this.value,
    this.last = false,
  });

  final String label;
  final String value;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 120,
                child: Text(
                  label,
                  style: Theme.of(
                    context,
                  ).textTheme.bodyMedium!.copyWith(color: colors.textSecondary),
                ),
              ),
              Expanded(
                child: Text(
                  value,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
            ],
          ),
        ),
        if (!last) Divider(height: 0.5, indent: 16, color: colors.divider),
      ],
    );
  }
}

/// Entry to the house-rules management screen (IMPROVEMENTS §7).
class _PoliciesSection extends StatelessWidget {
  const _PoliciesSection({required this.houseId});

  final String houseId;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(title: l10n.housePoliciesSectionTitle),
        ListTile(
          leading: const Icon(Icons.gavel_outlined),
          title: Text(l10n.houseRulesTitle),
          subtitle: Text(
            l10n.houseRulesOwnerSubtitle,
            style: TextStyle(color: colors.textSecondary),
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push('/o/rooms/house/$houseId/rules'),
        ),
        Divider(height: 0.5, indent: 72, color: colors.divider),
      ],
    );
  }
}

/// Entry to the recurring-charges (bill templates) management screen
/// (IMPROVEMENTS §7).
class _BillingSection extends StatelessWidget {
  const _BillingSection({required this.houseId});

  final String houseId;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(title: l10n.houseBillingSectionTitle),
        ListTile(
          leading: const Icon(Icons.receipt_long_outlined),
          title: Text(l10n.houseRecurringChargesTitle),
          subtitle: Text(
            l10n.houseRecurringChargesSubtitle,
            style: TextStyle(color: colors.textSecondary),
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push('/o/rooms/house/$houseId/bill-templates'),
        ),
        Divider(height: 0.5, indent: 72, color: colors.divider),
        ListTile(
          leading: const Icon(Icons.receipt_outlined),
          title: Text(l10n.houseExpensesTitle),
          subtitle: Text(
            l10n.houseExpensesSubtitle,
            style: TextStyle(color: colors.textSecondary),
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push('/o/rooms/house/$houseId/expenses'),
        ),
        Divider(height: 0.5, indent: 72, color: colors.divider),
      ],
    );
  }
}

class _OrderingSection extends ConsumerStatefulWidget {
  const _OrderingSection({required this.houseId, required this.enabled});

  final String houseId;
  final bool enabled;

  @override
  ConsumerState<_OrderingSection> createState() => _OrderingSectionState();
}

class _OrderingSectionState extends ConsumerState<_OrderingSection> {
  bool _busy = false;

  Future<void> _toggle(bool value) async {
    setState(() => _busy = true);
    try {
      await ref
          .read(dioProvider)
          .patch(
            '/houses/${widget.houseId}/ordering',
            data: {'enabled': value},
          );
      // Refresh the rooms overview so the toggle reflects server truth.
      ref.invalidate(roomsOverviewProvider);
    } on DioException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(apiErrorMessage(e, context.l10n))),
        // 403 from the server = non-Pro owner; the message will say to upgrade.
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(title: l10n.houseOrderingSectionTitle),
        SwitchListTile(
          value: widget.enabled,
          onChanged: _busy ? null : _toggle,
          title: Text(l10n.houseEnableOrderingTitle),
          subtitle: Text(
            widget.enabled
                ? l10n.houseOrderingEnabledSubtitle
                : l10n.houseOrderingDisabledSubtitle,
            style: TextStyle(color: colors.textSecondary),
          ),
        ),
        if (widget.enabled) ...[
          ListTile(
            leading: const Icon(Icons.menu_book_outlined),
            title: Text(l10n.houseCatalogTitle),
            trailing: const Icon(Icons.chevron_right),
            onTap: () =>
                context.push('/o/rooms/house/${widget.houseId}/catalog'),
          ),
          Divider(height: 0.5, indent: 72, color: colors.divider),
          // Orders route is registered in Task 6 (OwnerOrdersScreen).
          ListTile(
            leading: const Icon(Icons.receipt_long_outlined),
            title: Text(l10n.houseOrdersTitle),
            trailing: const Icon(Icons.chevron_right),
            onTap: () =>
                context.push('/o/rooms/house/${widget.houseId}/orders'),
          ),
          Divider(height: 0.5, indent: 72, color: colors.divider),
        ],
      ],
    );
  }
}
