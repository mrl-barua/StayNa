import 'package:boarding_house/core/widgets/async_states.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/test_theme.dart';

void main() {
  Widget wrap(Widget child) => MaterialApp(
        theme: testLightTheme(),
        home: Scaffold(body: child),
      );

  testWidgets('RefreshableEmpty shows its child and refreshes on pull',
      (tester) async {
    var refreshes = 0;
    await tester.pumpWidget(
      wrap(
        RefreshableEmpty(
          onRefresh: () async => refreshes++,
          child: const EmptyStateView(
            icon: Icons.inbox_outlined,
            title: 'Nothing here',
            message: 'Pull to refresh still works.',
          ),
        ),
      ),
    );

    expect(find.text('Nothing here'), findsOneWidget);

    // Drag down on the (non-scrolling) empty state — the wrapper's
    // always-scrollable list must hand the gesture to the RefreshIndicator.
    await tester.fling(find.text('Nothing here'), const Offset(0, 300), 1000);
    await tester.pumpAndSettle();

    expect(refreshes, 1);
  });
}
