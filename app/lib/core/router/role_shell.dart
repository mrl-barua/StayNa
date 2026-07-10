import 'package:flutter/material.dart';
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

/// Bottom-tab shell (MASTER.md navigation rules: max 5 tabs, floating pill
/// nav — the selected tab expands into an accent pill with its label, the
/// rest are icon-only with tooltips/semantics). `extendBody` lets content
/// scroll behind the floating bar; scrollables with explicit padding add
/// `navBarInset` so nothing ends hidden under it.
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
              label: tab.label(context.l10n),
              icon: tab.icon,
              selectedIcon: tab.selectedIcon,
              badgeCount: tab.showsUnreadBadge ? unread : null,
            ),
        ],
      ),
    );
  }
}
