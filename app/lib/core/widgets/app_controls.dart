import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_theme.dart';

/// Circle icon button: 48, surface at rest. [badgeCount] shows the accent
/// unread dot. [tooltip] is also the screen-reader label.
class CircleButton extends StatelessWidget {
  const CircleButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.badgeCount = 0,
    this.color,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final int badgeCount;

  /// Fill; defaults to `surface`.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Badge(
      isLabelVisible: badgeCount > 0,
      backgroundColor: c.accent,
      textColor: c.onAccent,
      label: Text(badgeCount > 9 ? '9+' : '$badgeCount'),
      offset: const Offset(-2, 2),
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        icon: Icon(icon, size: IconSizes.md),
        style: IconButton.styleFrom(
          backgroundColor: color ?? c.surface,
          foregroundColor: c.textPrimary,
          fixedSize: const Size.square(Sizes.control),
          shape: const CircleBorder(),
        ),
      ),
    );
  }
}

/// Back (or close) circle. Pops when there is something to pop; a screen
/// opened cold by deep link falls back to `/splash`, which the router's auth
/// redirect turns into the signed-in role's home (or the login screen).
class BackCircle extends StatelessWidget {
  const BackCircle({
    super.key,
    this.close = false,
    this.fallback = '/splash',
  });

  /// Where to go when there is nothing to pop.
  final String fallback;

  /// Full-screen create and edit flows show a close mark instead of an arrow.
  final bool close;

  @override
  Widget build(BuildContext context) {
    final l10n = MaterialLocalizations.of(context);
    return CircleButton(
      icon: close ? Icons.close : Icons.chevron_left,
      tooltip: close ? l10n.closeButtonTooltip : l10n.backButtonTooltip,
      onPressed: () => context.canPop() ? context.pop() : context.go(fallback),
    );
  }
}

/// Screen header. Root tab screens: title left, one action right. Detail
/// screens: back circle, title, optional action. Create/edit flows: [close].
class AppTopBar extends StatelessWidget implements PreferredSizeWidget {
  const AppTopBar({
    super.key,
    required this.title,
    this.actions = const [],
    this.root = false,
    this.close = false,
    this.bottom,
    this.backFallback = '/splash',
  });

  /// Where the back circle goes when there is nothing to pop.
  final String backFallback;

  final String title;
  final List<Widget> actions;

  /// A tab's root screen: no back circle.
  final bool root;
  final bool close;
  final PreferredSizeWidget? bottom;

  static const double _height = 64;

  @override
  Size get preferredSize =>
      Size.fromHeight(_height + (bottom?.preferredSize.height ?? 0));

  @override
  Widget build(BuildContext context) {
    return AppBar(
      toolbarHeight: _height,
      automaticallyImplyLeading: false,
      titleSpacing: Insets.lg,
      title: Row(
        children: [
          if (!root) ...[
            BackCircle(close: close, fallback: backFallback),
            Gaps.w12,
          ],
          Expanded(
            child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        ],
      ),
      actions: [
        for (final action in actions) ...[action, Gaps.w8],
        Gaps.w8,
      ],
      bottom: bottom,
    );
  }
}

/// Segmented control: a sunk pill track, 48 tall, with a surface pill behind
/// the selected item.
class SegmentedControl<T> extends StatelessWidget {
  const SegmentedControl({
    super.key,
    required this.segments,
    required this.selected,
    required this.onChanged,
  });

  /// Value → label, in display order.
  final Map<T, String> segments;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final style = Theme.of(context).textTheme.labelMedium!;
    return Container(
      height: Sizes.control,
      padding: const EdgeInsets.all(Insets.xs),
      decoration: ShapeDecoration(color: c.sunk, shape: const StadiumBorder()),
      child: Row(
        children: [
          for (final entry in segments.entries)
            Expanded(
              child: Semantics(
                button: true,
                selected: entry.key == selected,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onChanged(entry.key),
                  child: AnimatedContainer(
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 180),
                    curve: Curves.easeOut,
                    alignment: Alignment.center,
                    padding:
                        const EdgeInsets.symmetric(horizontal: Insets.sm),
                    decoration: ShapeDecoration(
                      color: entry.key == selected
                          ? c.surface
                          : c.surface.withValues(alpha: 0),
                      shape: const StadiumBorder(),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        entry.value,
                        maxLines: 1,
                        style: style.copyWith(
                          color: entry.key == selected
                              ? c.textPrimary
                              : c.textSecondary,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Filter chips: 40-tall pills in a wrapping row, ink when active, surface
/// otherwise. [onColor] is the resting fill when the chips sit on a surface
/// card instead of the ground.
class FilterPills<T> extends StatelessWidget {
  const FilterPills({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
    this.restingColor,
  });

  /// Value → label, in display order.
  final Map<T, String> options;
  final T selected;
  final ValueChanged<T> onChanged;
  final Color? restingColor;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final style = Theme.of(context).textTheme.labelMedium!;
    return Wrap(
      spacing: Insets.sm,
      runSpacing: Insets.sm,
      children: [
        for (final entry in options.entries)
          Semantics(
            button: true,
            selected: entry.key == selected,
            child: Material(
              color: entry.key == selected
                  ? c.ink
                  : (restingColor ?? c.surface),
              shape: const StadiumBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => onChanged(entry.key),
                child: Container(
                  // 40 tall visually; the 44 tap floor comes from run spacing
                  // plus the pill itself on every platform we ship.
                  constraints: const BoxConstraints(
                    minHeight: Sizes.chip,
                    minWidth: Sizes.tap,
                  ),
                  padding:
                      const EdgeInsets.symmetric(horizontal: Insets.lg),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        entry.value,
                        style: style.copyWith(
                          color: entry.key == selected
                              ? c.onInk
                              : c.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// How an [AppButton] is filled.
enum AppButtonKind {
  /// Accent: the one primary action on a screen.
  primary,

  /// Ink: the second action.
  ink,

  /// Surface: everything else.
  plain,

  /// Overdue tint: opens a destructive flow.
  danger,

  /// Solid red: the final confirm of a destructive flow.
  dangerConfirm,
}

/// A pill button in one of the five fills. [large] is the 56-tall main
/// action; [busy] swaps the label for a spinner and disables the button.
class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.kind = AppButtonKind.primary,
    this.icon,
    this.large = false,
    this.busy = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final AppButtonKind kind;
  final IconData? icon;
  final bool large;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final size = large
        ? const ButtonStyle(
            minimumSize: WidgetStatePropertyAll(Size(64, Sizes.action)),
          )
        : const ButtonStyle();
    final child = busy
        // The spinner takes the button's own label colour, so it shows on
        // every fill.
        ? Builder(
            builder: (context) => SizedBox.square(
              dimension: IconSizes.md,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: DefaultTextStyle.of(context).style.color,
              ),
            ),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[Icon(icon, size: IconSizes.md), Gaps.w8],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          );
    final onTap = busy ? null : onPressed;
    if (kind == AppButtonKind.plain) {
      return OutlinedButton(onPressed: onTap, style: size, child: child);
    }
    final fill = switch (kind) {
      AppButtonKind.ink => AppButtonStyles.ink(context),
      AppButtonKind.danger => AppButtonStyles.dangerTint(context),
      AppButtonKind.dangerConfirm => AppButtonStyles.dangerFilled(context),
      _ => const ButtonStyle(),
    };
    return FilledButton(
      onPressed: onTap,
      style: fill.merge(size),
      child: child,
    );
  }
}

/// Pinned actions for full-screen create and edit flows and for detail
/// screens with a standing action: 56-tall buttons side by side, 28 above the
/// bottom. Use as `Scaffold.bottomNavigationBar`. [note] is the 13px line
/// under the buttons.
class BottomActions extends StatelessWidget {
  const BottomActions({super.key, required this.children, this.note});

  /// One or two [AppButton]s (pass `large: true`).
  final List<Widget> children;
  final String? note;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.md, Insets.lg, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                for (var i = 0; i < children.length; i++) ...[
                  if (i > 0) Gaps.w12,
                  Expanded(child: children[i]),
                ],
              ],
            ),
            if (note != null) ...[
              Gaps.h12,
              Text(
                note!,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
