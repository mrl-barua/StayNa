import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formats.dart';
import '../../../../l10n/l10n.dart';
import '../../domain/dashboard_summary.dart';

/// Line chart of collected revenue over the trailing 6 months.
class RevenueChart extends StatelessWidget {
  const RevenueChart({super.key, required this.series});

  final List<RevenuePoint> series;

  static String _monthAbbrev(AppLocalizations l10n, int mm) => switch (mm) {
        1 => l10n.reportsMonthJan,
        2 => l10n.reportsMonthFeb,
        3 => l10n.reportsMonthMar,
        4 => l10n.reportsMonthApr,
        5 => l10n.reportsMonthMay,
        6 => l10n.reportsMonthJun,
        7 => l10n.reportsMonthJul,
        8 => l10n.reportsMonthAug,
        9 => l10n.reportsMonthSep,
        10 => l10n.reportsMonthOct,
        11 => l10n.reportsMonthNov,
        _ => l10n.reportsMonthDec,
      };

  static String _monthLabel(AppLocalizations l10n, String ym) {
    final parts = ym.split('-');
    if (parts.length < 2) return ym;
    final mm = int.tryParse(parts[1]) ?? 0;
    return (mm >= 1 && mm <= 12) ? _monthAbbrev(l10n, mm) : ym;
  }

  /// Compact axis money label: ₱950, ₱10k, ₱1.5M — the full amount lives in
  /// the tooltip, the axis only needs the order of magnitude.
  static String _compactPeso(double value) {
    String trim(double v) {
      final s = v.toStringAsFixed(1);
      return s.endsWith('.0') ? s.substring(0, s.length - 2) : s;
    }

    if (value >= 1000000) return '₱${trim(value / 1000000)}M';
    if (value >= 1000) return '₱${trim(value / 1000)}k';
    return '₱${value.round()}';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colors = context.colors;
    final maxY =
        series.fold<double>(0, (m, p) => p.collected > m ? p.collected : m);
    // Headroom so the peak isn't clipped; guard the all-zero case.
    final top = maxY <= 0 ? 1.0 : maxY * 1.2;

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 16, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 16),
              child: Text(l10n.dashboardRevenueChartTitle,
                  style: theme.textTheme.titleSmall),
            ),
            SizedBox(
              height: 160,
              child: LineChart(
                LineChartData(
                  minY: 0,
                  maxY: top,
                  // Tooltip = month + exact peso amount (label, not color
                  // alone), themed to match the app's dark snackbar surface.
                  lineTouchData: LineTouchData(
                    enabled: true,
                    touchTooltipData: LineTouchTooltipData(
                      getTooltipColor: (_) => colors.textPrimary,
                      getTooltipItems: (spots) => [
                        for (final spot in spots)
                          LineTooltipItem(
                            spot.x.toInt() < 0 ||
                                    spot.x.toInt() >= series.length
                                ? formatPeso(spot.y)
                                : '${_monthLabel(l10n, series[spot.x.toInt()].month)}'
                                    '\n${formatPeso(spot.y)}',
                            theme.textTheme.labelSmall!
                                .copyWith(color: colors.surface),
                          ),
                      ],
                    ),
                  ),
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    horizontalInterval: top / 2,
                    getDrawingHorizontalLine: (_) =>
                        FlLine(color: colors.divider, strokeWidth: 1),
                  ),
                  borderData: FlBorderData(show: false),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false)),
                    rightTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false)),
                    // Minimal scale: the two gridlines (mid + top) get
                    // compact peso labels; the zero baseline stays unlabeled.
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        interval: top / 2,
                        reservedSize: 44,
                        getTitlesWidget: (value, _) {
                          if (value <= 0) return const SizedBox.shrink();
                          return Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: Text(
                              _compactPeso(value),
                              textAlign: TextAlign.right,
                              style: theme.textTheme.labelSmall!
                                  .copyWith(color: colors.textSecondary),
                            ),
                          );
                        },
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        interval: 1,
                        getTitlesWidget: (value, _) {
                          final i = value.toInt();
                          if (i < 0 || i >= series.length) {
                            return const SizedBox.shrink();
                          }
                          return Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              _monthLabel(l10n, series[i].month),
                              style: theme.textTheme.labelSmall!
                                  .copyWith(color: colors.textSecondary),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  lineBarsData: [
                    LineChartBarData(
                      spots: [
                        for (var i = 0; i < series.length; i++)
                          FlSpot(i.toDouble(), series[i].collected),
                      ],
                      isCurved: true,
                      color: colors.accent,
                      barWidth: 3,
                      dotData: const FlDotData(show: false),
                      belowBarData: BarAreaData(
                        show: true,
                        color: colors.accent.withValues(alpha: 0.12),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
