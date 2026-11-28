import 'package:flutter/material.dart';

import '../../../../core/widgets/app_card.dart';

/// A half-width stat tile: label, one prominent value, optional note.
/// Designed to sit two-up in a row.
class KpiCard extends StatelessWidget {
  const KpiCard({
    super.key,
    required this.label,
    required this.value,
    this.sublabel,
    this.onTap,
  });

  final String label;
  final String value;
  final String? sublabel;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => HeroCard(
        tone: HeroTone.surface,
        compact: true,
        label: label,
        amount: value,
        note: sublabel,
        onTap: onTap,
      );
}
