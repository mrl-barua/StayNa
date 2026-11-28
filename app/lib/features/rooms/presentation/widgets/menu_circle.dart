import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';

/// Overflow menu as a 48 surface circle, matching `CircleButton` (which has
/// no menu variant). [items] maps each value to its label; the default
/// "Show menu" tooltip is the screen-reader label.
class MenuCircle extends StatelessWidget {
  const MenuCircle({super.key, required this.items, required this.onSelected});

  final Map<String, String> items;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return PopupMenuButton<String>(
      onSelected: onSelected,
      icon: const Icon(Icons.more_horiz, size: IconSizes.md),
      style: IconButton.styleFrom(
        backgroundColor: c.surface,
        foregroundColor: c.textPrimary,
        fixedSize: const Size.square(Sizes.control),
        shape: const CircleBorder(),
      ),
      itemBuilder: (_) => [
        for (final entry in items.entries)
          PopupMenuItem(value: entry.key, child: Text(entry.value)),
      ],
    );
  }
}
