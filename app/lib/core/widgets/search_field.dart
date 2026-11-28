import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import '../theme/app_spacing.dart';

/// Compact search field under an app bar for client-side list filtering.
/// Live-filters via [onChanged]; a clear button appears while text is present
/// (recorded deviation from the labels-above-fields form rule: search inputs
/// are self-describing via the leading icon + hint).
class SearchField extends StatelessWidget {
  const SearchField({
    super.key,
    required this.controller,
    required this.hint,
    required this.onChanged,
  });

  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      // Rebuilds on every text change so the clear button tracks emptiness
      // even when the text is set programmatically.
      child: ValueListenableBuilder<TextEditingValue>(
        valueListenable: controller,
        builder: (context, value, _) => TextField(
          controller: controller,
          onChanged: onChanged,
          textInputAction: TextInputAction.search,
          style: Theme.of(context).textTheme.bodyLarge,
          decoration: InputDecoration(
            hintText: hint,
            prefixIcon: const Padding(
              padding: EdgeInsets.only(left: Insets.sm),
              child: Icon(Icons.search, size: IconSizes.md),
            ),
            suffixIcon: value.text.isEmpty
                ? null
                : IconButton(
                    tooltip: context.l10n.commonClearSearch,
                    icon: const Icon(Icons.close, size: IconSizes.md),
                    onPressed: () {
                      controller.clear();
                      onChanged('');
                    },
                  ),
          ),
        ),
      ),
    );
  }
}
