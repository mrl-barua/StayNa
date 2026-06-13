import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../widgets/pill_nav_bar.dart';

class ShellTab {
  const ShellTab({
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

/// Bottom-tab shell (MASTER.md navigation rules: max 5 tabs, floating pill
/// nav — the selected tab expands into an accent pill with its label, the
/// rest are icon-only with tooltips/semantics). `extendBody` lets content
/// scroll behind the floating bar; scrollables with explicit padding add
/// `navBarInset` so nothing ends hidden under it.
class RoleShell extends StatelessWidget {
  const RoleShell({
    super.key,
    required this.navigationShell,
    required this.tabs,
  });

  final StatefulNavigationShell navigationShell;
  final List<ShellTab> tabs;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      body: navigationShell,
      bottomNavigationBar: PillNavBar(
        selectedIndex: navigationShell.currentIndex,
        onSelect: (index) => navigationShell.goBranch(
          index,
          initialLocation: index == navigationShell.currentIndex,
        ),
        items: [
          for (final tab in tabs)
            PillNavItem(
              label: tab.label,
              icon: tab.icon,
              selectedIcon: tab.selectedIcon,
            ),
        ],
      ),
    );
  }
}
