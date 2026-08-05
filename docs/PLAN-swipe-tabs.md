# Plan — Swipe-to-slide between bottom-nav tabs

**Goal:** Add horizontal paging between bottom-nav tabs in both the tenant and
owner shells, as an *additive* shortcut alongside the existing pill-nav taps.
Swiping must never break Cupertino swipe-back, `flutter_slidable` row actions,
or any current tab/scroll/form state.

## Locked decisions (from grill session)

| # | Decision | Choice |
|---|----------|--------|
| 1 | Feature | Horizontal paging between bottom-nav tabs |
| 2 | When active | **Root-only** — only when the visible branch has no detail pushed |
| 3 | Scope | **Both** shells, all adjacent pairs, **no wrap-around** |
| 4 | Pill-nav coupling | **Snap-on-settle** — nav morphs on commit; `PillNavBar` contract untouched |
| 5 | Tap vs swipe | **Tap = instant jump, swipe = animated slide** |
| 6 | State retention | **Keep all tabs alive** (matches today's `IndexedStack`) |
| 7 | Haptics | **Light/selection haptic on swipe-commit only** (not tap, not mid-drag) |
| 8 | Accessibility | **Respect reduce-motion** (instant settle); nav buttons are the screen-reader path |
| 9 | Discoverability | **No hint** — pill nav stays the primary, obvious affordance |

## Current architecture (baseline)

- `lib/core/router/app_router.dart` — two `StatefulShellRoute.indexedStack`
  routes (tenant `/t/*`, owner `/o/*`), 5 branches each. Branch roots use
  `NoTransitionPage`; details use `bubbleRevealPage`; modals use
  `MaterialPage(fullscreenDialog: true)`.
- `lib/core/router/role_shell.dart` — `RoleShell` renders `navigationShell`
  directly as the Scaffold `body`, with `PillNavBar` as `bottomNavigationBar`
  and `extendBody: true`.
- `lib/core/widgets/pill_nav_bar.dart` — discrete `selectedIndex` + `onSelect`.
  **Contract unchanged by this work.**
- `lib/core/utils/haptics.dart` — semantic haptics; no selection method yet.

`StatefulShellRoute.indexedStack` does not expose individual branch widgets, so
a `PageView` is impossible without moving to the general
`StatefulShellRoute(navigatorContainerBuilder:)` form, which hands us the list
of branch `Navigator`s to host ourselves.

---

## Step 0 — De-risk spike: per-branch "can pop" gating (do this FIRST)

The single real risk is decision #2: the pager must be swipeable only when the
**active branch is at its root**, and frozen the moment a detail is pushed.
Prove this reads cleanly before refactoring both shells.

- Each `StatefulShellBranch` already owns a `navigatorKey` (auto-created; we
  will pass explicit keys so the shell can read them).
- Gating signal for the active branch:
  `branchKeys[currentIndex].currentState?.canPop() ?? false`.
- Rebuild trigger: branch navigators don't notify the shell on push/pop, so
  wrap the active branch's `Navigator` content such that the shell re-evaluates
  on route changes — either a `NavigatorObserver` per branch that bumps a
  `ValueNotifier`, or recompute in `RoleShell.build` keyed off go_router's
  `GoRouterState` depth. Prefer the observer: deterministic, no string parsing.
- **Exit criteria for the spike:** in the tenant shell, swiping is enabled on a
  branch root, disabled after pushing a bill detail, and re-enabled after
  popping back — verified on the physical device.

If the observer approach proves flaky, fall back to: keep
`NeverScrollableScrollPhysics` as default and only enable swipe when
`GoRouterState.of(context).fullPath` equals the branch's root path.

---

## Step 1 — `Haptics`: add a selection tick

`lib/core/utils/haptics.dart`

```dart
/// A swipe committed to a new tab (selection change). Lighter than [impact];
/// deliberately NOT wired into tab taps.
static void selection() => HapticFeedback.selectionClick();
```

Keeps the "key moments only, not ordinary taps" doctrine: only the *swipe*
commit fires it; pill-nav taps stay silent as today.

---

## Step 2 — `SwipeableShellBody` widget (new)

New file `lib/core/widgets/swipeable_shell_body.dart`. Owns the `PageView` and
all the coupling logic so `RoleShell` stays thin.

Inputs:
- `StatefulNavigationShell navigationShell` — for `currentIndex` + `goBranch`.
- `List<Widget> branches` — the branch navigators from
  `navigatorContainerBuilder`.
- `List<GlobalKey<NavigatorState>> branchKeys` — for `canPop` gating.

Behavior:
- Hosts a `PageView` with a `PageController(initialPage: currentIndex)`.
- **Keep-alive:** wrap each branch child in an `AutomaticKeepAlive` (or build
  with `AutomaticKeepAliveClientMixin` wrappers) so off-screen tabs retain
  scroll/form state — `PageView` defaults would drop non-adjacent pages.
  `physics` must still allow all branches to stay mounted; combine with
  `Offstage`/`TickerMode` so kept-alive offscreen branches don't animate.
- **Physics gating (#2):** `physics = activeBranchCanPop ?
  NeverScrollableScrollPhysics() : <swipeable>`. No wrap (#3): default
  `ClampingScrollPhysics`-style edge, no looping.
- **Commit (#4, #7):** `onPageChanged` (settled) → if index differs from
  `navigationShell.currentIndex`, call `navigationShell.goBranch(index)` and
  `Haptics.selection()`. The pill nav morphs as a consequence of the index
  change — no `PillNavBar` change.
- **External → pager sync (#5):** when `navigationShell.currentIndex` changes
  from a *tap* (detect: change not originating from `onPageChanged`), call
  `pageController.jumpToPage(index)` (instant). Under reduce-motion, all
  programmatic moves use `jumpToPage`.
- **Reduce motion (#8):** read `MediaQuery.disableAnimationsOf(context)`;
  swipe gesture stays live (direct manipulation), settle/jumps are instant.
- Guard against the feedback loop between `goBranch` and `jumpToPage` with a
  small "programmatic move in progress" flag.

---

## Step 3 — `RoleShell`: host the swipeable body

`lib/core/router/role_shell.dart`

- Keep the Scaffold, `extendBody`, `PillNavBar`, and unread-badge wiring
  exactly as-is.
- Replace `body: navigationShell` with
  `body: SwipeableShellBody(navigationShell: …, branches: …, branchKeys: …)`.
- `RoleShell` now needs the branch children + keys, which come from the router
  (Step 4). Extend its constructor to accept `branches` and `branchKeys`, or
  have it consume what `navigatorContainerBuilder` provides.

---

## Step 4 — Router: move both shells to `navigatorContainerBuilder`

`lib/core/router/app_router.dart`

- For **both** `StatefulShellRoute`s, switch from `.indexedStack` to:

  ```dart
  StatefulShellRoute(
    builder: (context, state, navigationShell) =>
        RoleShell(navigationShell: navigationShell, tabs: _tenantTabs),
    navigatorContainerBuilder: (context, navigationShell, children) =>
        SwipeableShellBody(
          navigationShell: navigationShell,
          branches: children,
          branchKeys: _tenantBranchKeys,
        ),
    branches: [ /* unchanged, but each StatefulShellBranch gets an explicit
                   navigatorKey from _tenantBranchKeys */ ],
  )
  ```

  (Decide whether `RoleShell` or the `navigatorContainerBuilder` directly hosts
  `SwipeableShellBody`; simplest is `navigatorContainerBuilder` builds the body
  and `builder` wraps it with the Scaffold/nav via `RoleShell`. Reconcile so
  there's exactly one `SwipeableShellBody` per shell.)

- Declare `_tenantBranchKeys` / `_ownerBranchKeys` as top-level
  `List<GlobalKey<NavigatorState>>` (5 each), passed to both the branches and
  the container.
- **Unchanged:** all branch routes, `NoTransitionPage` roots,
  `bubbleRevealPage` details, fullscreen-dialog modals, redirect logic.

---

## Step 5 — Verify on device (no emulator — project rule)

Per `CLAUDE.md`: USB device only.
`adb reverse tcp:3001 tcp:3001` +
`flutter run --dart-define=API_BASE_URL=http://127.0.0.1:3001`.

Checklist:
1. Tenant: swipe Home↔Bills↔Tickets↔Alerts↔Profile; pill morphs on settle;
   light haptic on each commit.
2. Owner: swipe Dashboard↔Rooms↔Payments↔Tickets↔Profile.
3. No wrap: swipe-left on first tab / swipe-right on last tab = soft edge.
4. Push a bill/room/ticket detail → horizontal swipe pops (Cupertino back),
   does NOT change tabs; pop back → tab-swipe re-enabled.
5. Owner list rows: `flutter_slidable` reveal still works at branch root.
6. Tap a far tab → instant jump (no slide-through); swipe → animated slide.
7. Swipe away from a scrolled list / half-filled form and back → state intact.
8. Re-tap active tab → still pops that branch to root (existing behavior).
9. Reduce-motion ON (OS setting): swipe still works, settles instantly.
10. TalkBack: tabs reachable + labeled via pill-nav buttons.

---

## Out of scope (explicitly)

- Continuous pill-morph tracking during drag (chose snap-on-settle).
- Wrap-around looping.
- First-run coachmark / page-dot affordance.
- Any change to `PillNavBar`'s public contract or the bubble transition.

## Risk register

- **R1 (high):** per-branch `canPop` gating reliability → mitigated by Step 0
  spike + observer approach + fullPath fallback.
- **R2 (med):** `PageView` keep-alive vs `goBranch` lazy branch loading — ensure
  first visit to a never-opened tab still builds correctly when reached by
  swipe, not just tap.
- **R3 (low):** feedback loop `goBranch`↔`jumpToPage` → guarded by an
  in-progress flag.
