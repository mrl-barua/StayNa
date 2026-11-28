import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/onboarding/screen_tour.dart';
import '../../../core/router/role_shell.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/formats.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_controls.dart';
import '../../../core/widgets/async_states.dart';
import '../../../core/widgets/list_row.dart';
import '../../../core/widgets/pill_nav_bar.dart';
import '../../../core/widgets/search_field.dart';
import '../../../core/widgets/section_widgets.dart';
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

  // The tab bar's add circle mounts one frame after the data arrives; the
  // tour resolves its targets on mount, so it waits for that frame.
  bool _tourScheduled = false;
  bool _tourReady = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _openAddSheet(BuildContext context, List<HouseWithRooms> groups) {
    final l10n = context.l10n;
    Widget option(BuildContext sheetContext, String title, String route) =>
        Padding(
          padding: const EdgeInsets.only(bottom: Insets.md),
          child: AppCard(
            padding: EdgeInsets.zero,
            child: ListRow(
              title: title,
              chevron: true,
              onTap: () {
                Navigator.pop(sheetContext);
                context.push(route);
              },
            ),
          ),
        );
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            Insets.lg,
            0,
            Insets.lg,
            Insets.md,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.only(
                  left: Insets.xs,
                  bottom: Insets.md,
                ),
                child: Text(
                  l10n.roomsAddButton,
                  style: Theme.of(sheetContext).textTheme.titleLarge,
                ),
              ),
              // Archived houses can't take new rooms — the server rejects it.
              for (final group in groups)
                if (!group.house.isArchived)
                  option(
                    sheetContext,
                    l10n.roomsAddRoomToHouse(group.house.name),
                    '/o/rooms/new-room?houseId=${group.house.id}',
                  ),
              option(
                sheetContext,
                l10n.houseAddBoardingHouseAction,
                '/o/rooms/new-house',
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final overview = ref.watch(roomsOverviewProvider);
    final l10n = context.l10n;
    final loaded = overview.valueOrNull;
    if (loaded != null && !_tourScheduled) {
      _tourScheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _tourReady = true);
      });
    }

    return ShellAddAction(
      label: l10n.roomsAddButton,
      // The tour's first step points at the tab bar's add circle.
      targetKey: _addKey,
      // Read at tap time: the shell keeps the first closure it was given.
      onPressed: loaded == null
          ? null
          : () {
              final groups = ref.read(roomsOverviewProvider).valueOrNull;
              if (groups != null) _openAddSheet(context, groups);
            },
      child: Scaffold(
        appBar: AppTopBar(
          title: l10n.tabRooms,
          root: true,
          actions: const [NotificationBell()],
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
                  title: l10n.houseEmptyTitle,
                  message: l10n.houseEmptyBody,
                  actionLabel: l10n.houseAddBoardingHouseAction,
                  onAction: () => context.push('/o/rooms/new-house'),
                ),
              );
            }
            final filtered = filterRoomsOverview(groups, _query);
            return ScreenTour(
              // Remounts once, when the add circle exists to point at.
              key: ValueKey(_tourReady),
              screenId: 'o_rooms',
              steps: _tourReady ? _tourSteps(l10n) : const [],
              child: _content(context, filtered),
            );
          },
        ),
      ),
    );
  }

  List<TourStep> _tourSteps(AppLocalizations l10n) => [
    TourStep(
      targetKey: _addKey,
      title: l10n.roomsTourAddTitle,
      body: l10n.roomsTourAddBody,
      // The add action sits in the tab bar now, so the card goes above it.
      align: ContentAlign.top,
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
  ];

  Widget _content(BuildContext context, List<HouseWithRooms> filtered) {
    final l10n = context.l10n;
    return Column(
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
                  onRefresh: () => ref.refresh(roomsOverviewProvider.future),
                  child: EmptyStateView(
                    title: l10n.searchNoMatchesTitle,
                    message: l10n.roomsNoMatchesBody,
                  ),
                )
              : RefreshIndicator(
                  onRefresh: () => ref.refresh(roomsOverviewProvider.future),
                  child: SwipeActionsGroup(
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: EdgeInsets.only(bottom: navBarInset(context)),
                      children: [
                        for (var i = 0; i < filtered.length; i++) ...[
                          _HouseHeader(
                            key: i == 0 ? _firstHouseKey : null,
                            group: filtered[i],
                          ),
                          Padding(
                            padding: Insets.screenH,
                            child: AppCard(
                              padding: const EdgeInsets.symmetric(
                                vertical: Insets.sm,
                              ),
                              child: filtered[i].rooms.isEmpty
                                  ? SectionHint(l10n.roomsNoRoomsYet)
                                  : Column(
                                      children: [
                                        for (final room in filtered[i].rooms)
                                          _RoomRow(room: room),
                                      ],
                                    ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
        ),
      ],
    );
  }
}

/// Section title for one house: its name, occupancy and a chevron to the
/// house detail. Swipe mirrors the detail screen's edit and archive.
class _HouseHeader extends ConsumerWidget {
  const _HouseHeader({super.key, required this.group});

  final HouseWithRooms group;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final house = group.house;
    final colors = context.colors;
    final text = Theme.of(context).textTheme;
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
          padding: const EdgeInsets.fromLTRB(
            Insets.cardPad,
            Insets.xl,
            Insets.lg,
            Insets.md,
          ),
          child: Row(
            children: [
              Expanded(child: Text(house.name, style: text.titleLarge)),
              Gaps.w8,
              if (house.isArchived) ...[
                StatusBadge(
                  label: l10n.roomsArchivedBadge,
                  color: colors.neutral,
                ),
                Gaps.w8,
              ],
              Text(
                l10n.roomsOccupiedOfTotal(
                  house.occupiedSlots,
                  house.totalCapacity,
                ),
                style: text.bodySmall,
              ),
              Gaps.w4,
              Icon(
                Icons.chevron_right,
                size: IconSizes.md,
                color: colors.textPrimary,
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
    return SwipeActions(
      id: room.id,
      onEdit: () => context.push('/o/rooms/room/${room.id}/edit', extra: room),
      onDestructive: () => confirmArchiveRoom(context, ref, room.id),
      destructiveLabel: l10n.roomsArchiveAction,
      destructiveIcon: Icons.archive_outlined,
      child: ListRow(
        onTap: () => context.push('/o/rooms/room/${room.id}'),
        title: room.name,
        subtitle: l10n.roomsMonthlyOccupied(
          formatPeso(room.monthlyRate),
          room.occupied,
          room.capacity,
        ),
        trailing: room.isFull
            ? StatusBadge(label: l10n.roomsFullBadge, color: colors.neutral)
            : StatusBadge(
                label: l10n.roomsFreeSlots(room.freeSlots),
                color: colors.success,
              ),
      ),
    );
  }
}
