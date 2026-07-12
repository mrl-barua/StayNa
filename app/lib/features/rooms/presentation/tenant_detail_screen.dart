import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formats.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/widgets/async_states.dart';
import '../../../core/widgets/section_widgets.dart';
import '../../../core/widgets/auth_image.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../l10n/l10n.dart';
import '../../bills/presentation/widgets/tenancy_bills_section.dart';
import '../../subscription/application/subscription_providers.dart';
import '../../subscription/domain/models.dart';
import '../application/rooms_providers.dart';
import '../data/rooms_repository.dart';
import '../domain/models.dart';

/// Owner-facing tenant detail: contact info, owner-managed address/ID, and
/// the tenant's guests. Reached by tapping a tenancy in the room detail.
class TenantDetailScreen extends ConsumerWidget {
  const TenantDetailScreen({super.key, required this.tenancyId});

  final String tenancyId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(tenancyDetailProvider(tenancyId));
    final l10n = context.l10n;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          detail.valueOrNull?.tenancy.tenantName ?? l10n.tenancyDefaultTitle,
        ),
      ),
      body: detail.when(
        loading: () => const SkeletonList(),
        error: (error, _) => ErrorRetryView(
          error: error,
          onRetry: () => ref.invalidate(tenancyDetailProvider(tenancyId)),
        ),
        data: (data) => RefreshIndicator(
          onRefresh: () => ref.refresh(tenancyDetailProvider(tenancyId).future),
          child: ListView(
            padding: const EdgeInsets.only(bottom: 32),
            children: [
              _TenantHeader(detail: data),
              _ContactCard(detail: data),
              SectionHeader(title: l10n.tenancyPaymentTermsSectionTitle),
              _PaymentTermsCard(detail: data),
              SectionHeader(
                title: l10n.tenancyAddressIdTitle,
                trailing: data.isRegistered
                    ? TextButton(
                        onPressed: () => context.push(
                          '/o/rooms/room/${data.tenancy.roomId}'
                          '/tenancy/$tenancyId/identity',
                          extra: data,
                        ),
                        child: Text(l10n.commonEdit),
                      )
                    : null,
              ),
              if (!data.isRegistered)
                SectionHint(l10n.tenancyNotRegisteredHint)
              else
                _IdentityCard(detail: data),
              _GuestsSection(tenancyId: tenancyId, tenancy: data.tenancy),
              TenancyBillsSection(
                tenancyId: tenancyId,
                roomId: data.tenancy.roomId,
                canAdd: data.tenancy.status != TenancyStatus.archived,
              ),
              _StatementSection(tenancyId: tenancyId),
            ],
          ),
        ),
      ),
    );
  }
}

class _TenantHeader extends StatelessWidget {
  const _TenantHeader({required this.detail});

  final TenancyDetail detail;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final l10n = context.l10n;
    final isInvite = detail.tenancy.status == TenancyStatus.invited;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
      child: Column(
        children: [
          ClipOval(
            child: SizedBox(
              width: 72,
              height: 72,
              child: detail.avatarPath != null
                  ? AuthImage(path: detail.avatarPath!, cacheWidth: 72)
                  : ColoredBox(
                      color: colors.background,
                      child: Center(
                        child: Text(
                          detail.tenancy.tenantName.isNotEmpty
                              ? detail.tenancy.tenantName[0].toUpperCase()
                              : '?',
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 12),
          Text(detail.tenancy.tenantName,
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(
            '${detail.roomName} · ${detail.houseName}',
            style: Theme.of(context)
                .textTheme
                .bodyMedium!
                .copyWith(color: colors.textSecondary),
          ),
          const SizedBox(height: 8),
          isInvite
              ? StatusBadge(label: l10n.tenancyInvitedBadge, color: colors.warning)
              : StatusBadge(label: l10n.tenancyActiveBadge, color: colors.success),
        ],
      ),
    );
  }
}

class _ContactCard extends StatelessWidget {
  const _ContactCard({required this.detail});

  final TenancyDetail detail;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Card(
        child: Column(
          children: [
            _InfoTile(
              label: l10n.fieldEmailLabel,
              value: detail.tenancy.userEmail ?? l10n.tenancyEmailNotRegistered,
            ),
            _InfoTile(label: l10n.tenancyPhoneLabel, value: detail.userPhone ?? '—'),
            _InfoTile(
              label: l10n.tenancyRentLabel,
              value: l10n.tenancyRentDue(
                formatPeso(detail.tenancy.monthlyRent),
                formatDueDay(l10n, detail.tenancy.dueDay),
              ),
            ),
            _InfoTile(
              label: l10n.tenancyMovedInLabel,
              value: formatDate(detail.tenancy.moveIn),
              last: true,
            ),
          ],
        ),
      ),
    );
  }
}

/// Agreed payment terms (IMPROVEMENTS §7): grace period always shown ("None"
/// when 0); accepted methods and late-payment rules only when the owner set
/// them.
class _PaymentTermsCard extends StatelessWidget {
  const _PaymentTermsCard({required this.detail});

  final TenancyDetail detail;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final tenancy = detail.tenancy;
    final hasMethods = tenancy.acceptedMethods?.isNotEmpty ?? false;
    final hasRules = tenancy.lateRules?.isNotEmpty ?? false;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Card(
        child: Column(
          children: [
            _InfoTile(
              label: l10n.tenancyGracePeriodLabel,
              value: tenancy.graceDays > 0
                  ? l10n.tenancyDaysCount(tenancy.graceDays)
                  : l10n.tenancyGracePeriodNone,
              last: !hasMethods && !hasRules,
            ),
            if (hasMethods)
              _InfoTile(
                label: l10n.tenancyPaymentMethodsLabel,
                value: tenancy.acceptedMethods!,
                last: !hasRules,
              ),
            if (hasRules)
              _InfoTile(
                label: l10n.tenancyLateRulesLabel,
                value: tenancy.lateRules!,
                last: true,
              ),
          ],
        ),
      ),
    );
  }
}

class _IdentityCard extends StatelessWidget {
  const _IdentityCard({required this.detail});

  final TenancyDetail detail;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final hasId = detail.idType != null && detail.idType!.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Card(
        child: Column(
          children: [
            _InfoTile(
              label: l10n.tenancyPermanentAddressLabel,
              value: (detail.permanentAddress?.isNotEmpty ?? false)
                  ? detail.permanentAddress!
                  : l10n.tenancyNotSet,
            ),
            _InfoTile(
              label: l10n.tenancyIdLabel,
              value: hasId
                  ? '${detail.idType}'
                      '${(detail.idNumber?.isNotEmpty ?? false) ? ' · ${detail.idNumber}' : ''}'
                  : l10n.tenancyNotSet,
              last: true,
            ),
          ],
        ),
      ),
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
                  style: Theme.of(context)
                      .textTheme
                      .bodyMedium!
                      .copyWith(color: colors.textSecondary),
                ),
              ),
              Expanded(
                child: Text(value,
                    style: Theme.of(context).textTheme.bodyMedium),
              ),
            ],
          ),
        ),
        if (!last) Divider(height: 0.5, indent: 16, color: colors.divider),
      ],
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
      children: [
        SectionHeader(
          title: l10n.guestSectionTitle,
          trailing: canAdd
              ? TextButton(
                  onPressed: () => context.push(
                    '/o/rooms/room/${tenancy.roomId}'
                    '/tenancy/$tenancyId/add-guest',
                  ),
                  child: Text(l10n.roomsAddButton),
                )
              : null,
        ),
        guests.when(
          loading: () => const Padding(
            padding: EdgeInsets.all(16),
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
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: dialogContext.colors.danger,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(l10n.roomsRemoveAction),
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
    final colors = context.colors;
    final l10n = context.l10n;
    return Column(
      children: [
        ListTile(
          leading: ClipOval(
            child: SizedBox(
              width: 40,
              height: 40,
              child: guest.photoPath != null
                  ? AuthImage(path: guest.photoPath!, cacheWidth: 40)
                  : ColoredBox(
                      color: colors.background,
                      child: Icon(Icons.person_outline,
                          color: colors.textSecondary),
                    ),
            ),
          ),
          title: Text(guest.name),
          subtitle: Text(
            l10n.roomsRatePerMonth(formatPeso(guest.feeAmount)),
            style: Theme.of(context)
                .textTheme
                .bodySmall!
                .copyWith(color: colors.textSecondary),
          ),
          trailing: PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'edit') {
                context.push(
                  '/o/rooms/room/$roomId/tenancy/$tenancyId/guest/${guest.id}',
                  extra: guest,
                );
              } else if (value == 'remove') {
                _remove(context, ref);
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(value: 'edit', child: Text(l10n.commonEdit)),
              PopupMenuItem(value: 'remove', child: Text(l10n.roomsRemoveAction)),
            ],
          ),
        ),
        Divider(height: 0.5, indent: 72, color: colors.divider),
      ],
    );
  }
}

/// Statement of Account entry. Gated on the owner's PRO tier: Pro owners open
/// the SOA directly; others see an upsell that routes to the upgrade flow
/// instead of calling the (would-be-403) endpoint.
class _StatementSection extends ConsumerWidget {
  const _StatementSection({required this.tenancyId});

  final String tenancyId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final subscription = ref.watch(subscriptionProvider);
    final colors = context.colors;
    final l10n = context.l10n;
    return Column(
      children: [
        SectionHeader(title: l10n.tenancyStatementSectionTitle),
        subscription.when(
          loading: () => const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (error, _) => SectionError(
            error: error,
            onRetry: () => ref.invalidate(subscriptionProvider),
          ),
          data: (data) {
            if (data.tier == Tier.pro) {
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Card(
                  child: ListTile(
                    leading: Icon(Icons.description_outlined,
                        color: colors.textSecondary),
                    title: Text(l10n.tenancyViewStatementTitle),
                    subtitle: Text(l10n.tenancyStatementSubtitle),
                    trailing: Icon(Icons.chevron_right,
                        color: colors.textSecondary),
                    onTap: () => context.push('/statement/$tenancyId'),
                  ),
                ),
              );
            }
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: colors.accent.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: colors.accent.withValues(alpha: 0.4)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.workspace_premium_outlined,
                            color: colors.accent, size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(l10n.tenancyStatementProTitle,
                              style: Theme.of(context).textTheme.titleMedium),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      l10n.tenancyStatementProBody,
                      style: Theme.of(context)
                          .textTheme
                          .bodyMedium!
                          .copyWith(color: colors.textSecondary),
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: () => context.push(
                        '/o/dashboard/upgrade',
                        extra: data,
                      ),
                      child: Text(l10n.tenancyRequestUpgradeButton),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}
