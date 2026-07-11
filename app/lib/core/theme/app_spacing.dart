import 'package:flutter/widgets.dart';

/// Spacing tokens (design-system/MASTER.md: 4/8 scale — 4, 8, 12, 16, 24,
/// 32, 48). Use these instead of magic numbers so screens share one rhythm.
abstract final class Insets {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;
  static const double xxxl = 48;

  /// Standard screen gutter (MASTER.md: 16; 24+ on tablets/landscape).
  static const double gutter = lg;

  /// Horizontal screen padding at the standard gutter.
  static const EdgeInsets screenH = EdgeInsets.symmetric(horizontal: gutter);

  /// All-around padding for card interiors and full empty/error states.
  static const EdgeInsets card = EdgeInsets.all(lg);
}

/// Pre-built `SizedBox` gaps on the 4/8 grid — `const`-friendly replacements
/// for ad-hoc `SizedBox(height: …)` between widgets.
abstract final class Gaps {
  static const h4 = SizedBox(height: Insets.xs);
  static const h8 = SizedBox(height: Insets.sm);
  static const h12 = SizedBox(height: Insets.md);
  static const h16 = SizedBox(height: Insets.lg);
  static const h24 = SizedBox(height: Insets.xl);
  static const h32 = SizedBox(height: Insets.xxl);
  static const h48 = SizedBox(height: Insets.xxxl);

  static const w4 = SizedBox(width: Insets.xs);
  static const w8 = SizedBox(width: Insets.sm);
  static const w12 = SizedBox(width: Insets.md);
  static const w16 = SizedBox(width: Insets.lg);
  static const w24 = SizedBox(width: Insets.xl);
}

/// Corner radius tokens (MASTER.md: 8 buttons/inputs, 12 cards/sheets,
/// full for avatars/chips/pills).
abstract final class AppRadius {
  static const double control = 8;
  static const double card = 12;
  static const double full = 999;

  static final BorderRadius controlAll = BorderRadius.circular(control);
  static final BorderRadius cardAll = BorderRadius.circular(card);
  static final BorderRadius pill = BorderRadius.circular(full);
}

/// Icon size tokens (MASTER.md: one set, 24dp standard).
abstract final class IconSizes {
  /// Inline with small text (badges, footers).
  static const double sm = 16;

  /// Dense trailing/leading affordances.
  static const double md = 20;

  /// Standard icon size.
  static const double lg = 24;

  /// Empty-state / hero icons.
  static const double xl = 48;
}
