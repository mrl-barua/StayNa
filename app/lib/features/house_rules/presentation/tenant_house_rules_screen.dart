import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/formats.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_controls.dart';
import '../../../core/widgets/async_states.dart';
import '../../../core/widgets/pill_nav_bar.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../l10n/l10n.dart';
import '../application/house_rules_providers.dart';
import '../data/house_rules_repository.dart';
import '../domain/models.dart';

/// Read-only tenant view of their house's rules, with a one-time
/// "Acknowledge" action (confirm-gated). Once acknowledged the button gives
/// way to `Acknowledged on <date>`.
class TenantHouseRulesScreen extends ConsumerWidget {
  const TenantHouseRulesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final rules = ref.watch(tenantHouseRulesProvider);
    final loaded = rules.valueOrNull;
    return Scaffold(
      appBar: AppTopBar(title: l10n.houseRulesTitle),
      // Offered only while there are rules still to acknowledge.
      bottomNavigationBar:
          loaded == null || loaded.rules.isEmpty || loaded.isAcknowledged
              ? null
              : const _AcknowledgeBar(),
      body: rules.when(
        loading: () => const SkeletonList(rows: 4),
        error: (e, _) => ErrorRetryView(
          error: e,
          onRetry: () => ref.invalidate(tenantHouseRulesProvider),
        ),
        data: (data) => data.rules.isEmpty
            ? RefreshableEmpty(
                onRefresh: () => ref.refresh(tenantHouseRulesProvider.future),
                child: EmptyStateView(
                  title: l10n.houseRulesTenantEmptyTitle,
                  message: l10n.houseRulesTenantEmptyBody,
                ),
              )
            : RefreshIndicator(
                onRefresh: () => ref.refresh(tenantHouseRulesProvider.future),
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.fromLTRB(
                    Insets.lg,
                    Insets.sm,
                    Insets.lg,
                    navBarInset(context),
                  ),
                  children: [
                    for (final (index, rule) in data.rules.indexed) ...[
                      _RuleCard(index: index, rule: rule),
                      Gaps.h12,
                    ],
                    if (data.isAcknowledged)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: StatusBadge(
                          label: l10n.houseRulesAcknowledgedOn(
                            formatDate(data.acknowledgedAt!),
                          ),
                          color: context.colors.success,
                        ),
                      ),
                  ],
                ),
              ),
      ),
    );
  }
}

class _RuleCard extends StatelessWidget {
  const _RuleCard({required this.index, required this.rule});

  final int index;
  final HouseRule rule;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return AppCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('${index + 1}', style: text.titleLarge),
          Gaps.w16,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(rule.title, style: text.titleMedium),
                Gaps.h4,
                Text(rule.body, style: text.bodyMedium),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The pinned one-time "Acknowledge" action (confirm-gated).
class _AcknowledgeBar extends ConsumerStatefulWidget {
  const _AcknowledgeBar();

  @override
  ConsumerState<_AcknowledgeBar> createState() => _AcknowledgeBarState();
}

class _AcknowledgeBarState extends ConsumerState<_AcknowledgeBar> {
  bool _busy = false;

  Future<void> _acknowledge() async {
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.houseRulesAcknowledgeConfirmTitle),
        content: Text(l10n.houseRulesAcknowledgeConfirmBody),
        actions: [
          AppButton(
            label: l10n.commonCancel,
            kind: AppButtonKind.plain,
            onPressed: () => Navigator.pop(ctx, false),
          ),
          AppButton(
            label: l10n.houseRulesAcknowledgeButton,
            onPressed: () => Navigator.pop(ctx, true),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref.read(houseRulesRepositoryProvider).acknowledge();
      ref.invalidate(tenantHouseRulesProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.houseRulesAcknowledgedSnackbar)),
        );
      }
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(apiErrorMessage(e))),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return BottomActions(
      note: l10n.houseRulesAcknowledgeCaption,
      children: [
        AppButton(
          label: l10n.houseRulesAcknowledgeButton,
          icon: Icons.check,
          large: true,
          busy: _busy,
          onPressed: _acknowledge,
        ),
      ],
    );
  }
}
