import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import '../api/api_client.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import 'app_illustrations.dart';

/// Full-area error state with retry (used inside tab bodies).
class ErrorRetryView extends StatelessWidget {
  const ErrorRetryView({
    super.key,
    required this.error,
    required this.onRetry,
    this.illustration = AppIllustrationKind.disconnected,
  });

  final Object error;
  final VoidCallback onRetry;
  final AppIllustrationKind illustration;

  @override
  Widget build(BuildContext context) {
    final largeText = MediaQuery.textScalerOf(context).scale(16) > 16 * 1.3;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(Insets.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppIllustration(illustration, size: largeText ? 88 : 120),
            Gaps.h16,
            Text(
              apiErrorMessage(error, context.l10n),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                    color: context.colors.textSecondary,
                  ),
            ),
            Gaps.h16,
            // Retry is the screen's one primary action here, so it gets the
            // filled treatment (MASTER.md button hierarchy).
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: Text(context.l10n.commonRetry),
            ),
          ],
        ),
      ),
    );
  }
}

/// Empty-state pattern: illustration + title + explanation + optional action.
///
/// By default the screen's [icon] floats inside the generic empty-box scene;
/// pass [illustration] to use one of the other scenes (e.g. search, all
/// caught up) instead.
class EmptyStateView extends StatelessWidget {
  const EmptyStateView({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.illustration,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final AppIllustrationKind? illustration;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Give the grown text the vertical room instead of the art at large
    // accessibility text sizes (the state sits in a fixed-height scrollable).
    final largeText = MediaQuery.textScalerOf(context).scale(16) > 16 * 1.3;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(Insets.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppIllustration(
              illustration ?? AppIllustrationKind.emptyBox,
              size: largeText ? 96 : 128,
              icon: illustration == null ? icon : null,
            ),
            Gaps.h16,
            Text(title, style: theme.textTheme.titleMedium),
            Gaps.h8,
            Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium!.copyWith(
                color: context.colors.textSecondary,
              ),
            ),
            if (actionLabel != null) ...[
              Gaps.h16,
              FilledButton(onPressed: onAction, child: Text(actionLabel!)),
            ],
          ],
        ),
      ),
    );
  }
}

/// Keeps pull-to-refresh working on empty screens (MASTER.md: pull-to-refresh
/// on all lists): a bare [EmptyStateView] outside a scrollable swallows the
/// drag gesture, so wrap it in an always-scrollable list under a
/// [RefreshIndicator].
class RefreshableEmpty extends StatelessWidget {
  const RefreshableEmpty({
    super.key,
    required this.onRefresh,
    required this.child,
  });

  final Future<void> Function() onRefresh;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: LayoutBuilder(
        builder: (context, constraints) => ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            SizedBox(height: constraints.maxHeight, child: child),
          ],
        ),
      ),
    );
  }
}

/// Section label above a group of rows.
class SectionHeader extends StatelessWidget {
  const SectionHeader({super.key, required this.title, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title.toUpperCase(),
              style: Theme.of(context).textTheme.labelSmall!.copyWith(
                    color: context.colors.textSecondary,
                    letterSpacing: 0.8,
                  ),
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}
