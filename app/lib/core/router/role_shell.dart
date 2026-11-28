import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/notifications/application/notifications_providers.dart';
import '../../l10n/l10n.dart';
import '../widgets/pill_nav_bar.dart';

class ShellTab {
  const ShellTab({
    required this.label,
    required this.icon,
    required this.selectedIcon,
    this.showsUnreadBadge = false,
  });

  /// Resolves the localized tab label (a constant tear-off like
  /// `_homeLabel` where `String _homeLabel(AppLocalizations l10n) =>
  /// l10n.tabHome;`), so tab lists stay `const` while the copy comes from the
  /// ARB at build time.
  final String Function(AppLocalizations l10n) label;
  final IconData icon;
  final IconData selectedIcon;

  /// Whether this tab carries the unread-notifications badge — a stable flag
  /// on the definition rather than a fragile `label == 'Alerts'` string match.
  final bool showsUnreadBadge;
}

/// Add actions declared by the screens currently alive under the shell.
/// Branch stacks stay mounted while another tab is showing, and screens are
/// opened with both `go` and `push`, so the shell does not go by location: it
/// shows the action of the screen that is on top of the active branch.
final _shellActions = ValueNotifier<List<_ShellAddActionState>>(const []);

/// Declares the screen's add action. The shell shows it as the circle beside
/// the tab bar while this screen is the one on top — this replaces a floating
/// action button, so nothing hides behind the bar. A null [onPressed] (a
/// locked house, a full room) shows no circle.
class ShellAddAction extends StatefulWidget {
  const ShellAddAction({
    super.key,
    required this.label,
    required this.onPressed,
    required this.child,
    this.icon = Icons.add,
    this.targetKey,
  });

  /// Key placed on the circle, so an onboarding tour can point at it.
  final Key? targetKey;

  /// Tooltip and screen-reader label, e.g. "Add expense".
  final String label;
  final VoidCallback? onPressed;
  final IconData icon;
  final Widget child;

  @override
  State<ShellAddAction> createState() => _ShellAddActionState();
}

class _ShellAddActionState extends State<ShellAddAction> {
  // Changing the list notifies the shell, which must not be marked dirty
  // while this subtree is building or being torn down — hence after the frame.
  void _update(List<_ShellAddActionState> Function() next) {
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _shellActions.value = next();
    });
  }

  /// On top of its own navigator, and that navigator is [branch].
  bool _isOnTopOf(GlobalKey<NavigatorState> branch) =>
      mounted &&
      (ModalRoute.of(context)?.isCurrent ?? false) &&
      Navigator.of(context).widget.key == branch;

  @override
  void initState() {
    super.initState();
    _update(() => [..._shellActions.value, this]);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Depending on the route re-runs this when the screen is covered or
    // uncovered (`isCurrent` flips), which is when the shell must re-pick.
    ModalRoute.of(context);
    _update(() => [..._shellActions.value]);
  }

  @override
  void didUpdateWidget(ShellAddAction oldWidget) {
    super.didUpdateWidget(oldWidget);
    // The circle appears or disappears when the action becomes (un)available.
    if ((oldWidget.onPressed == null) != (widget.onPressed == null)) {
      _update(() => [..._shellActions.value]);
    }
  }

  @override
  void dispose() {
    _update(() => [
          for (final s in _shellActions.value)
            if (s != this) s,
        ]);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Bottom-tab shell: at most five tabs in a floating ink pill, with the
/// current screen's add action as a circle beside it. `extendBody` lets
/// content scroll behind the bar; scrollables add `navBarInset` so nothing
/// ends hidden under it.
class RoleShell extends ConsumerWidget {
  const RoleShell({
    super.key,
    required this.navigationShell,
    required this.tabs,
  });

  final StatefulNavigationShell navigationShell;
  final List<ShellTab> tabs;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The unread badge rides on the tab flagged [ShellTab.showsUnreadBadge]
    // (tenant shell's Alerts tab only — the owner shell has no Alerts tab and
    // surfaces unread via the bell instead).
    final unread = ref.watch(unreadCountProvider).valueOrNull ?? 0;
    final branch = navigationShell
        .route.branches[navigationShell.currentIndex].navigatorKey;
    return Scaffold(
      extendBody: true,
      body: navigationShell,
      bottomNavigationBar: ValueListenableBuilder(
        valueListenable: _shellActions,
        builder: (context, actions, _) {
          final top =
              actions.where((s) => s._isOnTopOf(branch)).lastOrNull;
          final add = top?.widget;
          final onAdd = add?.onPressed;
          return PillNavBar(
            selectedIndex: navigationShell.currentIndex,
            onSelect: (index) => navigationShell.goBranch(
              index,
              initialLocation: index == navigationShell.currentIndex,
            ),
            action: add == null || onAdd == null
                ? null
                : PillNavAction(
                    label: add.label,
                    icon: add.icon,
                    targetKey: add.targetKey,
                    // Read at tap time: the bar only rebuilds when the set of
                    // actions changes, so a captured closure would go stale.
                    onPressed: () => top?.widget.onPressed?.call(),
                  ),
            items: [
              for (final tab in tabs)
                PillNavItem(
                  label: tab.label(context.l10n),
                  icon: tab.icon,
                  selectedIcon: tab.selectedIcon,
                  badgeCount: tab.showsUnreadBadge ? unread : null,
                ),
            ],
          );
        },
      ),
    );
  }
}
