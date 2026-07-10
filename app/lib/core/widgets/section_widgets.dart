import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import '../api/api_client.dart';
import '../theme/app_colors.dart';

/// Muted one-liner under a [SectionHeader] when a section has nothing to show
/// (an inline empty state, lighter than a full EmptyStateView).
class SectionHint extends StatelessWidget {
  const SectionHint(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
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
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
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

/// Flat key-value row, IG settings-list style. Two arrangements:
///
/// - default: label left, value right-aligned, hairline divider under the row
///   (short facts — amounts, dates). [tabular] aligns digits.
/// - [labelWidth] set: fixed label column with a wrapping start-aligned value
///   and no divider (long values — notes, references).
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
        theme.textTheme.bodyMedium!.copyWith(color: context.colors.textSecondary);

    if (labelWidth != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: labelWidth,
              child: Text(label, style: labelStyle),
            ),
            Expanded(child: Text(value, style: theme.textTheme.bodyMedium)),
          ],
        ),
      );
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              Expanded(child: Text(label, style: labelStyle)),
              Text(
                value,
                style: theme.textTheme.labelMedium!.copyWith(
                  fontFeatures: tabular
                      ? const [FontFeature.tabularFigures()]
                      : null,
                ),
              ),
            ],
          ),
        ),
        Divider(height: 0.5, indent: 16, color: context.colors.divider),
      ],
    );
  }
}
