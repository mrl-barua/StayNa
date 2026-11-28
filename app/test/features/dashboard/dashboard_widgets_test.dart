import 'package:boarding_house/features/dashboard/application/dashboard_providers.dart';
import 'package:boarding_house/features/dashboard/domain/dashboard_summary.dart';
import 'package:boarding_house/features/dashboard/presentation/widgets/dashboard_analytics_section.dart';
import 'package:boarding_house/features/dashboard/presentation/widgets/attention_list.dart';
import 'package:boarding_house/features/dashboard/presentation/widgets/kpi_card.dart';
import 'package:boarding_house/features/dashboard/presentation/widgets/occupancy_donut.dart';
import 'package:boarding_house/features/dashboard/presentation/widgets/revenue_chart.dart';
import 'package:boarding_house/l10n/gen/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/test_theme.dart';

DashboardSummary _summary({int occupied = 4, int capacity = 11}) =>
    DashboardSummary(
      collectedThisMonth: 7000,
      outstanding: 1234567.89,
      revenueSeries: const [
        RevenuePoint(month: '2026-10', collected: 0),
        RevenuePoint(month: '2026-11', collected: 7000),
      ],
      pendingPayments: const MoneyCount(count: 2, total: 740),
      overdueBills: const MoneyCount(count: 3, total: 4970),
      occupancy: Occupancy(
        occupied: occupied,
        capacity: capacity,
        rate: capacity == 0 ? 0 : occupied / capacity,
      ),
      activeTenants: 4,
      openTickets: 1,
    );

/// Phone-width smoke render: any overflow or unbounded-height error fails.
Future<void> _pump(WidgetTester tester, ThemeData theme, DashboardSummary s) {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  return tester.pumpWidget(
    MaterialApp(
      theme: theme,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: OccupancyDonut(occupancy: s.occupancy)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: KpiCard(
                      label: 'Outstanding',
                      value: '₱${s.outstanding}',
                    ),
                  ),
                ],
              ),
            ),
            RevenueChart(series: s.revenueSeries),
            AttentionList(summary: s),
          ],
        ),
      ),
    ),
  );
}

void main() {
  for (final (name, theme) in [
    ('light', testLightTheme()),
    ('dark', testDarkTheme()),
  ]) {
    testWidgets('dashboard widgets lay out at phone width ($name)',
        (tester) async {
      await _pump(tester, theme, _summary());
      expect(find.text('4 of 11'), findsOneWidget);
      expect(find.text('Payments to review'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('occupancy tile survives zero and large capacity',
      (tester) async {
    await _pump(tester, testLightTheme(), _summary(occupied: 0, capacity: 0));
    expect(find.text('0 of 0'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await _pump(
      tester,
      testLightTheme(),
      _summary(occupied: 180, capacity: 240),
    );
    expect(find.text('180 of 240'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final (name, theme) in [
    ('light', testLightTheme()),
    ('dark', testDarkTheme()),
  ]) {
    testWidgets('analytics section shows the hero and review strip ($name)',
        (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            dashboardSummaryProvider.overrideWith((ref) async => _summary()),
          ],
          child: MaterialApp(
            theme: theme,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: ListView(children: const [DashboardAnalyticsSection()]),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Collected this month'), findsOneWidget);
      expect(find.text('Payments to review: 2'), findsOneWidget);
      expect(find.textContaining('Review ₱740'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('analytics error state fits at phone width', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dashboardSummaryProvider
              .overrideWith((ref) async => throw Exception('offline')),
        ],
        child: MaterialApp(
          theme: testLightTheme(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: ListView(children: const [DashboardAnalyticsSection()]),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Try again'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
