import 'package:boarding_house/core/widgets/pill_nav_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/test_theme.dart';

const _tenantTabs = [
  PillNavItem(
      label: 'Home', icon: Icons.home_outlined, selectedIcon: Icons.home),
  PillNavItem(
      label: 'Bills',
      icon: Icons.receipt_long_outlined,
      selectedIcon: Icons.receipt_long),
  PillNavItem(
      label: 'Tickets',
      icon: Icons.support_agent_outlined,
      selectedIcon: Icons.support_agent),
  PillNavItem(
      label: 'Alerts',
      icon: Icons.notifications_outlined,
      selectedIcon: Icons.notifications),
  PillNavItem(
      label: 'Profile',
      icon: Icons.person_outline,
      selectedIcon: Icons.person),
];

const _ownerTabs = [
  PillNavItem(
      label: 'Dashboard',
      icon: Icons.space_dashboard_outlined,
      selectedIcon: Icons.space_dashboard),
  PillNavItem(
      label: 'Rooms',
      icon: Icons.meeting_room_outlined,
      selectedIcon: Icons.meeting_room),
  PillNavItem(
      label: 'Payments',
      icon: Icons.payments_outlined,
      selectedIcon: Icons.payments),
  PillNavItem(
      label: 'Tickets',
      icon: Icons.support_agent_outlined,
      selectedIcon: Icons.support_agent),
  PillNavItem(
      label: 'Profile',
      icon: Icons.person_outline,
      selectedIcon: Icons.person),
];

// One shared instance: a fresh ThemeData per pump would make MaterialApp's
// AnimatedTheme run a lerp between equal-but-not-identical themes, leaving
// animations running in tests that assert none.
final _theme = testLightTheme();

Widget _harness({
  required int selectedIndex,
  ValueChanged<int>? onSelect,
  List<PillNavItem> items = _tenantTabs,
  bool disableAnimations = false,
}) {
  return MaterialApp(
    theme: _theme,
    home: Builder(
      builder: (context) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(disableAnimations: disableAnimations),
        child: Scaffold(
          extendBody: true,
          body: const SizedBox.expand(),
          bottomNavigationBar: PillNavBar(
            selectedIndex: selectedIndex,
            onSelect: onSelect ?? (_) {},
            items: items,
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('tapping an unselected tab reports its index', (tester) async {
    int? tapped;
    await tester.pumpWidget(
        _harness(selectedIndex: 0, onSelect: (i) => tapped = i));
    await tester.tap(find.byIcon(Icons.receipt_long_outlined));
    await tester.pumpAndSettle();
    expect(tapped, 1);
  });

  testWidgets('selected tab uses filled icon, others stay outlined',
      (tester) async {
    await tester.pumpWidget(_harness(selectedIndex: 0));
    expect(find.byIcon(Icons.home), findsOneWidget);
    expect(find.byIcon(Icons.home_outlined), findsNothing);
    expect(find.byIcon(Icons.receipt_long_outlined), findsOneWidget);
    expect(find.byIcon(Icons.receipt_long), findsNothing);
  });

  testWidgets('exposes semantic labels with selected state', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_harness(selectedIndex: 0));
    expect(
      tester.getSemantics(find.bySemanticsLabel('Home')),
      isSemantics(isSelected: true, isButton: true),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Bills')),
      isSemantics(isButton: true),
    );
    handle.dispose();
  });

  testWidgets('badge shows count, caps at 9+, hides at zero and null',
      (tester) async {
    const items = [
      PillNavItem(
          label: 'Home', icon: Icons.home_outlined, selectedIcon: Icons.home),
      PillNavItem(
          label: 'Alerts',
          icon: Icons.notifications_outlined,
          selectedIcon: Icons.notifications,
          badgeCount: 3),
      PillNavItem(
          label: 'Bills',
          icon: Icons.receipt_long_outlined,
          selectedIcon: Icons.receipt_long,
          badgeCount: 12),
      PillNavItem(
          label: 'Tickets',
          icon: Icons.support_agent_outlined,
          selectedIcon: Icons.support_agent,
          badgeCount: 0),
    ];
    await tester.pumpWidget(_harness(selectedIndex: 0, items: items));
    expect(find.text('3'), findsOneWidget);
    expect(find.text('9+'), findsOneWidget);
    expect(find.text('0'), findsNothing);
  });

  testWidgets('badge count is part of the semantic label', (tester) async {
    final handle = tester.ensureSemantics();
    const items = [
      PillNavItem(
          label: 'Home', icon: Icons.home_outlined, selectedIcon: Icons.home),
      PillNavItem(
          label: 'Alerts',
          icon: Icons.notifications_outlined,
          selectedIcon: Icons.notifications,
          badgeCount: 3),
    ];
    await tester.pumpWidget(_harness(selectedIndex: 0, items: items));
    expect(find.bySemanticsLabel('Alerts, 3 new'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('selection change animates, then settles', (tester) async {
    await tester.pumpWidget(_harness(selectedIndex: 0));
    await tester.pumpWidget(_harness(selectedIndex: 1));
    await tester.pump(const Duration(milliseconds: 50));
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byIcon(Icons.receipt_long), findsOneWidget);
  });

  testWidgets('reduced motion switches instantly with no running animations',
      (tester) async {
    await tester
        .pumpWidget(_harness(selectedIndex: 0, disableAnimations: true));
    await tester
        .pumpWidget(_harness(selectedIndex: 1, disableAnimations: true));
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);
    expect(find.byIcon(Icons.receipt_long), findsOneWidget);
  });

  testWidgets('Dashboard pill fits a 360dp-wide phone without overflow',
      (tester) async {
    tester.view.physicalSize = const Size(360 * 3, 720 * 3);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_harness(selectedIndex: 0, items: _ownerTabs));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    // Switch away and back at this width too.
    await tester.pumpWidget(_harness(selectedIndex: 2, items: _ownerTabs));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('the add action is a labelled circle beside the bar',
      (tester) async {
    final handle = tester.ensureSemantics();
    var added = 0;
    await tester.pumpWidget(MaterialApp(
      theme: _theme,
      home: Scaffold(
        extendBody: true,
        body: const SizedBox.expand(),
        bottomNavigationBar: PillNavBar(
          selectedIndex: 0,
          onSelect: (_) {},
          items: _ownerTabs,
          action: PillNavAction(label: 'Add expense', onPressed: () => added++),
        ),
      ),
    ));
    expect(
      tester.getSemantics(find.bySemanticsLabel('Add expense')),
      isSemantics(isButton: true),
    );
    await tester.tap(find.byIcon(Icons.add));
    expect(added, 1);
    // The circle is the tap target: 60, well over the 44 floor.
    final circle = find.ancestor(
      of: find.byIcon(Icons.add),
      matching: find.byType(InkWell),
    );
    expect(tester.getSize(circle.first), const Size.square(60));
    handle.dispose();
  });

  testWidgets('bar plus action circle fits a 360dp-wide phone', (tester) async {
    tester.view.physicalSize = const Size(360 * 3, 720 * 3);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    Widget bar(int index) => MaterialApp(
          theme: _theme,
          home: Scaffold(
            bottomNavigationBar: PillNavBar(
              selectedIndex: index,
              onSelect: (_) {},
              items: _ownerTabs,
              action: PillNavAction(label: 'Add', onPressed: () {}),
            ),
          ),
        );
    await tester.pumpWidget(bar(0));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(bar(2));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
