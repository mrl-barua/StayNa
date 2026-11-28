import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

/// The card shape: radius 28, padding 20, one tone up from the ground. No
/// border, no shadow. [nested] is the radius-20 block inside another card.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.color,
    this.padding = Insets.card,
    this.onTap,
    this.nested = false,
  });

  final Widget child;

  /// Defaults to `surface`.
  final Color? color;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final bool nested;

  @override
  Widget build(BuildContext context) {
    final radius = nested ? AppRadius.controlAll : AppRadius.cardAll;
    final theme = Theme.of(context);
    final c = context.colors;
    Widget content = Padding(padding: padding, child: child);
    if (color == null || color == c.surface) {
      // A surface pill on a surface card has no shape, so inside a card the
      // plain (outlined) button drops one tone to sunk.
      content = Theme(
        data: theme.copyWith(
          outlinedButtonTheme: OutlinedButtonThemeData(
            style: theme.outlinedButtonTheme.style?.copyWith(
              backgroundColor: WidgetStatePropertyAll(c.sunk),
            ),
          ),
        ),
        child: content,
      );
    }
    return Material(
      color: color ?? c.surface,
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(onTap: onTap, child: content),
    );
  }
}

/// Which colour field a [HeroCard] sits on.
enum HeroTone {
  /// Ink: the screen's headline number.
  ink,

  /// Butter: an amount still owed (the "money tile").
  butter,

  /// Plain surface: a neutral stat tile.
  surface,
}

/// Hero card: a 16px label, one very large amount, a 13px note. On butter it
/// is the money tile. [compact] is the half-width tile size.
class HeroCard extends StatelessWidget {
  const HeroCard({
    super.key,
    required this.label,
    required this.amount,
    this.note,
    this.tone = HeroTone.ink,
    this.compact = false,
    this.footer,
    this.onTap,
  });

  final String label;
  final String amount;
  final String? note;
  final HeroTone tone;
  final bool compact;

  /// Extra content under the note (a progress bar, an action strip).
  final Widget? footer;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final text = Theme.of(context).textTheme;
    final (bg, fg) = switch (tone) {
      HeroTone.ink => (c.ink, c.onInk),
      HeroTone.butter => (c.butter, c.onButter),
      HeroTone.surface => (c.surface, c.textPrimary),
    };
    return AppCard(
      color: bg,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: (compact ? text.titleSmall : text.bodyLarge)!
                .copyWith(color: fg),
          ),
          SizedBox(height: compact ? Insets.sm : Insets.md),
          // One line always: a long amount shrinks instead of wrapping.
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              amount,
              maxLines: 1,
              style: (compact ? text.displaySmall : text.displayLarge)!
                  .copyWith(color: fg),
            ),
          ),
          if (note != null) ...[
            SizedBox(height: compact ? Insets.sm : Insets.md),
            Text(note!, style: text.bodySmall!.copyWith(color: fg)),
          ],
          if (footer != null) ...[Gaps.h16, footer!],
        ],
      ),
    );
  }
}

/// Pill progress bar. Colours default to accent on sunk; pass the pair that
/// reads on the field it sits on.
class PillProgress extends StatelessWidget {
  const PillProgress({
    super.key,
    required this.value,
    this.color,
    this.track,
    this.semanticLabel,
  });

  /// 0–1.
  final double value;
  final Color? color;
  final Color? track;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      label: semanticLabel,
      child: ClipRRect(
        borderRadius: AppRadius.pill,
        child: LinearProgressIndicator(
          value: value.clamp(0, 1).toDouble(),
          minHeight: Insets.md,
          color: color ?? c.accent,
          backgroundColor: track ?? c.sunk,
          borderRadius: AppRadius.pill,
        ),
      ),
    );
  }
}

/// One fact on the lower half of a [BillTicket].
class TicketFact {
  const TicketFact({required this.label, required this.value, this.note});

  final String label;
  final String value;
  final String? note;
}

/// The bill "ticket": a butter top half with the amount and a progress bar,
/// a surface bottom half with up to three facts, and two ground-coloured
/// notches at the join. [settled] swaps butter for surface once nothing is
/// owed (butter is only ever behind money still owed).
class BillTicket extends StatelessWidget {
  const BillTicket({
    super.key,
    required this.label,
    required this.amount,
    required this.progress,
    required this.progressStart,
    required this.progressEnd,
    required this.facts,
    this.progressSemanticLabel,
    this.settled = false,
  });

  final String label;
  final String amount;

  /// 0–1 share already paid.
  final double progress;

  /// Captions under the bar ("₱1,500 paid" … "of ₱3,000").
  final String progressStart;
  final String progressEnd;
  final String? progressSemanticLabel;
  final List<TicketFact> facts;
  final bool settled;

  static const double _notch = 12;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final text = Theme.of(context).textTheme;
    final topBg = settled ? c.sunk : c.butter;
    final topFg = settled ? c.textPrimary : c.onButter;
    Widget notch({double? left, double? right}) => Positioned(
          top: -_notch,
          left: left,
          right: right,
          child: Container(
            width: _notch * 2,
            height: _notch * 2,
            decoration: ShapeDecoration(
              color: c.background,
              shape: const CircleBorder(),
            ),
          ),
        );
    return ClipRRect(
          borderRadius: AppRadius.cardAll,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ColoredBox(
                color: topBg,
                child: Padding(
                  padding: Insets.card,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: text.bodyLarge!.copyWith(color: topFg),
                      ),
                      Gaps.h12,
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          amount,
                          maxLines: 1,
                          style: text.displayLarge!.copyWith(color: topFg),
                        ),
                      ),
                      Gaps.h16,
                      PillProgress(
                        value: progress,
                        color: topFg,
                        track: c.surface,
                        semanticLabel: progressSemanticLabel,
                      ),
                      Gaps.h8,
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              progressStart,
                              style: text.bodySmall!.copyWith(color: topFg),
                            ),
                          ),
                          Text(
                            progressEnd,
                            style: text.bodySmall!.copyWith(color: topFg),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              // The notches hang off the lower half's top edge, so they sit on
              // the join whatever height either half takes.
              Stack(
                clipBehavior: Clip.none,
                children: [
              ColoredBox(
                color: c.surface,
                child: Padding(
                  padding: Insets.card,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final fact in facts)
                        Expanded(
                          // A gutter, so a long value shrinks instead of
                          // running into the next fact.
                          child: Padding(
                           padding: const EdgeInsets.only(right: Insets.sm),
                           child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(fact.label, style: text.bodySmall),
                              Gaps.h4,
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  fact.value,
                                  maxLines: 1,
                                  style: text.titleLarge,
                                ),
                              ),
                              if (fact.note != null) ...[
                                Gaps.h4,
                                Text(fact.note!, style: text.bodySmall),
                              ],
                            ],
                           ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
                  notch(left: -_notch),
                  notch(right: -_notch),
                ],
              ),
            ],
          ),
        );
  }
}
