import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import '../api/api_client.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

/// Shared layout of the empty and error states: a display-size title, one
/// sentence, at most one button. Left-aligned on the ground, like a card's
/// content without the card.
class _StateBody extends StatelessWidget {
  const _StateBody({
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(Insets.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: text.displaySmall),
            Gaps.h12,
            Text(
              message,
              style: text.bodyLarge!
                  .copyWith(color: context.colors.textSecondary),
            ),
            if (actionLabel != null) ...[
              Gaps.h24,
              FilledButton(onPressed: onAction, child: Text(actionLabel!)),
            ],
          ],
        ),
      ),
    );
  }
}

/// Full-area error state with retry (used inside tab bodies).
class ErrorRetryView extends StatelessWidget {
  const ErrorRetryView({super.key, required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return _StateBody(
      title: l10n.commonErrorTitle,
      message: apiErrorMessage(error, l10n),
      actionLabel: l10n.commonRetry,
      onAction: onRetry,
    );
  }
}

/// Empty state: a display-size title, one sentence, at most one button.
class EmptyStateView extends StatelessWidget {
  const EmptyStateView({
    super.key,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => _StateBody(
        title: title,
        message: message,
        actionLabel: actionLabel,
        onAction: onAction,
      );
}

/// Keeps pull-to-refresh working on empty screens: a bare [EmptyStateView] outside a scrollable swallows the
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

/// Section title above a group of cards: the display face at title size,
/// sentence case, with an optional trailing action.
class SectionHeader extends StatelessWidget {
  const SectionHeader({super.key, required this.title, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        Insets.cardPad,
        Insets.xl,
        Insets.lg,
        Insets.md,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(title, style: Theme.of(context).textTheme.titleLarge),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}
