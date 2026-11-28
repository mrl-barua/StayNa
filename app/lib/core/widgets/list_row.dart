import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

/// Initials in an ink circle; butter initials mark the signed-in user.
/// Sizes: 44 (rows) or 72 (profile header).
class AppAvatar extends StatelessWidget {
  const AppAvatar({
    super.key,
    required this.name,
    this.size = Sizes.avatar,
    this.self = false,
  });

  final String name;
  final double size;
  final bool self;

  /// "Paolo Ramos" → "PR"; a single word gives one letter; blank gives "?".
  static String initialsOf(String name) {
    final parts =
        name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    final first = parts.first.characters.first;
    final last = parts.length > 1 ? parts.last.characters.first : '';
    return (first + last).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final text = Theme.of(context).textTheme;
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: ShapeDecoration(color: c.ink, shape: const CircleBorder()),
        child: Text(
          initialsOf(name),
          textScaler: TextScaler.noScaling,
          style: (size > Sizes.avatar ? text.titleLarge : text.labelMedium)!
              .copyWith(color: self ? c.butter : c.onInk),
        ),
      ),
    );
  }
}

/// List row: title 16/600, subtitle 13 muted, optional trailing amount or
/// chip. A row starts with an avatar or with nothing — never an icon in a
/// tinted square. Rows are separated by space, not lines; put them in an
/// [AppCard] with zero vertical padding of its own.
class ListRow extends StatelessWidget {
  const ListRow({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.onTap,
    this.chevron = false,
    this.padding = const EdgeInsets.symmetric(
      horizontal: Insets.cardPad,
      vertical: Insets.md,
    ),
  });

  final String title;
  final String? subtitle;

  /// An [AppAvatar], or nothing.
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;

  /// Trailing chevron for rows that navigate.
  final bool chevron;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: Sizes.action),
        child: Padding(
          padding: padding,
          child: Row(
            children: [
              if (leading != null) ...[leading!, Gaps.w12],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(title, style: text.titleMedium),
                    if (subtitle != null)
                      Text(subtitle!, style: text.bodySmall),
                  ],
                ),
              ),
              if (trailing != null) ...[Gaps.w12, trailing!],
              if (chevron) ...[
                Gaps.w8,
                Icon(
                  Icons.chevron_right,
                  size: IconSizes.md,
                  color: context.colors.textPrimary,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// A money amount in the display face with tabular figures, for the trailing
/// slot of a [ListRow].
class AmountText extends StatelessWidget {
  const AmountText(this.amount, {super.key, this.color});

  final String amount;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Text(
      amount,
      maxLines: 1,
      style: Theme.of(context).textTheme.titleLarge!.copyWith(color: color),
    );
  }
}
