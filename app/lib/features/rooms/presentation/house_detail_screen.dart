import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_controls.dart';
import '../../../core/widgets/async_states.dart';
import '../../../core/widgets/list_row.dart';
import '../../../core/widgets/pill_nav_bar.dart';
import '../../../core/widgets/section_widgets.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../l10n/l10n.dart';
import '../application/rooms_providers.dart';
import 'widgets/house_actions.dart';
import 'widgets/menu_circle.dart';

class HouseDetailScreen extends ConsumerWidget {
  const HouseDetailScreen({required this.houseId, super.key});

  final String houseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final overview = ref.watch(roomsOverviewProvider);
    final l10n = context.l10n;

    return overview.when(
      loading: () => Scaffold(
        appBar: AppTopBar(title: l10n.houseDefaultTitle),
        body: const SkeletonList(rows: 3),
      ),
      error: (error, _) => Scaffold(
        appBar: AppTopBar(title: l10n.houseDefaultTitle),
        body: ErrorRetryView(
          error: error,
          onRetry: () => ref.invalidate(roomsOverviewProvider),
        ),
      ),
      data: (groups) {
        final group = groups.where((g) => g.house.id == houseId).firstOrNull;
        if (group == null) {
          return Scaffold(
            appBar: AppTopBar(title: l10n.houseDefaultTitle),
            body: Center(child: SectionHint(l10n.houseNotFound)),
          );
        }
        final house = group.house;
        return Scaffold(
          appBar: AppTopBar(
            title: house.name,
            // Editing/archiving an archived house makes no sense (the server
            // 409s a second archive anyway), so both actions disappear.
            actions: [
              if (!house.isArchived) ...[
                CircleButton(
                  icon: Icons.edit_outlined,
                  tooltip: l10n.houseEditTooltip,
                  onPressed: () => context.push(
                    '/o/rooms/house/${house.id}/edit',
                    extra: house,
                  ),
                ),
                MenuCircle(
                  items: {'archive': l10n.houseArchiveMenuItem},
                  onSelected: (_) => confirmArchiveHouse(
                    context,
                    ref,
                    house.id,
                    onArchived: () {
                      if (context.mounted) context.pop();
                    },
                  ),
                ),
              ],
            ],
          ),
          body: RefreshIndicator(
            onRefresh: () => ref.refresh(roomsOverviewProvider.future),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.only(bottom: navBarInset(context)),
              children: [
                SectionHeader(
                  title: l10n.houseDetailsSectionTitle,
                  trailing: house.isArchived
                      ? StatusBadge(
                          label: l10n.roomsArchivedBadge,
                          color: context.colors.neutral,
                        )
                      : null,
                ),
                // The values edited via the header action, visible here.
                _Group(
                  children: [
                    DetailRow(label: l10n.fieldNameLabel, value: house.name),
                    DetailRow(
                      label: l10n.houseAddressLabel,
                      value: house.address,
                    ),
                  ],
                ),
                // Reachable on archived houses too — the rules screen itself
                // goes read-only there.
                SectionHeader(title: l10n.housePoliciesSectionTitle),
                _Group(
                  children: [
                    ListRow(
                      title: l10n.houseRulesTitle,
                      subtitle: l10n.houseRulesOwnerSubtitle,
                      chevron: true,
                      onTap: () =>
                          context.push('/o/rooms/house/$houseId/rules'),
                    ),
                  ],
                ),
                // Reachable on archived houses too — the templates screen
                // itself goes read-only there (IMPROVEMENTS §7).
                SectionHeader(title: l10n.houseBillingSectionTitle),
                _Group(
                  children: [
                    ListRow(
                      title: l10n.houseRecurringChargesTitle,
                      subtitle: l10n.houseRecurringChargesSubtitle,
                      chevron: true,
                      onTap: () => context
                          .push('/o/rooms/house/$houseId/bill-templates'),
                    ),
                    ListRow(
                      title: l10n.houseExpensesTitle,
                      subtitle: l10n.houseExpensesSubtitle,
                      chevron: true,
                      onTap: () =>
                          context.push('/o/rooms/house/$houseId/expenses'),
                    ),
                  ],
                ),
                if (!house.isArchived)
                  _OrderingSection(
                    houseId: house.id,
                    enabled: house.orderingEnabled,
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// One card of rows at the screen margin.
class _Group extends StatelessWidget {
  const _Group({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: Insets.screenH,
      child: AppCard(
        padding: const EdgeInsets.symmetric(vertical: Insets.sm),
        child: Column(children: children),
      ),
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
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(title: l10n.houseOrderingSectionTitle),
        _Group(
          children: [
            MergeSemantics(
              child: ListRow(
                title: l10n.houseEnableOrderingTitle,
                subtitle: widget.enabled
                    ? l10n.houseOrderingEnabledSubtitle
                    : l10n.houseOrderingDisabledSubtitle,
                onTap: _busy ? null : () => _toggle(!widget.enabled),
                trailing: Switch(
                  value: widget.enabled,
                  onChanged: _busy ? null : _toggle,
                ),
              ),
            ),
            if (widget.enabled) ...[
              ListRow(
                title: l10n.houseCatalogTitle,
                chevron: true,
                onTap: () =>
                    context.push('/o/rooms/house/${widget.houseId}/catalog'),
              ),
              ListRow(
                title: l10n.houseOrdersTitle,
                chevron: true,
                onTap: () =>
                    context.push('/o/rooms/house/${widget.houseId}/orders'),
              ),
            ],
          ],
        ),
      ],
    );
  }
}
