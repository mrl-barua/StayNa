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
                  title: Text('Add room to ${group.house.name}'),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    context.push('/o/rooms/new-room?houseId=${group.house.id}');
                  },
                ),
            ListTile(
              leading: const Icon(Icons.add_home_outlined),
              title: const Text('Add boarding house'),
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

    return Scaffold(
      appBar: AppBar(
        title: const Text('Rooms'),
        actions: [
          if (overview.valueOrNull != null)
            IconButton(
              key: _addKey,
              tooltip: 'Add',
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
                title: 'No boarding house yet',
                message:
                    'Create your boarding house first, then add its rooms and tenants.',
                actionLabel: 'Add boarding house',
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
                title: 'Add a house or room',
                body:
                    'Start here to add a boarding house, then add its '
                    'rooms.',
              ),
              TourStep(
                targetKey: _searchKey,
                title: 'Search everything',
                body:
                    'Find a house or room by name or address across your '
                    'whole portfolio.',
              ),
              TourStep(
                targetKey: _firstHouseKey,
                title: 'Houses and rooms',
                body:
                    'Tap a house for its rooms, rules, and catalog; tap a '
                    "room to see who's staying there.",
              ),
            ],
            child: Column(
              children: [
                SearchField(
                  key: _searchKey,
                  controller: _search,
                  hint: 'Search houses and rooms',
                  onChanged: (value) => setState(() => _query = value),
                ),
                Expanded(
                  child: filtered.isEmpty
                      ? RefreshableEmpty(
                          onRefresh: () =>
                              ref.refresh(roomsOverviewProvider.future),
                          child: const EmptyStateView(
                            icon: Icons.search_off_outlined,
                            illustration: AppIllustrationKind.searchNoResults,
                            title: 'No matches',
                            message: 'No house or room matches your search.',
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
                                        'No rooms yet — add the first one.',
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
      destructiveLabel: 'Archive',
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
                  label: 'Archived',
                  color: colors.textSecondary,
                  icon: Icons.archive_outlined,
                ),
                Gaps.w8,
              ],
              Text(
                '${house.occupiedSlots}/${house.totalCapacity} occupied',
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
    return Column(
      children: [
        SwipeActions(
          id: room.id,
          onEdit: () =>
              context.push('/o/rooms/room/${room.id}/edit', extra: room),
          onDestructive: () => confirmArchiveRoom(context, ref, room.id),
          destructiveLabel: 'Archive',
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
              '${formatPeso(room.monthlyRate)} monthly · '
              '${room.occupied}/${room.capacity} occupied',
              style: Theme.of(
                context,
              ).textTheme.bodySmall!.copyWith(color: colors.textSecondary),
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                room.isFull
                    ? StatusBadge(label: 'Full', color: colors.textSecondary)
                    : StatusBadge(
                        label: '${room.freeSlots} free',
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
