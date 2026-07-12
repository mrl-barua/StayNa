import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/widgets/async_states.dart';
import '../../../core/widgets/error_banner.dart';
import '../../../core/widgets/labeled_text_field.dart';
import '../../../core/widgets/pill_nav_bar.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../l10n/l10n.dart';
import '../application/subscription_providers.dart';
import '../data/subscription_repository.dart';
import '../domain/models.dart';

/// Full-screen creation flow, mirroring [RequestUpgradeScreen]: pick a lower
/// tier + optional note, then POST the downgrade request. The admin handles
/// it offline (refund/proration is never automated in-app).
///
/// [subscription] is passed in for the fast path (a tap from the dashboard's
/// manage-plan sheet); when null it is fetched from [subscriptionProvider] so
/// the screen still works on a cold deep-link.
class RequestDowngradeScreen extends ConsumerWidget {
  const RequestDowngradeScreen({super.key, this.subscription});

  final Subscription? subscription;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final passed = subscription;
    if (passed != null) {
      return _RequestDowngradeForm(
        currentTier: passed.tier,
        options: passed.downgradeOptions,
      );
    }
    // Cold start with no object in hand — fetch the current subscription.
    final async = ref.watch(subscriptionProvider);
    return async.when(
      loading: () => const Scaffold(
        body: SafeArea(child: SkeletonList()),
      ),
      error: (error, _) => Scaffold(
        appBar: AppBar(title: Text(context.l10n.subscriptionRequestDowngradeTitle)),
        body: ErrorRetryView(
          error: error,
          onRetry: () => ref.invalidate(subscriptionProvider),
        ),
      ),
      data: (data) => _RequestDowngradeForm(
        currentTier: data.tier,
        options: data.downgradeOptions,
      ),
    );
  }
}

/// The pick-a-tier form. Split out so [RequestDowngradeScreen] can resolve
/// the subscription (passed or fetched) before building it.
class _RequestDowngradeForm extends ConsumerStatefulWidget {
  const _RequestDowngradeForm({
    required this.currentTier,
    required this.options,
  });

  final Tier currentTier;
  final List<Tier> options;

  @override
  ConsumerState<_RequestDowngradeForm> createState() =>
      _RequestDowngradeFormState();
}

class _RequestDowngradeFormState extends ConsumerState<_RequestDowngradeForm> {
  // Pre-select the nearest lower tier; null when there are no downgrade
  // options (already on Free) — build() guards that case so .last is never
  // read on [].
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
      await ref.read(subscriptionRepositoryProvider).requestDowngrade(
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
            content: Text(l10n.subscriptionDowngradeRequestSentSnack),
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
    if (widget.options.isEmpty) {
      // Already on Free — the lowest tier, so there's nothing to downgrade to.
      return Scaffold(
        appBar: AppBar(title: Text(l10n.subscriptionRequestDowngradeTitle)),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l10n.subscriptionAlreadyLowestBody(
                      widget.currentTier.label(l10n)),
                  textAlign: TextAlign.center,
                  style: Theme.of(context)
                      .textTheme
                      .bodyLarge!
                      .copyWith(color: colors.textSecondary),
                ),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: () => context.pop(),
                  child: Text(l10n.commonClose),
                ),
              ],
            ),
          ),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(title: Text(l10n.subscriptionRequestDowngradeTitle)),
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(24, 24, 24, 24 + navBarInset(context)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.subscriptionPickLowerTierBody(
                    widget.currentTier.label(l10n)),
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
                label: l10n.subscriptionNoteLabel,
                controller: _note,
                hint: l10n.subscriptionDowngradeNoteHint,
                maxLines: 3,
                textCapitalization: TextCapitalization.sentences,
              ),
              if (_error != null) ...[
                const SizedBox(height: 16),
                ErrorBanner(message: _error!),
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
                    : Text(l10n.subscriptionRequestTierButton(
                        _selected!.label(l10n))),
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
    final l10n = context.l10n;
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
                          tier.label(l10n),
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          tier.priceLabel(l10n),
                          style: Theme.of(context)
                              .textTheme
                              .bodyMedium!
                              .copyWith(color: colors.textSecondary),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      tier.allowanceLabel(l10n),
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
