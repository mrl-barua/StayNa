import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/onboarding/screen_tour.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/formats.dart';
import '../../../core/widgets/app_illustrations.dart';
import '../../../core/widgets/async_states.dart';
import '../../../core/widgets/search_field.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../core/widgets/swipe_actions.dart';
import '../../../l10n/l10n.dart';
import '../../notifications/presentation/widgets/notification_bell.dart';
import '../application/rooms_providers.dart';
import '../domain/models.dart';
import 'widgets/house_actions.dart';
import 'widgets/room_actions.dart';

/// Client-side search over the loaded overview: a house whose name or address
/// matches keeps all its rooms; otherwise only its matching rooms are kept and
/// houses with no hits drop out. Tenant names are not searchable here — the
/// overview payload does not carry tenancies.
List<HouseWithRooms> filterRoomsOverview(
  List<HouseWithRooms> groups,
  String query,
) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return groups;
  return [
    for (final group in groups)
      if (group.house.name.toLowerCase().contains(q) ||
          group.house.address.toLowerCase().contains(q))
        group
      else if (group.rooms.any((r) => r.name.toLowerCase().contains(q)))
        HouseWithRooms(
          house: group.house,
          rooms: [
            for (final room in group.rooms)
              if (room.name.toLowerCase().contains(q)) room,
          ],
        ),
  ];
}

class RoomsScreen extends ConsumerStatefulWidget {
  const RoomsScreen({super.key});

  @override
  ConsumerState<RoomsScreen> createState() => _RoomsScreenState();
}

class _RoomsScreenState extends ConsumerState<RoomsScreen> {
  final _search = TextEditingController();
  String _query = '';
  final _addKey = GlobalKey();
  final _searchKey = GlobalKey();
  final _firstHouseKey = GlobalKey();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _openAddSheet(BuildContext context, List<HouseWithRooms> groups) {
    final l10n = context.l10n;
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Archived houses can't take new rooms — the server rejects it.
            for (final group in groups)
              if (!group.house.isArchived)
                ListTile(
                  leading: const Icon(Icons.meeting_room_outlined),
                  title: Text(l10n.roomsAddRoomToHouse(group.house.name)),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    context.push('/o/rooms/new-room?houseId=${group.house.id}');
                  },
                ),
            ListTile(
              leading: const Icon(Icons.add_home_outlined),
              title: Text(l10n.houseAddBoardingHouseAction),
              onTap: () {
                Navigator.pop(sheetContext);
                context.push('/o/rooms/new-house');
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final overview = ref.watch(roomsOverviewProvider);
    final l10n = context.l10n;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.tabRooms),
        actions: [
          if (overview.valueOrNull != null)
            IconButton(
              key: _addKey,
              tooltip: l10n.roomsAddButton,
              icon: const Icon(Icons.add),
              onPressed: () => _openAddSheet(context, overview.value!),
            ),
          const NotificationBell(),
        ],
      ),
      body: overview.when(
        loading: () => const SkeletonList(),
        error: (error, _) => ErrorRetryView(
          error: error,
          onRetry: () => ref.invalidate(roomsOverviewProvider),
        ),
        data: (groups) {
          if (groups.isEmpty) {
            return RefreshableEmpty(
              onRefresh: () => ref.refresh(roomsOverviewProvider.future),
              child: EmptyStateView(
                icon: Icons.add_home_outlined,
                title: l10n.houseEmptyTitle,
                message: l10n.houseEmptyBody,
                actionLabel: l10n.houseAddBoardingHouseAction,
                onAction: () => context.push('/o/rooms/new-house'),
              ),
            );
          }
          final filtered = filterRoomsOverview(groups, _query);
          return ScreenTour(
            screenId: 'o_rooms',
            steps: [
              TourStep(
                targetKey: _addKey,
                title: l10n.roomsTourAddTitle,
                body: l10n.roomsTourAddBody,
              ),
              TourStep(
                targetKey: _searchKey,
                title: l10n.roomsTourSearchTitle,
                body: l10n.roomsTourSearchBody,
              ),
              TourStep(
                targetKey: _firstHouseKey,
                title: l10n.roomsTourHousesTitle,
                body: l10n.roomsTourHousesBody,
              ),
            ],
            child: Column(
              children: [
                SearchField(
                  key: _searchKey,
                  controller: _search,
                  hint: l10n.roomsSearchHint,
                  onChanged: (value) => setState(() => _query = value),
                ),
                Expanded(
                  child: filtered.isEmpty
                      ? RefreshableEmpty(
                          onRefresh: () =>
                              ref.refresh(roomsOverviewProvider.future),
                          child: EmptyStateView(
                            icon: Icons.search_off_outlined,
                            illustration: AppIllustrationKind.searchNoResults,
                            title: l10n.searchNoMatchesTitle,
                            message: l10n.roomsNoMatchesBody,
                          ),
                        )
                      : RefreshIndicator(
                          onRefresh: () =>
                              ref.refresh(roomsOverviewProvider.future),
                          child: SwipeActionsGroup(
                            child: ListView(
                              children: [
                                for (var i = 0; i < filtered.length; i++) ...[
                                  _HouseHeader(
                                    key: i == 0 ? _firstHouseKey : null,
                                    group: filtered[i],
                                  ),
                                  if (filtered[i].rooms.isEmpty)
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 16,
                                        vertical: 12,
                                      ),
                                      child: Text(
                                        l10n.roomsNoRoomsYet,
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodyMedium!
                                            .copyWith(
                                              color:
                                                  context.colors.textSecondary,
                                            ),
                                      ),
                                    ),
                                  for (final room in filtered[i].rooms)
                                    _RoomRow(room: room),
                                ],
                                Gaps.h24,
                              ],
                            ),
                          ),
                        ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _HouseHeader extends ConsumerWidget {
  const _HouseHeader({super.key, required this.group});

  final HouseWithRooms group;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final house = group.house;
    final colors = context.colors;
    final l10n = context.l10n;
    // Archived houses lose both swipe panes: edit and re-archive are rejected
    // server-side (DESIGN.md: swipes mirror real actions).
    return SwipeActions(
      id: house.id,
      onEdit: house.isArchived
          ? null
          : () => context.push('/o/rooms/house/${house.id}/edit', extra: house),
      onDestructive: house.isArchived
          ? null
          : () => confirmArchiveHouse(context, ref, house.id),
      destructiveLabel: l10n.roomsArchiveAction,
      destructiveIcon: Icons.archive_outlined,
      child: InkWell(
        onTap: () => context.push('/o/rooms/house/${house.id}'),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  house.name.toUpperCase(),
                  style: Theme.of(context).textTheme.labelSmall!.copyWith(
                    color: colors.textSecondary,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
              if (house.isArchived) ...[
                StatusBadge(
                  label: l10n.roomsArchivedBadge,
                  color: colors.textSecondary,
                  icon: Icons.archive_outlined,
                ),
                Gaps.w8,
              ],
              Text(
                l10n.roomsOccupiedOfTotal(
                  house.occupiedSlots,
                  house.totalCapacity,
                ),
                style: Theme.of(
                  context,
                ).textTheme.labelSmall!.copyWith(color: colors.textSecondary),
              ),
              Gaps.w4,
              Icon(
                Icons.chevron_right,
                size: IconSizes.sm,
                color: colors.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoomRow extends ConsumerWidget {
  const _RoomRow({required this.room});

  final RoomSummary room;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final l10n = context.l10n;
    return Column(
      children: [
        SwipeActions(
          id: room.id,
          onEdit: () =>
              context.push('/o/rooms/room/${room.id}/edit', extra: room),
          onDestructive: () => confirmArchiveRoom(context, ref, room.id),
          destructiveLabel: l10n.roomsArchiveAction,
          destructiveIcon: Icons.archive_outlined,
          child: ListTile(
            onTap: () => context.push('/o/rooms/room/${room.id}'),
            leading: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: colors.background,
                borderRadius: AppRadius.controlAll,
                border: Border.all(color: colors.divider, width: 0.5),
              ),
              child: Icon(
                Icons.meeting_room_outlined,
                color: colors.textSecondary,
              ),
            ),
            title: Text(
              room.name,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            subtitle: Text(
              l10n.roomsMonthlyOccupied(
                formatPeso(room.monthlyRate),
                room.occupied,
                room.capacity,
              ),
              style: Theme.of(
                context,
              ).textTheme.bodySmall!.copyWith(color: colors.textSecondary),
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                room.isFull
                    ? StatusBadge(
                        label: l10n.roomsFullBadge,
                        color: colors.textSecondary,
                      )
                    : StatusBadge(
                        label: l10n.roomsFreeSlots(room.freeSlots),
                        color: colors.success,
                      ),
                Gaps.w4,
                Icon(Icons.chevron_right, color: colors.textSecondary),
              ],
            ),
          ),
        ),
        Divider(height: 0.5, indent: 72, color: colors.divider),
      ],
    );
  }
}
