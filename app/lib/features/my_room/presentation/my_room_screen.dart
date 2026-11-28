import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/onboarding/screen_tour.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/formats.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_controls.dart';
import '../../../core/widgets/async_states.dart';
import '../../../core/widgets/list_row.dart';
import '../../../core/widgets/pill_nav_bar.dart';
import '../../../core/widgets/section_widgets.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../l10n/l10n.dart';
import '../application/my_room_providers.dart';
import '../domain/models.dart';

/// Vertical-only padding for a card that holds rows.
const _rows = EdgeInsets.symmetric(vertical: Insets.sm);

/// The 16 screen margin, for cards in a list whose section titles carry
/// their own inset.
Widget _gutter(Widget child) => Padding(padding: Insets.screenH, child: child);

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
      appBar: AppTopBar(title: l10n.myRoomTitle, root: true),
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
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.only(
                  top: Insets.sm,
                  bottom: navBarInset(context),
                ),
                children: [
                  _gutter(_RoomHeaderCard(key: _headerKey, room: room)),
                  Gaps.h12,
                  _gutter(
                    AppCard(
                      key: _policiesKey,
                      padding: _rows,
                      child: Column(
                        children: [
                          ListRow(
                            title: l10n.houseRulesTitle,
                            subtitle: l10n.myRoomHouseRulesSubtitle,
                            chevron: true,
                            onTap: () => context.push('/t/home/house-rules'),
                          ),
                          ListRow(
                            title: l10n.myRoomVisitorPassesTitle,
                            subtitle: l10n.myRoomVisitorPassesSubtitle,
                            chevron: true,
                            onTap: () => context.push('/t/home/visitor-passes'),
                          ),
                          if (room.orderingEnabled) ...[
                            ListRow(
                              title: l10n.myRoomOrderTitle,
                              subtitle: l10n.myRoomOrderSubtitle,
                              chevron: true,
                              onTap: () =>
                                  context.push('/t/home/order', extra: room.id),
                            ),
                            ListRow(
                              title: l10n.myRoomMyOrdersTitle,
                              subtitle: l10n.myRoomMyOrdersSubtitle,
                              chevron: true,
                              onTap: () => context.push(
                                '/t/home/orders',
                                extra: room.id,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  Gaps.h12,
                  _gutter(_DetailsCard(key: _detailsKey, room: room)),
                  SectionHeader(title: l10n.myRoomItemsSectionTitle),
                  _gutter(
                    AppCard(
                      padding: _rows,
                      child: room.items.isEmpty
                          ? Align(
                              alignment: Alignment.centerLeft,
                              child: SectionHint(l10n.myRoomNoItems),
                            )
                          : Column(
                              children: [
                                for (final item in room.items)
                                  ListRow(
                                    title: l10n.roomsItemNameQuantity(
                                      item.name,
                                      item.quantity,
                                    ),
                                    subtitle:
                                        item.conditionNote == null ||
                                            item.conditionNote!.isEmpty
                                        ? null
                                        : item.conditionNote,
                                  ),
                              ],
                            ),
                    ),
                  ),
                  const _VacanciesSection(),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// The room on an ink field: house and address, the room name, then rent,
/// due day and beds side by side.
class _RoomHeaderCard extends StatelessWidget {
  const _RoomHeaderCard({super.key, required this.room});

  final MyRoom room;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final l10n = context.l10n;
    final fg = context.colors.onInk;
    Widget fact(String label, String value) => Expanded(
      child: Padding(
        padding: const EdgeInsets.only(right: Insets.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: text.bodySmall!.copyWith(color: fg)),
            Gaps.h4,
            // One line always: a long value shrinks instead of wrapping.
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                maxLines: 1,
                style: text.titleLarge!.copyWith(color: fg),
              ),
            ),
          ],
        ),
      ),
    );
    return AppCard(
      color: context.colors.ink,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${room.houseName} · ${room.houseAddress}',
            style: text.bodyLarge!.copyWith(color: fg),
          ),
          Gaps.h12,
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              room.roomName,
              maxLines: 1,
              style: text.displayLarge!.copyWith(color: fg),
            ),
          ),
          Gaps.h16,
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              fact(l10n.tenancyRentLabel, formatPeso(room.monthlyRent)),
              fact(
                l10n.billsTicketDueLabel,
                l10n.myRoomDueDayValue('${room.dueDay}'),
              ),
              fact(
                l10n.myRoomBedsLabel,
                l10n.myRoomBedsValue('${room.occupied}', '${room.capacity}'),
              ),
            ],
          ),
          if (room.notes != null && room.notes!.isNotEmpty) ...[
            Gaps.h12,
            Text(room.notes!, style: text.bodyMedium!.copyWith(color: fg)),
          ],
        ],
      ),
    );
  }
}

/// Lease facts the hero has no room for.
class _DetailsCard extends StatelessWidget {
  const _DetailsCard({super.key, required this.room});

  final MyRoom room;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;

    // Free-text terms can run long: label above, wrapped value below.
    Widget longRow(String label, String value) => Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: Insets.cardPad,
        vertical: Insets.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: text.bodyLarge!.copyWith(
              color: context.colors.textSecondary,
            ),
          ),
          Gaps.h4,
          Text(value, style: text.bodyLarge),
        ],
      ),
    );

    return AppCard(
      padding: _rows,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DetailRow(
            label: l10n.tenancyMovedInLabel,
            value: formatDate(room.moveIn),
          ),
          DetailRow(
            label: l10n.myRoomRoomSharingLabel,
            value: l10n.myRoomSlotsOccupied(room.occupied, room.capacity),
          ),
          DetailRow(
            label: l10n.billsTicketDueLabel,
            value: formatDueDay(l10n, room.dueDay),
          ),
          if (room.depositHeld > 0)
            DetailRow(
              label: l10n.myRoomDepositHeldLabel,
              value: formatPeso(room.depositHeld),
              tabular: true,
            ),
          if (room.advanceHeld > 0)
            DetailRow(
              label: l10n.myRoomAdvanceHeldLabel,
              value: formatPeso(room.advanceHeld),
              tabular: true,
            ),
          if (room.graceDays > 0)
            DetailRow(
              label: l10n.tenancyGracePeriodLabel,
              value: l10n.tenancyDaysCount(room.graceDays),
            ),
          if (room.acceptedMethods != null && room.acceptedMethods!.isNotEmpty)
            longRow(l10n.tenancyPaymentMethodsLabel, room.acceptedMethods!),
          if (room.lateRules != null && room.lateRules!.isNotEmpty)
            longRow(l10n.tenancyLateRulesLabel, room.lateRules!),
        ],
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
        padding: EdgeInsets.symmetric(vertical: Insets.sm),
        child: SkeletonListTile(),
      ),
      // The vacancy list is secondary info; fail quietly.
      error: (_, __) => const SizedBox.shrink(),
      data: (rooms) {
        if (rooms.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionHeader(title: l10n.myRoomVacanciesSectionTitle),
            _gutter(
              AppCard(
                padding: _rows,
                child: Column(
                  children: [
                    for (final vacancy in rooms)
                      ListRow(
                        title: vacancy.name,
                        subtitle:
                            '${vacancy.houseName} · '
                            '${l10n.myRoomRatePerMonthShort(formatPeso(vacancy.monthlyRate))}',
                        trailing: StatusBadge(
                          label: l10n.roomsFreeSlots(vacancy.freeSlots),
                          color: context.colors.success,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Insets.cardPad,
                Insets.md,
                Insets.cardPad,
                0,
              ),
              child: Text(
                l10n.myRoomTransferInterestNote,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ],
        );
      },
    );
  }
}
