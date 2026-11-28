import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_controls.dart';
import '../../../core/widgets/async_states.dart';
import '../../../core/widgets/error_banner.dart';
import '../../../core/widgets/labeled_text_field.dart';
import '../../../core/widgets/pill_nav_bar.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../l10n/l10n.dart';
import '../application/subscription_providers.dart';
import '../data/subscription_repository.dart';
import '../domain/models.dart';

/// Full-screen creation flow (DESIGN.md): pick a higher tier + optional note,
/// then POST the upgrade request. The admin fulfils it offline.
///
/// [subscription] is passed in for the fast path (a tap from the dashboard);
/// when null — e.g. a cold deep-link tap that started the app — it is fetched
/// from [subscriptionProvider] so the screen still works.
class RequestUpgradeScreen extends ConsumerWidget {
  const RequestUpgradeScreen({super.key, this.subscription});

  final Subscription? subscription;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final passed = subscription;
    if (passed != null) {
      return _RequestUpgradeForm(
        currentTier: passed.tier,
        options: passed.upgradeOptions,
      );
    }
    // Cold start with no object in hand — fetch the current subscription.
    final async = ref.watch(subscriptionProvider);
    return async.when(
      loading: () => const Scaffold(
        body: SafeArea(child: SkeletonList()),
      ),
      error: (error, _) => Scaffold(
        appBar: AppTopBar(title: context.l10n.subscriptionRequestUpgradeAction, close: true),
        body: ErrorRetryView(
          error: error,
          onRetry: () => ref.invalidate(subscriptionProvider),
        ),
      ),
      data: (data) => _RequestUpgradeForm(
        currentTier: data.tier,
        options: data.upgradeOptions,
      ),
    );
  }
}

/// The pick-a-tier form. Split out so [RequestUpgradeScreen] can resolve the
/// subscription (passed or fetched) before building it.
class _RequestUpgradeForm extends ConsumerStatefulWidget {
  const _RequestUpgradeForm({
    required this.currentTier,
    required this.options,
  });

  final Tier currentTier;
  final List<Tier> options;

  @override
  ConsumerState<_RequestUpgradeForm> createState() =>
      _RequestUpgradeFormState();
}

class _RequestUpgradeFormState extends ConsumerState<_RequestUpgradeForm> {
  // Pre-select the top option; null when there are no upgrade options (already on
  // the highest tier) — build() guards that case so .last is never read on [].
  late Tier? _selected = widget.options.isEmpty ? null : widget.options.last;
  final _note = TextEditingController();
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await ref.read(subscriptionRepositoryProvider).requestUpgrade(
            requestedTier: _selected!,
            note: _note.text.trim(),
          );
      ref.invalidate(subscriptionProvider);
      if (mounted) {
        final l10n = context.l10n;
        Haptics.success();
        context.pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n.subscriptionUpgradeRequestSentSnack),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        Haptics.warning();
        setState(() {
          _submitting = false;
          _error = apiErrorMessage(e, context.l10n);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final text = Theme.of(context).textTheme;
    if (widget.options.isEmpty) {
      // Nothing to request on this side of the current tier.
      return Scaffold(
        appBar: AppTopBar(title: l10n.subscriptionRequestUpgradeAction, close: true),
        bottomNavigationBar: BottomActions(
          children: [
            AppButton(
              kind: AppButtonKind.ink,
              label: l10n.commonClose,
              large: true,
              onPressed: () => context.pop(),
            ),
          ],
        ),
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(Insets.xl),
              child: Text(
                l10n.subscriptionAlreadyHighestBody(widget.currentTier.label(l10n)),
                textAlign: TextAlign.center,
                style: text.bodyLarge!.copyWith(color: colors.textSecondary),
              ),
            ),
          ),
        ),
      );
    }
    return Scaffold(
      appBar: AppTopBar(title: l10n.subscriptionRequestUpgradeAction, close: true),
      bottomNavigationBar: BottomActions(
        children: [
          AppButton(
            label: l10n.subscriptionRequestTierButton(_selected!.label(l10n)),
            large: true,
            busy: _submitting,
            onPressed: _submit,
          ),
        ],
      ),
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            Insets.lg,
            Insets.sm,
            Insets.lg,
            navBarInset(context),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.subscriptionPickHigherTierBody(widget.currentTier.label(l10n)),
                style: text.bodyLarge!.copyWith(color: colors.textSecondary),
              ),
              Gaps.h16,
              for (final tier in widget.options)
                _TierOption(
                  tier: tier,
                  selected: _selected == tier,
                  onTap: () => setState(() => _selected = tier),
                ),
              Gaps.h12,
              LabeledTextField(
                label: l10n.subscriptionNoteLabel,
                controller: _note,
                hint: l10n.subscriptionUpgradeNoteHint,
                maxLines: 3,
                textCapitalization: TextCapitalization.sentences,
              ),
              if (_error != null) ...[
                Gaps.h16,
                ErrorBanner(message: _error!),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _TierOption extends StatelessWidget {
  const _TierOption({
    required this.tier,
    required this.selected,
    required this.onTap,
  });

  final Tier tier;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final text = Theme.of(context).textTheme;
    // The selected option is the ink card; the word and the fill both say so.
    final fg = selected ? colors.onInk : colors.textPrimary;
    return Padding(
      padding: const EdgeInsets.only(bottom: Insets.md),
      child: Semantics(
        button: true,
        selected: selected,
        child: AppCard(
          color: selected ? colors.ink : null,
          onTap: onTap,
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tier.label(l10n),
                      style: text.titleLarge!.copyWith(color: fg),
                    ),
                    Gaps.h4,
                    Text(
                      tier.allowanceLabel(l10n),
                      style: text.bodySmall!.copyWith(
                        color: selected ? colors.onInk : null,
                      ),
                    ),
                  ],
                ),
              ),
              Gaps.w12,
              Text(
                tier.priceLabel(l10n),
                style: text.labelMedium!.copyWith(color: fg),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
