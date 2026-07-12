import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../l10n/l10n.dart';
import '../../domain/dashboard_summary.dart';

/// Donut showing the share of room slots currently filled, with the rate and
/// occupied/capacity in the centre.
class OccupancyDonut extends StatelessWidget {
  const OccupancyDonut({super.key, required this.occupancy});

  final Occupancy occupancy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.colors;
    final hasData = occupancy.capacity > 0;
    final filled = occupancy.rate.clamp(0.0, 1.0);
    final pct = (occupancy.rate * 100).round();

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(context.l10n.dashboardOccupancyLabel,
                style: theme.textTheme.titleSmall),
            const SizedBox(height: 12),
            SizedBox(
              height: 120,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  PieChart(
                    PieChartData(
                      startDegreeOffset: -90,
                      sectionsSpace: 0,
                      centerSpaceRadius: 38,
                      sections: hasData
                          ? [
                              PieChartSectionData(
                                value: filled,
                                color: colors.accent,
                                radius: 14,
                                showTitle: false,
                              ),
                              PieChartSectionData(
                                value: 1 - filled,
                                color: colors.divider,
                                radius: 14,
                                showTitle: false,
                              ),
                            ]
                          : [
                              PieChartSectionData(
                                value: 1,
                                color: colors.divider,
                                radius: 14,
                                showTitle: false,
                              ),
                            ],
                    ),
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        hasData ? '$pct%' : '—',
                        style: theme.textTheme.titleLarge!
                            .copyWith(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        '${occupancy.occupied}/${occupancy.capacity}',
                        style: theme.textTheme.labelSmall!
                            .copyWith(color: colors.textSecondary),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
