import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../utils/haptics.dart';

/// Hosts the branch navigators of a [StatefulShellRoute] in a horizontally
/// swipeable [PageView], so users can slide between bottom-nav tabs in
/// addition to tapping the pill nav (DESIGN.md: swipe is an additive shortcut,
/// never the only path — the pill nav stays the primary, screen-reader-safe
/// affordance).
///
/// Wired as the route's `navigatorContainerBuilder`; [RoleShell] is unchanged
/// and still renders `navigationShell` as the Scaffold body, which delegates to
/// this container.
///
/// Behaviour (per grill decisions):
///  - **Root-only swiping:** the pager freezes the moment the active branch can
///    pop (a detail is pushed) so Cupertino swipe-back and `flutter_slidable`
///    row actions keep the horizontal axis. It re-enables on pop.
///  - **Snap-on-settle:** a swipe drives `goBranch` only once the page settles,
///    leaving `PillNavBar`'s discrete `selectedIndex` contract untouched.
///  - **Tap = instant jump:** when the index changes from a tab tap, the pager
///    jumps without sliding through intermediate pages.
///  - **Keep-alive:** every branch stays mounted, matching the prior
///    `IndexedStack` (no scroll/form reset on swipe-away-and-back).
///  - **Reduce motion:** the gesture (direct manipulation) stays live; only
///    programmatic moves are instant.
class SwipeableShellBody extends StatefulWidget {
  const SwipeableShellBody({
    super.key,
    required this.navigationShell,
    required this.branches,
    required this.branchKeys,
  });

  final StatefulNavigationShell navigationShell;

  /// The branch navigator widgets handed in by `navigatorContainerBuilder`.
  final List<Widget> branches;

  /// One key per branch, matching `StatefulShellBranch.navigatorKey`, used to
  /// read each branch's `canPop` for the root-only gate.
  final List<GlobalKey<NavigatorState>> branchKeys;

  @override
  State<SwipeableShellBody> createState() => _SwipeableShellBodyState();
}

class _SwipeableShellBodyState extends State<SwipeableShellBody> {
  late final PageController _controller =
      PageController(initialPage: widget.navigationShell.currentIndex);

  // The branch navigators don't notify this container on push/pop, so we
  // listen to the router and re-evaluate the active branch's `canPop` (which
  // gates the pager's physics) on every navigation change.
  GoRouter? _router;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final router = GoRouter.of(context);
    if (router != _router) {
      _router?.routerDelegate.removeListener(_onNavChanged);
      _router = router;
      _router!.routerDelegate.addListener(_onNavChanged);
    }
  }

  void _onNavChanged() {
    if (mounted) setState(() {}); // re-read canPop -> physics
  }

  @override
  void dispose() {
    _router?.routerDelegate.removeListener(_onNavChanged);
    _controller.dispose();
    super.dispose();
  }

  void _onPageSettled(int index) {
    final shell = widget.navigationShell;
    // Only a real swipe lands on a different index; a programmatic jump settles
    // on the already-current index and is intentionally ignored here.
    if (index != shell.currentIndex) {
      Haptics.selection();
      shell.goBranch(index);
    }
  }

  @override
  Widget build(BuildContext context) {
    final target = widget.navigationShell.currentIndex;

    // Keep the pager in lockstep with index changes that didn't come from a
    // swipe (a tab tap, or `goBranch` re-selecting the current branch). Tap =
    // instant jump (no slide-through); also the reduce-motion path.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_controller.hasClients) return;
      final current = _controller.page?.round() ?? _controller.initialPage;
      if (current != target) _controller.jumpToPage(target);
    });

    // Root-only gate: freeze the pager while the visible branch can pop.
    final canPop = widget.branchKeys[target].currentState?.canPop() ?? false;

    return PageView(
      controller: _controller,
      physics: canPop ? const NeverScrollableScrollPhysics() : null,
      onPageChanged: _onPageSettled,
      children: [
        for (final branch in widget.branches) _KeepAliveBranch(child: branch),
      ],
    );
  }
}

/// Keeps an off-screen branch mounted so its scroll offset, in-flight data and
/// half-filled forms survive a swipe to another tab and back — `PageView`
/// would otherwise drop non-adjacent pages.
class _KeepAliveBranch extends StatefulWidget {
  const _KeepAliveBranch({required this.child});

  final Widget child;

  @override
  State<_KeepAliveBranch> createState() => _KeepAliveBranchState();
}

class _KeepAliveBranchState extends State<_KeepAliveBranch>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
