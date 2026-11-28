import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

/// Bottom padding for scrollables: the shell uses `extendBody`, so the bar's
/// height arrives as ambient bottom padding; this adds a 16 gap so the last
/// card clears the floating tab bar (about 100 in a shell, safe area + 16
/// elsewhere). Don't consume it with a bottom `SafeArea`.
double navBarInset(BuildContext context) =>
    MediaQuery.paddingOf(context).bottom + Insets.lg;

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

/// The current screen's add action, shown as a circle beside the bar.
class PillNavAction {
  const PillNavAction({
    required this.label,
    required this.onPressed,
    this.icon = Icons.add,
    this.targetKey,
  });

  /// Key placed on the circle, so an onboarding tour can point at it.
  final Key? targetKey;

  /// Tooltip and screen-reader label ("Add expense").
  final String label;
  final VoidCallback onPressed;
  final IconData icon;
}

/// Floating tab bar: an ink pill 20 above the bottom safe area, 60 tall. The
/// selected tab is a white pill with an accent icon and its label; the rest
/// are icon-only with tooltips and semantic labels. [action], when present,
/// is a separate ink circle beside the bar. This is the only element in the
/// app with a shadow. Floats over content — the shell Scaffold must set
/// `extendBody: true`.
class PillNavBar extends StatelessWidget {
  const PillNavBar({
    super.key,
    required this.selectedIndex,
    required this.onSelect,
    required this.items,
    this.action,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelect;
  final List<PillNavItem> items;
  final PillNavAction? action;

  static const double _height = 60;
  static const double _slotMin = Sizes.tap; // touch-target floor per tab
  static const double _maxBarWidth = 480; // tablet cap, centered
  // Expand (ease-out, fast early) overlaps collapse (ease-in, slow early), so
  // the two morphing pills transiently sum to ~105% of one pill's extra
  // width; reserve that overshoot or the row overflows mid-animation.
  static const double _morphSlack = 8;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    // 0 14 24 -10 rgba(17,17,20,0.5)
    const shadow = [
      BoxShadow(
        color: Color(0x80111114),
        offset: Offset(0, 14),
        blurRadius: 24,
        spreadRadius: -10,
      ),
    ];
    final action = this.action;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, 20),
        child: Center(
          // Scaffold hands the bottomNavigationBar slot bounded loose
          // constraints; without heightFactor Center would fill the screen.
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _maxBarWidth),
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.3,
              child: Row(
                children: [
                  Expanded(
                    child: Container(
                      height: _height,
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      decoration: ShapeDecoration(
                        color: colors.ink,
                        shape: const StadiumBorder(),
                        shadows: shadow,
                      ),
                      child: Material(
                        type: MaterialType.transparency,
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            // The pill takes whatever the fixed slots of the
                            // other tabs leave over; its label shrinks to fit.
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
                  if (action != null) ...[
                    Gaps.w8,
                    Semantics(
                      key: action.targetKey,
                      container: true,
                      button: true,
                      label: action.label,
                      child: Tooltip(
                        message: action.label,
                        excludeFromSemantics: true,
                        child: Container(
                          width: _height,
                          height: _height,
                          decoration: ShapeDecoration(
                            color: colors.ink,
                            shape: const CircleBorder(),
                            shadows: shadow,
                          ),
                          child: Material(
                            type: MaterialType.transparency,
                            child: InkWell(
                              customBorder: const CircleBorder(),
                              onTap: action.onPressed,
                              child: ExcludeSemantics(
                                child: Icon(action.icon, color: colors.onInk),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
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
    // The active pill stays white with dark text in both themes.
    final pillColor = colors.navActive;
    final labelStyle = Theme.of(context)
        .textTheme
        .labelMedium!
        .copyWith(color: colors.onNavActive);
    final labelMax = math.max(0.0, widget.maxWidth - (14 * 2 + 24 + 8));
    // Too narrow for a readable label (small phone + action circle): the
    // pill stays icon-only; tooltip and semantics still name the tab.
    final showLabel = labelMax >= 36;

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
          // No press overlay: the pill morph itself is the tap feedback.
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
                      height: Sizes.control,
                      padding: EdgeInsets.symmetric(
                        // 10 centers a 24dp icon in the 44dp slot; 14 is the
                        // pill's horizontal padding.
                        horizontal: lerpDouble(10, showLabel ? 14 : 12, t)!,
                      ),
                      decoration: ShapeDecoration(
                        color: pillColor.withValues(alpha: t),
                        shape: const StadiumBorder(),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Badge(
                            isLabelVisible: badge > 0,
                            backgroundColor: colors.accent,
                            textColor: colors.onAccent,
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
                                colors.onInk,
                                colors.navActiveIcon,
                                t,
                              ),
                            ),
                          ),
                          if (showLabel)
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
