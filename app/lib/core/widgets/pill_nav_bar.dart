import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Ambient bottom inset for scrollables under the floating nav bar
/// (MASTER.md `fixed-element-offset`): the shell uses `extendBody`, so
/// scrollables with an explicit `padding:` must add this so their last row
/// ends above the bar instead of hidden behind it. Don't consume it with a
/// bottom `SafeArea`.
double navBarInset(BuildContext context) =>
    MediaQuery.paddingOf(context).bottom;

/// One destination in a [PillNavBar].
class PillNavItem {
  const PillNavItem({
    required this.label,
    required this.icon,
    required this.selectedIcon,
    this.badgeCount,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;

  /// Unread indicator (danger bubble, capped at 9+). Null or 0 hides it.
  final int? badgeCount;
}

/// Floating "expanding pill" bottom navigation (MASTER.md navigation rules):
/// the selected tab morphs into an accent-tinted pill showing filled icon +
/// label; the rest are icon-only with tooltips and semantic labels. Floats
/// over content — the shell Scaffold must set `extendBody: true`.
class PillNavBar extends StatelessWidget {
  const PillNavBar({
    super.key,
    required this.selectedIndex,
    required this.onSelect,
    required this.items,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelect;
  final List<PillNavItem> items;

  static const double _height = 64;
  static const double _slotMin = 48; // touch-target floor per inactive tab
  static const double _maxBarWidth = 480; // tablet cap, centered
  // Expand (ease-out, fast early) overlaps collapse (ease-in, slow early), so
  // the two morphing pills transiently sum to ~105% of one pill's extra
  // width; reserve that overshoot or the row overflows mid-animation.
  static const double _morphSlack = 8;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Center(
          // Scaffold hands the bottomNavigationBar slot bounded loose
          // constraints; without heightFactor Center would fill the screen.
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _maxBarWidth),
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.3,
              child: Material(
                color: colors.surface,
                shape: StadiumBorder(
                  side: BorderSide(color: colors.divider, width: 0.5),
                ),
                clipBehavior: Clip.antiAlias,
                child: SizedBox(
                  height: _height,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        // The pill may take whatever the fixed 48dp slots of
                        // the other tabs leave over; its label shrinks to fit.
                        final pillMax = math.max(
                          _slotMin,
                          constraints.maxWidth -
                              _slotMin * (items.length - 1) -
                              _morphSlack,
                        );
                        return Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            for (var i = 0; i < items.length; i++)
                              _PillNavButton(
                                item: items[i],
                                selected: i == selectedIndex,
                                maxWidth: pillMax,
                                onTap: () => onSelect(i),
                              ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PillNavButton extends StatefulWidget {
  const _PillNavButton({
    required this.item,
    required this.selected,
    required this.maxWidth,
    required this.onTap,
  });

  final PillNavItem item;
  final bool selected;
  final double maxWidth;
  final VoidCallback onTap;

  @override
  State<_PillNavButton> createState() => _PillNavButtonState();
}

class _PillNavButtonState extends State<_PillNavButton>
    with SingleTickerProviderStateMixin {
  // MASTER.md motion: 250ms ease-out enter, exit ≈70% of enter, ease-in.
  static const _expand = Duration(milliseconds: 250);
  static const _collapse = Duration(milliseconds: 175);

  late final AnimationController _controller;
  late final CurvedAnimation _morph;
  late final CurvedAnimation _labelFade;
  bool _reduceMotion = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: _expand,
      reverseDuration: _collapse,
      value: widget.selected ? 1 : 0, // first frame renders settled
    );
    _morph = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeIn,
    );
    // Label appears only in the back half of the expansion (and is gone
    // early in the collapse) so text never renders visibly squeezed.
    _labelFade = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.4, 1),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
  }

  @override
  void didUpdateWidget(_PillNavButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selected != widget.selected) {
      if (_reduceMotion) {
        _controller.value = widget.selected ? 1 : 0;
      } else if (widget.selected) {
        _controller.forward();
      } else {
        _controller.reverse();
      }
    }
  }

  @override
  void dispose() {
    _morph.dispose();
    _labelFade.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final item = widget.item;
    final badge = item.badgeCount ?? 0;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tint = colors.accent.withValues(alpha: isDark ? 0.20 : 0.12);
    final labelStyle = Theme.of(context)
        .textTheme
        .labelMedium!
        .copyWith(color: colors.accent);
    final labelMax = math.max(0.0, widget.maxWidth - (16 * 2 + 24 + 8));

    return Semantics(
      container: true,
      button: true,
      selected: widget.selected,
      label: badge > 0 ? '${item.label}, $badge new' : item.label,
      child: Tooltip(
        message: item.label,
        excludeFromSemantics: true,
        child: InkWell(
          onTap: widget.onTap,
          customBorder: const StadiumBorder(),
          // No press overlay: the pill morph itself is the tap feedback
          // (IG-style; user request 2026-06-13).
          splashFactory: NoSplash.splashFactory,
          highlightColor: Colors.transparent,
          hoverColor: Colors.transparent,
          child: ExcludeSemantics(
            child: SizedBox(
              height: PillNavBar._height,
              child: Center(
                child: AnimatedBuilder(
                  animation: _controller,
                  builder: (context, _) {
                    final t = _morph.value;
                    return Container(
                      height: 40,
                      padding: EdgeInsets.symmetric(
                        // 12 centers a 24dp icon in the 48dp slot; 16 is the
                        // pill's horizontal padding.
                        horizontal: lerpDouble(12, 16, t)!,
                      ),
                      decoration: ShapeDecoration(
                        color: tint.withValues(alpha: tint.a * t),
                        shape: const StadiumBorder(),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Badge(
                            isLabelVisible: badge > 0,
                            backgroundColor: colors.danger,
                            textColor: colors.surface,
                            textStyle: Theme.of(context)
                                .textTheme
                                .labelSmall!
                                .copyWith(height: 1),
                            label: Text(badge > 9 ? '9+' : '$badge'),
                            child: Icon(
                              _controller.value >= 0.5
                                  ? item.selectedIcon
                                  : item.icon,
                              size: 24,
                              color: Color.lerp(
                                colors.textSecondary,
                                colors.accent,
                                t,
                              ),
                            ),
                          ),
                          ClipRect(
                            child: Align(
                              alignment: Alignment.centerLeft,
                              widthFactor: t,
                              child: Opacity(
                                opacity: _labelFade.value,
                                child: Padding(
                                  padding: const EdgeInsets.only(left: 8),
                                  child: ConstrainedBox(
                                    constraints:
                                        BoxConstraints(maxWidth: labelMax),
                                    child: FittedBox(
                                      // Long labels shrink instead of
                                      // truncating (MASTER.md dynamic-type).
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        item.label,
                                        maxLines: 1,
                                        softWrap: false,
                                        style: labelStyle,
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
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
