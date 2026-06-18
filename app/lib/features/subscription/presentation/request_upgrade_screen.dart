import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/widgets/async_states.dart';
import '../../../core/widgets/labeled_text_field.dart';
import '../../../core/widgets/pill_nav_bar.dart';
import '../../../core/widgets/skeleton.dart';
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
        appBar: AppBar(title: const Text('Request upgrade')),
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
        Haptics.success();
        context.pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Upgrade request sent. We\'ll be in touch to arrange payment.',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        Haptics.warning();
        setState(() {
          _submitting = false;
          _error = apiErrorMessage(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    if (widget.options.isEmpty) {
      // Already on the highest tier (e.g. Pro over-cap): nothing to request.
      return Scaffold(
        appBar: AppBar(title: const Text('Request upgrade')),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  "You're already on the ${widget.currentTier.label} plan — the "
                  "highest tier, so there's nothing to upgrade to.",
                  textAlign: TextAlign.center,
                  style: Theme.of(context)
                      .textTheme
                      .bodyLarge!
                      .copyWith(color: colors.textSecondary),
                ),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: () => context.pop(),
                  child: const Text('Close'),
                ),
              ],
            ),
          ),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Request upgrade')),
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(24, 24, 24, 24 + navBarInset(context)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                "You're currently on the ${widget.currentTier.label} plan. "
                'Pick a higher tier — an admin will confirm and arrange '
                'payment with you.',
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium!
                    .copyWith(color: colors.textSecondary),
              ),
              const SizedBox(height: 24),
              for (final tier in widget.options)
                _TierOption(
                  tier: tier,
                  selected: _selected == tier,
                  onTap: () => setState(() => _selected = tier),
                ),
              const SizedBox(height: 24),
              LabeledTextField(
                label: 'Note (optional)',
                controller: _note,
                hint: 'e.g. Expanding to a second house next month.',
                maxLines: 3,
                textCapitalization: TextCapitalization.sentences,
              ),
              if (_error != null) ...[
                const SizedBox(height: 16),
                Text(
                  _error!,
                  style: Theme.of(context)
                      .textTheme
                      .bodyMedium!
                      .copyWith(color: colors.danger),
                ),
              ],
              const SizedBox(height: 24),
              FilledButton(
                onPressed: _submitting ? null : _submit,
                child: _submitting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white),
                      )
                    : Text('Request ${_selected!.label}'),
              ),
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
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? colors.accent : colors.divider,
              width: selected ? 2 : 1,
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          tier.label,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          tier.priceLabel,
                          style: Theme.of(context)
                              .textTheme
                              .bodyMedium!
                              .copyWith(color: colors.textSecondary),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      tier.allowanceLabel,
                      style: Theme.of(context)
                          .textTheme
                          .bodyMedium!
                          .copyWith(color: colors.textSecondary),
                    ),
                  ],
                ),
              ),
              Icon(
                selected
                    ? Icons.radio_button_checked
                    : Icons.radio_button_unchecked,
                color: selected ? colors.accent : colors.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
