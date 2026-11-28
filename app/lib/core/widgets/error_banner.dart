import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

/// Inline form error banner: color + icon + text (never color alone), tinted.
/// Shown between a form's fields and its submit button for API failures that
/// belong to the whole form rather than a single field (login-screen pattern).
class ErrorBanner extends StatelessWidget {
  const ErrorBanner({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: Insets.lg,
        vertical: Insets.md,
      ),
      decoration: BoxDecoration(
        color: colors.overdueBg,
        borderRadius: AppRadius.controlAll,
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline, size: 20, color: colors.danger),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium!
                  .copyWith(color: colors.danger),
            ),
          ),
        ],
      ),
    );
  }
}
