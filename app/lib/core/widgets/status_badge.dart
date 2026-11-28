import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

/// Status chip: a pill at 13/600 whose word carries the meaning; the colour
/// pair only backs it up.
///
/// [color] is one of the status foreground tokens (`success`, `warning`,
/// `danger`, `info`, `accent`); anything else renders as the neutral chip.
class StatusBadge extends StatelessWidget {
  const StatusBadge({super.key, required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (fg, bg) = color == c.success
        ? (c.success, c.paidBg)
        : color == c.warning
            ? (c.warning, c.partialBg)
            : color == c.danger
                ? (c.danger, c.overdueBg)
                : color == c.info || color == c.accent
                    ? (c.info, c.infoBg)
                    : (c.neutral, c.neutralBg);
    return Container(
      padding:
          const EdgeInsets.symmetric(horizontal: Insets.md, vertical: 6),
      decoration: ShapeDecoration(color: bg, shape: const StadiumBorder()),
      child: Text(
        label,
        maxLines: 1,
        style: Theme.of(context).textTheme.labelSmall!.copyWith(color: fg),
      ),
    );
  }
}
