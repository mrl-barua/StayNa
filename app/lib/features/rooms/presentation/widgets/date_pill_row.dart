import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';

/// A date picker entry shaped like a form field: label above, the chosen
/// date in a surface pill with a calendar icon. Tapping opens the picker.
class DatePillRow extends StatelessWidget {
  const DatePillRow({
    super.key,
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: Insets.xs),
          child: Text(label, style: text.titleSmall),
        ),
        Gaps.h8,
        Semantics(
          button: true,
          label: label,
          child: Material(
            color: context.colors.surface,
            shape: const StadiumBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: Sizes.action),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Insets.xl),
                  child: Row(
                    children: [
                      Expanded(child: Text(value, style: text.bodyLarge)),
                      const Icon(
                        Icons.calendar_today_outlined,
                        size: IconSizes.md,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
