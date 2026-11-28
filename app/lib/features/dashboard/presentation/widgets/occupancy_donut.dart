import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../l10n/l10n.dart';
import '../../domain/dashboard_summary.dart';

/// Occupancy stat tile: "4 of 11", the rate, and one pip per room slot (ink
/// for filled, sunk for empty). Past [_maxPips] slots the pips give way to a
/// single bar so the row never overflows.
class OccupancyDonut extends StatelessWidget {
  const OccupancyDonut({super.key, required this.occupancy});

  final Occupancy occupancy;

  static const _maxPips = 12;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final hasData = occupancy.capacity > 0;
    final label = l10n.dashboardOccupancyLabel;
    return HeroCard(
      tone: HeroTone.surface,
      compact: true,
      label: label,
      amount: l10n.dashboardOccupiedOfCapacity(
        '${occupancy.occupied}',
        '${occupancy.capacity}',
      ),
      note: hasData
          ? l10n.revenueOccupiedPercent((occupancy.rate * 100).round())
          : null,
      footer: !hasData
          ? null
          : occupancy.capacity > _maxPips
              ? PillProgress(
                  value: occupancy.rate,
                  color: colors.textPrimary,
                  semanticLabel: label,
                )
              : ExcludeSemantics(
                  child: Row(
                    children: [
                      for (var i = 0; i < occupancy.capacity; i++) ...[
                        if (i > 0) const SizedBox(width: Insets.xs),
                        Expanded(
                          child: Container(
                            height: Insets.lg,
                            decoration: ShapeDecoration(
                              color: i < occupancy.occupied
                                  ? colors.textPrimary
                                  : colors.sunk,
                              shape: const StadiumBorder(),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
    );
  }
}
