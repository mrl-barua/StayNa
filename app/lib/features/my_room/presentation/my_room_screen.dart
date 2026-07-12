import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/onboarding/screen_tour.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formats.dart';
import '../../../core/widgets/async_states.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../l10n/l10n.dart';
import '../application/my_room_providers.dart';
import '../domain/models.dart';

class MyRoomScreen extends ConsumerWidget {
  const MyRoomScreen({super.key});

  // Stable across rebuilds (this widget is stateless and rebuilt on every
  // provider change) so the tour's GlobalKeys keep pointing at the same
  // target across frames.
  static final _headerKey = GlobalKey();
  static final _detailsKey = GlobalKey();
  static final _policiesKey = GlobalKey();

  Future<void> _refresh(WidgetRef ref) {
    ref.invalidate(vacanciesProvider);
    return ref.refresh(myRoomProvider.future);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final myRoom = ref.watch(myRoomProvider);
    final l10n = context.l10n;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.myRoomTitle)),
      body: myRoom.when(
        loading: () => const SkeletonList(),
        error: (error, _) => ErrorRetryView(
          error: error,
          onRetry: () => ref.invalidate(myRoomProvider),
        ),
        data: (room) {
          if (room == null) {
            return RefreshableEmpty(
              onRefresh: () => _refresh(ref),
              child: EmptyStateView(
                icon: Icons.night_shelter_outlined,
                title: l10n.myRoomEmptyTitle,
                message: l10n.myRoomEmptyBody,
              ),
            );
          }
          return ScreenTour(
            screenId: 't_my_room',
            steps: [
              TourStep(
                targetKey: _headerKey,
                title: l10n.myRoomTourWelcomeTitle,
                body: l10n.myRoomTourWelcomeBody,
              ),
              TourStep(
                targetKey: _detailsKey,
                title: l10n.myRoomTourLeaseTitle,
                body: l10n.myRoomTourLeaseBody,
              ),
              TourStep(
                targetKey: _policiesKey,
                title: l10n.myRoomTourPoliciesTitle,
                body: l10n.myRoomTourPoliciesBody,
              ),
            ],
            child: RefreshIndicator(
              onRefresh: () => _refresh(ref),
              child: ListView(
                children: [
                  _RoomHeaderCard(key: _headerKey, room: room),
                  _DetailsCard(key: _detailsKey, room: room),
                  SectionHeader(title: l10n.myRoomItemsSectionTitle),
                  if (room.items.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      child: Text(
                        l10n.myRoomNoItems,
                        style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                          color: context.colors.textSecondary,
                        ),
                      ),
                    ),
                  for (final item in room.items)
                    Column(
                      children: [
                        ListTile(
                          leading: Icon(
                            Icons.inventory_2_outlined,
                            color: context.colors.textSecondary,
                          ),
                          title: Text(
                            l10n.roomsItemNameQuantity(
                              item.name,
                              item.quantity,
                            ),
                          ),
                          subtitle:
                              item.conditionNote == null ||
                                  item.conditionNote!.isEmpty
                              ? null
                              : Text(
                                  item.conditionNote!,
                                  style: Theme.of(context).textTheme.bodySmall!
                                      .copyWith(
                                        color: context.colors.textSecondary,
                                      ),
                                ),
                        ),
                        Divider(
                          height: 0.5,
                          indent: 72,
                          color: context.colors.divider,
                        ),
                      ],
                    ),
                  SectionHeader(title: l10n.housePoliciesSectionTitle),
                  Column(
                    key: _policiesKey,
                    children: [
                      ListTile(
                        leading: Icon(
                          Icons.gavel_outlined,
                          color: context.colors.textSecondary,
                        ),
                        title: Text(l10n.houseRulesTitle),
                        subtitle: Text(l10n.myRoomHouseRulesSubtitle),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => context.push('/t/home/house-rules'),
                      ),
                      Divider(
                        height: 0.5,
                        indent: 72,
                        color: context.colors.divider,
                      ),
                      ListTile(
                        leading: Icon(
                          Icons.badge_outlined,
                          color: context.colors.textSecondary,
                        ),
                        title: Text(l10n.myRoomVisitorPassesTitle),
                        subtitle: Text(l10n.myRoomVisitorPassesSubtitle),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => context.push('/t/home/visitor-passes'),
                      ),
                      Divider(
                        height: 0.5,
                        indent: 72,
                        color: context.colors.divider,
                      ),
                    ],
                  ),
                  if (room.orderingEnabled) ...[
                    SectionHeader(title: l10n.houseOrderingSectionTitle),
                    Column(
                      children: [
                        ListTile(
                          leading: Icon(
                            Icons.shopping_bag_outlined,
                            color: context.colors.textSecondary,
                          ),
                          title: Text(l10n.myRoomOrderTitle),
                          subtitle: Text(l10n.myRoomOrderSubtitle),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () =>
                              context.push('/t/home/order', extra: room.id),
                        ),
                        Divider(
                          height: 0.5,
                          indent: 72,
                          color: context.colors.divider,
                        ),
                        ListTile(
                          leading: Icon(
                            Icons.receipt_long_outlined,
                            color: context.colors.textSecondary,
                          ),
                          title: Text(l10n.myRoomMyOrdersTitle),
                          subtitle: Text(l10n.myRoomMyOrdersSubtitle),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () =>
                              context.push('/t/home/orders', extra: room.id),
                        ),
                        Divider(
                          height: 0.5,
                          indent: 72,
                          color: context.colors.divider,
                        ),
                      ],
                    ),
                  ],
                  const _VacanciesSection(),
                  const SizedBox(height: 32),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _RoomHeaderCard extends StatelessWidget {
  const _RoomHeaderCard({super.key, required this.room});

  final MyRoom room;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(room.roomName, style: theme.textTheme.headlineSmall),
              const SizedBox(height: 4),
              Text(
                '${room.houseName} · ${room.houseAddress}',
                style: theme.textTheme.bodyMedium!.copyWith(
                  color: context.colors.textSecondary,
                ),
              ),
              const SizedBox(height: 16),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.myRoomMonthlyRentLabel,
                          style: theme.textTheme.bodySmall,
                        ),
                        Text(
                          formatPeso(room.monthlyRent),
                          style: theme.textTheme.titleLarge,
                        ),
                      ],
                    ),
                  ),
                  StatusBadge(
                    label: l10n.myRoomDueBadge(formatDueDay(l10n, room.dueDay)),
                    color: context.colors.accent,
                  ),
                ],
              ),
              if (room.notes != null && room.notes!.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(room.notes!, style: theme.textTheme.bodyMedium),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _DetailsCard extends StatelessWidget {
  const _DetailsCard({super.key, required this.room});

  final MyRoom room;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    Widget row(String label, String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: theme.textTheme.bodyMedium!.copyWith(
                color: context.colors.textSecondary,
              ),
            ),
          ),
          Text(value, style: theme.textTheme.bodyMedium),
        ],
      ),
    );

    // Free-text terms can run long — stacked (label above, wrapped value
    // below) instead of the fixed-width `row` above, which would overflow.
    Widget longRow(String label, String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: theme.textTheme.bodyMedium!.copyWith(
              color: context.colors.textSecondary,
            ),
          ),
          const SizedBox(height: 2),
          Text(value, style: theme.textTheme.bodyMedium),
        ],
      ),
    );

    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Column(
            children: [
              row(l10n.tenancyMovedInLabel, formatDate(room.moveIn)),
              row(
                l10n.myRoomRoomSharingLabel,
                l10n.myRoomSlotsOccupied(room.occupied, room.capacity),
              ),
              if (room.depositHeld > 0)
                row(l10n.myRoomDepositHeldLabel, formatPeso(room.depositHeld)),
              if (room.advanceHeld > 0)
                row(l10n.myRoomAdvanceHeldLabel, formatPeso(room.advanceHeld)),
              if (room.graceDays > 0)
                row(l10n.tenancyGracePeriodLabel, l10n.tenancyDaysCount(room.graceDays)),
              if (room.acceptedMethods != null &&
                  room.acceptedMethods!.isNotEmpty)
                longRow(l10n.tenancyPaymentMethodsLabel, room.acceptedMethods!),
              if (room.lateRules != null && room.lateRules!.isNotEmpty)
                longRow(l10n.tenancyLateRulesLabel, room.lateRules!),
            ],
          ),
        ),
      ),
    );
  }
}

class _VacanciesSection extends ConsumerWidget {
  const _VacanciesSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final vacancies = ref.watch(vacanciesProvider);
    final l10n = context.l10n;
    return vacancies.when(
      loading: () => const Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: SkeletonListTile(),
      ),
      // The vacancy list is secondary info; fail quietly with a small note.
      error: (_, __) => const SizedBox.shrink(),
      data: (rooms) {
        if (rooms.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SectionHeader(title: l10n.myRoomVacanciesSectionTitle),
            for (final vacancy in rooms)
              Column(
                children: [
                  ListTile(
                    leading: Icon(
                      Icons.meeting_room_outlined,
                      color: context.colors.textSecondary,
                    ),
                    title: Text(vacancy.name),
                    subtitle: Text(
                      vacancy.houseName,
                      style: Theme.of(context).textTheme.bodySmall!.copyWith(
                        color: context.colors.textSecondary,
                      ),
                    ),
                    trailing: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          l10n.myRoomRatePerMonthShort(
                            formatPeso(vacancy.monthlyRate),
                          ),
                          style: Theme.of(context).textTheme.labelMedium,
                        ),
                        const SizedBox(height: 2),
                        StatusBadge(
                          label: l10n.roomsFreeSlots(vacancy.freeSlots),
                          color: context.colors.success,
                        ),
                      ],
                    ),
                  ),
                  Divider(
                    height: 0.5,
                    indent: 72,
                    color: context.colors.divider,
                  ),
                ],
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Text(
                l10n.myRoomTransferInterestNote,
                style: Theme.of(context).textTheme.bodySmall!.copyWith(
                  color: context.colors.textSecondary,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
