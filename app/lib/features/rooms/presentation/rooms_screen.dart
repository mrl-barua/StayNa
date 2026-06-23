import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formats.dart';
import '../../../core/widgets/async_states.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../core/widgets/swipe_actions.dart';
import '../../notifications/presentation/widgets/notification_bell.dart';
import '../application/rooms_providers.dart';
import '../domain/models.dart';
import 'widgets/room_actions.dart';

class RoomsScreen extends ConsumerWidget {
  const RoomsScreen({super.key});

  void _openAddSheet(BuildContext context, List<HouseWithRooms> groups) {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final group in groups)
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
  Widget build(BuildContext context, WidgetRef ref) {
    final overview = ref.watch(roomsOverviewProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Rooms'),
        actions: [
          if (overview.valueOrNull != null)
            IconButton(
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
            return EmptyStateView(
              icon: Icons.add_home_outlined,
              title: 'No boarding house yet',
              message:
                  'Create your boarding house first, then add its rooms and tenants.',
              actionLabel: 'Add boarding house',
              onAction: () => context.push('/o/rooms/new-house'),
            );
          }
          return RefreshIndicator(
            onRefresh: () => ref.refresh(roomsOverviewProvider.future),
            child: SwipeActionsGroup(
              child: ListView(
                children: [
                  for (final group in groups) ...[
                    _HouseHeader(group: group),
                    if (group.rooms.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        child: Text(
                          'No rooms yet — add the first one.',
                          style: Theme.of(context).textTheme.bodyMedium!
                              .copyWith(color: context.colors.textSecondary),
                        ),
                      ),
                    for (final room in group.rooms) _RoomRow(room: room),
                  ],
                  const SizedBox(height: 24),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _HouseHeader extends ConsumerWidget {
  const _HouseHeader({required this.group});

  final HouseWithRooms group;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final house = group.house;
    final colors = context.colors;
    return InkWell(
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
            Text(
              '${house.occupiedSlots}/${house.totalCapacity} occupied',
              style: Theme.of(context).textTheme.labelSmall!.copyWith(
                    color: colors.textSecondary,
                  ),
            ),
            const SizedBox(width: 4),
            Icon(Icons.chevron_right, size: 16, color: colors.textSecondary),
          ],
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
                borderRadius: BorderRadius.circular(8),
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
                const SizedBox(width: 4),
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
