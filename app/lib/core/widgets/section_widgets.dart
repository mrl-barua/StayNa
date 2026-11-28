import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import '../api/api_client.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

/// Muted one-liner under a [SectionHeader] when a section has nothing to show
/// (an inline empty state, lighter than a full EmptyStateView).
class SectionHint extends StatelessWidget {
  const SectionHint(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: Insets.cardPad,
        vertical: Insets.sm,
      ),
      child: Text(
        text,
        style: Theme.of(context)
            .textTheme
            .bodyMedium!
            .copyWith(color: context.colors.textSecondary),
      ),
    );
  }
}

/// Inline error for a nested async section (guests, bills, statement): the
/// message plus a Try-again, so a transient failure recovers without a
/// full-screen refresh.
class SectionError extends StatelessWidget {
  const SectionError({super.key, required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        Insets.cardPad,
        Insets.sm,
        Insets.lg,
        Insets.sm,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              apiErrorMessage(error, context.l10n),
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium!
                  .copyWith(color: colors.textSecondary),
            ),
          ),
          const SizedBox(width: 8),
          TextButton(onPressed: onRetry, child: Text(context.l10n.commonRetry)),
        ],
      ),
    );
  }
}

/// Key-value row inside a card. Two arrangements:
///
/// - default: muted label left, value right-aligned at 16/600 (short facts —
///   amounts, dates). [tabular] marks a standalone amount: it is set in the
///   display face, whose figures are tabular.
/// - [labelWidth] set: fixed label column with a wrapping start-aligned value
///   (long values — notes, references).
///
/// Rows are separated by space, never by lines.
class DetailRow extends StatelessWidget {
  const DetailRow({
    super.key,
    required this.label,
    required this.value,
    this.tabular = false,
    this.labelWidth,
  });

  final String label;
  final String value;
  final bool tabular;
  final double? labelWidth;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final labelStyle =
        theme.textTheme.bodyLarge!.copyWith(color: context.colors.textSecondary);

    if (labelWidth != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: Insets.cardPad,
          vertical: Insets.sm,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: labelWidth,
              child: Text(label, style: labelStyle),
            ),
            Expanded(child: Text(value, style: theme.textTheme.bodyLarge)),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: Insets.cardPad,
        vertical: Insets.md,
      ),
      child: Row(
        children: [
          Expanded(child: Text(label, style: labelStyle)),
          Gaps.w12,
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: tabular
                  ? theme.textTheme.titleLarge!.copyWith(
                      fontSize: theme.textTheme.labelLarge!.fontSize,
                    )
                  : theme.textTheme.labelLarge,
            ),
          ),
        ],
      ),
    );
  }
}
