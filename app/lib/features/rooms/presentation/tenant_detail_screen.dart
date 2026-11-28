import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/formats.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_controls.dart';
import '../../../core/widgets/async_states.dart';
import '../../../core/widgets/auth_image.dart';
import '../../../core/widgets/list_row.dart';
import '../../../core/widgets/pill_nav_bar.dart';
import '../../../core/widgets/section_widgets.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../l10n/l10n.dart';
import '../../bills/presentation/widgets/tenancy_bills_section.dart';
import '../../subscription/application/subscription_providers.dart';
import '../../subscription/domain/models.dart';
import '../application/rooms_providers.dart';
import '../data/rooms_repository.dart';
import '../domain/models.dart';
import 'widgets/menu_circle.dart';
import 'widgets/tenancy_move_out.dart';

/// Owner-facing tenant detail: rent, contact info, owner-managed address/ID,
/// bills and the tenant's guests. Reached by tapping a tenancy in the room
/// detail.
class TenantDetailScreen extends ConsumerWidget {
  const TenantDetailScreen({super.key, required this.tenancyId});

  final String tenancyId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(tenancyDetailProvider(tenancyId));
    final l10n = context.l10n;
    final colors = context.colors;
    final tenancy = detail.valueOrNull?.tenancy;

    return Scaffold(
      appBar: AppTopBar(
        title: tenancy?.tenantName ?? l10n.tenancyDefaultTitle,
        actions: [
          if (tenancy != null)
            tenancy.status == TenancyStatus.invited
                ? StatusBadge(
                    label: l10n.tenancyInvitedBadge,
                    color: colors.warning,
                  )
                : StatusBadge(
                    label: l10n.tenancyActiveBadge,
                    color: colors.success,
                  ),
        ],
      ),
      body: detail.when(
        loading: () => const SkeletonList(),
        error: (error, _) => ErrorRetryView(
          error: error,
          onRetry: () => ref.invalidate(tenancyDetailProvider(tenancyId)),
        ),
        data: (data) {
          final tenancy = data.tenancy;
          final roomPath = '/o/rooms/room/${tenancy.roomId}/tenancy/$tenancyId';
          final open = tenancy.status != TenancyStatus.archived;
          return RefreshIndicator(
            onRefresh: () =>
                ref.refresh(tenancyDetailProvider(tenancyId).future),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.only(
                top: Insets.sm,
                bottom: navBarInset(context),
              ),
              children: [
                Padding(
                  padding: Insets.screenH,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _TenantHeader(detail: data),
                      Gaps.h12,
                      HeroCard(
                        label: l10n.tenancyRentLabel,
                        amount: formatPeso(tenancy.monthlyRent),
                        note: l10n.tenancyRentHeroNote(
                          formatDueDay(l10n, tenancy.dueDay),
                          formatDate(tenancy.moveIn),
                        ),
                      ),
                      Gaps.h12,
                      Row(
                        children: [
                          if (open) ...[
                            Expanded(
                              child: AppButton(
                                kind: AppButtonKind.ink,
                                label: l10n.billsAddChargeAction,
                                onPressed: () =>
                                    context.push('$roomPath/add-charge'),
                              ),
                            ),
                            Gaps.w12,
                          ],
                          Expanded(
                            child: _StatementButton(tenancyId: tenancyId),
                          ),
                        ],
                      ),
                      Gaps.h12,
                      _InfoCard(
                        detail: data,
                        onEditIdentity: () =>
                            context.push('$roomPath/identity', extra: data),
                      ),
                    ],
                  ),
                ),
                TenancyBillsSection(
                  tenancyId: tenancyId,
                  roomId: tenancy.roomId,
                  // The ink "Add charge" button above is the one entry point.
                  canAdd: false,
                ),
                _GuestsSection(tenancyId: tenancyId, tenancy: tenancy),
                if (open)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      Insets.lg,
                      Insets.xl,
                      Insets.lg,
                      0,
                    ),
                    child: Row(
                      children: [
                        if (tenancy.status == TenancyStatus.active) ...[
                          Expanded(
                            child: AppButton(
                              kind: AppButtonKind.plain,
                              label: l10n.transferRoomTitle,
                              onPressed: () =>
                                  context.push('$roomPath/transfer'),
                            ),
                          ),
                          Gaps.w12,
                        ],
                        Expanded(
                          child: AppButton(
                            kind: AppButtonKind.danger,
                            label: tenancy.status == TenancyStatus.invited
                                ? l10n.inviteCancelAction
                                : l10n.tenancyMoveOutAction,
                            onPressed: () => confirmMoveOut(
                              context,
                              ref,
                              roomId: tenancy.roomId,
                              tenancy: tenancy,
                              // The tenancy is gone from the room; this
                              // screen would only show stale data.
                              onArchived: () {
                                if (context.mounted && context.canPop()) {
                                  context.pop();
                                }
                              },
                            ),
                          ),
                        ),
                      ],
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

/// Photo (or initials) with the tenant's name and where they stay.
class _TenantHeader extends StatelessWidget {
  const _TenantHeader({required this.detail});

  final TenancyDetail detail;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final name = detail.tenancy.tenantName;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Insets.xs),
      child: Row(
        children: [
          detail.avatarPath != null
              ? ClipOval(
                  child: SizedBox.square(
                    dimension: Sizes.avatarLg,
                    child: AuthImage(
                      path: detail.avatarPath!,
                      cacheWidth: Sizes.avatarLg.toInt(),
                    ),
                  ),
                )
              : AppAvatar(name: name, size: Sizes.avatarLg),
          Gaps.w16,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: text.titleLarge),
                Gaps.h4,
                Text(
                  '${detail.roomName} · ${detail.houseName}',
                  style: text.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Contact, agreed payment terms (IMPROVEMENTS §7: grace period always shown,
/// "None" when 0; accepted methods and late-payment rules only when the owner
/// set them) and the owner-managed address and ID.
class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.detail, required this.onEditIdentity});

  final TenancyDetail detail;
  final VoidCallback onEditIdentity;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final tenancy = detail.tenancy;
    final hasId = detail.idType != null && detail.idType!.isNotEmpty;
    return AppCard(
      padding: const EdgeInsets.symmetric(vertical: Insets.sm),
      child: Column(
        children: [
          DetailRow(
            label: l10n.fieldEmailLabel,
            value: tenancy.userEmail ?? l10n.tenancyEmailNotRegistered,
          ),
          DetailRow(
            label: l10n.tenancyPhoneLabel,
            value: detail.userPhone ?? '—',
          ),
          DetailRow(
            label: l10n.tenancyGracePeriodLabel,
            value: tenancy.graceDays > 0
                ? l10n.tenancyDaysCount(tenancy.graceDays)
                : l10n.tenancyGracePeriodNone,
          ),
          if (tenancy.acceptedMethods?.isNotEmpty ?? false)
            DetailRow(
              label: l10n.tenancyPaymentMethodsLabel,
              value: tenancy.acceptedMethods!,
            ),
          if (tenancy.lateRules?.isNotEmpty ?? false)
            DetailRow(
              label: l10n.tenancyLateRulesLabel,
              value: tenancy.lateRules!,
            ),
          if (!detail.isRegistered)
            ListRow(
              title: l10n.tenancyAddressIdTitle,
              subtitle: l10n.tenancyNotRegisteredHint,
            )
          else ...[
            ListRow(
              title: l10n.tenancyAddressIdTitle,
              chevron: true,
              onTap: onEditIdentity,
            ),
            DetailRow(
              label: l10n.tenancyPermanentAddressLabel,
              value: (detail.permanentAddress?.isNotEmpty ?? false)
                  ? detail.permanentAddress!
                  : l10n.tenancyNotSet,
            ),
            DetailRow(
              label: l10n.tenancyIdLabel,
              value: hasId
                  ? '${detail.idType}'
                      '${(detail.idNumber?.isNotEmpty ?? false) ? ' · ${detail.idNumber}' : ''}'
                  : l10n.tenancyNotSet,
            ),
          ],
        ],
      ),
    );
  }
}

class _GuestsSection extends ConsumerWidget {
  const _GuestsSection({required this.tenancyId, required this.tenancy});

  final String tenancyId;
  final Tenancy tenancy;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final guests = ref.watch(tenancyGuestsProvider(tenancyId));
    final l10n = context.l10n;
    final canAdd = tenancy.status != TenancyStatus.archived;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          title: l10n.guestSectionTitle,
          trailing: canAdd
              ? AppButton(
                  kind: AppButtonKind.plain,
                  label: l10n.guestFormAddTitle,
                  onPressed: () => context.push(
                    '/o/rooms/room/${tenancy.roomId}'
                    '/tenancy/$tenancyId/add-guest',
                  ),
                )
              : null,
        ),
        Padding(
          padding: Insets.screenH,
          child: AppCard(
            padding: const EdgeInsets.symmetric(vertical: Insets.sm),
            child: guests.when(
              loading: () => const Padding(
                padding: Insets.card,
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (error, _) => SectionError(
                error: error,
                onRetry: () => ref.invalidate(tenancyGuestsProvider(tenancyId)),
              ),
              data: (list) => list.isEmpty
                  ? SectionHint(l10n.guestNoneYet)
                  : Column(
                      children: [
                        for (final guest in list)
                          _GuestRow(
                            tenancyId: tenancyId,
                            roomId: tenancy.roomId,
                            guest: guest,
                          ),
                      ],
                    ),
            ),
          ),
        ),
      ],
    );
  }
}

class _GuestRow extends ConsumerWidget {
  const _GuestRow({
    required this.tenancyId,
    required this.roomId,
    required this.guest,
  });

  final String tenancyId;
  final String roomId;
  final Guest guest;

  Future<void> _remove(BuildContext context, WidgetRef ref) async {
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.guestRemoveConfirmTitle(guest.name)),
        content: Text(l10n.guestRemoveConfirmBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(l10n.commonCancel),
          ),
          AppButton(
            kind: AppButtonKind.dangerConfirm,
            label: l10n.roomsRemoveAction,
            onPressed: () => Navigator.pop(dialogContext, true),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    Haptics.warning();
    try {
      await ref.read(roomsRepositoryProvider).removeGuest(guest.id);
      ref.invalidate(tenancyGuestsProvider(tenancyId));
      ref.invalidate(roomDetailProvider(roomId));
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.guestRemovedSnack(guest.name))),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(apiErrorMessage(e, l10n))),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    void edit() => context.push(
          '/o/rooms/room/$roomId/tenancy/$tenancyId/guest/${guest.id}',
          extra: guest,
        );
    return ListRow(
      onTap: edit,
      leading: guest.photoPath != null
          ? ClipOval(
              child: SizedBox.square(
                dimension: Sizes.avatar,
                child: AuthImage(
                  path: guest.photoPath!,
                  cacheWidth: Sizes.avatar.toInt(),
                ),
              ),
            )
          : AppAvatar(name: guest.name),
      title: guest.name,
      subtitle: l10n.roomsRatePerMonth(formatPeso(guest.feeAmount)),
      // The guest form has no remove button, so the menu stays as the
      // visible path to Remove.
      trailing: MenuCircle(
        items: {'edit': l10n.commonEdit, 'remove': l10n.roomsRemoveAction},
        onSelected: (value) =>
            value == 'edit' ? edit() : _remove(context, ref),
      ),
    );
  }
}

/// Statement of Account entry. Gated on the owner's PRO tier: Pro owners open
/// the SOA directly; others see an upsell that routes to the upgrade flow
/// instead of calling the (would-be-403) endpoint.
class _StatementButton extends ConsumerWidget {
  const _StatementButton({required this.tenancyId});

  final String tenancyId;

  void _showUpsell(BuildContext context, Subscription data) {
    final l10n = context.l10n;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) {
        final text = Theme.of(sheetContext).textTheme;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              Insets.xl,
              0,
              Insets.xl,
              Insets.xl,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(l10n.tenancyStatementProTitle, style: text.titleLarge),
                Gaps.h8,
                Text(
                  l10n.tenancyStatementProBody,
                  style: text.bodyLarge!.copyWith(
                    color: sheetContext.colors.textSecondary,
                  ),
                ),
                Gaps.h24,
                AppButton(
                  large: true,
                  label: l10n.tenancyRequestUpgradeButton,
                  onPressed: () {
                    Navigator.pop(sheetContext);
                    context.push('/o/dashboard/upgrade', extra: data);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final subscription = ref.watch(subscriptionProvider);
    final l10n = context.l10n;
    return AppButton(
      kind: AppButtonKind.plain,
      label: l10n.tenancyStatementButton,
      busy: subscription.isLoading && !subscription.hasValue,
      onPressed: () {
        final data = subscription.valueOrNull;
        if (data == null) {
          // The plan failed to load: say why and retry it.
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(apiErrorMessage(subscription.error!, l10n)),
            ),
          );
          ref.invalidate(subscriptionProvider);
        } else if (data.tier == Tier.pro) {
          context.push('/statement/$tenancyId');
        } else {
          _showUpsell(context, data);
        }
      },
    );
  }
}
